import 'package:flutter_test/flutter_test.dart';
import 'package:overload/domain/body_stats.dart';
import 'package:overload/domain/models.dart';

BodyweightEntry _bw(int id, DateTime date, double kg) =>
    BodyweightEntry(id: id, date: date, weightKg: kg);

ExerciseHistoryPoint _point(DateTime date, double e1rm) => ExerciseHistoryPoint(
  sessionId: 1,
  date: date,
  topWeight: e1rm * 0.8,
  topReps: 5,
  estimated1Rm: e1rm,
  volume: 0,
  setsDone: 3,
  totalReps: 15,
  mostReps: 5,
);

void main() {
  group('weeklyBodyweightAverages', () {
    test('groups Mon-Sun weeks and averages, sorted ascending', () {
      // 2026-11-02 is a Monday; 2026-11-08 Sunday; 2026-11-09 next Monday.
      final result = weeklyBodyweightAverages([
        _bw(3, DateTime(2026, 11, 9), 82),
        _bw(1, DateTime(2026, 11, 2), 80),
        _bw(2, DateTime(2026, 11, 8), 84),
      ]);
      expect(result, hasLength(2));
      expect(result[0].weekStart, DateTime(2026, 11, 2));
      expect(result[0].avgKg, 82);
      expect(result[0].entries, 2);
      expect(result[1].weekStart, DateTime(2026, 11, 9));
      expect(result[1].avgKg, 82);
      expect(result[1].entries, 1);
    });

    test('empty input returns empty', () {
      expect(weeklyBodyweightAverages(const []), isEmpty);
    });
  });

  group('strengthScoreSeries', () {
    test('uses best as-of each entry and divides by that weight', () {
      final series = strengthScoreSeries(
        entries: [
          _bw(1, DateTime(2026, 1, 1), 80), // before any lift: skipped
          _bw(2, DateTime(2026, 2, 1), 80), // squat 150 + bench 100 -> 3.125
          _bw(3, DateTime(2026, 3, 1), 100), // squat 150 + bench 100 -> 2.5
          _bw(4, DateTime(2026, 4, 1), 100), // bench improves to 120 -> 2.7
        ],
        historiesByExerciseId: {
          1: [_point(DateTime(2026, 1, 15), 150)], // squat
          2: [
            _point(DateTime(2026, 1, 20), 100),
            _point(DateTime(2026, 3, 15), 120),
          ], // bench
        },
      );
      expect(series, hasLength(3));
      expect(series[0].score, closeTo(3.125, 1e-9));
      expect(series[0].totalKg, 250);
      expect(series[1].score, closeTo(2.5, 1e-9));
      expect(series[2].score, closeTo(2.7, 1e-9));
      expect(series[2].totalKg, 270);
    });

    test('empty histories yield no points', () {
      expect(
        strengthScoreSeries(
          entries: [_bw(1, DateTime(2026, 1, 1), 80)],
          historiesByExerciseId: const {},
        ),
        isEmpty,
      );
    });

    test('appends a synthetic current point after newer lifts', () {
      final series = strengthScoreSeries(
        entries: [
          _bw(1, DateTime(2026, 2, 1), 80),
          _bw(2, DateTime(2026, 3, 1), 100),
        ],
        historiesByExerciseId: {
          1: [
            _point(DateTime(2026, 2, 15), 250),
            _point(DateTime(2026, 3, 15), 300),
          ],
        },
      );
      expect(series, hasLength(2));
      expect(series.first.score, closeTo(2.5, 1e-9));
      expect(series.last.date, DateTime(2026, 3, 15));
      expect(series.last.score, closeTo(3.0, 1e-9));
    });
  });
}
