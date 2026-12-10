import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:overload/data/database.dart';
import 'package:overload/data/repository.dart';

void main() {
  test('v2 database migrates to v5 and keeps existing rows', () async {
    final executor = NativeDatabase.memory(
      setup: (db) {
        db.execute('PRAGMA foreign_keys = OFF');
        db.execute('''
          CREATE TABLE exercises (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            name TEXT NOT NULL,
            equipment TEXT NOT NULL,
            muscle_group TEXT NOT NULL DEFAULT 'Full body',
            default_sets INTEGER NOT NULL DEFAULT 3,
            rep_min INTEGER NOT NULL DEFAULT 8,
            rep_max INTEGER NOT NULL DEFAULT 12,
            rest_seconds INTEGER NOT NULL DEFAULT 120,
            starting_weight REAL,
            notes TEXT,
            archived INTEGER NOT NULL DEFAULT 0
          )
        ''');
        db.execute('''
          CREATE TABLE routines (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            name TEXT NOT NULL,
            position INTEGER NOT NULL DEFAULT 0
          )
        ''');
        db.execute('''
          CREATE TABLE routine_exercises (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            routine_id INTEGER NOT NULL REFERENCES routines (id),
            exercise_id INTEGER NOT NULL REFERENCES exercises (id),
            position INTEGER NOT NULL DEFAULT 0,
            sets INTEGER NOT NULL DEFAULT 3,
            rep_min INTEGER NOT NULL DEFAULT 8,
            rep_max INTEGER NOT NULL DEFAULT 12,
            rest_seconds INTEGER NOT NULL DEFAULT 120
          )
        ''');
        db.execute('''
          CREATE TABLE workout_sessions (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            routine_id INTEGER REFERENCES routines (id),
            started_at INTEGER NOT NULL,
            completed_at INTEGER,
            notes TEXT
          )
        ''');
        db.execute('''
          CREATE TABLE session_exercises (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            session_id INTEGER NOT NULL REFERENCES workout_sessions (id),
            exercise_id INTEGER NOT NULL REFERENCES exercises (id),
            position INTEGER NOT NULL DEFAULT 0,
            planned_sets INTEGER NOT NULL DEFAULT 3,
            rep_min INTEGER NOT NULL DEFAULT 8,
            rep_max INTEGER NOT NULL DEFAULT 12,
            rest_seconds INTEGER NOT NULL DEFAULT 120,
            rir_target INTEGER NOT NULL DEFAULT 2,
            why_json TEXT
          )
        ''');
        db.execute('''
          CREATE TABLE set_logs (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            session_exercise_id INTEGER NOT NULL
              REFERENCES session_exercises (id),
            set_number INTEGER NOT NULL,
            target_weight REAL,
            target_reps INTEGER NOT NULL,
            target_rir INTEGER NOT NULL DEFAULT 2,
            actual_weight REAL,
            actual_reps INTEGER,
            actual_rir INTEGER,
            completed INTEGER NOT NULL DEFAULT 0,
            is_warmup INTEGER NOT NULL DEFAULT 0,
            completed_at INTEGER
          )
        ''');
        db.execute('''
          CREATE TABLE exercise_progress_rows (
            exercise_id INTEGER PRIMARY KEY REFERENCES exercises (id),
            next_weight REAL,
            next_reps_json TEXT NOT NULL DEFAULT '[]',
            next_rir_json TEXT NOT NULL DEFAULT '[]',
            failure_count INTEGER NOT NULL DEFAULT 0,
            at_max_load INTEGER NOT NULL DEFAULT 0,
            effort_phase INTEGER NOT NULL DEFAULT 0,
            why_json TEXT,
            updated_at INTEGER NOT NULL
          )
        ''');
        db.execute('''
          CREATE TABLE app_settings (
            key TEXT PRIMARY KEY,
            value TEXT NOT NULL
          )
        ''');

        db.execute(
          "INSERT INTO exercises (id, name, equipment) "
          "VALUES (1, 'Bench Press', 'barbell')",
        );
        db.execute(
          'INSERT INTO workout_sessions (id, started_at) VALUES (1, 1767225600)',
        );
        db.execute(
          'INSERT INTO session_exercises (id, session_id, exercise_id, position, '
          'planned_sets, rep_min, rep_max, rest_seconds, rir_target) '
          'VALUES (1, 1, 1, 0, 3, 6, 10, 120, 2)',
        );
        db.execute(
          'INSERT INTO set_logs (id, session_exercise_id, set_number, '
          'target_weight, target_reps, target_rir) '
          'VALUES (1, 1, 1, 30, 8, 2)',
        );
        db.execute(
          'INSERT INTO exercise_progress_rows (exercise_id, updated_at) '
          'VALUES (1, 1767225600)',
        );
        db.execute('PRAGMA user_version = 2');
      },
    );

    final db = AppDatabase.forTesting(executor);
    addTearDown(db.close);
    final repo = GymRepository(db);

    final existingSession = await repo.getSession(1);
    expect(existingSession, isNotNull);
    expect(existingSession!.blockId, isNull);
    expect(existingSession.blockWeek, isNull);

    final existingProgress = await repo.getProgress(1);
    expect(existingProgress, isNotNull);
    expect(existingProgress!.deloadCooldown, 0);
    expect(existingProgress.reentrySessionsRemaining, 0);
    final exerciseRow = await db.select(db.exercises).getSingle();
    final setRow = await db.select(db.setLogs).getSingle();
    final sessionExerciseRow = await db.select(db.sessionExercises).getSingle();
    expect(exerciseRow.progressionResetAt, isNull);
    expect(setRow.originalTargetReps, isNull);
    expect(setRow.originalTargetRir, isNull);
    expect(sessionExerciseRow.equipment, 'barbell');

    final blockId = await db
        .into(db.trainingBlocks)
        .insert(
          TrainingBlocksCompanion.insert(startedAt: DateTime(2026, 1, 1)),
        );

    final block = await repo.getBlock(blockId);
    expect(block, isNotNull);
    expect(block!.name, 'Block');
    expect(block.lengthWeeks, 6);
    expect(block.deloadWeek, 6);
    expect(block.rirRamp, const [3, 2, 2, 1, 1, 4]);
    expect(block.rirForWeek(3), 2);

    final sessionId = await db
        .into(db.workoutSessions)
        .insert(
          WorkoutSessionsCompanion.insert(
            startedAt: DateTime(2026, 2, 1),
            blockId: Value(blockId),
            blockWeek: const Value(3),
          ),
        );

    final snapshot = await repo.getSession(sessionId);
    expect(snapshot, isNotNull);
    expect(snapshot!.blockId, blockId);
    expect(snapshot.blockWeek, 3);
  });
}
