import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:overload/data/database.dart';
import 'package:overload/data/repository.dart';
import 'package:overload/domain/autoprogression.dart';
import 'package:overload/domain/equipment.dart';
import 'package:overload/domain/models.dart';

typedef _Fixture = ({int exerciseId, int routineId});

Future<_Fixture> _seedSingleExercise(
  AppDatabase db, {
  required String name,
  required EquipmentType equipment,
  required int repMin,
  required int repMax,
  required double startingWeight,
  bool autoWarmups = false,
}) async {
  final exerciseId = await db
      .into(db.exercises)
      .insert(
        ExercisesCompanion.insert(
          name: name,
          equipment: equipment.name,
          repMin: Value(repMin),
          repMax: Value(repMax),
          startingWeight: Value(startingWeight),
        ),
      );
  final routineId = await db
      .into(db.routines)
      .insert(RoutinesCompanion.insert(name: 'Test Full Body'));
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
          autoWarmups: Value(autoWarmups),
        ),
      );
  return (exerciseId: exerciseId, routineId: routineId);
}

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
    'an in-session raise carries through to the next barbell workout target',
    () async {
      final fixture = await _seedSingleExercise(
        db,
        name: 'Test Romanian Deadlift',
        equipment: EquipmentType.barbell,
        repMin: 6,
        repMax: 10,
        startingWeight: 30,
      );
      await repo.ensureActiveBlock(now: DateTime.now());

      final preview = await repo.getWorkoutPreview(fixture.routineId);
      expect(preview, isNotNull);
      expect(preview!.exercises.single.nextReps, [8, 8, 8]);
      expect(preview.exercises.single.nextRirs, [3, 3, 3]);

      final sessionId = await repo.startWorkout(fixture.routineId);
      var detail = await repo.getSessionDetail(sessionId);
      final sets = detail.exercises.single.sets;
      expect(sets.map((set) => set.targetReps), [8, 8, 8]);
      expect(sets.map((set) => set.targetRir), [3, 3, 3]);

      // Log a stronger first set, exactly as the active-workout screen does.
      await repo.updateSet(
        sets[0].id,
        actualWeight: 30,
        actualReps: 10,
        actualRir: 3,
        completed: true,
      );
      final adjustment =
          AutoProgressionEngine(
            EquipmentInventory.defaultInventory,
          ).adjustNextSet(
            equipment: EquipmentType.barbell,
            repMin: 6,
            repMax: 10,
            performed: const AutoSetTarget(
              setNumber: 1,
              weight: 30,
              reps: 8,
              rir: 3,
            ),
            actualReps: 10,
            actualRir: 3,
            next: const AutoSetTarget(
              setNumber: 2,
              weight: 30,
              reps: 8,
              rir: 3,
            ),
            atMaxLoad: false,
          );
      expect(adjustment.changed, isTrue);
      expect(adjustment.adjusted.reps, 9);
      expect(adjustment.headline, 'Set 2 raised to 9 reps');

      await repo.updateSet(
        sets[1].id,
        actualWeight: 30,
        actualReps: adjustment.adjusted.reps,
        actualRir: 3,
        completed: true,
        targetReps: adjustment.adjusted.reps,
      );
      await repo.updateSet(
        sets[2].id,
        actualWeight: 30,
        actualReps: 8,
        actualRir: 3,
        completed: true,
      );

      detail = await repo.getSessionDetail(sessionId);
      final adjustedSet = detail.exercises.single.sets[1];
      expect(adjustedSet.targetReps, 9);
      expect(adjustedSet.actualReps, 9);

      await repo.finishWorkout(sessionId);

      final progress = await repo.getProgress(fixture.exerciseId);
      expect(progress, isNotNull);
      expect(progress!.nextWeight, 30);
      expect(progress.nextReps, [11, 10, 9]);
      expect(progress.nextRirs, [3, 3, 3]);
      expect(progress.whyJson, contains('smallProgress'));

      final nextPreview = await repo.getNextWorkoutPreview();
      expect(nextPreview, isNotNull);
      expect(nextPreview!.routine.id, fixture.routineId);
      final nextExercise = nextPreview.exercises.single;
      expect(nextExercise.nextReps, progress.nextReps);
      expect(nextExercise.nextRirs, [3, 3, 3]);
      expect(nextExercise.whyJson, contains('Small progress'));
    },
  );

  test(
    'a live dumbbell adjustment also carries into the next workout target',
    () async {
      final fixture = await _seedSingleExercise(
        db,
        name: 'Test Dumbbell Bench Press',
        equipment: EquipmentType.dumbbell,
        repMin: 8,
        repMax: 15,
        startingWeight: 10,
      );
      await repo.ensureActiveBlock(now: DateTime.now());

      final preview = await repo.getWorkoutPreview(fixture.routineId);
      expect(preview, isNotNull);
      final initial = preview!.exercises.single;
      final initialReps = initial.nextReps.first;
      expect(initial.nextWeight, 10);
      expect(initial.nextRirs, [3, 3, 3]);

      final sessionId = await repo.startWorkout(fixture.routineId);
      var detail = await repo.getSessionDetail(sessionId);
      final sets = detail.exercises.single.sets;
      expect(sets.every((set) => set.targetWeight == 10), isTrue);
      expect(sets.every((set) => set.targetReps == initialReps), isTrue);

      await repo.updateSet(
        sets[0].id,
        actualWeight: 10,
        actualReps: initialReps + 2,
        actualRir: 3,
        completed: true,
      );
      final adjustment =
          AutoProgressionEngine(
            EquipmentInventory.defaultInventory,
          ).adjustNextSet(
            equipment: EquipmentType.dumbbell,
            repMin: 8,
            repMax: 15,
            performed: AutoSetTarget(
              setNumber: 1,
              weight: 10,
              reps: initialReps,
              rir: 3,
            ),
            actualReps: initialReps + 2,
            actualRir: 3,
            next: AutoSetTarget(
              setNumber: 2,
              weight: 10,
              reps: initialReps,
              rir: 3,
            ),
            atMaxLoad: false,
          );
      expect(adjustment.changed, isTrue);
      expect(adjustment.adjusted.reps, initialReps + 1);
      expect(adjustment.headline, 'Set 2 raised to ${initialReps + 1} reps');

      await repo.updateSet(
        sets[1].id,
        actualWeight: 10,
        actualReps: adjustment.adjusted.reps,
        actualRir: 3,
        completed: true,
        targetReps: adjustment.adjusted.reps,
      );
      await repo.updateSet(
        sets[2].id,
        actualWeight: 10,
        actualReps: initialReps,
        actualRir: 3,
        completed: true,
      );

      detail = await repo.getSessionDetail(sessionId);
      final adjustedSet = detail.exercises.single.sets[1];
      expect(adjustedSet.targetReps, initialReps + 1);
      expect(adjustedSet.actualReps, initialReps + 1);

      await repo.finishWorkout(sessionId);

      final progress = await repo.getProgress(fixture.exerciseId);
      expect(progress, isNotNull);
      expect(progress!.nextWeight, 10);
      expect(progress.nextReps.first, greaterThan(initialReps));
      expect(progress.nextRirs, [3, 3, 3]);
      expect(progress.whyJson, contains('smallProgress'));

      final nextPreview = await repo.getNextWorkoutPreview();
      expect(nextPreview, isNotNull);
      expect(nextPreview!.routine.id, fixture.routineId);
      final nextExercise = nextPreview.exercises.single;
      expect(nextExercise.nextWeight, progress.nextWeight);
      expect(nextExercise.nextReps, progress.nextReps);
      expect(nextExercise.nextRirs, [3, 3, 3]);
      expect(nextExercise.whyJson, contains('Small progress'));
    },
  );

  test('empty routines cannot start a workout', () async {
    final routineId = await db
        .into(db.routines)
        .insert(RoutinesCompanion.insert(name: 'Empty'));
    await expectLater(repo.startWorkout(routineId), throwsA(isA<StateError>()));
  });

  test('concurrent starts create only one unfinished workout', () async {
    final fixture = await _seedSingleExercise(
      db,
      name: 'Test Bench Press',
      equipment: EquipmentType.barbell,
      repMin: 6,
      repMax: 10,
      startingWeight: 30,
    );
    await repo.ensureActiveBlock(now: DateTime.now());
    final ids = await Future.wait([
      repo.startWorkout(fixture.routineId),
      repo.startWorkout(fixture.routineId),
    ]);
    expect(ids[0], ids[1]);
    final sessions = await db.select(db.workoutSessions).get();
    expect(
      sessions.where((session) => session.completedAt == null),
      hasLength(1),
    );
  });

  test(
    'reset progression excludes older sessions from the engine trend',
    () async {
      final fixture = await _seedSingleExercise(
        db,
        name: 'Test Bench Press',
        equipment: EquipmentType.barbell,
        repMin: 6,
        repMax: 10,
        startingWeight: 30,
      );
      await repo.ensureActiveBlock(now: DateTime.now());
      final sessionId = await repo.startWorkout(fixture.routineId);
      var detail = await repo.getSessionDetail(sessionId);
      for (final set in detail.exercises.single.sets) {
        await repo.updateSet(
          set.id,
          actualWeight: 30,
          actualReps: 7,
          actualRir: 3,
          completed: true,
        );
      }
      await repo.finishWorkout(sessionId);
      expect(
        await repo.getPerformanceHistory(fixture.exerciseId),
        hasLength(1),
      );

      await repo.resetProgress(fixture.exerciseId);
      expect(await repo.getProgress(fixture.exerciseId), isNull);
      expect(await repo.getPerformanceHistory(fixture.exerciseId), isEmpty);
    },
  );

  test(
    'resetting before the first set is logged is not undone on finish',
    () async {
      final fixture = await _seedSingleExercise(
        db,
        name: 'Test Bench Press',
        equipment: EquipmentType.barbell,
        repMin: 6,
        repMax: 10,
        startingWeight: 30,
      );
      await repo.ensureActiveBlock(now: DateTime.now());
      final sessionId = await repo.startWorkout(fixture.routineId);
      await repo.resetProgress(fixture.exerciseId);

      // Drift stores DateTimes at second precision. Place the reset epoch
      // deterministically between the session start and the set completions.
      final now = DateTime.now();
      await (db.update(
        db.workoutSessions,
      )..where((table) => table.id.equals(sessionId))).write(
        WorkoutSessionsCompanion(
          startedAt: Value(now.subtract(const Duration(minutes: 10))),
        ),
      );
      await (db.update(
        db.exercises,
      )..where((table) => table.id.equals(fixture.exerciseId))).write(
        ExercisesCompanion(
          progressionResetAt: Value(now.subtract(const Duration(minutes: 5))),
        ),
      );

      final detail = await repo.getSessionDetail(sessionId);
      for (final set in detail.exercises.single.sets) {
        await repo.updateSet(
          set.id,
          actualWeight: 30,
          actualReps: 6,
          actualRir: 2,
          completed: true,
        );
      }
      await repo.finishWorkout(sessionId);

      expect(await repo.getProgress(fixture.exerciseId), isNull);
      expect(await repo.getPerformanceHistory(fixture.exerciseId), isEmpty);
    },
  );

  test(
    'resetting during an unfinished workout is not undone on finish',
    () async {
      final fixture = await _seedSingleExercise(
        db,
        name: 'Test Bench Press',
        equipment: EquipmentType.barbell,
        repMin: 6,
        repMax: 10,
        startingWeight: 30,
      );
      await repo.ensureActiveBlock(now: DateTime.now());
      final sessionId = await repo.startWorkout(fixture.routineId);
      final detail = await repo.getSessionDetail(sessionId);
      for (final set in detail.exercises.single.sets) {
        await repo.updateSet(
          set.id,
          actualWeight: 30,
          actualReps: 8,
          actualRir: 3,
          completed: true,
        );
      }

      await repo.resetProgress(fixture.exerciseId);
      await repo.finishWorkout(sessionId);

      expect(await repo.getProgress(fixture.exerciseId), isNull);
      expect(await repo.getPerformanceHistory(fixture.exerciseId), isEmpty);
    },
  );

  test('equipment changes preserve historical session units', () async {
    final fixture = await _seedSingleExercise(
      db,
      name: 'Test Bench Press',
      equipment: EquipmentType.barbell,
      repMin: 6,
      repMax: 10,
      startingWeight: 30,
    );
    await repo.ensureActiveBlock(now: DateTime.now());
    final sessionId = await repo.startWorkout(fixture.routineId);
    await repo.updateExercise(
      fixture.exerciseId,
      const ExerciseDraft(
        name: 'Test Dumbbell Bench Press',
        equipment: EquipmentType.dumbbell,
        repMin: 6,
        repMax: 10,
        startingWeight: 10,
      ),
    );
    final detail = await repo.getSessionDetail(sessionId);
    for (final set in detail.exercises.single.sets) {
      await repo.updateSet(
        set.id,
        actualWeight: 30,
        actualReps: 8,
        actualRir: 3,
        completed: true,
      );
    }
    await repo.finishWorkout(sessionId);

    final saved = await repo.getSessionDetail(sessionId);
    expect(
      saved.exercises.single.sessionExercise.equipment,
      EquipmentType.barbell,
    );
    expect(await repo.getProgress(fixture.exerciseId), isNull);
    expect(await repo.getExerciseHistory(fixture.exerciseId), isEmpty);
  });

  test('charts still estimate 1RM for normal working sets', () async {
    final fixture = await _seedSingleExercise(
      db,
      name: 'Test Bench Press',
      equipment: EquipmentType.barbell,
      repMin: 6,
      repMax: 10,
      startingWeight: 30,
    );
    await repo.ensureActiveBlock(now: DateTime.now());
    final sessionId = await repo.startWorkout(fixture.routineId);
    final detail = await repo.getSessionDetail(sessionId);
    for (final set in detail.exercises.single.sets) {
      await repo.updateSet(
        set.id,
        actualWeight: 30,
        actualReps: 10,
        actualRir: 2,
        completed: true,
      );
    }
    await repo.finishWorkout(sessionId);

    // 10 reps at RIR 2 is outside the engine's conservative e1RM domain, but
    // the Progress chart must still show a sensible estimate.
    final points = await repo.getExerciseHistory(fixture.exerciseId);
    expect(points, hasLength(1));
    expect(points.single.estimated1Rm, closeTo(42, 0.001));
  });

  test(
    'changing equipment resets incompatible progression and history',
    () async {
      final fixture = await _seedSingleExercise(
        db,
        name: 'Test Bench Press',
        equipment: EquipmentType.barbell,
        repMin: 6,
        repMax: 10,
        startingWeight: 30,
      );
      await repo.ensureActiveBlock(now: DateTime.now());
      final sessionId = await repo.startWorkout(fixture.routineId);
      final detail = await repo.getSessionDetail(sessionId);
      for (final set in detail.exercises.single.sets) {
        await repo.updateSet(
          set.id,
          actualWeight: 30,
          actualReps: 8,
          actualRir: 3,
          completed: true,
        );
      }
      await repo.finishWorkout(sessionId);
      expect(await repo.getProgress(fixture.exerciseId), isNotNull);

      await repo.updateExercise(
        fixture.exerciseId,
        const ExerciseDraft(
          name: 'Test Dumbbell Bench Press',
          equipment: EquipmentType.dumbbell,
          defaultSets: 3,
          repMin: 6,
          repMax: 10,
          restSeconds: 120,
          startingWeight: 10,
        ),
      );

      expect(await repo.getProgress(fixture.exerciseId), isNull);
      expect(await repo.getPerformanceHistory(fixture.exerciseId), isEmpty);
      final preview = await repo.getWorkoutPreview(fixture.routineId);
      expect(preview!.exercises.single.nextWeight, 10);
    },
  );

  test(
    'incomplete and mixed sessions never enter performance history',
    () async {
      final fixture = await _seedSingleExercise(
        db,
        name: 'Test Bench Press',
        equipment: EquipmentType.barbell,
        repMin: 6,
        repMax: 10,
        startingWeight: 30,
      );
      await repo.ensureActiveBlock(now: DateTime.now());

      final incompleteId = await repo.startWorkout(fixture.routineId);
      var detail = await repo.getSessionDetail(incompleteId);
      await repo.updateSet(
        detail.exercises.single.sets.first.id,
        actualWeight: 30,
        actualReps: 12,
        actualRir: 2,
        completed: true,
      );
      await repo.finishWorkout(incompleteId);
      expect(await repo.getPerformanceHistory(fixture.exerciseId), isEmpty);

      final mixedId = await repo.startWorkout(fixture.routineId);
      detail = await repo.getSessionDetail(mixedId);
      for (
        var index = 0;
        index < detail.exercises.single.sets.length;
        index++
      ) {
        final set = detail.exercises.single.sets[index];
        await repo.updateSet(
          set.id,
          actualWeight: index == 0 ? 30 : 25,
          actualReps: 8,
          actualRir: 3,
          completed: true,
        );
      }
      await repo.finishWorkout(mixedId);
      expect(await repo.getPerformanceHistory(fixture.exerciseId), isEmpty);
    },
  );

  test('most-reps PR includes lighter high-rep sets', () async {
    final fixture = await _seedSingleExercise(
      db,
      name: 'Test Bench Press',
      equipment: EquipmentType.barbell,
      repMin: 6,
      repMax: 10,
      startingWeight: 30,
    );
    await repo.ensureActiveBlock(now: DateTime.now());
    final sessionId = await repo.startWorkout(fixture.routineId);
    final detail = await repo.getSessionDetail(sessionId);
    final sets = detail.exercises.single.sets;
    await repo.updateSet(
      sets[0].id,
      actualWeight: 30,
      actualReps: 5,
      actualRir: 3,
      completed: true,
    );
    for (final set in sets.skip(1)) {
      await repo.updateSet(
        set.id,
        actualWeight: 25,
        actualReps: 12,
        actualRir: 3,
        completed: true,
      );
    }
    await repo.finishWorkout(sessionId);

    final point = (await repo.getExerciseHistory(fixture.exerciseId)).single;
    expect(point.topReps, 5);
    expect(point.mostReps, 12);
    expect((await repo.getPersonalRecords(fixture.exerciseId)).mostReps, 12);
  });

  test('planned deload sessions never enter performance history', () async {
    final fixture = await _seedSingleExercise(
      db,
      name: 'Test Bench Press',
      equipment: EquipmentType.barbell,
      repMin: 6,
      repMax: 10,
      startingWeight: 30,
    );
    await repo.ensureActiveBlock(
      now: DateTime.now().subtract(const Duration(days: 35)),
    );
    final sessionId = await repo.startWorkout(fixture.routineId);
    final detail = await repo.getSessionDetail(sessionId);
    for (final set in detail.exercises.single.sets) {
      await repo.updateSet(
        set.id,
        actualWeight: 30,
        actualReps: 6,
        actualRir: 4,
        completed: true,
      );
    }
    await repo.finishWorkout(sessionId);
    expect(await repo.getPerformanceHistory(fixture.exerciseId), isEmpty);
  });

  test(
    'auto warmups do not replace the working load on a planned deload',
    () async {
      final fixture = await _seedSingleExercise(
        db,
        name: 'Test Bench Press',
        equipment: EquipmentType.barbell,
        repMin: 6,
        repMax: 10,
        startingWeight: 40,
        autoWarmups: true,
      );
      await repo.ensureActiveBlock(
        now: DateTime.now().subtract(const Duration(days: 35)),
      );
      final sessionId = await repo.startWorkout(fixture.routineId);
      final detail = await repo.getSessionDetail(sessionId);
      final sets = detail.exercises.single.sets;
      expect(sets.where((set) => set.isWarmup), isNotEmpty);
      final workingSets = sets.where((set) => !set.isWarmup).toList();
      expect(workingSets.every((set) => set.targetWeight == 40), isTrue);
      for (final set in workingSets) {
        await repo.updateSet(
          set.id,
          actualWeight: 40,
          actualReps: 6,
          actualRir: 4,
          completed: true,
        );
      }
      await repo.finishWorkout(sessionId);

      final progress = await repo.getProgress(fixture.exerciseId);
      expect(progress, isNotNull);
      expect(progress!.nextWeight, 40);
    },
  );

  test(
    'duplicate exercise rows in one session produce separate history points',
    () async {
      final fixture = await _seedSingleExercise(
        db,
        name: 'Test Bench Press',
        equipment: EquipmentType.barbell,
        repMin: 6,
        repMax: 10,
        startingWeight: 30,
      );
      await db
          .into(db.routineExercises)
          .insert(
            RoutineExercisesCompanion.insert(
              routineId: fixture.routineId,
              exerciseId: fixture.exerciseId,
              position: const Value(1),
              sets: const Value(3),
              repMin: const Value(6),
              repMax: const Value(10),
              restSeconds: const Value(120),
            ),
          );
      await repo.ensureActiveBlock(now: DateTime.now());
      final sessionId = await repo.startWorkout(fixture.routineId);
      final detail = await repo.getSessionDetail(sessionId);
      expect(detail.exercises.length, 2);
      for (final exercise in detail.exercises) {
        for (final set in exercise.sets) {
          await repo.updateSet(
            set.id,
            actualWeight: 30,
            actualReps: 8,
            actualRir: 3,
            completed: true,
          );
        }
      }
      await repo.finishWorkout(sessionId);

      final history = await repo.getPerformanceHistory(fixture.exerciseId);
      expect(history.length, 2);
      expect(history.every((point) => point.sets == 3), isTrue);
      expect(history.every((point) => point.topWeight == 30), isTrue);
    },
  );

  test(
    'completed sets with missing actuals hold and stay out of history',
    () async {
      final fixture = await _seedSingleExercise(
        db,
        name: 'Test Bench Press',
        equipment: EquipmentType.barbell,
        repMin: 6,
        repMax: 10,
        startingWeight: 30,
      );
      await repo.ensureActiveBlock(now: DateTime.now());
      final sessionId = await repo.startWorkout(fixture.routineId);
      final detail = await repo.getSessionDetail(sessionId);
      for (final set in detail.exercises.single.sets) {
        await repo.updateSet(
          set.id,
          actualWeight: 30,
          actualReps: null,
          actualRir: null,
          completed: true,
        );
      }
      await repo.finishWorkout(sessionId);
      final progress = await repo.getProgress(fixture.exerciseId);
      expect(progress!.whyJson, contains('Missing or invalid data'));
      expect(await repo.getPerformanceHistory(fixture.exerciseId), isEmpty);
      expect(await repo.getExerciseHistory(fixture.exerciseId), isEmpty);
    },
  );
}
