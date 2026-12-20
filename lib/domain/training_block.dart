import 'package:equatable/equatable.dart';

const int defaultBlockLengthWeeks = 6;
const int defaultDeloadWeek = 6;

/// Default effort ramps for the supported block lengths.
///
/// The final week is always a planned deload at RIR 4.
const Map<int, List<int>> defaultRirRamps = {
  4: [3, 2, 1, 4],
  5: [3, 2, 1, 1, 4],
  6: [3, 2, 2, 1, 1, 4],
  7: [3, 2, 2, 1, 1, 1, 4],
  8: [3, 3, 2, 2, 1, 1, 1, 4],
};

/// Return a valid ramp for [lengthWeeks].
///
/// Invalid ramps fall back to the default table: empty, wrong length, a value
/// outside 0..6, or the deload week's entry other than the deload RIR 4. The
/// returned list is always a fresh copy.
List<int> normalizeRirRamp(List<int> ramp, int lengthWeeks, {int? deloadWeek}) {
  final length = lengthWeeks.clamp(4, 8).toInt();
  final deload = (deloadWeek ?? length).clamp(1, length).toInt();
  final fallback = List<int>.from(defaultRirRamps[length]!);
  if (deload != length) {
    // Move the default planned deload to the configured week and fill the
    // vacated final week with the preceding week's target.
    fallback[deload - 1] = 4;
    fallback[length - 1] = fallback[length - 2];
  }
  final valid =
      ramp.length == length &&
      ramp.every((value) => value >= 0 && value <= 6) &&
      ramp[deload - 1] == 4;
  if (!valid) return fallback;
  return List<int>.from(ramp);
}

/// Calendar-day arithmetic on the local wall clock (DST-safe).
int wallClockDaysBetween(DateTime a, DateTime b) {
  final ua = DateTime.utc(
    a.year,
    a.month,
    a.day,
    a.hour,
    a.minute,
    a.second,
    a.millisecond,
    a.microsecond,
  );
  final ub = DateTime.utc(
    b.year,
    b.month,
    b.day,
    b.hour,
    b.minute,
    b.second,
    b.millisecond,
    b.microsecond,
  );
  return ua.difference(ub).inDays;
}

/// Adds calendar days on the local wall clock without DST drift.
DateTime wallClockAddDays(DateTime a, int days) {
  return DateTime(
    a.year,
    a.month,
    a.day + days,
    a.hour,
    a.minute,
    a.second,
    a.millisecond,
    a.microsecond,
  );
}

/// One calendar-based training block.
///
/// The block is pure data. Pause and resume persistence live in the
/// repository; the model only knows how to report the current week and RIR.
class TrainingBlock extends Equatable {
  const TrainingBlock({
    required this.id,
    required this.name,
    required this.startedAt,
    required this.lengthWeeks,
    required this.deloadWeek,
    required this.rirRamp,
    this.pausedAt,
    this.pausedWeek,
    this.completedAt,
  }) : assert(lengthWeeks >= 4 && lengthWeeks <= 8),
       assert(deloadWeek >= 1 && deloadWeek <= lengthWeeks);

  final int id;
  final String name;
  final DateTime startedAt;

  /// Supported lengths are 4..8 weeks; v1 always uses 6.
  final int lengthWeeks;

  /// The planned deload week, normally [lengthWeeks].
  final int deloadWeek;

  /// One RIR target per week; normalized on read.
  final List<int> rirRamp;

  final DateTime? pausedAt;
  final int? pausedWeek;
  final DateTime? completedAt;

  bool get isActive => completedAt == null;
  bool get isPaused => pausedAt != null;

  int get scheduledDays => lengthWeeks * 7;
  DateTime get scheduledEnd => wallClockAddDays(startedAt, scheduledDays);

  /// Wall-clock start of [week] (1-based), used by calendar refresh timers.
  DateTime weekBoundary(int week) => wallClockAddDays(startedAt, week * 7);

  /// The current week, clamped to 1..[lengthWeeks].
  int weekFor(DateTime now) {
    if (completedAt != null) return lengthWeeks;
    if (isPaused) {
      return (pausedWeek ?? 1).clamp(1, lengthWeeks).toInt();
    }
    if (now.isBefore(startedAt)) return 1;
    final days = wallClockDaysBetween(now, startedAt);
    return (days ~/ 7 + 1).clamp(1, lengthWeeks).toInt();
  }

  /// The target RIR for [week], clamped to a valid week and a 0..6 RIR.
  int rirForWeek(int week) {
    final length = lengthWeeks.clamp(4, 8).toInt();
    final normalizedWeek = week.clamp(1, length).toInt();
    final deload = deloadWeek.clamp(1, length).toInt();
    if (normalizedWeek == deload) return 4;
    final index = normalizedWeek - 1;
    final ramp = normalizeRirRamp(rirRamp, length, deloadWeek: deload);
    return ramp[index].clamp(0, 6).toInt();
  }

  /// A snapshot of this block for one week.
  ///
  /// Pass [isPaused] explicitly when the snapshot is historical: a past
  /// session is not paused merely because the live block is paused today.
  BlockContext contextFor(int week, {bool? isPaused}) {
    final normalizedWeek = week.clamp(1, lengthWeeks).toInt();
    final normalizedDeload = deloadWeek.clamp(1, lengthWeeks).toInt();
    return BlockContext(
      blockId: id,
      week: normalizedWeek,
      lengthWeeks: lengthWeeks,
      deloadWeek: normalizedDeload,
      targetRir: rirForWeek(normalizedWeek),
      isPaused: isPaused ?? this.isPaused,
    );
  }

  @override
  List<Object?> get props => [
    id,
    name,
    startedAt,
    lengthWeeks,
    deloadWeek,
    rirRamp,
    pausedAt,
    pausedWeek,
    completedAt,
  ];
}

/// The block state the pure engine and UI need for one week.
class BlockContext extends Equatable {
  const BlockContext({
    required this.blockId,
    required this.week,
    required this.lengthWeeks,
    required this.deloadWeek,
    required this.targetRir,
    this.isPaused = false,
  });

  final int blockId;
  final int week;
  final int lengthWeeks;
  final int deloadWeek;
  final int targetRir;
  final bool isPaused;

  bool get isDeload => week == deloadWeek;
  int get weeksUntilDeload => (deloadWeek - week).clamp(0, lengthWeeks).toInt();
  String get label => isPaused
      ? 'Paused · Week $week of $lengthWeeks'
      : 'Week $week of $lengthWeeks';

  @override
  List<Object?> get props => [
    blockId,
    week,
    lengthWeeks,
    deloadWeek,
    targetRir,
    isPaused,
  ];
}
