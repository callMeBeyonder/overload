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
}
