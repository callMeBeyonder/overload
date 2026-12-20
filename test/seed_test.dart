import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:overload/data/database.dart';
import 'package:overload/data/repository.dart';
import 'package:overload/domain/models.dart';

void main() {
  test('deleting all routines does not resurrect seeds on restart', () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final repo = GymRepository(db);
    await repo.initialize();
    expect(await repo.getRoutines(), isNotEmpty);

    for (final routine in await repo.getRoutines()) {
      await repo.deleteRoutine(routine.id);
    }
    expect(await repo.getRoutines(), isEmpty);

    await repo.initialize();
    expect(await repo.getRoutines(), isEmpty);
  });

  test('installs the Jeff Nippard beginner programs exactly once', () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final repo = GymRepository(db);
    await repo.initialize();

    final routines = await repo.getRoutines();
    final names = routines.map((routine) => routine.name).toSet();
    const expected = {
      'JN Fundamentals — Full Body 1',
      'JN Fundamentals — Full Body 2',
      'JN Fundamentals — Full Body 3',
      'JN Essentials — Full Body',
      'JN Essentials — Upper',
      'JN Essentials — Lower',
      'JN Upper/Lower — Lower 1',
      'JN Upper/Lower — Upper 1',
      'JN Upper/Lower — Lower 2',
      'JN Upper/Lower — Upper 2',
      'JN Upper/Lower — Lower 3',
      'JN Upper/Lower — Upper 3',
      'JN Full Body 4x — Day 1: Lower Focus',
      'JN Full Body 4x — Day 2: Chest Focus',
      'JN Full Body 4x — Day 3: Back Focus',
      'JN Full Body 4x — Day 4: Lower Focus 2',
      'JN Min-Max — Upper 1',
      'JN Min-Max — Lower 1',
      'JN Min-Max — Upper 2',
      'JN Min-Max — Lower 2',
      'JN Min-Max — Arms & Delts',
    };
    expect(names, containsAll(expected));

    // Re-initializing must not duplicate the programs.
    await repo.initialize();
    final afterSecond = await repo.getRoutines();
    expect(afterSecond, hasLength(routines.length));

    // Machine/cable exercises from the programs exist with those types.
    final exercises = await repo.getExercises();
    final byName = {for (final exercise in exercises) exercise.name: exercise};
    expect(byName['Leg Press']?.equipment.name, 'machine');
    expect(byName['Lat Pulldown']?.equipment.name, 'cable');
    expect(byName['Cable Flye']?.equipment.name, 'cable');

    // A JN routine has its Week 1 items wired with sets/reps/rest.
    final fundamentals1 = routines.firstWhere(
      (routine) => routine.name == 'JN Fundamentals — Full Body 1',
    );
    final items = await repo.getRoutineExercises(fundamentals1.id);
    expect(items, hasLength(7));
    expect(items.first.exercise.name, 'Barbell Back Squat');
    expect(items.first.sets, 3);
    expect(items.first.repMin, 4);
    expect(items.first.repMax, 8);
    expect(items.first.restSeconds, 180);
  });

  test('installs the Fitness FAQ Hybrid programs exactly once', () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final repo = GymRepository(db);
    await repo.initialize();

    final routines = await repo.getRoutines();
    final names = routines.map((routine) => routine.name).toSet();
    expect(
      names,
      containsAll(<String>{
        'FF Full Body — Day 1',
        'FF Full Body — Day 2',
        'FF Full Body — Day 3',
        'FF Full Body — Day 4',
        'FF Push/Pull/Legs — Pull 1',
        'FF Push/Pull/Legs — Push 1',
        'FF Push/Pull/Legs — Legs 1',
        'FF Push/Pull/Legs — Pull 2',
        'FF Push/Pull/Legs — Push 2',
        'FF Push/Pull/Legs — Legs 2',
      }),
    );

    await repo.initialize();
    expect(await repo.getRoutines(), hasLength(routines.length));

    // Band work uses the cable ladder; Larsen press is a barbell lift.
    final exercises = await repo.getExercises();
    final byName = {for (final e in exercises) e.name: e};
    expect(byName['Band Rear Delt Fly']?.equipment.name, 'cable');
    expect(byName['Larsen Bench Press']?.equipment.name, 'barbell');
    expect(byName['Vertical Push-Up']?.equipment.name, 'bodyweight');

    // Week 1 items carry the printed sets/reps/rest (RDL opener, Day 1).
    final fullBody1 = routines.firstWhere(
      (r) => r.name == 'FF Full Body — Day 1',
    );
    final items = await repo.getRoutineExercises(fullBody1.id);
    expect(items, hasLength(7));
    expect(items.first.exercise.name, 'Barbell Romanian Deadlift');
    expect(items.first.sets, 3);
    expect(items.first.repMin, 6);
    expect(items.first.repMax, 8);
    expect(items.first.restSeconds, 180);
  });

  test('deleting a Nippard routine does not resurrect it', () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final repo = GymRepository(db);
    await repo.initialize();

    final routines = await repo.getRoutines();
    final target = routines.firstWhere(
      (routine) => routine.name == 'JN Min-Max — Arms & Delts',
    );
    await repo.deleteRoutine(target.id);
    await repo.initialize();

    final names = (await repo.getRoutines()).map((r) => r.name);
    expect(names, isNot(contains('JN Min-Max — Arms & Delts')));
  });

  test('ships the balanced Push / Pull + Arms plan', () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final repo = GymRepository(db);
    await repo.initialize();

    final routines = await repo.getRoutines();
    final push = routines.firstWhere((r) => r.name == 'Session P — Push');
    final pull = routines.firstWhere(
      (r) => r.name == 'Session Q — Pull, Delts & Arms',
    );
    expect(push.inRotation, isTrue);
    expect(pull.inRotation, isTrue);
    // Only the Push/Pull plan rotates by default.
    for (final routine in routines) {
      if (routine.id == push.id || routine.id == pull.id) continue;
      expect(routine.inRotation, isFalse, reason: routine.name);
    }
    expect(
      (await repo.getNextWorkoutPreview())!.routine.name,
      'Session P — Push',
    );

    String prescription(RoutineExerciseView view) =>
        '${view.sets}×${view.repMin}-${view.repMax}@${view.restSeconds}';

    final pushItems = await repo.getRoutineExercises(push.id);
    expect(
      [for (final item in pushItems) item.exercise.name],
      [
        'Barbell Bench Press (1s Pause)',
        'Incline Dumbbell Press (30°)',
        'Lean-Away Dumbbell Lateral Raise',
        'Overhead Dumbbell Triceps Extension',
      ],
    );
    expect(
      [for (final item in pushItems) prescription(item)],
      ['3×6-8@150', '3×8-10@120', '3×12-20@90', '4×10-12@90'],
    );
    expect(pushItems.first.exercise.equipment.name, 'barbell');

    final pullItems = await repo.getRoutineExercises(pull.id);
    expect(
      [for (final item in pullItems) item.exercise.name],
      [
        'Pull-Up',
        'Meadows Row',
        'Lean-Away Dumbbell Lateral Raise',
        'Incline Dumbbell Preacher Curl',
        'Hammer Curl (2–3s Lowering)',
      ],
    );
    expect(
      [for (final item in pullItems) prescription(item)],
      ['3×6-12@150', '3×8-12@60', '3×12-20@90', '3×8-10@90', '2×10-12@90'],
    );
    expect(pullItems.first.exercise.equipment.name, 'bodyweight');
    expect(pullItems[1].exercise.equipment.name, 'barbell');
    expect(pullItems.first.exercise.notes, contains('3 × 12 cleanly'));
    expect(pullItems[1].exercise.notes, contains('landmine'));
  });

  test('upgrades an untouched Session Q in place and keeps history', () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final repo = GymRepository(db);
    await repo.initialize();

    final routineId = await _installLegacySessionQ(db, repo);
    final sessionId = await repo.startWorkout(routineId);
    final before = await repo.getSessionDetail(sessionId);
    final setsBefore = before.exercises.fold<int>(
      0,
      (sum, exercise) => sum + exercise.sets.length,
    );
    expect(setsBefore, greaterThan(0));

    await repo.initialize();

    final upgraded = await repo.getRoutine(routineId);
    expect(upgraded, isNotNull);
    expect(upgraded!.name, 'Session Q — Pull, Delts & Arms');
    final items = await repo.getRoutineExercises(routineId);
    expect(items, hasLength(5));
    expect(items.first.exercise.name, 'Pull-Up');

    // The logged session keeps its snapshot and its routine link.
    final session = await repo.getSession(sessionId);
    expect(session, isNotNull);
    expect(session!.routineId, routineId);
    final after = await repo.getSessionDetail(sessionId);
    expect(
      after.exercises.fold<int>(
        0,
        (sum, exercise) => sum + exercise.sets.length,
      ),
      setsBefore,
    );
  });

  test('leaves a customized Session Q alone on upgrade', () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final repo = GymRepository(db);
    await repo.initialize();

    final routineId = await _installLegacySessionQ(db, repo);
    final first = (await repo.getRoutineExercises(routineId)).first;
    await repo.updateRoutineExercise(
      first.routineExercise.id,
      sets: 5,
      repMin: 12,
      repMax: 20,
      restSeconds: 60,
    );

    await repo.initialize();

    final routine = await repo.getRoutine(routineId);
    expect(routine!.name, 'Session Q — Delts & Arms');
    expect(await repo.getRoutineExercises(routineId), hasLength(4));
  });

  test(
    'resetDefaultRoutines restores templates and spares custom ones',
    () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final repo = GymRepository(db);
      await repo.initialize();

      final routineId = await _installLegacySessionQ(db, repo);
      final exercises = {
        for (final exercise in await repo.getExercises())
          exercise.name: exercise,
      };
      final customId = await repo.createRoutine('My Custom Day');
      await repo.addExerciseToRoutine(
        customId,
        exercises['Barbell Bench Press']!.id,
      );
      final fullBodyC = (await repo.getRoutines()).firstWhere(
        (routine) => routine.name == 'Full Body C',
      );
      await repo.deleteRoutine(fullBodyC.id);

      await repo.resetDefaultRoutines();

      final restored = await repo.getRoutine(routineId);
      expect(restored!.name, 'Session Q — Pull, Delts & Arms');
      expect(restored.inRotation, isTrue);
      final items = await repo.getRoutineExercises(routineId);
      expect(
        [for (final item in items) item.exercise.name],
        [
          'Pull-Up',
          'Meadows Row',
          'Lean-Away Dumbbell Lateral Raise',
          'Incline Dumbbell Preacher Curl',
          'Hammer Curl (2–3s Lowering)',
        ],
      );

      // Deleted defaults come back; lifter-made routines are untouched.
      final names = (await repo.getRoutines()).map((r) => r.name).toSet();
      expect(names, contains('Full Body C'));
      expect(names, contains('My Custom Day'));
      expect(await repo.getRoutineExercises(customId), hasLength(1));
    },
  );

  test(
    'a customized Session Q with a superset is left alone on upgrade',
    () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final repo = GymRepository(db);
      await repo.initialize();
      final routineId = await _installLegacySessionQ(db, repo);
      final items = await repo.getRoutineExercises(routineId);
      final first = items[0].routineExercise;
      await repo.updateRoutineExercise(
        first.id,
        sets: first.sets,
        repMin: first.repMin,
        repMax: first.repMax,
        restSeconds: first.restSeconds,
        supersetGroup: 1,
      );

      await repo.initialize();

      final routine = await repo.getRoutine(routineId);
      expect(routine!.name, 'Session Q — Delts & Arms');
      final after = await repo.getRoutineExercises(routineId);
      expect(after, hasLength(4));
      expect(after.first.routineExercise.supersetGroup, 1);
    },
  );

  test(
    'resetDefaultRoutines spares a custom routine sharing a starter name',
    () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final repo = GymRepository(db);
      await repo.initialize();
      final shipped = (await repo.getRoutines()).firstWhere(
        (routine) => routine.name == 'Full Body A',
      );
      await repo.deleteRoutine(shipped.id);
      final customId = await repo.createRoutine('Full Body A');
      final exercises = {
        for (final exercise in await repo.getExercises())
          exercise.name: exercise,
      };
      await repo.addExerciseToRoutine(
        customId,
        exercises['Barbell Bench Press']!.id,
      );

      await repo.resetDefaultRoutines();

      final customItems = await repo.getRoutineExercises(customId);
      expect(customItems, hasLength(1));
      expect(customItems.single.exercise.name, 'Barbell Bench Press');
      final fullBodyAs = (await repo.getRoutines())
          .where((routine) => routine.name == 'Full Body A')
          .toList();
      expect(fullBodyAs, hasLength(2));
      final restoredId = fullBodyAs
          .firstWhere((routine) => routine.id != customId)
          .id;
      expect(
        (await repo.getRoutineExercises(restoredId)).length,
        greaterThan(1),
      );
    },
  );

  test(
    'v3 upgrades untouched v2 Push/Pull templates and rotation flags',
    () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final repo = GymRepository(db);
      await repo.initialize();
      final exercises = {
        for (final exercise in await repo.getExercises())
          exercise.name: exercise,
      };
      final push = (await repo.getRoutines()).firstWhere(
        (routine) => routine.name == 'Session P — Push',
      );
      for (final view in await repo.getRoutineExercises(push.id)) {
        await repo.removeRoutineExercise(view.routineExercise.id);
      }
      const v2Push = [
        ('Barbell Bench Press (1s Pause)', 3, 6, 8, 150),
        ('Incline Dumbbell Press (30°)', 3, 8, 10, 150),
        ('Lean-Away Dumbbell Lateral Raise', 3, 12, 20, 60),
        ('Overhead Dumbbell Triceps Extension', 4, 10, 12, 90),
      ];
      for (final (name, sets, repMin, repMax, rest) in v2Push) {
        await repo.addExerciseToRoutine(
          push.id,
          exercises[name]!.id,
          sets: sets,
          repMin: repMin,
          repMax: repMax,
          restSeconds: rest,
        );
      }
      final pull = (await repo.getRoutines()).firstWhere(
        (routine) => routine.name == 'Session Q — Pull, Delts & Arms',
      );
      for (final view in await repo.getRoutineExercises(pull.id)) {
        await repo.removeRoutineExercise(view.routineExercise.id);
      }
      const v2Pull = [
        ('Pull-Up', 3, 6, 12, 120),
        ('Chest-Supported Dumbbell Row (45° Elbow Flare)', 3, 8, 12, 120),
        ('Lean-Away Dumbbell Lateral Raise', 3, 12, 20, 60),
        ('Incline Dumbbell Preacher Curl', 3, 8, 10, 90),
        ('Hammer Curl (2–3s Lowering)', 2, 10, 12, 90),
      ];
      for (final (name, sets, repMin, repMax, rest) in v2Pull) {
        await repo.addExerciseToRoutine(
          pull.id,
          exercises[name]!.id,
          sets: sets,
          repMin: repMin,
          repMax: repMax,
          restSeconds: rest,
        );
      }
      for (final routine in await repo.getRoutines()) {
        await repo.setRoutineInRotation(routine.id, true);
      }
      await (db.delete(
        db.appSettings,
      )..where((table) => table.key.equals('plan_pq_v3'))).go();

      await repo.initialize();

      String prescription(RoutineExerciseView view) =>
          '${view.sets}×${view.repMin}-${view.repMax}@${view.restSeconds}';
      final upgradedPush = await repo.getRoutineExercises(push.id);
      expect(
        [for (final item in upgradedPush) prescription(item)],
        ['3×6-8@150', '3×8-10@120', '3×12-20@90', '4×10-12@90'],
      );
      final upgradedPull = await repo.getRoutineExercises(pull.id);
      expect(upgradedPull[1].exercise.name, 'Meadows Row');
      expect(prescription(upgradedPull[1]), '3×8-12@60');
      final routines = await repo.getRoutines();
      for (final routine in routines) {
        final isPlan = routine.id == push.id || routine.id == pull.id;
        expect(routine.inRotation, isPlan, reason: routine.name);
      }
    },
  );

  test(
    'program install keeps exercises whose seed exercise was renamed',
    () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final repo = GymRepository(db);
      await repo.initialize();

      Routine? targetRoutine;
      List<RoutineExerciseView> targetItems = const [];
      for (final routine in await repo.getRoutines()) {
        if (!routine.name.startsWith('JN ')) continue;
        final items = await repo.getRoutineExercises(routine.id);
        if (items.any((item) => item.exercise.name == 'Barbell Bench Press')) {
          targetRoutine = routine;
          targetItems = items;
          break;
        }
      }
      expect(targetRoutine, isNotNull);
      final expectedNames = [
        for (final item in targetItems) item.exercise.name,
      ];
      await repo.deleteRoutine(targetRoutine!.id);
      final bench = (await repo.getExercises()).firstWhere(
        (exercise) => exercise.name == 'Barbell Bench Press',
      );
      await repo.updateExercise(
        bench.id,
        ExerciseDraft(
          name: 'My Renamed Bench',
          equipment: bench.equipment,
          muscleGroup: bench.muscleGroup,
          defaultSets: bench.defaultSets,
          repMin: bench.repMin,
          repMax: bench.repMax,
          restSeconds: bench.restSeconds,
          startingWeight: bench.startingWeight,
          notes: bench.notes,
          profileKind: bench.profileKind,
          metricType: bench.metricType,
        ),
      );
      await (db.delete(
        db.appSettings,
      )..where((table) => table.key.equals('plan_nippard_beginner_v1'))).go();

      await repo.initialize();

      final recreated = (await repo.getRoutines()).firstWhere(
        (routine) => routine.name == targetRoutine!.name,
      );
      final recreatedItems = await repo.getRoutineExercises(recreated.id);
      expect([
        for (final item in recreatedItems) item.exercise.name,
      ], expectedNames);
    },
  );
}

/// Rewrites Session Q to the previous shipped template and forgets the v2
/// marker, simulating a device that has not upgraded yet. Returns its id.
Future<int> _installLegacySessionQ(AppDatabase db, GymRepository repo) async {
  final routine = (await repo.getRoutines()).firstWhere(
    (routine) => routine.name == 'Session Q — Pull, Delts & Arms',
  );
  await repo.renameRoutine(routine.id, 'Session Q — Delts & Arms');
  for (final view in await repo.getRoutineExercises(routine.id)) {
    await repo.removeRoutineExercise(view.routineExercise.id);
  }
  final exercises = {
    for (final exercise in await repo.getExercises()) exercise.name: exercise,
  };
  const legacy = [
    ('Lean-Away Dumbbell Lateral Raise', 4, 12, 20, 60),
    ('Incline Dumbbell Preacher Curl', 3, 8, 10, 90),
    ('Chest-Supported Reverse Fly', 3, 12, 20, 60),
    ('Hammer Curl (2–3s Lowering)', 3, 10, 12, 90),
  ];
  for (final (name, sets, repMin, repMax, rest) in legacy) {
    await repo.addExerciseToRoutine(
      routine.id,
      exercises[name]!.id,
      sets: sets,
      repMin: repMin,
      repMax: repMax,
      restSeconds: rest,
    );
  }
  await (db.delete(
    db.appSettings,
  )..where((table) => table.key.equals('plan_pq_v2'))).go();
  return routine.id;
}
