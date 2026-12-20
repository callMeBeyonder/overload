import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:overload/core/format.dart';
import 'package:overload/data/database.dart';
import 'package:overload/data/repository.dart';
import 'package:overload/domain/autoprogression.dart';
import 'package:overload/domain/equipment.dart';
import 'package:overload/domain/models.dart';
import 'package:overload/domain/training_block.dart';

SetLog _set({
  required int number,
  required int targetReps,
  int targetRir = 2,
  double? targetWeight = 20,
  int? actualReps,
  int? actualRir,
  double? actualWeight,
  double? leftWeight,
  double? rightWeight,
  bool completed = true,
}) {
  return SetLog(
    id: number,
    sessionExerciseId: 1,
    setNumber: number,
    targetWeight: targetWeight,
    targetReps: targetReps,
    targetRir: targetRir,
    originalTargetReps: targetReps,
    originalTargetRir: targetRir,
    actualWeight: actualWeight ?? targetWeight,
    actualReps: actualReps ?? targetReps,
    actualRir: actualRir ?? targetRir,
    completed: completed,
    leftWeight: leftWeight,
    rightWeight: rightWeight,
  );
}

Future<({int exerciseId, int routineId})> _fixture(
  AppDatabase db, {
  String name = 'Test Bench Press',
  EquipmentType equipment = EquipmentType.barbell,
  int repMin = 6,
  int repMax = 10,
  double startingWeight = 30,
  int sets = 3,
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
      .insert(RoutinesCompanion.insert(name: 'Test Routine'));
  await db
      .into(db.routineExercises)
      .insert(
        RoutineExercisesCompanion.insert(
          routineId: routineId,
          exerciseId: exerciseId,
          sets: Value(sets),
          repMin: Value(repMin),
          repMax: Value(repMax),
          restSeconds: const Value(120),
          autoWarmups: Value(autoWarmups),
        ),
      );
  return (exerciseId: exerciseId, routineId: routineId);
}

void main() {
  group('routine deletion after workouts', () {
    test('deleteRoutine clears session FK references and keeps name', () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final repo = GymRepository(db);
      await repo.initialize();
      final routine = (await repo.getRoutines()).first;
      final sessionId = await repo.startWorkout(routine.id);
      await repo.finishWorkout(sessionId);

      await repo.deleteRoutine(routine.id);

      expect(await repo.getRoutine(routine.id), isNull);
      final session = await repo.getSession(sessionId);
      expect(session, isNotNull);
      expect(session!.routineId, isNull);
      expect(session.routineName, routine.name);
      final recent = await repo.getRecentWorkouts();
      expect(recent.single.routineName, routine.name);
      final detail = await repo.getSessionDetail(sessionId);
      expect(detail.routineName, routine.name);
    });

    test('removeRoutineExercise works after a session started', () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final repo = GymRepository(db);
      await repo.initialize();
      final routine = (await repo.getRoutines()).first;
      final items = await repo.getRoutineExercises(routine.id);
      await repo.startWorkout(routine.id);

      await repo.removeRoutineExercise(items.first.routineExercise.id);

      expect(
        await repo.getRoutineExercises(routine.id),
        hasLength(items.length - 1),
      );
    });

    test(
      'createRoutine and addExerciseToRoutine avoid position reuse',
      () async {
        final db = AppDatabase.forTesting(NativeDatabase.memory());
        addTearDown(db.close);
        final repo = GymRepository(db);
        final a = await repo.createRoutine('A');
        final b = await repo.createRoutine('B');
        final c = await repo.createRoutine('C');
        await repo.deleteRoutine(b);
        final d = await repo.createRoutine('D');
        final routines = await repo.getRoutines();
        final positions = routines.map((routine) => routine.position).toList();
        expect(positions.toSet().length, positions.length);
        expect(routines.map((routine) => routine.id), contains(d));
        expect(routines.map((routine) => routine.id), containsAll([a, c]));

        for (var i = 0; i < 4; i++) {
          await db
              .into(db.exercises)
              .insert(
                ExercisesCompanion.insert(
                  name: 'Exercise $i',
                  equipment: 'barbell',
                ),
              );
        }
        final exercises = await repo.getExercises();
        await repo.addExerciseToRoutine(a, exercises[0].id);
        final second = await repo.addExerciseToRoutine(a, exercises[1].id);
        final third = await repo.addExerciseToRoutine(a, exercises[2].id);
        await repo.removeRoutineExercise(second);
        final fourth = await repo.addExerciseToRoutine(a, exercises[3].id);
        final items = await repo.getRoutineExercises(a);
        final itemPositions = items
            .map((item) => item.routineExercise.position)
            .toList();
        expect(itemPositions.toSet().length, itemPositions.length);
        expect(items.map((item) => item.routineExercise.id), contains(fourth));
        expect(items.map((item) => item.routineExercise.id), contains(third));
      },
    );
  });

  group('finishWorkout', () {
    test(
      'duplicate exercise rows chain progress instead of overwriting',
      () async {
        final db = AppDatabase.forTesting(NativeDatabase.memory());
        addTearDown(db.close);
        final repo = GymRepository(db);
        final fixture = await _fixture(db);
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
        for (final set in detail.exercises[0].sets) {
          await repo.updateSet(
            set.id,
            actualWeight: 30,
            actualReps: 8,
            actualRir: 3,
            completed: true,
          );
        }
        await repo.finishWorkout(sessionId);
        final progress = await repo.getProgress(fixture.exerciseId);
        expect(progress, isNotNull);
        expect(progress!.nextReps, [9, 9, 9]);
      },
    );

    test('skipped exercise leaves existing progress untouched', () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final repo = GymRepository(db);
      final fixture = await _fixture(db);
      final now = DateTime.now();
      await db
          .into(db.exerciseProgressRows)
          .insert(
            ExerciseProgressRowsCompanion.insert(
              exerciseId: Value(fixture.exerciseId),
              nextWeight: const Value(30),
              nextRepsJson: const Value('[8,8,8]'),
              nextRirJson: const Value('[3,3,3]'),
              failureCount: const Value(1),
              effortPhase: const Value(2),
              deloadCooldown: const Value(1),
              whyJson: const Value('{"headline":"old"}'),
              updatedAt: now,
            ),
          );
      await repo.ensureActiveBlock(now: now);
      final sessionId = await repo.startWorkout(fixture.routineId);
      await repo.finishWorkout(sessionId);
      final progress = await repo.getProgress(fixture.exerciseId);
      expect(progress!.failureCount, 1);
      expect(progress.effortPhase, 2);
      expect(progress.deloadCooldown, 1);
      expect(progress.nextReps, [8, 8, 8]);
      expect(progress.whyJson, '{"headline":"old"}');
    });

    test('re-entry preview and finish agree after a skipped session', () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final repo = GymRepository(db);
      final fixture = await _fixture(db);
      final now = DateTime.now();
      final sessionA = await db
          .into(db.workoutSessions)
          .insert(
            WorkoutSessionsCompanion.insert(
              routineId: Value(fixture.routineId),
              startedAt: now.subtract(const Duration(days: 10, hours: 1)),
              completedAt: Value(now.subtract(const Duration(days: 10))),
            ),
          );
      final seA = await db
          .into(db.sessionExercises)
          .insert(
            SessionExercisesCompanion.insert(
              sessionId: sessionA,
              exerciseId: fixture.exerciseId,
              plannedSets: const Value(3),
              repMin: const Value(6),
              repMax: const Value(10),
              restSeconds: const Value(120),
              equipment: const Value('barbell'),
            ),
          );
      for (var i = 1; i <= 3; i++) {
        await db
            .into(db.setLogs)
            .insert(
              SetLogsCompanion.insert(
                sessionExerciseId: seA,
                setNumber: i,
                targetWeight: const Value(30),
                targetReps: 8,
                targetRir: const Value(3),
                actualWeight: const Value(30),
                actualReps: const Value(8),
                actualRir: const Value(3),
                completed: const Value(true),
                completedAt: Value(now.subtract(const Duration(days: 10))),
              ),
            );
      }
      final sessionB = await db
          .into(db.workoutSessions)
          .insert(
            WorkoutSessionsCompanion.insert(
              routineId: Value(fixture.routineId),
              startedAt: now.subtract(const Duration(days: 5, hours: 1)),
              completedAt: Value(now.subtract(const Duration(days: 5))),
            ),
          );
      await db
          .into(db.sessionExercises)
          .insert(
            SessionExercisesCompanion.insert(
              sessionId: sessionB,
              exerciseId: fixture.exerciseId,
              plannedSets: const Value(3),
              repMin: const Value(6),
              repMax: const Value(10),
              restSeconds: const Value(120),
              equipment: const Value('barbell'),
            ),
          );

      final preview = await repo.getWorkoutPreview(fixture.routineId);
      final item = preview!.exercises.single;
      expect(item.nextWeight, 25);
      expect(item.nextReps, [8, 8, 8]);
      expect(item.nextRirs, [4, 4, 4]);

      final sessionId = await repo.startWorkout(fixture.routineId);
      final detail = await repo.getSessionDetail(sessionId);
      for (final set in detail.exercises.single.sets) {
        await repo.updateSet(
          set.id,
          actualWeight: item.nextWeight,
          actualReps: item.nextReps.first,
          actualRir: item.nextRirs.first,
          completed: true,
        );
      }
      await repo.finishWorkout(sessionId);
      final progress = await repo.getProgress(fixture.exerciseId);
      expect(progress!.reentrySessionsRemaining, 1);
      expect(progress.nextRirs, [4, 4, 4]);
    });

    test('last completed sets ignore a later skipped session', () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final repo = GymRepository(db);
      final fixture = await _fixture(db);
      await repo.ensureActiveBlock(now: DateTime.now());
      final first = await repo.startWorkout(fixture.routineId);
      final firstDetail = await repo.getSessionDetail(first);
      for (final set in firstDetail.exercises.single.sets) {
        await repo.updateSet(
          set.id,
          actualWeight: 30,
          actualReps: 8,
          actualRir: 3,
          completed: true,
        );
      }
      await repo.finishWorkout(first);
      final firstCompletedAt = (await repo.getSession(first))!.completedAt;

      final second = await repo.startWorkout(fixture.routineId);
      await repo.finishWorkout(second);

      final lastSets = await repo.getLastCompletedSets(fixture.exerciseId);
      expect(lastSets, hasLength(3));
      expect(lastSets.every((set) => set.completed), isTrue);
      final lastDate = await repo.getLastCompletedSessionDate(
        fixture.exerciseId,
      );
      expect(lastDate, firstCompletedAt);
    });
  });

  group('updateSet and replacement', () {
    test('keeps completedAt on edit, clears it when uncompleted', () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final repo = GymRepository(db);
      final fixture = await _fixture(db);
      await repo.ensureActiveBlock(now: DateTime.now());
      final sessionId = await repo.startWorkout(fixture.routineId);
      final detail = await repo.getSessionDetail(sessionId);
      final setId = detail.exercises.single.sets.first.id;

      await repo.updateSet(
        setId,
        actualWeight: 30,
        actualReps: 8,
        actualRir: 3,
        completed: true,
        leftWeight: 10,
        rightWeight: 15,
      );
      final firstRow = await (db.select(
        db.setLogs,
      )..where((table) => table.id.equals(setId))).getSingle();
      expect(firstRow.completedAt, isNotNull);
      expect(firstRow.leftWeight, 10);
      expect(firstRow.rightWeight, 15);

      await repo.updateSet(
        setId,
        actualWeight: 30,
        actualReps: 9,
        actualRir: 2,
        completed: true,
      );
      final edited = await (db.select(
        db.setLogs,
      )..where((table) => table.id.equals(setId))).getSingle();
      expect(edited.completedAt, firstRow.completedAt);
      expect(edited.actualReps, 9);

      await repo.updateSet(
        setId,
        actualWeight: 30,
        actualReps: 9,
        actualRir: 2,
        completed: false,
        clearSideWeights: true,
      );
      final cleared = await (db.select(
        db.setLogs,
      )..where((table) => table.id.equals(setId))).getSingle();
      expect(cleared.completedAt, isNull);
      expect(cleared.leftWeight, isNull);
      expect(cleared.rightWeight, isNull);
    });

    test(
      'replacement re-links routine slot and regenerates warm-ups',
      () async {
        final db = AppDatabase.forTesting(NativeDatabase.memory());
        addTearDown(db.close);
        final repo = GymRepository(db);
        final fixture = await _fixture(db, autoWarmups: true);
        final replacementId = await db
            .into(db.exercises)
            .insert(
              ExercisesCompanion.insert(
                name: 'Test Replacement',
                equipment: EquipmentType.barbell.name,
                repMin: const Value(6),
                repMax: const Value(10),
              ),
            );
        await repo.ensureActiveBlock(now: DateTime.now());
        final sessionId = await repo.startWorkout(fixture.routineId);
        final before = await repo.getSessionDetail(sessionId);
        expect(before.exercises.single.sets.any((set) => set.isWarmup), isTrue);

        await repo.replaceSessionExercise(
          before.exercises.single.sessionExercise.id,
          replacementId,
        );
        final after = await repo.getSessionDetail(sessionId);
        final view = after.exercises.single;
        expect(view.exercise.id, replacementId);
        expect(view.sessionExercise.routineExerciseId, isNull);
        final working = view.sets.where((set) => !set.isWarmup).toList();
        final warmups = view.sets.where((set) => set.isWarmup).toList();
        expect(working, hasLength(3));
        expect(warmups, isNotEmpty);
        // Fallback carries the old working load, not the first warm-up load.
        expect(working.first.targetWeight, 30);
        expect(working.first.setNumber, warmups.length + 1);
      },
    );

    test('equipment change hides old best sets and last sets', () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final repo = GymRepository(db);
      final fixture = await _fixture(db);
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
      expect(await repo.getBestSetsByReps(fixture.exerciseId), isNotEmpty);

      await repo.updateExercise(
        fixture.exerciseId,
        const ExerciseDraft(
          name: 'Test Bench Press',
          equipment: EquipmentType.dumbbell,
          repMin: 6,
          repMax: 10,
          startingWeight: 10,
        ),
      );
      expect(await repo.getBestSetsByReps(fixture.exerciseId), isEmpty);
      expect(await repo.getLastCompletedSets(fixture.exerciseId), isEmpty);
    });
  });

  group('autoprogression correctness', () {
    final engine = AutoProgressionEngine(EquipmentInventory.defaultInventory);

    test('rejects unilateral sets whose actualWeight is not the side mean', () {
      final result = engine.nextPrescription(
        equipment: EquipmentType.dumbbell,
        plannedSets: 3,
        repMin: 6,
        repMax: 10,
        previousWeight: 10,
        previousTargetReps: const [8, 8, 8],
        previousTargetRirs: const [2, 2, 2],
        lastSets: [
          for (var i = 1; i <= 3; i++)
            _set(
              number: i,
              targetReps: 8,
              actualReps: 8,
              targetRir: 2,
              actualWeight: 12,
              leftWeight: 10,
              rightWeight: 15,
            ),
        ],
        failureCount: 0,
        effortPhase: 0,
      );
      expect(result.action, AutoAction.repeatMissingData);
    });

    test('mixed unilateral side pairs with the same mean are rejected', () {
      final result = engine.nextPrescription(
        equipment: EquipmentType.dumbbell,
        plannedSets: 3,
        repMin: 6,
        repMax: 10,
        previousWeight: 10,
        previousTargetReps: const [8, 8, 8],
        previousTargetRirs: const [2, 2, 2],
        lastSets: [
          _set(
            number: 1,
            targetReps: 8,
            actualReps: 8,
            targetRir: 2,
            actualWeight: 15,
            leftWeight: 10,
            rightWeight: 20,
          ),
          for (var i = 2; i <= 3; i++)
            _set(
              number: i,
              targetReps: 8,
              actualReps: 8,
              targetRir: 2,
              actualWeight: 15,
              leftWeight: 15,
              rightWeight: 15,
            ),
        ],
        failureCount: 0,
        effortPhase: 0,
      );
      expect(result.action, AutoAction.repeatMixedWeights);
    });

    test('deload-week missing data resets failure count', () {
      final result = engine.nextPrescription(
        equipment: EquipmentType.barbell,
        plannedSets: 3,
        repMin: 6,
        repMax: 10,
        previousWeight: 30,
        previousTargetReps: const [6, 6, 6],
        previousTargetRirs: const [4, 4, 4],
        lastSets: [
          for (var i = 1; i <= 3; i++)
            _set(
              number: i,
              targetReps: 6,
              targetRir: 4,
              actualWeight: 30,
              completed: true,
            ).copyWith(clearActualRir: true),
        ],
        failureCount: 2,
        effortPhase: 0,
        block: const BlockContext(
          blockId: 1,
          week: 6,
          lengthWeeks: 6,
          deloadWeek: 6,
          targetRir: 4,
        ),
      );
      expect(result.action, AutoAction.repeatMissingData);
      expect(result.failureCount, 0);
    });

    test('bodyweight sessions produce no e1RM trend signal', () {
      final result = engine.nextPrescription(
        equipment: EquipmentType.bodyweight,
        plannedSets: 3,
        repMin: 6,
        repMax: 10,
        previousWeight: 10,
        previousTargetReps: const [8, 8, 8],
        previousTargetRirs: const [3, 3, 3],
        lastSets: [
          for (var i = 1; i <= 3; i++)
            _set(
              number: i,
              targetReps: 8,
              targetRir: 3,
              actualWeight: 10,
              actualReps: 8,
              actualRir: 3,
            ),
        ],
        failureCount: 0,
        effortPhase: 0,
      );
      expect(result.trendE1rm, isNull);
    });

    test('adjustNextSet does not lower a target above the cap', () {
      final result = engine.adjustNextSet(
        equipment: EquipmentType.barbell,
        repMin: 6,
        repMax: 10,
        performed: const AutoSetTarget(
          setNumber: 1,
          weight: 30,
          reps: 13,
          rir: 1,
        ),
        actualReps: 13,
        actualRir: 4,
        next: const AutoSetTarget(setNumber: 2, weight: 30, reps: 13, rir: 1),
        atMaxLoad: false,
      );
      expect(result.changed, isFalse);
      expect(result.adjusted.reps, 13);
    });

    test('small miss at the rep floor with no lighter load holds honestly', () {
      final result = engine.nextPrescription(
        equipment: EquipmentType.bodyweight,
        plannedSets: 3,
        repMin: 8,
        repMax: 12,
        previousWeight: 0,
        previousTargetReps: const [8, 8, 8],
        previousTargetRirs: const [2, 2, 2],
        lastSets: [
          for (var i = 1; i <= 3; i++)
            _set(
              number: i,
              targetReps: 8,
              targetRir: 2,
              actualWeight: 0,
              actualReps: 7,
              actualRir: 2,
            ),
        ],
        failureCount: 0,
        effortPhase: 0,
      );
      expect(result.action, AutoAction.hold);
      expect(result.nextReps, [8, 8, 8]);
      expect(result.explanation.summary, contains('bottom'));
    });
  });

  group('misc', () {
    test('FixedStepLoadLadder deload honours the factor at high loads', () {
      const ladder = FixedStepLoadLadder();
      expect(ladder.deloadLoad(100), 90);
      expect(ladder.deloadLoad(100, factor: 0.92), 90);
      expect(ladder.deloadLoad(12.5), 10);
      expect(ladder.deloadLoad(10), 7.5);
      expect(ladder.deloadLoad(2.5), 0);
    });

    test('health sync id sets persist', () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final repo = GymRepository(db);
      await repo.setHealthSyncedWeightIds({3, 1, 2});
      expect(await repo.getHealthSyncedWeightIds(), {1, 2, 3});
      await repo.setHealthSyncedSessionIds({7});
      expect(await repo.getHealthSyncedSessionIds(), {7});
      expect(await repo.getHealthSyncedWeightIds(), {1, 2, 3});
    });

    test('training block week boundaries are DST-safe wall clock', () {
      final block = TrainingBlock(
        id: 1,
        name: 'Block 1',
        startedAt: DateTime(2026, 3, 2),
        lengthWeeks: 6,
        deloadWeek: 6,
        rirRamp: const [3, 2, 2, 1, 1, 4],
      );
      expect(block.weekFor(DateTime(2026, 3, 9)), 2);
      expect(block.weekBoundary(1), DateTime(2026, 3, 9));
      expect(block.scheduledEnd, DateTime(2026, 4, 13));
      final custom = TrainingBlock(
        id: 2,
        name: 'Block 2',
        startedAt: DateTime(2026, 1, 1),
        lengthWeeks: 6,
        deloadWeek: 3,
        rirRamp: const [3, 2, 2, 1, 1, 4],
      );
      expect(custom.rirForWeek(3), 4);
      expect(custom.rirForWeek(6), isNot(4));
    });

    test('format helpers avoid negative zero and handle subsecond', () {
      expect(formatWeight(-0.0), '0');
      expect(formatWeightDelta(-0.0), '0');
      expect(formatDuration(const Duration(milliseconds: 500)), '<1 min');
      expect(formatWeight(0.0), '0');
      expect(formatWeight(42.5), '42.5');
    });
  });
}
