import 'package:flutter_test/flutter_test.dart';
import 'package:overload/domain/equipment.dart';
import 'package:overload/domain/models.dart';

import '../docs/reference/progression_engine.dart';

List<SetLog> _sets(
  List<int> reps, {
  double? weight,
  List<double?>? weights,
  int startId = 1,
  int targetReps = 8,
}) {
  return List<SetLog>.generate(reps.length, (index) {
    final actualWeight = weights != null ? weights[index] : weight;
    return SetLog(
      id: startId + index,
      sessionExerciseId: 1,
      setNumber: index + 1,
      targetWeight: weight,
      targetReps: targetReps,
      actualWeight: actualWeight,
      actualReps: reps[index],
      completed: true,
    );
  });
}

void main() {
  final engine = ProgressionEngine(EquipmentInventory.defaultInventory);

  ProgressionOutcome run({
    EquipmentType equipment = EquipmentType.barbell,
    int plannedSets = 3,
    int repMin = 6,
    int repMax = 10,
    double? previousWeight = 40,
    List<int> previousTargetReps = const [10, 10, 10],
    required List<SetLog> sets,
    int failureCount = 0,
  }) {
    return engine.nextPrescription(
      equipment: equipment,
      plannedSets: plannedSets,
      repMin: repMin,
      repMax: repMax,
      previousWeight: previousWeight,
      previousTargetReps: previousTargetReps,
      lastSets: sets,
      failureCount: failureCount,
    );
  }

  group('initial targets', () {
    test('use the starting weight and bottom of the rep range', () {
      final targets = engine.initialTargets(
        sets: 3,
        repMin: 8,
        startingWeight: 20,
      );
      expect(targets.length, 3);
      expect(targets.every((set) => set.weight == 20 && set.reps == 8), isTrue);
    });

    test('leave weight empty when there is no starting weight', () {
      final targets = engine.initialTargets(sets: 3, repMin: 8);
      expect(
        targets.every((set) => set.weight == null && set.reps == 8),
        isTrue,
      );
    });
  });

  group('loading', () {
    test('adds load when every set hits the top of the range', () {
      final result = run(sets: _sets([10, 10, 10], weight: 40));
      expect(result.type, ProgressionOutcomeType.addLoad);
      expect(result.nextWeight, 44);
      expect(result.nextReps, [6, 6, 6]);
      expect(result.loadIncreased, isTrue);
      expect(result.failureCount, 0);
    });

    test(
      'adds reps when every set is above the minimum but not at the top',
      () {
        final result = run(
          previousTargetReps: const [9, 9, 8],
          sets: _sets([9, 9, 8], weight: 40),
        );
        expect(result.type, ProgressionOutcomeType.addReps);
        expect(result.nextWeight, 40);
        expect(result.nextReps, [10, 10, 9]);
      },
    );

    test('does not lower the target after a below-target session', () {
      final result = run(
        previousTargetReps: const [10, 10, 10],
        sets: _sets([8, 8, 8], weight: 40),
      );
      expect(result.type, ProgressionOutcomeType.addReps);
      expect(result.nextWeight, 40);
      expect(result.nextReps, [10, 10, 10]);
    });

    test('uses the actual weight when the lifter changes it', () {
      final result = run(
        previousWeight: 40,
        previousTargetReps: const [10, 10, 10],
        sets: _sets([10, 10, 10], weight: 44),
      );
      expect(result.nextWeight, 45);
      expect(result.nextReps, [6, 6, 6]);
    });
  });

  group('failure and deload', () {
    test('repeats after one failed session', () {
      final result = run(
        repMin: 8,
        previousTargetReps: const [9, 9, 8],
        sets: _sets([8, 7, 7], weight: 40),
        failureCount: 0,
      );
      expect(result.type, ProgressionOutcomeType.repeatFailure);
      expect(result.failureCount, 1);
      expect(result.nextWeight, 40);
      expect(result.nextReps, [9, 9, 8]);
    });

    test('deloads on the second consecutive failure', () {
      final result = run(
        repMin: 8,
        previousTargetReps: const [9, 9, 8],
        sets: _sets([8, 7, 7], weight: 40),
        failureCount: 1,
      );
      expect(result.type, ProgressionOutcomeType.deload);
      expect(result.deloaded, isTrue);
      expect(result.nextWeight, 35);
      expect(result.nextReps, [8, 8, 8]);
      expect(result.failureCount, 0);
    });

    test('deloading off the max load clears the max-load flag', () {
      final result = run(
        previousWeight: 49,
        previousTargetReps: const [6, 6, 6],
        sets: _sets([6, 5, 5], weight: 49),
        failureCount: 1,
      );
      expect(result.type, ProgressionOutcomeType.deload);
      expect(result.nextWeight, 44);
      expect(result.atMaxLoad, isFalse);
    });
  });

  group('incomplete and mixed sessions', () {
    test('does not progress an incomplete exercise', () {
      final result = run(
        previousTargetReps: const [9, 9, 8],
        sets: _sets([9, 9], weight: 40),
        failureCount: 1,
      );
      expect(result.type, ProgressionOutcomeType.repeatIncomplete);
      expect(result.nextWeight, 40);
      expect(result.nextReps, [9, 9, 8]);
      expect(result.failureCount, 1);
    });

    test('holds when different weights are logged', () {
      final result = run(
        previousTargetReps: const [10, 10, 10],
        sets: _sets([10, 10, 10], weights: const [40, 35, 35]),
      );
      expect(result.type, ProgressionOutcomeType.repeatMixedWeights);
      expect(result.nextWeight, 40);
      expect(result.nextReps, [10, 10, 10]);
    });

    test('learns a first weight even if the session is incomplete', () {
      final result = run(
        previousWeight: null,
        previousTargetReps: const [],
        sets: _sets([8], weight: 40),
      );
      expect(result.type, ProgressionOutcomeType.repeatIncomplete);
      expect(result.nextWeight, 40);
      expect(result.nextReps, [6, 6, 6]);
    });
  });

  group('equipment maximum', () {
    test('extends reps at the barbell max instead of stalling', () {
      final result = run(
        previousWeight: 49,
        previousTargetReps: const [10, 10, 10],
        sets: _sets([10, 10, 10], weight: 49),
      );
      expect(result.type, ProgressionOutcomeType.maxLoadReps);
      expect(result.nextWeight, 49);
      expect(result.nextReps, [11, 11, 11]);
      expect(result.atMaxLoad, isTrue);
    });

    test('does not lower extended reps after a below-range max session', () {
      final result = run(
        previousWeight: 49,
        repMax: 12,
        previousTargetReps: const [15, 15, 15],
        sets: _sets([11, 11, 11], weight: 49),
      );
      expect(result.type, ProgressionOutcomeType.addReps);
      expect(result.nextReps, [15, 15, 15]);
      expect(result.atMaxLoad, isTrue);
    });

    test('does not lower extended reps on a near-target max session', () {
      final result = run(
        previousWeight: 49,
        repMax: 12,
        previousTargetReps: const [15, 15, 15],
        sets: _sets([13, 13, 13], weight: 49),
      );
      expect(result.type, ProgressionOutcomeType.maxLoadReps);
      expect(result.nextReps, [15, 15, 15]);
      expect(result.atMaxLoad, isTrue);
    });

    test('holds at the rep ceiling', () {
      final result = run(
        previousWeight: 49,
        previousTargetReps: const [15, 15, 15],
        sets: _sets([15, 15, 15], weight: 49),
      );
      expect(result.type, ProgressionOutcomeType.maxLoadHeld);
      expect(result.nextReps, [15, 15, 15]);
      expect(result.atMaxLoad, isTrue);
    });

    test('keeps the max-load flag for an incomplete max-load session', () {
      final result = run(
        previousWeight: 49,
        previousTargetReps: const [10, 10, 10],
        sets: _sets([10, 10], weight: 49),
      );
      expect(result.type, ProgressionOutcomeType.repeatIncomplete);
      expect(result.nextWeight, 49);
      expect(result.atMaxLoad, isTrue);
    });

    test(
      'clears the max-load flag when the next load is below the maximum',
      () {
        final result = run(
          previousWeight: 40,
          previousTargetReps: const [9, 9, 9],
          sets: _sets([9, 9, 9], weight: 40),
        );
        expect(result.type, ProgressionOutcomeType.addReps);
        expect(result.nextWeight, 40);
        expect(result.atMaxLoad, isFalse);
      },
    );

    test('dumbbells use the next pair and stop at 20 kg', () {
      final next = run(
        equipment: EquipmentType.dumbbell,
        repMin: 8,
        repMax: 12,
        previousWeight: 15,
        previousTargetReps: const [12, 12, 12],
        sets: _sets([12, 12, 12], weight: 15),
      );
      expect(next.nextWeight, 20);
      expect(next.nextReps, [8, 8, 8]);

      final maxed = run(
        equipment: EquipmentType.dumbbell,
        repMin: 8,
        repMax: 12,
        previousWeight: 20,
        previousTargetReps: const [12, 12, 12],
        sets: _sets([12, 12, 12], weight: 20),
      );
      expect(maxed.nextWeight, 20);
      expect(maxed.nextReps, [13, 13, 13]);
      expect(maxed.atMaxLoad, isTrue);
    });

    test('bodyweight progresses reps', () {
      final result = run(
        equipment: EquipmentType.bodyweight,
        repMin: 6,
        repMax: 12,
        previousWeight: 0,
        previousTargetReps: const [12, 12, 12],
        sets: _sets([12, 12, 12], weight: 0),
      );
      // Topping out pure bodyweight now earns the first +2.5 kg added-load
      // step (the ladder's nextLoad(0) is 2.5), resetting reps to repMin.
      expect(result.nextWeight, 2.5);
      expect(result.nextReps, [6, 6, 6]);
      expect(result.atMaxLoad, isFalse);
    });
  });

  test('rep targets are padded to the planned set count', () {
    final result = run(
      plannedSets: 4,
      previousTargetReps: const [10, 9],
      sets: _sets([10, 9, 9, 8], weight: 40),
    );
    expect(result.nextReps.length, 4);
  });
}
