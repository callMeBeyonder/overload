import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:overload/data/database.dart';
import 'package:overload/data/repository.dart';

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

  test('recent workouts aggregate sets, volume and routine names', () async {
    final exerciseId = await db
        .into(db.exercises)
        .insert(ExercisesCompanion.insert(name: 'Bench', equipment: 'barbell'));
    final routineId = await db
        .into(db.routines)
        .insert(RoutinesCompanion.insert(name: 'Push'));
    final sessionId = await db
        .into(db.workoutSessions)
        .insert(
          WorkoutSessionsCompanion.insert(
            routineId: Value(routineId),
            startedAt: DateTime(2026, 1, 1, 10),
            completedAt: Value(DateTime(2026, 1, 1, 11)),
          ),
        );
    final sessionExerciseId = await db
        .into(db.sessionExercises)
        .insert(
          SessionExercisesCompanion.insert(
            sessionId: sessionId,
            exerciseId: exerciseId,
            plannedSets: const Value(3),
          ),
        );
    for (var index = 0; index < 3; index++) {
      await db
          .into(db.setLogs)
          .insert(
            SetLogsCompanion.insert(
              sessionExerciseId: sessionExerciseId,
              setNumber: index + 1,
              targetReps: 8,
              actualWeight: const Value(30.0),
              actualReps: const Value(8),
              completed: const Value(true),
              isWarmup: Value(index == 0),
            ),
          );
    }

    final summaries = await repo.getRecentWorkouts();
    final summary = summaries.single;
    expect(summary.routineName, 'Push');
    expect(summary.setsDone, 2);
    expect(summary.totalSets, 2);
    expect(summary.volume, 480);
    expect(summary.duration, const Duration(hours: 1));

    expect(await repo.getRecentWorkouts(since: DateTime(2026, 1, 2)), isEmpty);
    expect(
      await repo.getNextReentryBoundary(now: DateTime(2026, 1, 5)),
      DateTime(2026, 1, 9, 11),
    );
  });

  test('rotation skips routines marked out of rotation', () async {
    Future<int> seedRoutine(String name, int position) {
      return db
          .into(db.routines)
          .insert(
            RoutinesCompanion.insert(name: name, position: Value(position)),
          );
    }

    final a = await seedRoutine('A', 0);
    final b = await seedRoutine('B', 1);
    final c = await seedRoutine('C', 2);
    await db
        .into(db.workoutSessions)
        .insert(
          WorkoutSessionsCompanion.insert(
            routineId: Value(a),
            startedAt: DateTime(2026, 1, 1, 10),
            completedAt: Value(DateTime(2026, 1, 1, 11)),
          ),
        );
    await repo.ensureActiveBlock(now: DateTime(2026, 1, 2));

    Future<int?> nextId() async => (await repo.getNextWorkoutPreview(
      now: DateTime(2026, 1, 2),
    ))?.routine.id;

    // Plain rotation: after A comes B.
    expect(await nextId(), b);

    // Excluding B skips straight to C; the routine itself is untouched.
    await repo.setRoutineInRotation(b, false);
    expect(await nextId(), c);
    expect((await repo.getRoutine(b))!.inRotation, isFalse);
    expect((await repo.getRoutine(b))?.name, 'B');

    // Excluding C as well wraps back to A (the only routine left in).
    await repo.setRoutineInRotation(c, false);
    expect(await nextId(), a);

    // Excluding everything falls back to plain rotation so Today always
    // has a pick: after A comes B again.
    await repo.setRoutineInRotation(a, false);
    expect(await nextId(), b);

    // Re-including B restores it as the pick after A.
    await repo.setRoutineInRotation(b, true);
    expect(await nextId(), b);
  });

  test('rest observations learn an EMA suggestion snapped to 15s', () async {
    final exerciseId = await db
        .into(db.exercises)
        .insert(ExercisesCompanion.insert(name: 'Row', equipment: 'barbell'));
    final routineId = await db
        .into(db.routines)
        .insert(RoutinesCompanion.insert(name: 'Pull'));
    final routineExerciseId = await db
        .into(db.routineExercises)
        .insert(
          RoutineExercisesCompanion.insert(
            routineId: routineId,
            exerciseId: exerciseId,
            restSeconds: const Value(120),
          ),
        );

    Future<int?> suggested() async =>
        (await repo.getRoutineExercises(routineId)).single.suggestedRestSeconds;

    expect(await suggested() == null, true);

    // First observation seeds the suggestion verbatim (already snapped).
    await repo.recordRestObservation(routineExerciseId, 90);
    expect(await suggested(), 90);

    // EMA: 90 * 0.7 + 30 * 0.3 = 72, snapped to the nearest 15s = 75.
    await repo.recordRestObservation(routineExerciseId, 30);
    expect(await suggested(), 75);

    // Absurd observations are clamped to 600 before blending:
    // 75 * 0.7 + 600 * 0.3 = 232.5, snapped = 240.
    await repo.recordRestObservation(routineExerciseId, 10000);
    expect(await suggested(), 240);

    // Editing the prescription by hand clears the learned suggestion.
    await repo.updateRoutineExercise(
      routineExerciseId,
      sets: 3,
      repMin: 8,
      repMax: 12,
      restSeconds: 150,
    );
    expect(await suggested() == null, true);
  });
}
