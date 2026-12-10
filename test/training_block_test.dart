import 'package:flutter_test/flutter_test.dart';
import 'package:overload/domain/training_block.dart';

TrainingBlock _block({
  int id = 1,
  String name = 'Block 1',
  DateTime? startedAt,
  int lengthWeeks = 6,
  int? deloadWeek,
  List<int>? rirRamp,
  DateTime? pausedAt,
  int? pausedWeek,
  DateTime? completedAt,
}) {
  return TrainingBlock(
    id: id,
    name: name,
    startedAt: startedAt ?? DateTime(2026, 1, 1),
    lengthWeeks: lengthWeeks,
    deloadWeek: deloadWeek ?? lengthWeeks,
    rirRamp: rirRamp ?? defaultRirRamps[lengthWeeks]!,
    pausedAt: pausedAt,
    pausedWeek: pausedWeek,
    completedAt: completedAt,
  );
}

void main() {
  group('weekFor', () {
    test('maps calendar weeks and clamps at the block end', () {
      final block = _block();

      expect(block.weekFor(DateTime(2026, 1, 1)), 1);
      expect(block.weekFor(DateTime(2026, 1, 8)), 2);
      expect(block.weekFor(DateTime(2026, 2, 5)), 6);
      expect(block.weekFor(DateTime(2026, 2, 12)), 6);
      expect(block.scheduledEnd, DateTime(2026, 2, 12));
    });

    test('clamps before the start and after the end', () {
      final block = _block();

      expect(block.weekFor(DateTime(2025, 12, 31)), 1);
      expect(block.weekFor(DateTime(2026, 3, 1)), 6);
    });

    test('a completed block stays on its final week', () {
      final block = _block(completedAt: DateTime(2026, 2, 20));

      expect(block.isActive, isFalse);
      expect(block.weekFor(DateTime(2026, 1, 1)), 6);
      expect(block.weekFor(DateTime(2026, 3, 1)), 6);
    });

    test('pause freezes the week and a shifted start preserves it', () {
      final paused = _block(pausedAt: DateTime(2026, 1, 15), pausedWeek: 3);

      expect(paused.isPaused, isTrue);
      expect(paused.weekFor(DateTime(2026, 1, 25)), 3);
      expect(paused.weekFor(DateTime(2026, 2, 20)), 3);

      // The repository resumes by shifting startedAt by the pause duration.
      final resumed = _block(startedAt: DateTime(2026, 1, 11));

      expect(resumed.weekFor(DateTime(2026, 1, 25)), 3);
      expect(resumed.scheduledEnd, DateTime(2026, 2, 22));
    });
  });

  group('RIR ramp', () {
    test('default ramps match every supported block length', () {
      for (final entry in defaultRirRamps.entries) {
        final block = _block(lengthWeeks: entry.key, rirRamp: entry.value);

        expect([
          for (var week = 1; week <= entry.key; week++) block.rirForWeek(week),
        ], entry.value);
        expect(entry.value.last, 4);
      }
    });

    test('a valid custom ramp is preserved', () {
      final block = _block(lengthWeeks: 4, rirRamp: const [2, 1, 4, 4]);

      expect(
        [for (var week = 1; week <= 4; week++) block.rirForWeek(week)],
        [2, 1, 4, 4],
      );
    });

    test('a custom deload week always uses RIR 4', () {
      final block = _block(deloadWeek: 3);
      expect(block.rirForWeek(3), 4);
      expect(block.contextFor(3).isDeload, isTrue);
      expect(block.contextFor(3).targetRir, 4);
    });

    test('invalid ramps fall back to the default table', () {
      expect(normalizeRirRamp(const [3, 2, 2, 1, 0], 6), defaultRirRamps[6]);
      expect(normalizeRirRamp(const [], 6), defaultRirRamps[6]);
      expect(normalizeRirRamp(const [3, 2, 2, 1, 0, 7], 6), defaultRirRamps[6]);
      expect(normalizeRirRamp(const [3, 2, 2, 1, 0, 3], 6), defaultRirRamps[6]);
      expect(normalizeRirRamp(const [3, 2, 2, 1, 0, 4], 5), defaultRirRamps[5]);
    });

    test('week and RIR values are clamped', () {
      final block = _block();

      expect(block.rirForWeek(0), 3);
      expect(block.rirForWeek(99), 4);
    });

    test('normalization never mutates the input and returns a copy', () {
      final invalid = [3, 2, 2, 1, 0, 7];
      final invalidResult = normalizeRirRamp(invalid, 6);

      expect(invalid, [3, 2, 2, 1, 0, 7]);
      expect(invalidResult, defaultRirRamps[6]);
      expect(identical(invalid, invalidResult), isFalse);

      final valid = [2, 1, 4, 4];
      final validResult = normalizeRirRamp(valid, 4);

      expect(validResult, [2, 1, 4, 4]);
      expect(identical(valid, validResult), isFalse);
    });
  });

  group('BlockContext', () {
    test('carries the week, target RIR, and deload distance', () {
      final block = _block();
      final context = block.contextFor(3);

      expect(context.blockId, 1);
      expect(context.week, 3);
      expect(context.lengthWeeks, 6);
      expect(context.deloadWeek, 6);
      expect(context.targetRir, 2);
      expect(context.isPaused, isFalse);
      expect(context.isDeload, isFalse);
      expect(context.weeksUntilDeload, 3);
      expect(context.label, 'Week 3 of 6');
    });

    test('marks the deload week', () {
      final deload = _block().contextFor(6);

      expect(deload.isDeload, isTrue);
      expect(deload.weeksUntilDeload, 0);
      expect(deload.targetRir, 4);
      expect(deload.label, 'Week 6 of 6');
    });

    test('reflects the paused state and allows a historical override', () {
      final paused = _block(pausedAt: DateTime(2026, 1, 15), pausedWeek: 3);

      final live = paused.contextFor(3);
      final historical = paused.contextFor(3, isPaused: false);

      expect(live.isPaused, isTrue);
      expect(live.label, 'Paused · Week 3 of 6');
      expect(historical.isPaused, isFalse);
      expect(historical.label, 'Week 3 of 6');
    });

    test('clamps a context week into the block', () {
      final block = _block();

      expect(block.contextFor(0).week, 1);
      expect(block.contextFor(99).week, 6);
    });

    test('weeksUntilDeload never goes negative', () {
      const context = BlockContext(
        blockId: 1,
        week: 6,
        lengthWeeks: 6,
        deloadWeek: 6,
        targetRir: 4,
      );

      expect(context.isDeload, isTrue);
      expect(context.weeksUntilDeload, 0);
    });
  });
}
