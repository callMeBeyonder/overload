import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:overload/data/database.dart';
import 'package:overload/data/repository.dart';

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
}
