import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:overload/data/database.dart';
import 'package:overload/data/repository.dart';
import 'package:overload/domain/equipment.dart';
import 'package:overload/domain/models.dart';

typedef _Fixture = ({int exerciseId, int routineId});

Future<_Fixture> _seed(
  AppDatabase db, {
  required EquipmentType equipment,
  required int repMin,
  required int repMax,
  required double startingWeight,
}) async {
  final exerciseId = await db
      .into(db.exercises)
      .insert(
        ExercisesCompanion.insert(
          name: 'Verify Exercise',
          equipment: equipment.name,
          repMin: Value(repMin),
          repMax: Value(repMax),
          startingWeight: Value(startingWeight),
        ),
      );
  final routineId = await db
      .into(db.routines)
      .insert(RoutinesCompanion.insert(name: 'Verify Routine'));
  await db
      .into(db.routineExercises)
      .insert(
        RoutineExercisesCompanion.insert(
          routineId: routineId,
          exerciseId: exerciseId,
          sets: const Value(3),
          repMin: Value(repMin),
          repMax: Value(repMax),
          restSeconds: const Value(120),
        ),
      );
  return (exerciseId: exerciseId, routineId: routineId);
}

/// Logs one full session performing [reps]/[rirs] at the prescribed weight,
/// finishes it, and returns the prescription for the next session. Also
/// asserts the stored progress row and the next preview always agree.
Future<({double? weight, List<int> reps, List<int> rirs})> _runSession(
  GymRepository repo,
  _Fixture fixture, {
  required List<int> Function(List<int> prescribedReps) performReps,
  required List<int> Function(List<int> prescribedRirs) performRirs,
}) async {
  final sessionId = await repo.startWorkout(fixture.routineId);
  final detail = await repo.getSessionDetail(sessionId);
  final sets = detail.exercises.single.sets;
  final prescribedReps = [for (final s in sets) s.targetReps];
  final prescribedRirs = [for (final s in sets) s.targetRir];
  final weight = sets.first.targetWeight;
  final reps = performReps(prescribedReps);
  final rirs = performRirs(prescribedRirs);
  for (var i = 0; i < sets.length; i++) {
    await repo.updateSet(
      sets[i].id,
      actualWeight: weight,
      actualReps: reps[i],
      actualRir: rirs[i],
      completed: true,
    );
  }
  await repo.finishWorkout(sessionId);

  final progress = await repo.getProgress(fixture.exerciseId);
  final preview = await repo.getWorkoutPreview(fixture.routineId);
  final next = preview!.exercises.single;
  expect(progress, isNotNull);
  expect(next.nextWeight, progress!.nextWeight);
  expect(next.nextReps, progress.nextReps);
  expect(next.nextRirs, progress.nextRirs);
  return (weight: next.nextWeight, reps: next.nextReps, rirs: next.nextRirs);
}

/// End-to-end verification of the behaviour the app is built around:
/// perform the prescription and the next session asks for more — first
/// reps at the same load, then (after the range expands past a coarse
/// plate jump) the next load with reps reset to the bottom.
void main() {
  late AppDatabase db;
  late GymRepository repo;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    repo = GymRepository(db);
  });

  tearDown(() async {
    await db.close();
  });

  test(
    'compliant lifter staircases reps, then jumps load (barbell 6-10)',
    () async {
      final fixture = await _seed(
        db,
        equipment: EquipmentType.barbell,
        repMin: 6,
        repMax: 10,
        startingWeight: 40,
      );
      await repo.ensureActiveBlock(now: DateTime.now());

      // First prescription starts at the range midpoint: 3 x 8 @ RIR 3.
      // Do exactly that -> next session asks for 9s at the same load.
      var next = await _runSession(
        repo,
        fixture,
        performReps: (prescribed) => prescribed,
        performRirs: (prescribed) => prescribed,
      );
      expect(next.weight, 40);
      expect(next.reps, [9, 9, 9]);

      // Keep complying: 10s, then the range expands past 10 (11s, 12s)
      // because the 40 -> 44 kg jump is coarse relative to the lift.
      next = await _runSession(
        repo,
        fixture,
        performReps: (prescribed) => prescribed,
        performRirs: (prescribed) => prescribed,
      );
      expect(next.reps, [10, 10, 10]);

      await _runSession(
        repo,
        fixture,
        performReps: (prescribed) => prescribed,
        performRirs: (prescribed) => prescribed,
      );
      await _runSession(
        repo,
        fixture,
        performReps: (prescribed) => prescribed,
        performRirs: (prescribed) => prescribed,
      );

      // After clearing 12s the load jumps and reps reset to the bottom.
      next = await _runSession(
        repo,
        fixture,
        performReps: (prescribed) => prescribed,
        performRirs: (prescribed) => prescribed,
      );
      expect(next.weight, 44);
      expect(next.reps, [6, 6, 6]);

      // And the staircase starts climbing again at the new load.
      next = await _runSession(
        repo,
        fixture,
        performReps: (prescribed) => prescribed,
        performRirs: (prescribed) => prescribed,
      );
      expect(next.weight, 44);
      expect(next.reps, [7, 7, 7]);
    },
  );

  test('always performing 6,6,6 at RIR 2 against an 8-rep prescription '
      'trims load immediately, then deloads on the second miss', () async {
    final fixture = await _seed(
      db,
      equipment: EquipmentType.barbell,
      repMin: 6,
      repMax: 10,
      startingWeight: 40,
    );
    await repo.ensureActiveBlock(now: DateTime.now());

    // Prescribed 8,8,8 @ RIR 3; performing 6s at RIR 2 scores well below
    // the benchmark (reps + RIR), so the engine trims one load step
    // immediately (MacroFactor-style) instead of repeating the target.
    var next = await _runSession(
      repo,
      fixture,
      performReps: (_) => [6, 6, 6],
      performRirs: (_) => [2, 2, 2],
    );
    expect(next.weight, 39);
    expect(next.reps, [8, 8, 8]);

    // Second consecutive large miss at the trimmed load: reactive deload
    // (another step down) with reps reset to the bottom of the range.
    next = await _runSession(
      repo,
      fixture,
      performReps: (_) => [6, 6, 6],
      performRirs: (_) => [2, 2, 2],
    );
    expect(next.weight, 35);
    expect(next.reps, [6, 6, 6]);
  });

  test('crushing the top of the range adds reps before adding load', () async {
    final fixture = await _seed(
      db,
      equipment: EquipmentType.barbell,
      repMin: 6,
      repMax: 10,
      startingWeight: 40,
    );
    await repo.ensureActiveBlock(now: DateTime.now());

    final next = await _runSession(
      repo,
      fixture,
      performReps: (_) => [10, 10, 10],
      performRirs: (_) => [1, 1, 1],
    );
    expect(next.weight, 40);
    expect(next.reps, [11, 11, 11]);
  });

  test('repeated bad misses trigger a deload step-down', () async {
    final fixture = await _seed(
      db,
      equipment: EquipmentType.barbell,
      repMin: 6,
      repMax: 10,
      startingWeight: 40,
    );
    await repo.ensureActiveBlock(now: DateTime.now());

    await _runSession(
      repo,
      fixture,
      performReps: (_) => [4, 4, 4],
      performRirs: (_) => [0, 0, 0],
    );
    final next = await _runSession(
      repo,
      fixture,
      performReps: (_) => [4, 4, 4],
      performRirs: (_) => [0, 0, 0],
    );
    expect(next.weight, lessThan(40));
    expect(next.reps, [6, 6, 6]);
  });

  test('bodyweight progresses reps at zero load first', () async {
    final fixture = await _seed(
      db,
      equipment: EquipmentType.bodyweight,
      repMin: 6,
      repMax: 12,
      startingWeight: 0,
    );
    await repo.ensureActiveBlock(now: DateTime.now());

    final next = await _runSession(
      repo,
      fixture,
      performReps: (prescribed) => prescribed,
      performRirs: (prescribed) => prescribed,
    );
    expect(next.weight, 0);
    expect(next.reps, [10, 10, 10]);
  });
}
