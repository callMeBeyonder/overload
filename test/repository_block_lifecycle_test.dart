import 'dart:convert';

import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:overload/data/database.dart';
import 'package:overload/data/repository.dart';
import 'package:overload/domain/autoprogression.dart';
import 'package:overload/domain/training_block.dart';

class _Fixture {
  const _Fixture({required this.exerciseId, required this.routineId});

  final int exerciseId;
  final int routineId;
}

Future<_Fixture> _fixture(AppDatabase db) async {
  final exerciseId = await db
      .into(db.exercises)
      .insert(
        ExercisesCompanion.insert(
          name: 'Test Bench',
          equipment: 'barbell',
          repMin: const Value(6),
          repMax: const Value(10),
          startingWeight: const Value(30.0),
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
          sets: const Value(3),
          repMin: const Value(6),
          repMax: const Value(10),
          restSeconds: const Value(120),
        ),
      );
  return _Fixture(exerciseId: exerciseId, routineId: routineId);
}

Future<void> _setProgress(
  AppDatabase db,
  int exerciseId, {
  double weight = 30,
  List<int> reps = const [9, 9, 9],
  List<int> rirs = const [2, 2, 2],
  int failureCount = 0,
  int deloadCooldown = 0,
}) async {
  await db
      .into(db.exerciseProgressRows)
      .insertOnConflictUpdate(
        ExerciseProgressRowsCompanion.insert(
          exerciseId: Value(exerciseId),
          nextWeight: Value(weight),
          nextRepsJson: Value(jsonEncode(reps)),
          nextRirJson: Value(jsonEncode(rirs)),
          failureCount: Value(failureCount),
          deloadCooldown: Value(deloadCooldown),
          updatedAt: DateTime.now(),
        ),
      );
}

Future<void> _completeSession(
  GymRepository repo,
  int sessionId, {
  int? actualReps,
  int? actualRir,
}) async {
  final detail = await repo.getSessionDetail(sessionId);
  for (final exercise in detail.exercises) {
    for (final set in exercise.sets) {
      await repo.updateSet(
        set.id,
        actualWeight: set.actualWeight ?? set.targetWeight,
        actualReps: actualReps ?? set.actualReps ?? set.targetReps,
        actualRir: actualRir ?? set.actualRir ?? set.targetRir,
        completed: true,
      );
    }
  }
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

  test('ensureActiveBlock creates a default six-week block', () async {
    final now = DateTime(2026, 1, 1, 12);
    final block = await repo.ensureActiveBlock(now: now);

    expect(block.name, 'Block 1');
    expect(block.startedAt, now);
    expect(block.lengthWeeks, 6);
    expect(block.deloadWeek, 6);
    expect(block.rirRamp, const [3, 2, 2, 1, 1, 4]);
    expect((await repo.getActiveBlock())!.id, block.id);
  });

  test('concurrent block reads create only one active block', () async {
    final now = DateTime(2026, 1, 1, 12);
    await Future.wait([
      repo.currentBlockContext(now: now),
      repo.currentBlockContext(now: now),
    ]);

    final rows = await db.select(db.trainingBlocks).get();
    expect(rows.length, 1);
    expect(rows.single.completedAt, isNull);
  });

  test('rotation at the scheduled end creates a new week-one block', () async {
    final first = await repo.ensureActiveBlock(now: DateTime(2026, 1, 1));
    final second = await repo.ensureActiveBlock(now: first.scheduledEnd);

    expect(second.id, isNot(first.id));
    expect(second.name, 'Block 2');
    expect(second.startedAt, first.scheduledEnd);
    expect(second.lengthWeeks, first.lengthWeeks);
    expect(second.deloadWeek, first.deloadWeek);
    expect(second.rirRamp, first.rirRamp);
    expect(second.weekFor(first.scheduledEnd), 1);

    final completed = await repo.getBlock(first.id);
    expect(completed!.completedAt, first.scheduledEnd);
  });

  test('a long gap rotates through every missed block', () async {
    final first = await repo.ensureActiveBlock(now: DateTime(2026, 1, 1));
    final now = first.startedAt.add(const Duration(days: 42 * 5 + 1));
    final active = await repo.ensureActiveBlock(now: now);
    final rows = await db.select(db.trainingBlocks).get();

    expect(rows.length, greaterThanOrEqualTo(6));
    expect(active.startedAt.isAfter(now), isFalse);
    expect(now.isBefore(active.scheduledEnd), isTrue);
    expect(active.name, 'Block ${rows.length}');
  });

  test(
    'pause freezes the week and resume preserves the remaining days',
    () async {
      final start = DateTime(2026, 1, 1, 12);
      final block = await repo.ensureActiveBlock(now: start);
      final pausedAt = start.add(const Duration(days: 14));
      await repo.pauseActiveBlock(now: pausedAt);

      final paused = (await repo.getActiveBlock())!;
      expect(paused.pausedAt, pausedAt);
      expect(paused.pausedWeek, 3);
      expect(paused.weekFor(pausedAt.add(const Duration(days: 21))), 3);

      final resumedAt = pausedAt.add(const Duration(days: 17));
      await repo.resumeActiveBlock(now: resumedAt);
      final resumed = (await repo.getActiveBlock())!;
      expect(resumed.pausedAt, isNull);
      expect(resumed.pausedWeek, isNull);
      expect(resumed.startedAt, start.add(const Duration(days: 17)));
      expect(resumed.weekFor(resumedAt), 3);
      expect(
        resumed.scheduledEnd,
        block.scheduledEnd.add(const Duration(days: 17)),
      );
    },
  );

  test(
    'week-six preview uses repMin and RIR 4 despite stored progress',
    () async {
      final fixture = await _fixture(db);
      final now = DateTime.now();
      await repo.ensureActiveBlock(now: now.subtract(const Duration(days: 35)));
      await _setProgress(
        db,
        fixture.exerciseId,
        reps: const [10, 10, 10],
        rirs: const [2, 2, 2],
      );

      final preview = await repo.getWorkoutPreview(fixture.routineId);
      expect(preview, isNotNull);
      expect(preview!.block, isNotNull);
      expect(preview.block!.week, 6);
      expect(preview.block!.isDeload, isTrue);
      final exercise = preview.exercises.single;
      expect(exercise.nextReps, [6, 6, 6]);
      expect(exercise.nextRirs, [4, 4, 4]);
      expect(exercise.whyJson, contains('Planned deload'));
    },
  );

  test('preview explanation follows the block RIR', () async {
    final fixture = await _fixture(db);
    final now = DateTime.now();
    // Week 3 targets RIR 2.
    await repo.ensureActiveBlock(now: now.subtract(const Duration(days: 14)));
    final stale = AutoExplanation(
      headline: 'Hold 30 kg × 9 @ 3 RIR',
      summary: 'Week 1 decision.',
    );
    await db
        .into(db.exerciseProgressRows)
        .insert(
          ExerciseProgressRowsCompanion.insert(
            exerciseId: Value(fixture.exerciseId),
            nextWeight: const Value(30.0),
            nextRepsJson: const Value('[9,9,9]'),
            nextRirJson: const Value('[3,3,3]'),
            whyJson: Value(stale.encode()),
            updatedAt: now,
          ),
        );

    final preview = await repo.getWorkoutPreview(fixture.routineId);
    final item = preview!.exercises.single;
    expect(item.nextRirs, [2, 2, 2]);
    final why = AutoExplanation.decode(item.whyJson)!;
    expect(why.headline, contains('@ 2 RIR'));
    expect(why.headline, isNot(contains('@ 3 RIR')));
    expect(why.summary, contains('Week 3'));
  });

  test('preview uses RIR 3 while the reactive cooldown is active', () async {
    final fixture = await _fixture(db);
    final now = DateTime.now();
    await repo.ensureActiveBlock(now: now.subtract(const Duration(days: 14)));
    await _setProgress(db, fixture.exerciseId, deloadCooldown: 1);

    final preview = await repo.getWorkoutPreview(fixture.routineId);
    expect(preview, isNotNull);
    expect(preview!.block!.week, 3);
    expect(preview.exercises.single.nextRirs, [3, 3, 3]);
  });

  test(
    'effective target uses the routine range, not the exercise range',
    () async {
      final fixture = await _fixture(db);
      final now = DateTime.now();
      await repo.ensureActiveBlock(now: now.subtract(const Duration(days: 35)));
      await _setProgress(db, fixture.exerciseId, reps: const [10, 10, 10]);

      final routineExercise = (await repo.getRoutineExercises(
        fixture.routineId,
      )).single;
      await repo.updateRoutineExercise(
        routineExercise.routineExercise.id,
        sets: 4,
        repMin: 12,
        repMax: 15,
        restSeconds: 120,
      );

      // Progress must show what Today/startWorkout will prescribe for the
      // routine: its four sets at its rep minimum, not the exercise defaults.
      final target = (await repo.getEffectiveTarget(fixture.exerciseId))!;
      expect(target.nextWeight, 30);
      expect(target.nextReps, [12, 12, 12, 12]);
      expect(target.nextRirs, [4, 4, 4, 4]);
      expect(target.progress, isNotNull);
    },
  );

  test('startWorkout snapshots the block and week', () async {
    final fixture = await _fixture(db);
    final now = DateTime.now();
    final block = await repo.ensureActiveBlock(
      now: now.subtract(const Duration(days: 7)),
    );

    final sessionId = await repo.startWorkout(fixture.routineId);
    final session = await repo.getSession(sessionId);
    expect(session, isNotNull);
    expect(session!.blockId, block.id);
    expect(session.blockWeek, 2);
  });

  test(
    'finishWorkout scores against the session snapshot after rotation',
    () async {
      final fixture = await _fixture(db);
      final now = DateTime.now();
      final block = await repo.ensureActiveBlock(
        now: now.subtract(const Duration(days: 28)),
      );
      final sessionId = await repo.startWorkout(fixture.routineId);
      await _completeSession(repo, sessionId);

      await (db.update(
        db.trainingBlocks,
      )..where((table) => table.id.equals(block.id))).write(
        TrainingBlocksCompanion(
          startedAt: Value(now.subtract(const Duration(days: 35))),
        ),
      );

      await repo.finishWorkout(sessionId);
      final progress = await repo.getProgress(fixture.exerciseId);
      expect(progress, isNotNull);
      expect(progress!.nextRirs, [1, 1, 1]);
      expect(progress.whyJson, isNot(contains('Planned deload')));
    },
  );

  test(
    'getSessionDetail keeps the session block context after rotation',
    () async {
      final now = DateTime.now();
      final old = await repo.ensureActiveBlock(
        now: now.subtract(const Duration(days: 14)),
      );
      final sessionId = await db
          .into(db.workoutSessions)
          .insert(
            WorkoutSessionsCompanion.insert(
              startedAt: now.subtract(const Duration(days: 14)),
              blockId: Value<int?>(old.id),
              blockWeek: const Value<int?>(3),
            ),
          );

      await repo.startNewBlock(now: now);
      final detail = await repo.getSessionDetail(sessionId);

      expect(detail.block, isNotNull);
      expect(detail.block!.blockId, old.id);
      expect(detail.block!.week, 3);
      expect(detail.block!.isPaused, isFalse);
    },
  );

  test(
    'startNewBlock keeps exercise progress and uses the new length',
    () async {
      final fixture = await _fixture(db);
      final now = DateTime.now();
      await repo.ensureActiveBlock(now: now.subtract(const Duration(days: 7)));
      await _setProgress(
        db,
        fixture.exerciseId,
        weight: 55,
        reps: const [8, 8, 8],
        rirs: const [2, 2, 2],
      );

      final block = await repo.startNewBlock(now: now, lengthWeeks: 8);
      final progress = await repo.getProgress(fixture.exerciseId);

      expect(block.lengthWeeks, 8);
      expect(block.deloadWeek, 8);
      expect(block.rirRamp, defaultRirRamps[8]);
      expect(block.name, 'Block 2');
      expect(progress, isNotNull);
      expect(progress!.nextWeight, 55);
      expect(progress.nextReps, [8, 8, 8]);
      expect(progress.nextRirs, [2, 2, 2]);
      expect((await repo.getActiveBlock())!.id, block.id);
    },
  );

  test('a break triggers two conservative re-entry sessions', () async {
    final fixture = await _fixture(db);
    final now = DateTime.now();
    await repo.ensureActiveBlock(now: now);

    final firstSession = await repo.startWorkout(fixture.routineId);
    await _completeSession(repo, firstSession);
    await repo.finishWorkout(firstSession);
    await (db.update(
      db.workoutSessions,
    )..where((table) => table.id.equals(firstSession))).write(
      WorkoutSessionsCompanion(
        completedAt: Value(now.subtract(const Duration(days: 10))),
      ),
    );

    var preview = await repo.getWorkoutPreview(fixture.routineId);
    expect(preview!.exercises.single.nextRirs, [4, 4, 4]);
    expect(preview.exercises.single.nextReps, [8, 8, 8]);
    // Date-triggered re-entry also steps the load down one achievable step
    // (30 -> 25 kg of plates) for the comeback session.
    expect(preview.exercises.single.nextWeight, 25);
    expect(preview.exercises.single.whyJson, contains('Return after a break'));

    final secondSession = await repo.startWorkout(fixture.routineId);
    await _completeSession(repo, secondSession);
    await repo.finishWorkout(secondSession);
    expect(
      (await repo.getProgress(fixture.exerciseId))!.reentrySessionsRemaining,
      1,
    );

    preview = await repo.getWorkoutPreview(fixture.routineId);
    expect(preview!.exercises.single.nextRirs, [4, 4, 4]);
    // The load reduction applies once (date trigger); the counter-driven
    // session reuses the reduced weight instead of stepping down again.
    expect(preview.exercises.single.nextWeight, 25);
    final thirdSession = await repo.startWorkout(fixture.routineId);
    await _completeSession(repo, thirdSession);
    await repo.finishWorkout(thirdSession);
    expect(
      (await repo.getProgress(fixture.exerciseId))!.reentrySessionsRemaining,
      0,
    );

    preview = await repo.getWorkoutPreview(fixture.routineId);
    expect(preview!.exercises.single.nextRirs, [3, 3, 3]);
  });

  test('a large-miss RIR easing survives preview for one session', () async {
    final fixture = await _fixture(db);
    final now = DateTime.now();
    // Start the block three weeks ago so the current week targets RIR 1.
    await repo.ensureActiveBlock(now: now.subtract(const Duration(days: 21)));
    await _setProgress(
      db,
      fixture.exerciseId,
      reps: const [8, 8, 8],
      rirs: const [1, 1, 1],
    );

    final firstSession = await repo.startWorkout(fixture.routineId);
    await _completeSession(repo, firstSession, actualReps: 5, actualRir: 1);
    await repo.finishWorkout(firstSession);

    final progress = await repo.getProgress(fixture.exerciseId);
    expect(progress!.rirOverride, 2);
    expect(progress.nextRirs, [2, 2, 2]);

    // Preview must honor the override instead of overwriting it with the
    // weekly RIR 1 ramp.
    var preview = await repo.getWorkoutPreview(fixture.routineId);
    expect(preview!.exercises.single.nextRirs, [2, 2, 2]);

    // Completing the eased repeat clears the override; the ramp resumes.
    final secondSession = await repo.startWorkout(fixture.routineId);
    await _completeSession(repo, secondSession);
    await repo.finishWorkout(secondSession);
    expect((await repo.getProgress(fixture.exerciseId))!.rirOverride, isNull);

    preview = await repo.getWorkoutPreview(fixture.routineId);
    expect(preview!.exercises.single.nextRirs, [1, 1, 1]);
  });

  test('a reactive deload persists and then clears the cooldown', () async {
    final fixture = await _fixture(db);
    final now = DateTime.now();
    await repo.ensureActiveBlock(now: now.subtract(const Duration(days: 14)));
    await _setProgress(
      db,
      fixture.exerciseId,
      failureCount: 1,
      reps: const [8, 8, 8],
      rirs: const [2, 2, 2],
    );

    final firstSession = await repo.startWorkout(fixture.routineId);
    await _completeSession(repo, firstSession, actualReps: 5);
    await repo.finishWorkout(firstSession);

    final afterDeload = await repo.getProgress(fixture.exerciseId);
    expect(afterDeload, isNotNull);
    expect(afterDeload!.deloadCooldown, 1);
    expect(afterDeload.nextRirs, [3, 3, 3]);

    final secondPreview = await repo.getWorkoutPreview(fixture.routineId);
    expect(secondPreview!.exercises.single.nextRirs, [3, 3, 3]);

    final secondSession = await repo.startWorkout(fixture.routineId);
    await _completeSession(repo, secondSession);
    await repo.finishWorkout(secondSession);

    final afterResume = await repo.getProgress(fixture.exerciseId);
    expect(afterResume, isNotNull);
    expect(afterResume!.deloadCooldown, 0);

    final resumedPreview = await repo.getWorkoutPreview(fixture.routineId);
    expect(resumedPreview!.exercises.single.nextRirs, [2, 2, 2]);
  });
}
