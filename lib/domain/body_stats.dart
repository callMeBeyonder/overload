import 'models.dart';

/// One calendar week's average bodyweight (weeks start Monday).
class WeeklyBodyweightAverage {
  const WeeklyBodyweightAverage({
    required this.weekStart,
    required this.avgKg,
    required this.entries,
  });

  final DateTime weekStart;
  final double avgKg;
  final int entries;

  @override
  bool operator ==(Object other) =>
      other is WeeklyBodyweightAverage &&
      other.weekStart == weekStart &&
      other.avgKg == avgKg &&
      other.entries == entries;

  @override
  int get hashCode => Object.hash(weekStart, avgKg, entries);
}

/// Groups bodyweight entries into Monday-start weeks and averages each week,
/// so daily noise smooths into a trend line.
List<WeeklyBodyweightAverage> weeklyBodyweightAverages(
  List<BodyweightEntry> entries,
) {
  final sums = <DateTime, double>{};
  final counts = <DateTime, int>{};
  for (final entry in entries) {
    // Calendar-day arithmetic via UTC avoids DST midnight shifts splitting a
    // single Monday-start week into two groups.
    final utcDay = DateTime.utc(
      entry.date.year,
      entry.date.month,
      entry.date.day,
    );
    final mondayUtc = utcDay.subtract(Duration(days: utcDay.weekday - 1));
    final monday = DateTime(mondayUtc.year, mondayUtc.month, mondayUtc.day);
    sums[monday] = (sums[monday] ?? 0) + entry.weightKg;
    counts[monday] = (counts[monday] ?? 0) + 1;
  }
  final weeks = sums.keys.toList()..sort();
  return [
    for (final week in weeks)
      WeeklyBodyweightAverage(
        weekStart: week,
        avgKg: sums[week]! / counts[week]!,
        entries: counts[week]!,
      ),
  ];
}

/// Strength score (total best estimated 1RM / bodyweight) at one point in
/// time, using only lifts performed on or before [date].
class StrengthScorePoint {
  const StrengthScorePoint({
    required this.date,
    required this.score,
    required this.totalKg,
    required this.bodyweightKg,
  });

  final DateTime date;
  final double score;
  final double totalKg;
  final double bodyweightKg;

  @override
  bool operator ==(Object other) =>
      other is StrengthScorePoint &&
      other.date == date &&
      other.score == score &&
      other.totalKg == totalKg &&
      other.bodyweightKg == bodyweightKg;

  @override
  int get hashCode => Object.hash(date, score, totalKg, bodyweightKg);
}

/// Recomputes the strength score at every bodyweight entry: for each lift in
/// [historiesByExerciseId], the best estimated 1RM from sessions on or before
/// the entry date, summed and divided by that entry's weight. Entries before
/// any recorded lift are skipped.
List<StrengthScorePoint> strengthScoreSeries({
  required List<BodyweightEntry> entries,
  required Map<int, List<ExerciseHistoryPoint>> historiesByExerciseId,
}) {
  final sorted = [...entries]..sort((a, b) => a.date.compareTo(b.date));
  final points = <StrengthScorePoint>[];
  for (final entry in sorted) {
    if (entry.weightKg <= 0) continue;
    var total = 0.0;
    for (final history in historiesByExerciseId.values) {
      var best = 0.0;
      for (final point in history) {
        final sameOrEarlierDay =
            !DateTime.utc(
              point.date.year,
              point.date.month,
              point.date.day,
            ).isAfter(
              DateTime.utc(entry.date.year, entry.date.month, entry.date.day),
            );
        if (sameOrEarlierDay && point.estimated1Rm > best) {
          best = point.estimated1Rm;
        }
      }
      total += best;
    }
    if (total <= 0) continue;
    points.add(
      StrengthScorePoint(
        date: entry.date,
        score: total / entry.weightKg,
        totalKg: total,
        bodyweightKg: entry.weightKg,
      ),
    );
  }
  // Append a synthetic current point when lifts exist after the last weigh-in
  // (or before the first one) so the trend endpoint matches the headline.
  BodyweightEntry? latestEntry;
  for (final entry in sorted) {
    if (entry.weightKg > 0) latestEntry = entry;
  }
  if (latestEntry != null) {
    var total = 0.0;
    DateTime? latestLiftDate;
    for (final history in historiesByExerciseId.values) {
      var best = 0.0;
      for (final point in history) {
        if (point.estimated1Rm > best) best = point.estimated1Rm;
        if (point.estimated1Rm > 0 &&
            (latestLiftDate == null || point.date.isAfter(latestLiftDate))) {
          latestLiftDate = point.date;
        }
      }
      total += best;
    }
    if (total > 0) {
      final current = total / latestEntry.weightKg;
      final lastPoint = points.isEmpty ? null : points.last;
      final hasNewerLift =
          latestLiftDate != null &&
          (lastPoint == null || latestLiftDate.isAfter(lastPoint.date));
      final scoreChanged =
          lastPoint == null || (lastPoint.score - current).abs() > 1e-9;
      if (hasNewerLift || scoreChanged) {
        final pointDate =
            latestLiftDate != null && latestLiftDate.isAfter(latestEntry.date)
            ? latestLiftDate
            : latestEntry.date;
        if (lastPoint == null || pointDate.isAfter(lastPoint.date)) {
          points.add(
            StrengthScorePoint(
              date: pointDate,
              score: current,
              totalKg: total,
              bodyweightKg: latestEntry.weightKg,
            ),
          );
        } else {
          points[points.length - 1] = StrengthScorePoint(
            date: lastPoint.date,
            score: current,
            totalKg: total,
            bodyweightKg: latestEntry.weightKg,
          );
        }
      }
    }
  }
  return points;
}

/// Current strength score from the latest positive bodyweight entry and the
/// best estimated 1RM across all recorded lift history. This is the headline
/// value shown alongside the trend series, so it stays current even when no
/// new weigh-in was logged after a PR.
double? currentStrengthScore({
  required List<BodyweightEntry> entries,
  required Map<int, List<ExerciseHistoryPoint>> historiesByExerciseId,
}) {
  BodyweightEntry? latest;
  for (final entry in entries) {
    if (entry.weightKg <= 0) continue;
    if (latest == null || entry.date.isAfter(latest.date)) latest = entry;
  }
  if (latest == null) return null;
  var total = 0.0;
  for (final history in historiesByExerciseId.values) {
    var best = 0.0;
    for (final point in history) {
      if (point.estimated1Rm > best) best = point.estimated1Rm;
    }
    total += best;
  }
  if (total <= 0) return null;
  return total / latest.weightKg;
}
