import 'package:flutter_test/flutter_test.dart';
import 'package:overload/domain/autoprogression.dart';
import 'package:overload/domain/equipment.dart';
import 'package:overload/domain/exercise_profile.dart';
import 'package:overload/domain/models.dart';
import 'package:overload/domain/training_block.dart';

SetLog _set({
  required int number,
  double? weight = 30,
  int targetReps = 9,
  int targetRir = 2,
  int? actualReps,
  int? actualRir,
  bool completed = true,
  bool isWarmup = false,
}) {
  return SetLog(
    id: number,
    sessionExerciseId: 1,
    setNumber: number,
    targetWeight: weight,
    targetReps: targetReps,
    targetRir: targetRir,
    actualWeight: weight,
    actualReps: actualReps ?? targetReps,
    actualRir: actualRir ?? targetRir,
    completed: completed,
    isWarmup: isWarmup,
  );
}

List<SetLog> _sets({
  int count = 3,
  double? weight = 30,
  int targetReps = 9,
  int targetRir = 2,
  int? actualReps,
  int? actualRir,
}) {
  return List<SetLog>.generate(
    count,
    (index) => _set(
      number: index + 1,
      weight: weight,
      targetReps: targetReps,
      targetRir: targetRir,
      actualReps: actualReps,
      actualRir: actualRir,
    ),
  );
}

List<PerformancePoint> _stableHistory({int count = 2, double e1rm = 42}) {
  return [
    for (var index = 0; index < count; index++)
      PerformancePoint(
        date: DateTime(2026, 1, 1).add(Duration(days: index * 7)),
        bestE1rm: e1rm,
        medianE1rm: e1rm,
        topWeight: 30,
        topReps: 10,
        topRir: 2,
        sets: 3,
      ),
  ];
}

void main() {
  final inventory = EquipmentInventory.defaultInventory;
  final engine = AutoProgressionEngine(inventory);

  BlockContext ctx({
    int week = 1,
    int lengthWeeks = 6,
    int deloadWeek = 6,
    int? targetRir,
    bool isPaused = false,
  }) {
    return BlockContext(
      blockId: 1,
      week: week,
      lengthWeeks: lengthWeeks,
      deloadWeek: deloadWeek,
      targetRir: targetRir ?? const [3, 2, 2, 1, 1, 4][week - 1],
      isPaused: isPaused,
    );
  }

  AutoPrescription run({
    EquipmentType equipment = EquipmentType.barbell,
    int plannedSets = 3,
    int repMin = 6,
    int repMax = 10,
    double? previousWeight = 30,
    List<int> previousTargetReps = const [9, 9, 9],
    List<int> previousTargetRirs = const [2, 2, 2],
    required List<SetLog> sets,
    int failureCount = 0,
    int effortPhase = 0,
    List<PerformancePoint> history = const [],
    ExerciseProfile profile = ExerciseProfile.generic,
    BlockContext? block,
    int deloadCooldown = 0,
  }) {
    return engine.nextPrescription(
      equipment: equipment,
      plannedSets: plannedSets,
      repMin: repMin,
      repMax: repMax,
      previousWeight: previousWeight,
      previousTargetReps: previousTargetReps,
      previousTargetRirs: previousTargetRirs,
      lastSets: sets,
      failureCount: failureCount,
      effortPhase: effortPhase,
      history: history,
      profile: profile,
      block: block,
      deloadCooldown: deloadCooldown,
    );
  }

  group('initial prescription with a block', () {
    test('week 3 starts at the midpoint with RIR 2', () {
      final result = engine.initialPrescription(
        equipment: EquipmentType.barbell,
        plannedSets: 3,
        repMin: 6,
        repMax: 10,
        startingWeight: 30,
        block: ctx(week: 3),
      );

      expect(result.action, AutoAction.initial);
      expect(result.nextReps, [8, 8, 8]);
      expect(result.nextRirs, [2, 2, 2]);
      expect(result.grade, isNull);
      expect(
        result.explanation.reasons.any((reason) => reason.title == 'Block'),
        isTrue,
      );
    });

    test('week 6 starts at repMin and RIR 4', () {
      final result = engine.initialPrescription(
        equipment: EquipmentType.barbell,
        plannedSets: 3,
        repMin: 6,
        repMax: 10,
        startingWeight: 30,
        block: ctx(week: 6),
      );

      expect(result.nextReps, [6, 6, 6]);
      expect(result.nextRirs, [4, 4, 4]);
      expect(
        result.explanation.reasons.any(
          (reason) => reason.title == 'Planned deload',
        ),
        isTrue,
      );
    });

    test('bodyweight deload keeps zero added weight', () {
      final result = engine.initialPrescription(
        equipment: EquipmentType.bodyweight,
        plannedSets: 3,
        repMin: 6,
        repMax: 10,
        startingWeight: null,
        block: ctx(week: 6),
      );

      expect(result.nextWeight, 0);
      expect(result.nextReps, [6, 6, 6]);
      expect(result.nextRirs, [4, 4, 4]);
      // A +2.5 kg added-load step exists, so pure bodyweight is not flagged
      // as being at the equipment maximum any more.
      expect(result.atMaxLoad, isFalse);
    });

    test('a custom four-week ramp is used', () {
      final week1 = engine.initialPrescription(
        equipment: EquipmentType.barbell,
        plannedSets: 3,
        repMin: 6,
        repMax: 10,
        startingWeight: 30,
        block: ctx(week: 1, lengthWeeks: 4, deloadWeek: 4, targetRir: 2),
      );
      final week2 = engine.initialPrescription(
        equipment: EquipmentType.barbell,
        plannedSets: 3,
        repMin: 6,
        repMax: 10,
        startingWeight: 30,
        block: ctx(week: 2, lengthWeeks: 4, deloadWeek: 4, targetRir: 1),
      );
      final week3 = engine.initialPrescription(
        equipment: EquipmentType.barbell,
        plannedSets: 3,
        repMin: 6,
        repMax: 10,
        startingWeight: 30,
        block: ctx(week: 3, lengthWeeks: 4, deloadWeek: 4, targetRir: 4),
      );

      expect(week1.nextRirs, [2, 2, 2]);
      expect(week2.nextRirs, [1, 1, 1]);
      expect(week3.nextRirs, [4, 4, 4]);
      expect(week3.nextReps, [8, 8, 8]);
    });
  });

  group('RIR ramp', () {
    test('week 1 keeps RIR 3 after adding a rep', () {
      final result = run(
        block: ctx(week: 1),
        previousTargetReps: const [8, 8, 8],
        previousTargetRirs: const [3, 3, 3],
        sets: _sets(targetReps: 8, targetRir: 3),
      );

      expect(result.action, AutoAction.addReps);
      expect(result.nextReps, [9, 9, 9]);
      expect(result.nextRirs, [3, 3, 3]);
      expect(result.grade, AutoGrade.smallProgress);
      expect(result.effortPhase, 0);
    });

    test('weeks 2 and 4 return their ramp RIR', () {
      final week2 = run(
        block: ctx(week: 2),
        previousTargetReps: const [8, 8, 8],
        sets: _sets(targetReps: 8),
      );
      final week4 = run(
        block: ctx(week: 4),
        previousTargetReps: const [8, 8, 8],
        previousTargetRirs: const [1, 1, 1],
        sets: _sets(targetReps: 8, targetRir: 1),
      );

      expect(week2.nextRirs, [2, 2, 2]);
      expect(week4.nextRirs, [1, 1, 1]);
    });

    test('week 5 keeps a conservative RIR 1 target', () {
      final result = run(
        block: ctx(week: 5),
        previousTargetReps: const [8, 8, 8],
        previousTargetRirs: const [1, 1, 1],
        sets: _sets(targetReps: 8, targetRir: 1),
      );

      expect(result.nextRirs, [1, 1, 1]);
      expect(
        result.explanation.warnings.any(
          (warning) => warning.title == 'RIR 0 target',
        ),
        isFalse,
      );
    });

    test('an explicitly configured RIR 0 week still warns', () {
      final result = run(
        block: ctx(week: 5, targetRir: 0),
        previousTargetReps: const [8, 8, 8],
        previousTargetRirs: const [0, 0, 0],
        sets: _sets(targetReps: 8, targetRir: 0),
      );
      expect(result.nextRirs, [0, 0, 0]);
      expect(
        result.explanation.warnings.any(
          (warning) => warning.title == 'RIR 0 target',
        ),
        isTrue,
      );
    });

    test('max load does not run the legacy effort wave', () {
      final result = run(
        block: ctx(week: 3),
        previousWeight: 49,
        previousTargetReps: const [10, 10, 10],
        sets: _sets(weight: 49, targetReps: 10),
      );

      expect(result.action, AutoAction.maxLoadReps);
      expect(result.nextReps, [11, 11, 11]);
      expect(result.nextRirs, [2, 2, 2]);
      expect(result.effortPhase, 0);
    });

    test('reactive deload cooldown keeps RIR 3 for one session', () {
      final deload = run(
        block: ctx(week: 3),
        failureCount: 1,
        previousTargetReps: const [8, 8, 8],
        sets: _sets(targetReps: 8, actualReps: 6),
      );
      expect(deload.action, AutoAction.deload);
      expect(deload.nextRirs, [3, 3, 3]);
      expect(deload.grade, AutoGrade.largeMiss);

      final cooled = run(
        block: ctx(week: 3),
        previousWeight: deload.nextWeight,
        previousTargetReps: const [6, 6, 6],
        previousTargetRirs: const [3, 3, 3],
        sets: _sets(weight: deload.nextWeight, targetReps: 6, targetRir: 3),
        deloadCooldown: 1,
      );
      expect(cooled.nextRirs, [3, 3, 3]);

      final resumed = run(
        block: ctx(week: 3),
        previousWeight: deload.nextWeight,
        previousTargetReps: const [6, 6, 6],
        previousTargetRirs: const [3, 3, 3],
        sets: _sets(weight: deload.nextWeight, targetReps: 6, targetRir: 3),
      );
      expect(resumed.nextRirs, [2, 2, 2]);
    });

    test('out-of-range block RIR clamps to the engine range', () {
      final result = run(
        block: ctx(targetRir: 9),
        previousTargetReps: const [8, 8, 8],
        previousTargetRirs: const [3, 3, 3],
        sets: _sets(targetReps: 8, targetRir: 3),
      );

      expect(result.nextRirs, [6, 6, 6]);
    });

    test('an invalid ramp falls back to the default table', () {
      final block = TrainingBlock(
        id: 1,
        name: 'Block 1',
        startedAt: DateTime(2026, 1, 1),
        lengthWeeks: 6,
        deloadWeek: 6,
        rirRamp: const [9, 2, 2, 1, 0, 4],
      );
      final result = engine.initialPrescription(
        equipment: EquipmentType.barbell,
        plannedSets: 3,
        repMin: 6,
        repMax: 10,
        startingWeight: 30,
        block: block.contextFor(1),
      );

      expect(result.nextRirs, [3, 3, 3]);
    });
  });

  group('planned deload', () {
    test('a good week 6 session is still a planned deload', () {
      final result = run(
        block: ctx(week: 6),
        previousTargetReps: const [8, 8, 8],
        sets: _sets(targetReps: 8),
      );

      expect(result.action, AutoAction.plannedDeload);
      expect(result.nextWeight, 30);
      expect(result.nextReps, [6, 6, 6]);
      expect(result.nextRirs, [4, 4, 4]);
      expect(result.failureCount, 0);
      expect(result.grade, isNull);
      expect(result.deloaded, isTrue);
    });

    test('a bad week 6 session does not trigger a reactive deload', () {
      final result = run(
        block: ctx(week: 6),
        failureCount: 1,
        previousTargetReps: const [8, 8, 8],
        sets: _sets(targetReps: 8, actualReps: 6),
      );

      expect(result.action, AutoAction.plannedDeload);
      expect(result.failureCount, 0);
      expect(result.grade, isNull);
    });

    test('actual load changes do not alter the planned deload load', () {
      final result = run(
        block: ctx(week: 6),
        previousWeight: 30,
        previousTargetReps: const [6, 6, 6],
        sets: _sets(weight: 34, targetReps: 6, targetRir: 4),
      );
      expect(result.action, AutoAction.plannedDeload);
      expect(result.nextWeight, 30);
    });

    test('bodyweight and max-load deloads keep the same load', () {
      final bodyweight = run(
        equipment: EquipmentType.bodyweight,
        block: ctx(week: 6),
        previousWeight: 0,
        previousTargetReps: const [6, 6, 6],
        sets: _sets(weight: 0, targetReps: 6, targetRir: 4),
      );
      final maxLoad = run(
        block: ctx(week: 6),
        previousWeight: 49,
        previousTargetReps: const [6, 6, 6],
        sets: _sets(weight: 49, targetReps: 6, targetRir: 4),
      );

      expect(bodyweight.nextWeight, 0);
      expect(bodyweight.nextReps, [6, 6, 6]);
      expect(bodyweight.nextRirs, [4, 4, 4]);
      expect(maxLoad.nextWeight, 49);
      expect(maxLoad.nextReps, [6, 6, 6]);
      expect(maxLoad.nextRirs, [4, 4, 4]);
    });

    test('an incomplete deload still resets fatigue state', () {
      final result = run(
        block: ctx(week: 6),
        failureCount: 1,
        effortPhase: 3,
        sets: _sets(count: 2, targetReps: 6, targetRir: 4),
      );
      expect(result.action, AutoAction.repeatIncomplete);
      expect(result.failureCount, 0);
      expect(result.effortPhase, 0);
    });

    test('resets phase and failure count without a cooldown write', () {
      final result = run(
        block: ctx(week: 6),
        effortPhase: 3,
        failureCount: 2,
        previousTargetReps: const [8, 8, 8],
        sets: _sets(targetReps: 8),
      );

      expect(result.effortPhase, 0);
      expect(result.failureCount, 0);
      expect(result.grade, isNull);
      expect(result.action, AutoAction.plannedDeload);
    });
  });

  group('graded ladder', () {
    test('smallProgress adds one rep', () {
      final result = run(
        block: ctx(week: 2),
        previousTargetReps: const [8, 8, 8],
        sets: _sets(targetReps: 8),
      );

      expect(result.grade, AutoGrade.smallProgress);
      expect(result.action, AutoAction.addReps);
      expect(result.nextReps, [9, 9, 9]);
      expect(result.nextRirs, [2, 2, 2]);
      expect(result.failureCount, 0);
    });

    test('largeProgress adds two reps below the top', () {
      final result = run(
        block: ctx(week: 2),
        previousTargetReps: const [9, 9, 9],
        sets: [
          _set(number: 1, targetReps: 9, actualReps: 10),
          _set(number: 2, targetReps: 9, actualReps: 10),
          _set(number: 3, targetReps: 9, actualReps: 9),
        ],
        history: _stableHistory(),
      );

      expect(result.grade, AutoGrade.largeProgress);
      expect(result.action, AutoAction.addReps);
      expect(result.nextReps, [12, 12, 11]);
      expect(result.nextRirs, [2, 2, 2]);
    });

    test(
      'largeProgress at the top jumps load when the prediction supports it',
      () {
        final result = run(
          block: ctx(week: 2),
          previousWeight: 44,
          previousTargetReps: const [10, 10, 10],
          sets: _sets(weight: 44, targetReps: 10),
          history: _stableHistory(e1rm: 61.6),
        );

        expect(result.grade, AutoGrade.largeProgress);
        expect(result.action, AutoAction.loadJump);
        expect(result.nextWeight, 45);
        expect(result.nextReps, [6, 6, 6]);
        expect(result.nextRirs, [2, 2, 2]);
        expect(result.effortPhase, 0);
      },
    );

    test('block mode keeps extending reps through the full range', () {
      final result = run(
        block: ctx(week: 2),
        previousTargetReps: const [12, 12, 12],
        sets: _sets(targetReps: 12, actualReps: 12),
        history: _stableHistory(e1rm: 40),
      );

      expect(result.action, AutoAction.expandRepRange);
      expect(result.nextWeight, 30);
      expect(result.nextReps, [13, 13, 13]);
    });

    test('block mode holds instead of forcing an unsafe load jump', () {
      final result = run(
        block: ctx(week: 2),
        previousTargetReps: const [15, 15, 15],
        sets: _sets(targetReps: 15, actualReps: 15),
        history: _stableHistory(e1rm: 40),
      );

      expect(result.action, AutoAction.hold);
      expect(result.nextWeight, 30);
      expect(result.nextReps, [15, 15, 15]);
      expect(
        result.explanation.warnings.any(
          (warning) => warning.kind == AutoWarningKind.noOptimalTarget,
        ),
        isTrue,
      );
    });

    test('raw predicted reps below the minimum never round up to a jump', () {
      const isolation = ExerciseProfile(
        pattern: MovementPattern.isolation,
        compound: false,
        unilateral: false,
        machine: false,
        jumpTolerance: 0.07,
        repBuffer: 1,
        coarseJumpRepExtension: 1,
        maxRepExtension: 4,
        deloadFactor: 0.92,
        fatiguePerSet: 0.3,
      );
      final result = run(
        block: ctx(week: 2),
        previousWeight: 44,
        previousTargetReps: const [9, 9, 9],
        sets: _sets(weight: 44, targetReps: 9, targetRir: 0, actualReps: 10),
        history: _stableHistory(count: 5, e1rm: 57.27),
        profile: isolation,
      );

      // The trend predicts 6.5 reps at 45 kg, which the UI rounds to "about 7"
      // but which must stay below the required 7 (repMin 6 + repBuffer 1).
      expect(result.action, AutoAction.expandRepRange);
      expect(result.nextWeight, 44);
      expect(result.explanation.summary, contains('about 7 reps'));
    });

    test('largeProgress at the top expands the range for a coarse jump', () {
      final result = run(
        block: ctx(week: 2),
        previousTargetReps: const [10, 10, 10],
        sets: _sets(targetReps: 10),
        history: _stableHistory(),
      );

      expect(result.grade, AutoGrade.largeProgress);
      expect(result.action, AutoAction.expandRepRange);
      expect(result.nextWeight, 30);
      expect(result.nextReps, [11, 11, 11]);
      expect(result.nextRirs, [2, 2, 2]);
    });

    test('largeProgress caps the two-rep extension', () {
      final result = run(
        block: ctx(week: 2),
        previousTargetReps: const [9, 9, 9],
        sets: [
          _set(number: 1, targetReps: 9, actualReps: 10),
          _set(number: 2, targetReps: 9, actualReps: 10),
          _set(number: 3, targetReps: 9, actualReps: 9),
        ],
        history: _stableHistory(),
      );

      expect(result.nextReps, [12, 12, 11]);
    });

    test('largeProgress at max load extends two reps with block RIR', () {
      final result = run(
        block: ctx(week: 2),
        previousWeight: 49,
        previousTargetReps: const [10, 10, 10],
        sets: _sets(weight: 49, targetReps: 10),
        history: _stableHistory(e1rm: 68.6),
      );

      expect(result.grade, AutoGrade.largeProgress);
      expect(result.action, AutoAction.maxLoadReps);
      expect(result.nextReps, [12, 12, 12]);
      expect(result.nextRirs, [2, 2, 2]);
    });

    test('a hard last set caps a positive average at hold', () {
      final result = run(
        block: ctx(week: 2),
        previousTargetReps: const [8, 8, 8],
        sets: [
          _set(number: 1, targetReps: 8, actualReps: 10),
          _set(number: 2, targetReps: 8, actualReps: 10),
          _set(number: 3, targetReps: 8, actualReps: 6),
        ],
        history: _stableHistory(),
      );

      expect(result.grade, AutoGrade.hold);
      expect(result.action, AutoAction.hold);
      expect(result.nextReps, [8, 8, 8]);
      expect(result.failureCount, 0);
    });

    test('low confidence degrades largeProgress to smallProgress', () {
      final result = run(
        block: ctx(week: 2),
        previousTargetReps: const [9, 9, 9],
        sets: [
          _set(number: 1, targetReps: 9, actualReps: 10),
          _set(number: 2, targetReps: 9, actualReps: 10),
          _set(number: 3, targetReps: 9, actualReps: 9),
        ],
      );

      expect(result.grade, AutoGrade.smallProgress);
      expect(result.action, AutoAction.addReps);
      expect(result.nextReps, [11, 11, 10]);
    });

    test('hold keeps the target when the session is within a rep', () {
      final result = run(
        block: ctx(week: 2),
        previousTargetReps: const [10, 10, 10],
        sets: [
          _set(number: 1, targetReps: 10, actualReps: 10),
          _set(number: 2, targetReps: 10, actualReps: 9),
          _set(number: 3, targetReps: 10, actualReps: 9),
        ],
      );

      expect(result.grade, AutoGrade.hold);
      expect(result.action, AutoAction.hold);
      expect(result.nextReps, [10, 10, 10]);
      expect(result.failureCount, 0);
    });

    test('smallMiss trims one rep and records a failure', () {
      final result = run(
        block: ctx(week: 2),
        previousTargetReps: const [8, 8, 8],
        sets: _sets(targetReps: 8, actualReps: 7),
      );

      expect(result.grade, AutoGrade.smallMiss);
      expect(result.action, AutoAction.adjustDown);
      expect(result.nextReps, [7, 7, 7]);
      expect(result.failureCount, 1);
      expect(result.nextRirs, [2, 2, 2]);
    });

    test('largeMiss trims one load step immediately, then deloads', () {
      final first = run(
        block: ctx(week: 2),
        previousTargetReps: const [8, 8, 8],
        sets: _sets(targetReps: 8, actualReps: 6),
      );
      expect(first.grade, AutoGrade.largeMiss);
      expect(first.action, AutoAction.adjustDown);
      expect(first.failureCount, 1);
      expect(first.nextReps, [8, 8, 8]);
      expect(first.nextWeight, lessThan(30));
      expect(inventory.barbellLadder.loads, contains(first.nextWeight));

      final second = run(
        block: ctx(week: 2),
        failureCount: 1,
        previousTargetReps: const [8, 8, 8],
        sets: _sets(targetReps: 8, actualReps: 6),
      );
      expect(second.grade, AutoGrade.largeMiss);
      expect(second.action, AutoAction.deload);
      expect(second.nextRirs, [3, 3, 3]);
      expect(second.failureCount, 0);
      expect(second.effortPhase, 0);
    });

    test('performing exactly at a below-midpoint target still progresses', () {
      // Regression: the midpoint benchmark made an exact bottom-of-range
      // target (e.g. right after a load jump) hold forever, because the
      // benchmark anchored above the prescription itself.
      final result = run(
        block: ctx(week: 1),
        previousTargetReps: const [6, 6, 6],
        previousTargetRirs: const [3, 3, 3],
        sets: _sets(targetReps: 6, targetRir: 3),
      );

      expect(result.grade, AutoGrade.smallProgress);
      expect(result.action, AutoAction.addReps);
      expect(result.nextReps, [7, 7, 7]);
    });

    test('one set below the minimum is a small miss, not a large miss', () {
      // Regression: any single set below repMin with a negative average used
      // to force a largeMiss (and a deload on repeat), even when the
      // session average was only one rep under target.
      final result = run(
        block: ctx(week: 2),
        previousTargetReps: const [10, 10, 10],
        sets: [
          _set(number: 1, targetReps: 10, actualReps: 7),
          _set(number: 2, targetReps: 10, actualReps: 10),
          _set(number: 3, targetReps: 10, actualReps: 10),
        ],
      );

      expect(result.grade, AutoGrade.smallMiss);
      expect(result.action, AutoAction.adjustDown);
      expect(result.failureCount, 1);
      expect(result.nextReps, [9, 9, 9]);
    });

    test('a large-miss trim in an RIR 1 week carries an RIR override', () {
      // The trim eases effort to RIR 2; the override field carries that
      // easing past the repository preview, which otherwise overwrites
      // stored RIRs with the weekly ramp.
      final result = run(
        block: ctx(week: 4),
        previousTargetReps: const [8, 8, 8],
        previousTargetRirs: const [1, 1, 1],
        sets: _sets(targetReps: 8, targetRir: 1, actualReps: 5),
      );

      expect(result.grade, AutoGrade.largeMiss);
      expect(result.action, AutoAction.adjustDown);
      expect(result.nextWeight, lessThan(30));
      expect(result.nextRirs, [2, 2, 2]);
      expect(result.rirOverride, 2);
    });

    test('block topHit requires every analysis set to reach the top', () {
      final blockResult = run(
        block: ctx(week: 2),
        previousTargetReps: const [9, 9, 9],
        sets: [
          _set(number: 1, targetReps: 9, actualReps: 10),
          _set(number: 2, targetReps: 9, actualReps: 9),
          _set(number: 3, targetReps: 9, actualReps: 9),
        ],
      );
      final legacyResult = run(
        previousTargetReps: const [9, 9, 9],
        sets: [
          _set(number: 1, targetReps: 9, actualReps: 10),
          _set(number: 2, targetReps: 9, actualReps: 9),
          _set(number: 3, targetReps: 9, actualReps: 9),
        ],
      );

      expect(blockResult.action, AutoAction.addReps);
      expect(blockResult.grade, AutoGrade.smallProgress);
      expect(legacyResult.action, AutoAction.expandRepRange);
      expect(legacyResult.grade, isNull);
    });

    test('mixed loads hold instead of letting one top set carry a miss', () {
      final result = run(
        block: ctx(week: 2),
        plannedSets: 2,
        previousTargetReps: const [10, 10],
        sets: [
          _set(number: 1, targetReps: 10, actualReps: 10),
          _set(number: 2, weight: 24, targetReps: 10, actualReps: 8),
        ],
        history: _stableHistory(),
      );

      expect(result.action, AutoAction.repeatMixedWeights);
      expect(result.grade, isNull);
      expect(result.nextWeight, 30);
      expect(result.nextReps, [10, 10]);
    });

    test(
      'warm-ups are ignored and incomplete or mixed sessions are ungraded',
      () {
        final warmup = run(
          block: ctx(week: 2),
          plannedSets: 2,
          previousTargetReps: const [8, 8],
          sets: [
            _set(number: 1, weight: 20, isWarmup: true),
            _set(number: 2, targetReps: 8),
            _set(number: 3, targetReps: 8),
          ],
        );
        final incomplete = run(
          block: ctx(week: 2),
          sets: _sets(count: 2, targetReps: 8),
        );
        final mixed = run(
          block: ctx(week: 2),
          sets: _sets(weight: null, targetReps: 8),
        );

        expect(warmup.grade, isNotNull);
        expect(incomplete.action, AutoAction.repeatIncomplete);
        expect(incomplete.grade, isNull);
        expect(mixed.action, AutoAction.repeatMissingData);
        expect(mixed.grade, isNull);
      },
    );
  });

  group('compatibility and serialization', () {
    test('legacy block-null behavior keeps the .any top hit and no grade', () {
      final result = run(
        sets: [
          _set(number: 1, targetReps: 9, actualReps: 10),
          _set(number: 2, targetReps: 9, actualReps: 9),
          _set(number: 3, targetReps: 9, actualReps: 9),
        ],
      );

      expect(result.action, AutoAction.expandRepRange);
      expect(result.grade, isNull);
      expect(result.effortPhase, 1);
    });

    test('the grade reason round-trips through the explanation JSON', () {
      final result = run(
        block: ctx(week: 2),
        previousTargetReps: const [8, 8, 8],
        sets: _sets(targetReps: 8),
      );
      final decoded = AutoExplanation.decode(result.explanation.encode());

      expect(decoded, isNotNull);
      final gradeReason = decoded!.reasons.firstWhere(
        (reason) => reason.title == 'Grade',
      );
      expect(gradeReason.detail, contains('smallProgress'));
      expect(result.grade, AutoGrade.smallProgress);
    });
  });
}
