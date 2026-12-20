import 'package:flutter_test/flutter_test.dart';
import 'package:overload/domain/autoprogression.dart';
import 'package:overload/domain/equipment.dart';
import 'package:overload/domain/exercise_profile.dart';
import 'package:overload/domain/models.dart';

SetLog _set({
  required int number,
  double? weight = 30,
  int targetReps = 8,
  int targetRir = 2,
  int? actualReps,
  int? actualRir,
  int? originalTargetReps,
  int? originalTargetRir,
  bool missingActuals = false,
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
    originalTargetReps: originalTargetReps,
    originalTargetRir: originalTargetRir,
    actualWeight: weight,
    actualReps: missingActuals ? null : (actualReps ?? targetReps),
    actualRir: missingActuals ? null : (actualRir ?? targetRir),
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
  bool missingActuals = false,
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
      missingActuals: missingActuals,
    ),
  );
}

void main() {
  final inventory = EquipmentInventory.defaultInventory;
  final engine = AutoProgressionEngine(inventory);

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
    int effortPhase = 1,
    List<PerformancePoint> history = const [],
    ExerciseProfile profile = ExerciseProfile.generic,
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
    );
  }

  group('initial prescription', () {
    test('starts in the middle of the range at RIR 3', () {
      final result = engine.initialPrescription(
        equipment: EquipmentType.barbell,
        plannedSets: 3,
        repMin: 6,
        repMax: 10,
        startingWeight: 30,
      );
      expect(result.action, AutoAction.initial);
      expect(result.nextWeight, 30);
      expect(result.sets.length, 3);
      expect(
        result.sets.every((set) => set.weight == 30 && set.reps == 8),
        isTrue,
      );
      expect(result.sets.every((set) => set.rir == 3), isTrue);
      expect(result.atMaxLoad, isFalse);
      expect(result.explanation.headline, contains('30 kg'));
    });

    test('leaves the weight empty until the lifter sets it', () {
      final result = engine.initialPrescription(
        equipment: EquipmentType.barbell,
        plannedSets: 3,
        repMin: 8,
        repMax: 12,
        startingWeight: null,
      );
      expect(result.nextWeight, isNull);
      expect(result.sets.every((set) => set.weight == null), isTrue);
      expect(result.explanation.headline, 'Set a starting weight');
    });

    test('bodyweight starts at zero added weight', () {
      final result = engine.initialPrescription(
        equipment: EquipmentType.bodyweight,
        plannedSets: 3,
        repMin: 6,
        repMax: 12,
        startingWeight: null,
      );
      expect(result.nextWeight, 0);
      // Not at max load: the first 2.5 kg added-load step exists.
      expect(result.atMaxLoad, isFalse);
    });

    test('a starting weight at the equipment max is flagged', () {
      final result = engine.initialPrescription(
        equipment: EquipmentType.barbell,
        plannedSets: 3,
        repMin: 6,
        repMax: 10,
        startingWeight: 49,
      );
      expect(result.atMaxLoad, isTrue);
    });

    test('re-entry mode caps reps and uses RIR 4', () {
      final result = engine.initialPrescription(
        equipment: EquipmentType.barbell,
        plannedSets: 3,
        repMin: 6,
        repMax: 12,
        startingWeight: 30,
        reentryMode: true,
      );
      expect(result.nextReps, [8, 8, 8]);
      expect(result.nextRirs, [4, 4, 4]);
      expect(
        result.explanation.reasons.any(
          (reason) => reason.title == 'Return after a break',
        ),
        isTrue,
      );
    });

    test('off-inventory starting weights snap to real loads', () {
      final result = engine.initialPrescription(
        equipment: EquipmentType.barbell,
        plannedSets: 3,
        repMin: 6,
        repMax: 10,
        startingWeight: 42,
      );
      expect(result.nextWeight, 40);

      final aboveMax = engine.initialPrescription(
        equipment: EquipmentType.barbell,
        plannedSets: 3,
        repMin: 6,
        repMax: 10,
        startingWeight: 50,
      );
      expect(aboveMax.nextWeight, 49);
      expect(aboveMax.atMaxLoad, isTrue);
    });
  });

  group('MacroFactor benchmark', () {
    test('bench sample: 30 x 9 @ 2 becomes 30 x 10 @ 2', () {
      final result = run(sets: _sets());
      expect(result.action, AutoAction.addReps);
      expect(result.nextWeight, 30);
      expect(result.nextReps, [10, 10, 10]);
      expect(result.nextRirs, [2, 2, 2]);
      expect(result.effortPhase, 1);
      expect(result.explanation.benchmark, contains('9 + 2 = 11 vs 10'));
    });

    test('matching the first midpoint target moves to RIR 2', () {
      final result = run(
        previousTargetReps: const [8, 8, 8],
        previousTargetRirs: const [3, 3, 3],
        sets: _sets(targetReps: 8, targetRir: 3, actualReps: 8, actualRir: 3),
        effortPhase: 0,
      );
      expect(result.action, AutoAction.addReps);
      expect(result.nextReps, [9, 9, 9]);
      expect(result.nextRirs, [2, 2, 2]);
      expect(result.effortPhase, 1);
    });

    test('one rep under target at one set holds the plan', () {
      final result = run(
        previousTargetReps: const [10, 10, 10],
        sets: [
          _set(number: 1, targetReps: 10, actualReps: 9),
          _set(number: 2, targetReps: 10, actualReps: 10),
          _set(number: 3, targetReps: 10, actualReps: 10),
        ],
      );
      expect(result.action, AutoAction.hold);
      expect(result.nextReps, [10, 10, 10]);
      expect(result.failureCount, 0);
    });
  });

  group('load progression', () {
    test('expands the rep range when the next plate jump is coarse', () {
      final result = run(
        previousTargetReps: const [10, 10, 10],
        sets: _sets(targetReps: 10, actualReps: 10),
      );
      expect(result.action, AutoAction.expandRepRange);
      expect(result.nextWeight, 30);
      expect(result.nextReps, [11, 11, 11]);
      expect(result.nextRirs, [2, 2, 2]);
      expect(result.explanation.summary, contains('13.3%'));
    });

    test('rep-range expansion preserves a later effort phase', () {
      // Regression: expansion used to hardcode phase 1 / RIR 2, rewinding a
      // phase-3 (RIR 0) lifter back to an easier effort target.
      final result = run(
        repMin: 8,
        repMax: 12,
        previousWeight: 20,
        previousTargetReps: const [12, 12, 12],
        previousTargetRirs: const [0, 0, 0],
        sets: _sets(weight: 20, targetReps: 12, targetRir: 0, actualReps: 12),
        effortPhase: 3,
      );
      expect(result.action, AutoAction.expandRepRange);
      expect(result.nextReps, [13, 13, 13]);
      expect(result.nextRirs, [0, 0, 0]);
      expect(result.effortPhase, 3);
    });

    test('keeps expanding until the coarse jump cap', () {
      final second = run(
        previousTargetReps: const [11, 11, 11],
        sets: _sets(targetReps: 11, actualReps: 11),
      );
      expect(second.action, AutoAction.expandRepRange);
      expect(second.nextReps, [12, 12, 12]);

      final third = run(
        previousTargetReps: const [12, 12, 12],
        sets: _sets(targetReps: 12, actualReps: 12),
      );
      expect(third.action, AutoAction.effortStep);
      expect(third.nextWeight, 30);
      expect(third.nextReps, [12, 12, 12]);
      expect(third.nextRirs, [1, 1, 1]);
    });

    test(
      'effortStep advances the effort phase so later holds do not rewind RIR',
      () {
        final step = run(
          previousWeight: 20,
          previousTargetReps: const [12, 12, 12],
          previousTargetRirs: const [2, 2, 2],
          sets: _sets(weight: 20, targetReps: 12, actualReps: 12, actualRir: 2),
          effortPhase: 1,
        );
        expect(step.action, AutoAction.effortStep);
        expect(step.nextRirs, [1, 1, 1]);
        expect(step.effortPhase, 2);

        // A follow-up hold at the still-coarse jump must keep the lowered RIR
        // instead of letting the preserved phase raise it back to 2.
        final hold = run(
          previousWeight: 20,
          previousTargetReps: step.nextReps,
          previousTargetRirs: step.nextRirs,
          sets: _sets(
            weight: 20,
            targetReps: 12,
            targetRir: 1,
            actualReps: 12,
            actualRir: 1,
          ),
          effortPhase: step.effortPhase,
        );
        expect(hold.action, AutoAction.hold);
        expect(hold.nextRirs, [1, 1, 1]);
        expect(hold.effortPhase, 2);
      },
    );

    test('allows a modest observed jump at the expanded range and RIR 1', () {
      final result = run(
        previousTargetReps: const [12, 12, 12],
        sets: _sets(targetReps: 12, actualReps: 13, actualRir: 1),
      );
      // No reliable e1RM exists, but a completed expanded range at RIR 1
      // justifies the 13.3% observed jump (the observed cap is 15%).
      expect(result.action, AutoAction.loadJump);
      expect(result.nextWeight, 34);
    });

    test('does not allow an observed jump above the 15% cap', () {
      final result = run(
        previousWeight: 20,
        previousTargetReps: const [12, 12, 12],
        sets: _sets(weight: 20, targetReps: 12, actualReps: 13, actualRir: 1),
      );
      // 20 -> 24 is a 20% jump: more than observed performance may justify.
      expect(result.action, AutoAction.hold);
      expect(result.nextWeight, 20);
    });

    test('takes a proportionate load jump immediately', () {
      final result = run(
        previousWeight: 44,
        previousTargetReps: const [10, 10, 10],
        sets: _sets(weight: 44, targetReps: 10, actualReps: 10),
      );
      expect(result.action, AutoAction.loadJump);
      expect(result.nextWeight, 45);
      expect(result.nextReps, [6, 6, 6]);
      expect(result.nextRirs, [3, 3, 3]);
      expect(result.atMaxLoad, isFalse);
    });

    test('dumbbell coarse jumps prefer reps first', () {
      final result = run(
        equipment: EquipmentType.dumbbell,
        repMin: 8,
        repMax: 12,
        previousWeight: 15,
        previousTargetReps: const [12, 12, 12],
        sets: _sets(weight: 15, targetReps: 12, actualReps: 12),
      );
      expect(result.action, AutoAction.expandRepRange);
      expect(result.nextWeight, 15);
      expect(result.nextReps, [13, 13, 13]);
    });
  });

  test('fixed-rep ranges hold instead of silently expanding', () {
    final result = run(
      repMin: 10,
      repMax: 10,
      previousTargetReps: const [10, 10, 10],
      sets: _sets(targetReps: 10, actualReps: 10),
    );
    expect(result.action, AutoAction.hold);
    expect(result.nextWeight, 30);
    expect(result.nextReps, [10, 10, 10]);
    expect(
      result.explanation.warnings.any(
        (warning) => warning.kind == AutoWarningKind.noOptimalTarget,
      ),
      isTrue,
    );
  });

  group('equipment maximum', () {
    test('periodizes RIR down before extending reps', () {
      final first = run(
        previousWeight: 49,
        previousTargetReps: const [10, 10, 10],
        sets: _sets(weight: 49, targetReps: 10, actualReps: 10),
      );
      expect(first.action, AutoAction.maxLoadEffort);
      expect(first.nextWeight, 49);
      expect(first.nextReps, [10, 10, 10]);
      expect(first.nextRirs, [1, 1, 1]);
      expect(first.effortPhase, 2);
      expect(first.atMaxLoad, isTrue);

      final second = run(
        previousWeight: 49,
        previousTargetReps: const [10, 10, 10],
        previousTargetRirs: const [1, 1, 1],
        sets: _sets(weight: 49, targetReps: 10, targetRir: 1, actualReps: 10),
        effortPhase: 2,
      );
      expect(second.action, AutoAction.maxLoadEffort);
      expect(second.nextRirs, [0, 0, 0]);
      expect(second.effortPhase, 3);

      final third = run(
        previousWeight: 49,
        previousTargetReps: const [10, 10, 10],
        previousTargetRirs: const [0, 0, 0],
        sets: _sets(
          weight: 49,
          targetReps: 10,
          targetRir: 0,
          actualReps: 10,
          actualRir: 0,
        ),
        effortPhase: 3,
      );
      expect(third.action, AutoAction.maxLoadReps);
      expect(third.nextReps, [11, 11, 11]);
      expect(third.nextRirs, [0, 0, 0]);
      expect(third.atMaxLoad, isTrue);
    });

    test('holds at the rep ceiling', () {
      final result = run(
        previousWeight: 49,
        previousTargetReps: const [15, 15, 15],
        previousTargetRirs: const [0, 0, 0],
        sets: _sets(
          weight: 49,
          targetReps: 15,
          targetRir: 0,
          actualReps: 15,
          actualRir: 0,
        ),
        effortPhase: 3,
      );
      expect(result.action, AutoAction.maxLoadHeld);
      expect(result.nextReps, [15, 15, 15]);
      expect(result.atMaxLoad, isTrue);
    });

    test('pure bodyweight progresses reps at zero added weight', () {
      final result = run(
        equipment: EquipmentType.bodyweight,
        repMin: 6,
        repMax: 12,
        previousWeight: 0,
        previousTargetReps: const [9, 9, 9],
        previousTargetRirs: const [0, 0, 0],
        sets: _sets(
          weight: 0,
          targetReps: 9,
          targetRir: 0,
          actualReps: 9,
          actualRir: 0,
        ),
        effortPhase: 3,
      );
      // Pure bodyweight is no longer treated as an equipment maximum: the
      // first +2.5 kg added-load step exists, so in-range progress adds a
      // rep at zero added weight (effort wave stays at phase 3 / RIR 0).
      expect(result.action, AutoAction.addReps);
      expect(result.nextWeight, 0);
      expect(result.nextReps, [10, 10, 10]);
      expect(result.nextRirs, [0, 0, 0]);
      expect(result.atMaxLoad, isFalse);
    });

    test('weighted bodyweight can progress external load at low RIR', () {
      final result = run(
        equipment: EquipmentType.bodyweight,
        previousWeight: 10,
        previousTargetReps: const [10, 10, 10],
        previousTargetRirs: const [1, 1, 1],
        sets: _sets(weight: 10, targetReps: 10, targetRir: 1),
      );
      expect(result.action, AutoAction.loadJump);
      expect(result.nextWeight, 12.5);
      expect(result.nextReps, [6, 6, 6]);
    });

    test('weighted bodyweight adds reps when the next load is too coarse', () {
      final result = run(
        equipment: EquipmentType.bodyweight,
        previousWeight: 10,
        previousTargetReps: const [10, 10, 10],
        previousTargetRirs: const [2, 2, 2],
        sets: _sets(weight: 10, targetReps: 10, targetRir: 2),
      );
      expect(result.action, AutoAction.expandRepRange);
      expect(result.nextWeight, 10);
      expect(result.nextReps, [11, 11, 11]);
    });

    test('a dumbbell max does not try a heavier pair', () {
      final result = run(
        equipment: EquipmentType.dumbbell,
        repMin: 8,
        repMax: 12,
        previousWeight: 20,
        previousTargetReps: const [12, 12, 12],
        sets: _sets(weight: 20, targetReps: 12, actualReps: 12),
      );
      expect(result.action, AutoAction.maxLoadEffort);
      expect(result.nextWeight, 20);
      expect(result.atMaxLoad, isTrue);
    });
  });

  group('failure and deload', () {
    test('trims one load step immediately after a missed session', () {
      final result = run(
        repMin: 8,
        repMax: 12,
        previousWeight: 40,
        previousTargetReps: const [9, 9, 9],
        sets: _sets(weight: 40, targetReps: 9, actualReps: 6, actualRir: 2),
        failureCount: 0,
      );
      expect(result.action, AutoAction.adjustDown);
      expect(result.failureCount, 1);
      expect(result.nextWeight, lessThan(40));
      expect(result.nextReps, [9, 9, 9]);
    });

    test('deloads after a second consecutive miss', () {
      final result = run(
        repMin: 8,
        repMax: 12,
        previousWeight: 40,
        previousTargetReps: const [9, 9, 9],
        sets: _sets(weight: 40, targetReps: 9, actualReps: 6, actualRir: 2),
        failureCount: 1,
      );
      expect(result.action, AutoAction.deload);
      expect(result.nextWeight, 35);
      expect(result.nextReps, [8, 8, 8]);
      expect(result.nextRirs, [3, 3, 3]);
      expect(result.failureCount, 0);
      expect(result.effortPhase, 0);
      expect(result.atMaxLoad, isFalse);
    });

    test('deloading off the max load clears the badge', () {
      final result = run(
        repMin: 8,
        repMax: 12,
        previousWeight: 49,
        previousTargetReps: const [8, 8, 8],
        sets: _sets(weight: 49, targetReps: 8, actualReps: 5, actualRir: 2),
        failureCount: 1,
      );
      expect(result.action, AutoAction.deload);
      expect(result.nextWeight, 44);
      expect(result.atMaxLoad, isFalse);
    });

    test('dumbbell deload steps down even past a coarse ladder gap', () {
      // Regression: a hard 20% cut cap rejected every default dumbbell
      // deload except 2.5 -> 2, turning deloads into same-load resets.
      final result = run(
        equipment: EquipmentType.dumbbell,
        repMin: 8,
        repMax: 12,
        previousWeight: 20,
        previousTargetReps: const [9, 9, 9],
        sets: _sets(weight: 20, targetReps: 9, actualReps: 6, actualRir: 2),
        failureCount: 1,
      );
      expect(result.action, AutoAction.deload);
      expect(result.nextWeight, 15);
      expect(result.deloaded, isTrue);
    });

    test('reduces one rep after a small miss', () {
      final result = run(
        previousTargetReps: const [10, 10, 10],
        sets: _sets(targetReps: 10, actualReps: 9),
      );
      expect(result.action, AutoAction.adjustDown);
      expect(result.nextReps, [9, 9, 9]);
      expect(result.nextWeight, 30);
      expect(result.failureCount, 1);
    });

    test('deloads after a second small miss', () {
      final result = run(
        previousTargetReps: const [10, 10, 10],
        sets: _sets(targetReps: 10, actualReps: 9),
        failureCount: 1,
      );
      expect(result.action, AutoAction.deload);
      expect(result.nextWeight, 25);
      expect(result.nextReps, [6, 6, 6]);
      expect(result.nextRirs, [3, 3, 3]);
      expect(result.failureCount, 0);
    });
  });

  group('incomplete and mixed sessions', () {
    test('does not progress an incomplete exercise', () {
      final result = run(
        sets: [_set(number: 1, targetReps: 9), _set(number: 2, targetReps: 9)],
        failureCount: 1,
      );
      expect(result.action, AutoAction.repeatIncomplete);
      expect(result.nextWeight, 30);
      expect(result.nextReps, [9, 9, 9]);
      expect(result.failureCount, 1);
    });

    test('mixed loads hold instead of progressing from the top set', () {
      final result = run(
        previousTargetReps: const [10, 10, 10],
        sets: [
          _set(number: 1, weight: 40, targetReps: 10),
          _set(number: 2, weight: 35, targetReps: 10),
          _set(number: 3, weight: 35, targetReps: 10),
        ],
      );
      expect(result.action, AutoAction.repeatMixedWeights);
      expect(result.nextWeight, 30);
      expect(result.nextReps, [10, 10, 10]);
      expect(
        result.explanation.reasons.any(
          (reason) => reason.title == 'Mixed loads',
        ),
        isTrue,
      );
    });

    test('ignores warm-up sets when choosing the top load', () {
      final result = run(
        previousTargetReps: const [9, 9, 9],
        sets: [
          _set(number: 1, weight: 50, targetReps: 5, isWarmup: true),
          _set(number: 2, weight: 30, targetReps: 9),
          _set(number: 3, weight: 30, targetReps: 9),
          _set(number: 4, weight: 30, targetReps: 9),
        ],
      );
      expect(result.action, AutoAction.addReps);
      expect(result.nextWeight, 30);
      expect(result.nextReps, [10, 10, 10]);
      expect(result.explanation.benchmark, isNot(contains('50 kg')));
    });

    test('drop sets hold rather than hiding missed top-load sets', () {
      final result = run(
        previousTargetReps: const [10, 10, 10],
        sets: [
          _set(number: 1, weight: 40, targetReps: 10),
          _set(number: 2, weight: 35, targetReps: 10, actualReps: 12),
          _set(number: 3, weight: 25, targetReps: 10, actualReps: 15),
        ],
      );
      expect(result.action, AutoAction.repeatMixedWeights);
      expect(result.nextWeight, 30);
      expect(result.nextReps, [10, 10, 10]);
    });

    test('learns a first weight from an incomplete session', () {
      final result = run(
        previousWeight: null,
        previousTargetReps: const [],
        previousTargetRirs: const [],
        sets: [
          _set(
            number: 1,
            weight: 40,
            targetReps: 8,
            targetRir: 3,
            actualReps: 8,
          ),
        ],
        effortPhase: 0,
      );
      expect(result.action, AutoAction.repeatIncomplete);
      expect(result.nextWeight, 40);
      expect(result.nextReps, [8, 8, 8]);
      expect(result.nextRirs, [3, 3, 3]);
    });
  });

  group('data integrity and original prescriptions', () {
    test('missing actual performance holds instead of progressing', () {
      final result = run(sets: _sets(missingActuals: true));
      expect(result.action, AutoAction.repeatMissingData);
      expect(result.nextWeight, 30);
      expect(result.nextReps, [9, 9, 9]);
    });

    test('off-inventory actual loads hold instead of progressing', () {
      final result = run(sets: _sets(weight: 42));
      expect(result.action, AutoAction.repeatMissingData);
      expect(result.nextWeight, 30);
    });

    test('asymmetric unilateral sides with an off-ladder mean progress', () {
      final result = run(
        equipment: EquipmentType.dumbbell,
        previousWeight: 10,
        previousTargetReps: const [9, 9, 9],
        previousTargetRirs: const [2, 2, 2],
        sets: [
          for (var index = 0; index < 3; index++)
            _set(
              number: index + 1,
              weight: 10,
              targetReps: 9,
              targetRir: 2,
              actualReps: 9,
              actualRir: 2,
            ).copyWith(actualWeight: 12.5, leftWeight: 10, rightWeight: 15),
        ],
      );
      // The mean of 10 and 15 is not an owned dumbbell size, but both sides
      // are valid and the next prescription must snap to an owned size.
      expect(result.action, AutoAction.addReps);
      expect(result.nextWeight, 10);
      expect(
        engine.normalizeLoad(EquipmentType.dumbbell, result.nextWeight),
        result.nextWeight,
      );
    });

    test('rejects unilateral sets with off-inventory side loads', () {
      final result = run(
        equipment: EquipmentType.dumbbell,
        previousWeight: 10,
        previousTargetReps: const [9, 9, 9],
        previousTargetRirs: const [2, 2, 2],
        sets: [
          for (var index = 0; index < 3; index++)
            _set(
              number: index + 1,
              weight: 10,
              targetReps: 9,
              targetRir: 2,
              actualReps: 9,
              actualRir: 2,
            ).copyWith(actualWeight: 15, leftWeight: 10, rightWeight: 20),
        ],
      );
      expect(result.action, AutoAction.addReps);

      final invalid = run(
        equipment: EquipmentType.dumbbell,
        previousWeight: 10,
        previousTargetReps: const [9, 9, 9],
        previousTargetRirs: const [2, 2, 2],
        sets: [
          for (var index = 0; index < 3; index++)
            _set(
              number: index + 1,
              weight: 10,
              targetReps: 9,
              targetRir: 2,
              actualReps: 9,
              actualRir: 2,
            ).copyWith(actualWeight: 15, leftWeight: 12, rightWeight: 18),
        ],
      );
      expect(invalid.action, AutoAction.repeatMissingData);
    });

    test('rejects non-consecutive working set numbers', () {
      final result = run(
        sets: [
          _set(number: 1, targetReps: 9, actualReps: 9),
          _set(number: 2, targetReps: 9, actualReps: 9),
          _set(number: 4, targetReps: 9, actualReps: 9),
        ],
      );
      expect(result.action, AutoAction.repeatMissingData);
    });

    test('in-session target edits cannot erase the original miss', () {
      final result = run(
        previousTargetReps: const [10, 10, 10],
        sets: [
          _set(
            number: 1,
            targetReps: 10,
            originalTargetReps: 10,
            actualReps: 8,
          ),
          _set(number: 2, targetReps: 9, originalTargetReps: 10, actualReps: 9),
          _set(number: 3, targetReps: 9, originalTargetReps: 10, actualReps: 9),
        ],
      );
      expect(result.action, AutoAction.adjustDown);
      expect(result.failureCount, 1);
    });

    test('legacy rep progression is based on each set, not the best set', () {
      final result = run(
        previousTargetReps: const [8, 8, 8],
        previousTargetRirs: const [3, 3, 3],
        sets: [
          _set(number: 1, targetReps: 8, targetRir: 3, actualReps: 9),
          _set(number: 2, targetReps: 8, targetRir: 3, actualReps: 8),
          _set(number: 3, targetReps: 8, targetRir: 3, actualReps: 8),
        ],
        effortPhase: 0,
      );
      expect(result.nextReps, [10, 9, 9]);
    });
  });

  group('in-session adjustment', () {
    AutoSetTarget target({int reps = 10, int rir = 2}) {
      return AutoSetTarget(setNumber: 2, weight: 30, reps: reps, rir: rir);
    }

    test('trims the next set when the set came in one RIR harder', () {
      final adjustment = engine.adjustNextSet(
        equipment: EquipmentType.barbell,
        repMin: 6,
        repMax: 10,
        performed: const AutoSetTarget(
          setNumber: 1,
          weight: 30,
          reps: 10,
          rir: 2,
        ),
        actualReps: 10,
        actualRir: 1,
        next: target(),
        atMaxLoad: false,
      );
      expect(adjustment.changed, isTrue);
      expect(adjustment.adjusted.reps, 9);
      expect(adjustment.repsDelta, -1);
      expect(adjustment.headline, contains('trimmed'));
      expect(adjustment.detail, contains('10 reps + 1 RIR = 11'));
      expect(adjustment.detail, contains('target 10 reps + 2 RIR = 12'));
      expect(adjustment.reason, contains('3.3%'));
    });

    test('adds a rep when the set came in easier than target', () {
      final adjustment = engine.adjustNextSet(
        equipment: EquipmentType.barbell,
        repMin: 6,
        repMax: 10,
        performed: const AutoSetTarget(
          setNumber: 1,
          weight: 30,
          reps: 10,
          rir: 2,
        ),
        actualReps: 10,
        actualRir: 3,
        next: target(),
        atMaxLoad: false,
      );
      expect(adjustment.changed, isTrue);
      expect(adjustment.adjusted.reps, 11);
      expect(adjustment.repsDelta, 1);
    });

    test('trims several reps when the set fell far below target', () {
      // First-session shape: prescribed 16 reps @ 3 RIR, only 9 @ 2 RIR
      // demonstrated. The deadband is 2 (reps > 12), the deficit beyond it
      // is 6 points, so the trim is 4 reps — not a token one — bounded by
      // the bottom of the 12–20 range.
      final adjustment = engine.adjustNextSet(
        equipment: EquipmentType.dumbbell,
        repMin: 12,
        repMax: 20,
        performed: const AutoSetTarget(
          setNumber: 2,
          weight: 6,
          reps: 16,
          rir: 3,
        ),
        actualReps: 9,
        actualRir: 2,
        next: const AutoSetTarget(setNumber: 3, weight: 6, reps: 16, rir: 3),
        atMaxLoad: false,
      );
      expect(adjustment.changed, isTrue);
      expect(adjustment.adjusted.reps, 12);
      expect(adjustment.repsDelta, -4);
      expect(adjustment.headline, 'Set 3 trimmed to 12 reps');
      expect(adjustment.detail, contains('9 reps + 2 RIR = 11'));
      expect(adjustment.detail, contains('4 reps were trimmed'));
    });

    test('raises several reps when the set came in far easier', () {
      // Prescribed 8 @ 3 RIR (11), demonstrated 12 @ 3 RIR (15): a
      // four-point surplus raises the next set by two reps, not one.
      final adjustment = engine.adjustNextSet(
        equipment: EquipmentType.barbell,
        repMin: 6,
        repMax: 10,
        performed: const AutoSetTarget(
          setNumber: 1,
          weight: 30,
          reps: 8,
          rir: 3,
        ),
        actualReps: 12,
        actualRir: 3,
        next: target(reps: 8, rir: 3),
        atMaxLoad: false,
      );
      expect(adjustment.changed, isTrue);
      expect(adjustment.adjusted.reps, 10);
      expect(adjustment.repsDelta, 2);
      expect(adjustment.headline, contains('raised'));
      expect(adjustment.detail, contains('2 reps were added'));
    });

    test('holds when the set matches the target', () {
      final adjustment = engine.adjustNextSet(
        equipment: EquipmentType.barbell,
        repMin: 6,
        repMax: 10,
        performed: const AutoSetTarget(
          setNumber: 1,
          weight: 30,
          reps: 10,
          rir: 2,
        ),
        actualReps: 10,
        actualRir: 2,
        next: target(),
        atMaxLoad: false,
      );
      expect(adjustment.changed, isFalse);
      expect(adjustment.adjusted.reps, 10);
    });

    test('uses a two-rep deadband at high RIR', () {
      const performed = AutoSetTarget(
        setNumber: 1,
        weight: 30,
        reps: 10,
        rir: 4,
      );
      const next = AutoSetTarget(setNumber: 2, weight: 30, reps: 10, rir: 4);
      final noisy = engine.adjustNextSet(
        equipment: EquipmentType.barbell,
        repMin: 6,
        repMax: 10,
        performed: performed,
        actualReps: 10,
        actualRir: 3,
        next: next,
        atMaxLoad: false,
      );
      expect(noisy.changed, isFalse);

      final harder = engine.adjustNextSet(
        equipment: EquipmentType.barbell,
        repMin: 6,
        repMax: 10,
        performed: performed,
        actualReps: 10,
        actualRir: 2,
        next: next,
        atMaxLoad: false,
      );
      expect(harder.changed, isTrue);
      expect(harder.adjusted.reps, 9);
    });

    test('does not trim below the rep minimum', () {
      final adjustment = engine.adjustNextSet(
        equipment: EquipmentType.barbell,
        repMin: 6,
        repMax: 10,
        performed: const AutoSetTarget(
          setNumber: 1,
          weight: 30,
          reps: 10,
          rir: 2,
        ),
        actualReps: 8,
        actualRir: 2,
        next: target(reps: 6),
        atMaxLoad: false,
      );
      expect(adjustment.changed, isFalse);
      expect(adjustment.adjusted.reps, 6);
      expect(adjustment.detail, contains('bottom of the range'));
    });

    test('does not raise past the max-load ceiling', () {
      final adjustment = engine.adjustNextSet(
        equipment: EquipmentType.barbell,
        repMin: 6,
        repMax: 10,
        performed: const AutoSetTarget(
          setNumber: 1,
          weight: 49,
          reps: 15,
          rir: 0,
        ),
        actualReps: 15,
        actualRir: 1,
        next: const AutoSetTarget(setNumber: 2, weight: 49, reps: 15, rir: 0),
        atMaxLoad: true,
      );
      expect(adjustment.changed, isFalse);
      expect(adjustment.adjusted.reps, 15);
    });
  });

  group('set consistency', () {
    test('one great set cannot carry a session with a poor set', () {
      final result = run(
        plannedSets: 2,
        repMin: 6,
        repMax: 10,
        previousTargetReps: const [10, 10],
        previousTargetRirs: const [2, 2],
        sets: [
          _set(number: 1, targetReps: 10, actualReps: 20),
          _set(number: 2, targetReps: 10, actualReps: 1),
        ],
      );
      expect(result.action, AutoAction.hold);
      expect(result.nextWeight, 30);
      expect(result.nextReps, [10, 10]);
    });
  });

  group('performance history', () {
    test('e1RM includes logged RIR', () {
      expect(rirAdjustedE1Rm(weight: 30, reps: 8, rir: 2), closeTo(40, 0.001));
      expect(rirAdjustedE1Rm(weight: 30, reps: 9, rir: 0), closeTo(39, 0.001));
      expect(rirAdjustedE1Rm(weight: 0, reps: 10, rir: 2), 0);
      // Sets beyond the classic 10-rep Epley domain are clamped (15
      // effective reps), not discarded: 9 reps @ RIR 2 estimates 11
      // effective reps, and a normal 10@3 session now feeds the trend.
      expect(rirAdjustedE1Rm(weight: 30, reps: 9, rir: 2), closeTo(41, 0.001));
      expect(rirAdjustedE1Rm(weight: 30, reps: 10, rir: 3), closeTo(43, 0.001));
      expect(rirAdjustedE1Rm(weight: 20, reps: 20, rir: 2), closeTo(30, 0.001));
      expect(rirAdjustedE1Rm(weight: 30, reps: 10, rir: -1), 0);
      expect(rirAdjustedE1Rm(weight: double.infinity, reps: 10, rir: 2), 0);
    });

    test('display 1RM keeps chart values for normal working sets', () {
      expect(displayE1Rm(weight: 30, reps: 9, rir: 2), closeTo(41, 0.001));
      expect(displayE1Rm(weight: 30, reps: 10, rir: 2), closeTo(42, 0.001));
      // Very high-rep sets clamp at 15 effective reps instead of inflating.
      expect(displayE1Rm(weight: 20, reps: 20, rir: 2), closeTo(30, 0.001));
      expect(displayE1Rm(weight: 0, reps: 10, rir: 2), 0);
      expect(displayE1Rm(weight: 30, reps: 0, rir: 2), 0);
    });

    test(
      'a consistent history still holds when raw predicted reps are low',
      () {
        final history = [
          for (var index = 0; index < 3; index++)
            PerformancePoint(
              date: DateTime(2026, 1, 1 + index),
              bestE1rm: 42.0,
              medianE1rm: 41.0,
              topWeight: 30,
              topReps: 10 + index,
              topRir: 2,
              sets: 3,
            ),
        ];
        final withoutHistory = run(
          previousTargetReps: const [10, 10, 10],
          sets: _sets(targetReps: 10, actualReps: 10),
        );
        final withHistory = run(
          previousTargetReps: const [10, 10, 10],
          sets: _sets(targetReps: 10, actualReps: 10),
          history: history,
        );

        expect(withoutHistory.action, AutoAction.expandRepRange);
        expect(withHistory.action, AutoAction.expandRepRange);
        expect(withHistory.nextWeight, 30);
        expect(withHistory.trendE1rm, closeTo(42, 0.1));
        expect(withHistory.confidence, greaterThan(withoutHistory.confidence));
        expect(
          withHistory.explanation.reasons.any(
            (reason) => reason.title == 'Trend',
          ),
          isTrue,
        );
      },
    );
  });

  test('a wildly noisy history produces low confidence and a warning', () {
    final history = [
      for (var index = 0; index < 4; index++)
        PerformancePoint(
          date: DateTime(2026, 1, 1 + index),
          bestE1rm: index.isEven ? 40 : 80,
          medianE1rm: index.isEven ? 40 : 80,
          topWeight: 30,
          topReps: 10,
          topRir: 2,
          sets: 3,
        ),
    ];
    final result = run(
      previousTargetReps: const [10, 10, 10],
      sets: _sets(targetReps: 10, actualReps: 10),
      history: history,
    );
    expect(result.confidence, lessThan(0.3));
    expect(
      result.explanation.warnings.any(
        (warning) => warning.title == 'Noisy strength trend',
      ),
      isTrue,
    );
  });

  test('one great set with poor support lowers trend confidence', () {
    final history = [
      for (var index = 0; index < 2; index++)
        PerformancePoint(
          date: DateTime(2026, 1, 1 + index),
          bestE1rm: 50,
          medianE1rm: 30,
          topWeight: 30,
          topReps: 12,
          topRir: 2,
          sets: 3,
        ),
    ];
    final result = run(
      previousTargetReps: const [10, 10, 10],
      sets: _sets(targetReps: 10, actualReps: 10),
      history: history,
    );
    expect(result.confidence, 0);
  });

  group('exercise profiles', () {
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
    const compound = ExerciseProfile(
      pattern: MovementPattern.horizontalPush,
      compound: true,
      unilateral: false,
      machine: false,
      jumpTolerance: 0.10,
      repBuffer: 0,
      coarseJumpRepExtension: 2,
      maxRepExtension: 5,
      deloadFactor: 0.9,
      fatiguePerSet: 0.7,
    );

    List<PerformancePoint> consistentHistory({double base = 44}) {
      return [
        for (var index = 0; index < 3; index++)
          PerformancePoint(
            date: DateTime(2026, 1, 1 + index),
            bestE1rm: base + index,
            medianE1rm: base - 1 + index,
            topWeight: 30,
            topReps: 10 + index,
            topRir: 2,
            sets: 3,
          ),
      ];
    }

    test('an isolation profile requires a larger rep buffer before a jump', () {
      // The current session (10 @ RIR 2 at 30 kg, e1RM 42) is part of the
      // trend EMA, which settles near 44.6 for base 45: the prediction at
      // 34 kg is ~6.3 reps — above the generic minimum (repMin 6) but below
      // the isolation minimum (repMin + repBuffer 7).
      final generic = run(
        previousTargetReps: const [10, 10, 10],
        sets: _sets(targetReps: 10, actualReps: 10),
        history: consistentHistory(base: 45),
        profile: ExerciseProfile.generic,
      );
      final safe = run(
        previousTargetReps: const [10, 10, 10],
        sets: _sets(targetReps: 10, actualReps: 10),
        history: consistentHistory(base: 45),
        profile: isolation,
      );
      expect(generic.action, AutoAction.loadJump);
      expect(safe.action, AutoAction.expandRepRange);
      expect(safe.nextWeight, 30);
    });

    test('compound fatigue suppresses a one-point raise', () {
      const performed = AutoSetTarget(
        setNumber: 1,
        weight: 30,
        reps: 10,
        rir: 2,
      );
      const next = AutoSetTarget(setNumber: 2, weight: 30, reps: 10, rir: 2);
      final result = engine.adjustNextSet(
        equipment: EquipmentType.barbell,
        repMin: 6,
        repMax: 10,
        performed: performed,
        actualReps: 10,
        actualRir: 3,
        next: next,
        atMaxLoad: false,
        profile: compound,
      );
      expect(result.changed, isFalse);
      expect(result.adjusted.reps, 10);
      expect(result.detail, contains('0.7 reps of fatigue'));
    });

    test('a two-point surplus clears the compound fatigue threshold', () {
      const performed = AutoSetTarget(
        setNumber: 1,
        weight: 30,
        reps: 10,
        rir: 2,
      );
      const next = AutoSetTarget(setNumber: 2, weight: 30, reps: 10, rir: 2);
      final result = engine.adjustNextSet(
        equipment: EquipmentType.barbell,
        repMin: 6,
        repMax: 10,
        performed: performed,
        actualReps: 10,
        actualRir: 4,
        next: next,
        atMaxLoad: false,
        profile: compound,
      );
      expect(result.changed, isTrue);
      expect(result.adjusted.reps, 11);
    });

    test('an isolation profile allows the one-point raise', () {
      const performed = AutoSetTarget(
        setNumber: 1,
        weight: 30,
        reps: 10,
        rir: 2,
      );
      const next = AutoSetTarget(setNumber: 2, weight: 30, reps: 10, rir: 2);
      final result = engine.adjustNextSet(
        equipment: EquipmentType.dumbbell,
        repMin: 12,
        repMax: 20,
        performed: performed,
        actualReps: 10,
        actualRir: 3,
        next: next,
        atMaxLoad: false,
        profile: isolation,
      );
      expect(result.changed, isTrue);
      expect(result.adjusted.reps, 11);
    });
  });

  group('smart progression warnings', () {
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

    test('steps effort instead of forcing a coarse load jump', () {
      final result = run(
        previousTargetReps: const [12, 12, 12],
        sets: _sets(targetReps: 12, actualReps: 12),
        profile: isolation,
      );
      expect(result.action, AutoAction.effortStep);
      expect(result.nextWeight, 30);
      expect(result.nextRirs, [1, 1, 1]);
    });

    test('warns when the equipment and rep ceiling are both exhausted', () {
      final result = run(
        previousWeight: 49,
        previousTargetReps: const [15, 15, 15],
        previousTargetRirs: const [0, 0, 0],
        sets: _sets(
          weight: 49,
          targetReps: 15,
          targetRir: 0,
          actualReps: 15,
          actualRir: 0,
        ),
        effortPhase: 3,
      );
      expect(result.action, AutoAction.maxLoadHeld);
      final warning = result.explanation.warnings.firstWhere(
        (warning) => warning.kind == AutoWarningKind.equipment,
      );
      expect(warning.fixes, isNotEmpty);
      expect(warning.detail, contains('ceiling'));
    });

    test('flags open-ended RIR 6 without blocking progression', () {
      final result = run(sets: _sets(actualRir: 6));
      expect(result.action, AutoAction.addReps);
      expect(
        result.explanation.warnings.any(
          (warning) => warning.title == 'Open-ended RIR',
        ),
        isTrue,
      );
    });
  });

  group('persistence helpers', () {
    test('explanation round-trips through JSON', () {
      final explanation = AutoExplanation(
        headline: 'Test headline',
        summary: 'Test summary',
        reasons: const [
          AutoReason(
            title: 'Reason',
            detail: 'Detail',
            tone: AutoTone.positive,
          ),
        ],
        warnings: const [
          AutoWarning(
            title: 'No optimal load',
            detail: 'The next load is too heavy.',
            kind: AutoWarningKind.noOptimalTarget,
            tone: AutoTone.caution,
            fixes: [
              AutoFix(label: 'Keep the current load'),
              AutoFix(label: 'Widen the rep range', detail: 'One more rep'),
            ],
          ),
        ],
        benchmark: '9 + 2 = 11 vs 10',
        equipmentNote: 'Plates only',
      );
      final decoded = AutoExplanation.decode(explanation.encode());
      expect(decoded, explanation);
    });

    test('set target round-trips through JSON', () {
      const target = AutoSetTarget(setNumber: 2, weight: 34, reps: 11, rir: 1);
      expect(AutoSetTarget.fromJson(target.toJson()), target);
    });

    test('a corrupt trace decodes to null', () {
      expect(AutoExplanation.decode('not json'), isNull);
      expect(AutoExplanation.decode(null), isNull);
    });
  });
}
