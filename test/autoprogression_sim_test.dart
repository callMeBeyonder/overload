import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:overload/domain/autoprogression.dart';
import 'package:overload/domain/equipment.dart';
import 'package:overload/domain/models.dart';
import 'package:overload/domain/training_block.dart';

class _Simulation {
  _Simulation({
    required this.actions,
    required this.weights,
    required this.reps,
    required this.rirs,
    required this.finalWeight,
    required this.finalReps,
  });

  final List<AutoAction> actions;
  final List<double> weights;
  final List<int> reps;
  final List<List<int>> rirs;
  final double finalWeight;
  final List<int> finalReps;
}

_Simulation _simulate({
  required double startE1rm,
  required int sessions,
  double startWeight = 30,
  double fatigueAtSession = -1,
  double fatigueFactor = 1,
  int seed = 7,
  BlockContext Function(int session)? blockForSession,
}) {
  final inventory = EquipmentInventory.defaultInventory;
  final engine = AutoProgressionEngine(inventory);
  final random = Random(seed);

  var trueE1rm = startE1rm;
  var weight = startWeight;
  var targetReps = <int>[8, 8, 8];
  var targetRirs = <int>[3, 3, 3];
  var failureCount = 0;
  var effortPhase = 0;
  var nextId = 1;
  final history = <PerformancePoint>[];
  final actions = <AutoAction>[];
  final weights = <double>[];
  final reps = <int>[];
  final rirs = <List<int>>[];

  for (var session = 0; session < sessions; session++) {
    final failureReps = 30 * (trueE1rm / weight - 1);
    final sets = <SetLog>[];
    final setE1rms = <({double e1rm, int reps, int rir})>[];

    for (var index = 0; index < 3; index++) {
      final noise = random.nextInt(3) - 1;
      final actualReps = (failureReps - targetRirs[index] + noise)
          .round()
          .clamp(1, 30);
      final actualRir = targetRirs[index];
      sets.add(
        SetLog(
          id: nextId++,
          sessionExerciseId: 1,
          setNumber: index + 1,
          targetWeight: weight,
          targetReps: targetReps[index],
          targetRir: targetRirs[index],
          actualWeight: weight,
          actualReps: actualReps,
          actualRir: actualRir,
          completed: true,
        ),
      );
      final e1rm = rirAdjustedE1Rm(
        weight: weight,
        reps: actualReps,
        rir: actualRir,
      );
      if (e1rm > 0) {
        setE1rms.add((e1rm: e1rm, reps: actualReps, rir: actualRir));
      }
    }

    final outcome = engine.nextPrescription(
      equipment: EquipmentType.barbell,
      plannedSets: 3,
      repMin: 6,
      repMax: 10,
      previousWeight: weight,
      previousTargetReps: targetReps,
      previousTargetRirs: targetRirs,
      lastSets: sets,
      failureCount: failureCount,
      effortPhase: effortPhase,
      history: history,
      block: blockForSession?.call(session),
    );
    actions.add(outcome.action);
    weights.add(outcome.nextWeight ?? weight);
    reps.addAll(outcome.nextReps);
    rirs.add(List<int>.from(outcome.nextRirs));

    // Mirror the repository: a session only enters performance history when
    // every planned working set produced a valid e1RM signal.
    if (setE1rms.length == 3) {
      setE1rms.sort((a, b) => a.e1rm.compareTo(b.e1rm));
      final middle = setE1rms.length ~/ 2;
      final median = setE1rms.length.isOdd
          ? setE1rms[middle].e1rm
          : (setE1rms[middle - 1].e1rm + setE1rms[middle].e1rm) / 2;
      final top = setE1rms.last;
      history.add(
        PerformancePoint(
          date: DateTime(2026, 1, 1 + session),
          bestE1rm: top.e1rm,
          medianE1rm: median,
          topWeight: weight,
          topReps: top.reps,
          topRir: top.rir,
          sets: setE1rms.length,
        ),
      );
    }

    weight = outcome.nextWeight ?? weight;
    targetReps = List<int>.from(outcome.nextReps);
    targetRirs = List<int>.from(outcome.nextRirs);
    failureCount = outcome.failureCount;
    effortPhase = outcome.effortPhase;

    trueE1rm *= 1.003;
    if (session == fatigueAtSession) {
      trueE1rm *= fatigueFactor;
    }
  }

  return _Simulation(
    actions: actions,
    weights: weights,
    reps: reps,
    rirs: rirs,
    finalWeight: weight,
    finalReps: targetReps,
  );
}

BlockContext _block(int blockId, int week) {
  return BlockContext(
    blockId: blockId,
    week: week,
    lengthWeeks: 6,
    deloadWeek: 6,
    targetRir: const [3, 2, 2, 1, 1, 4][week - 1],
  );
}

void main() {
  final inventory = EquipmentInventory.defaultInventory;

  test('a progressing lifter adds load or reps without leaving the ladder', () {
    // At 42 kg e1RM the 30 -> 34 kg jump is 13.3%, so the engine first
    // expands to 11-12 reps. At 12 sessions it is still in that phase; 16
    // sessions let the lifter clear the expanded target and earn the jump.
    final result = _simulate(startE1rm: 42, sessions: 16);

    expect(
      result.actions.any(
        (action) =>
            action == AutoAction.addReps ||
            action == AutoAction.loadJump ||
            action == AutoAction.expandRepRange,
      ),
      isTrue,
    );
    expect(result.finalWeight, greaterThan(30));
    expect(
      result.weights.every(
        (weight) => inventory.barbellLadder.loads.contains(weight),
      ),
      isTrue,
    );
    expect(result.reps.every((reps) => reps >= 6 && reps <= 15), isTrue);
    expect(result.finalReps.every((reps) => reps >= 6 && reps <= 15), isTrue);
  });

  test('a fatigued lifter is deloaded instead of grinding the same target', () {
    final result = _simulate(
      startE1rm: 42,
      sessions: 9,
      fatigueAtSession: 3,
      fatigueFactor: 0.82,
    );

    expect(result.actions.contains(AutoAction.deload), isTrue);
    expect(
      result.weights.every(
        (weight) => inventory.barbellLadder.loads.contains(weight),
      ),
      isTrue,
    );
  });

  test('a strong lifter at the equipment maximum progresses reps', () {
    final result = _simulate(startE1rm: 78, startWeight: 49, sessions: 8);

    expect(result.finalWeight, 49);
    expect(result.actions.contains(AutoAction.maxLoadEffort), isTrue);
    expect(
      result.actions.any(
        (action) =>
            action == AutoAction.maxLoadReps ||
            action == AutoAction.maxLoadHeld,
      ),
      isTrue,
    );
    expect(result.finalReps.every((reps) => reps >= 6 && reps <= 15), isTrue);
  });

  test('a six-week block ramps, deloads, and resets', () {
    final result = _simulate(
      startE1rm: 60,
      sessions: 12,
      blockForSession: (session) =>
          session < 6 ? _block(1, session + 1) : _block(2, session - 6 + 1),
    );

    expect(result.rirs.take(5).map((rirs) => rirs.first), [3, 2, 2, 1, 1]);
    expect(result.actions[5], AutoAction.plannedDeload);
    expect(result.rirs[5].first, 4);
    expect(result.rirs[6].first, 3);
    expect(
      result.weights.every(
        (weight) => inventory.barbellLadder.loads.contains(weight),
      ),
      isTrue,
    );
    expect(result.reps.every((reps) => reps >= 6 && reps <= 15), isTrue);
    expect(result.finalReps.every((reps) => reps >= 6 && reps <= 15), isTrue);
  });
}
