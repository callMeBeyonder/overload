import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

part 'database.g.dart';

@DataClassName('ExerciseRow')
class Exercises extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text()();
  TextColumn get equipment => text()();
  TextColumn get muscleGroup =>
      text().withDefault(const Constant('Full body'))();
  IntColumn get defaultSets => integer().withDefault(const Constant(3))();
  IntColumn get repMin => integer().withDefault(const Constant(8))();
  IntColumn get repMax => integer().withDefault(const Constant(12))();
  IntColumn get restSeconds => integer().withDefault(const Constant(120))();
  RealColumn get startingWeight => real().nullable()();
  TextColumn get profileKind => text().nullable()();
  TextColumn get metricType =>
      text().withDefault(const Constant('load_reps'))();
  DateTimeColumn get progressionResetAt => dateTime().nullable()();
  TextColumn get notes => text().nullable()();

  /// Explicit animation template (an `ExerciseMotionKind` name), or null to
  /// infer the motion from the name and muscle group.
  TextColumn get motionOverride => text().nullable()();
  BoolColumn get archived => boolean().withDefault(const Constant(false))();
}

@DataClassName('RoutineRow')
class Routines extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text()();
  IntColumn get position => integer().withDefault(const Constant(0))();
  TextColumn get folder => text().nullable()();

  /// Stable provenance for shipped templates (null for user-created routines).
  /// Lets reset/upgrade target built-ins even if they were renamed, and leave
  /// user routines with a colliding display name untouched.
  TextColumn get templateKey => text().nullable()();

  /// Whether Today’s automatic rotation may pick this routine next.
  /// Excluded routines stay fully usable manually (play button, picker,
  /// editor) — rotation just skips them.
  BoolColumn get inRotation => boolean().withDefault(const Constant(true))();
}

@DataClassName('RoutineExerciseRow')
class RoutineExercises extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get routineId => integer().references(Routines, #id)();
  IntColumn get exerciseId => integer().references(Exercises, #id)();
  IntColumn get position => integer().withDefault(const Constant(0))();
  IntColumn get sets => integer().withDefault(const Constant(3))();
  IntColumn get repMin => integer().withDefault(const Constant(8))();
  IntColumn get repMax => integer().withDefault(const Constant(12))();
  IntColumn get restSeconds => integer().withDefault(const Constant(120))();
  IntColumn get supersetGroup => integer().nullable()();
  BoolColumn get autoWarmups => boolean().withDefault(const Constant(false))();

  /// Learned rest duration from actual rests taken (EMA, snapped to 15s).
  /// Null until enough rests are observed; when present it overrides
  /// [restSeconds] for new sessions. Cleared when the prescription is
  /// edited manually.
  IntColumn get suggestedRestSeconds => integer().nullable()();
}

@DataClassName('TrainingBlockRow')
class TrainingBlocks extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text().withDefault(const Constant('Block'))();
  DateTimeColumn get startedAt => dateTime()();
  IntColumn get lengthWeeks => integer().withDefault(const Constant(6))();
  IntColumn get deloadWeek => integer().withDefault(const Constant(6))();
  TextColumn get rirRampJson =>
      text().withDefault(const Constant('[3,2,2,1,1,4]'))();
  DateTimeColumn get pausedAt => dateTime().nullable()();
  IntColumn get pausedWeek => integer().nullable()();
  DateTimeColumn get completedAt => dateTime().nullable()();
}

@DataClassName('WorkoutSessionRow')
class WorkoutSessions extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get routineId => integer().nullable().references(Routines, #id)();

  /// Routine name snapshot so deleting a routine keeps the name in history.
  TextColumn get routineName => text().nullable()();
  IntColumn get blockId =>
      integer().nullable().references(TrainingBlocks, #id)();
  IntColumn get blockWeek => integer().nullable()();
  DateTimeColumn get startedAt => dateTime()();
  DateTimeColumn get completedAt => dateTime().nullable()();
  TextColumn get notes => text().nullable()();
}

@DataClassName('SessionExerciseRow')
class SessionExercises extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get sessionId => integer().references(WorkoutSessions, #id)();
  IntColumn get exerciseId => integer().references(Exercises, #id)();
  IntColumn get position => integer().withDefault(const Constant(0))();
  IntColumn get plannedSets => integer().withDefault(const Constant(3))();
  IntColumn get repMin => integer().withDefault(const Constant(8))();
  IntColumn get repMax => integer().withDefault(const Constant(12))();
  IntColumn get restSeconds => integer().withDefault(const Constant(120))();
  IntColumn get rirTarget => integer().withDefault(const Constant(2))();
  TextColumn get equipment => text().withDefault(const Constant('barbell'))();
  TextColumn get whyJson => text().nullable()();
  IntColumn get supersetGroup => integer().nullable()();
  TextColumn get metricType =>
      text().withDefault(const Constant('load_reps'))();
  IntColumn get routineExerciseId =>
      integer().nullable().references(RoutineExercises, #id)();
}

@DataClassName('SetLogRow')
class SetLogs extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get sessionExerciseId =>
      integer().references(SessionExercises, #id)();
  IntColumn get setNumber => integer()();
  RealColumn get targetWeight => real().nullable()();
  IntColumn get targetReps => integer()();
  IntColumn get targetRir => integer().withDefault(const Constant(2))();
  IntColumn get originalTargetReps => integer().nullable()();
  IntColumn get originalTargetRir => integer().nullable()();
  RealColumn get actualWeight => real().nullable()();
  IntColumn get actualReps => integer().nullable()();
  IntColumn get actualRir => integer().nullable()();
  BoolColumn get completed => boolean().withDefault(const Constant(false))();
  BoolColumn get isWarmup => boolean().withDefault(const Constant(false))();
  TextColumn get setType => text().withDefault(const Constant('normal'))();
  RealColumn get leftWeight => real().nullable()();
  RealColumn get rightWeight => real().nullable()();
  DateTimeColumn get completedAt => dateTime().nullable()();
}

@DataClassName('ExerciseProgressRow')
class ExerciseProgressRows extends Table {
  IntColumn get exerciseId => integer().references(Exercises, #id)();
  RealColumn get nextWeight => real().nullable()();
  TextColumn get nextRepsJson => text().withDefault(const Constant('[]'))();
  TextColumn get nextRirJson => text().withDefault(const Constant('[]'))();
  IntColumn get failureCount => integer().withDefault(const Constant(0))();
  BoolColumn get atMaxLoad => boolean().withDefault(const Constant(false))();
  IntColumn get effortPhase => integer().withDefault(const Constant(0))();
  IntColumn get deloadCooldown => integer().withDefault(const Constant(0))();
  IntColumn get reentrySessionsRemaining =>
      integer().withDefault(const Constant(0))();
  IntColumn get rirOverride => integer().nullable()();
  TextColumn get whyJson => text().nullable()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {exerciseId};
}

@DataClassName('BodyweightEntryRow')
class BodyweightEntries extends Table {
  IntColumn get id => integer().autoIncrement()();
  DateTimeColumn get date => dateTime()();
  RealColumn get weightKg => real()();
}

@DataClassName('ProgressPhotoRow')
class ProgressPhotos extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get fileName => text()();
  DateTimeColumn get date => dateTime()();
  RealColumn get weightKg => real().nullable()();
}

@DataClassName('AppSettingRow')
class AppSettings extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column> get primaryKey => {key};
}

@DriftDatabase(
  tables: [
    Exercises,
    Routines,
    RoutineExercises,
    TrainingBlocks,
    WorkoutSessions,
    SessionExercises,
    SetLogs,
    ExerciseProgressRows,
    AppSettings,
    BodyweightEntries,
    ProgressPhotos,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase() : super(driftDatabase(name: 'overload'));

  AppDatabase.forTesting(super.executor);

  @override
  int get schemaVersion => 14;

  @override
  MigrationStrategy get migration {
    Future<void> createPerfIndexes() async {
      const statements = [
        'CREATE INDEX IF NOT EXISTS idx_workout_sessions_completed_at '
            'ON workout_sessions (completed_at)',
        'CREATE INDEX IF NOT EXISTS idx_session_exercises_session_id '
            'ON session_exercises (session_id)',
        'CREATE INDEX IF NOT EXISTS idx_session_exercises_exercise_id '
            'ON session_exercises (exercise_id)',
        'CREATE INDEX IF NOT EXISTS idx_set_logs_session_exercise_id '
            'ON set_logs (session_exercise_id)',
        'CREATE INDEX IF NOT EXISTS idx_exercise_progress_rows_exercise_id '
            'ON exercise_progress_rows (exercise_id)',
        'CREATE INDEX IF NOT EXISTS idx_routine_exercises_routine_id '
            'ON routine_exercises (routine_id)',
        'CREATE INDEX IF NOT EXISTS idx_routine_exercises_exercise_id '
            'ON routine_exercises (exercise_id)',
      ];
      for (final sql in statements) {
        await customStatement(sql);
      }
    }

    return MigrationStrategy(
      onCreate: (migrator) async {
        await migrator.createAll();
        await createPerfIndexes();
      },
      onUpgrade: (migrator, from, to) async {
        if (from < 2) {
          await migrator.addColumn(
            sessionExercises,
            sessionExercises.rirTarget,
          );
          await migrator.addColumn(sessionExercises, sessionExercises.whyJson);
          await migrator.addColumn(setLogs, setLogs.targetRir);
          await migrator.addColumn(setLogs, setLogs.actualRir);
          await migrator.addColumn(
            exerciseProgressRows,
            exerciseProgressRows.nextRirJson,
          );
          await migrator.addColumn(
            exerciseProgressRows,
            exerciseProgressRows.effortPhase,
          );
          await migrator.addColumn(
            exerciseProgressRows,
            exerciseProgressRows.whyJson,
          );
        }
        if (from < 3) {
          await migrator.createTable(trainingBlocks);
          await migrator.addColumn(workoutSessions, workoutSessions.blockId);
          await migrator.addColumn(workoutSessions, workoutSessions.blockWeek);
          await migrator.addColumn(
            exerciseProgressRows,
            exerciseProgressRows.deloadCooldown,
          );
        }
        if (from < 4) {
          await migrator.addColumn(exercises, exercises.progressionResetAt);
          await migrator.addColumn(setLogs, setLogs.originalTargetReps);
          await migrator.addColumn(setLogs, setLogs.originalTargetRir);
        }
        if (from < 5) {
          await migrator.addColumn(
            sessionExercises,
            sessionExercises.equipment,
          );
          await customStatement('''
            UPDATE session_exercises
            SET equipment = (
              SELECT equipment FROM exercises
              WHERE exercises.id = session_exercises.exercise_id
            )
          ''');
          await migrator.addColumn(
            exerciseProgressRows,
            exerciseProgressRows.reentrySessionsRemaining,
          );
          await customStatement('''
            UPDATE training_blocks
            SET rir_ramp_json = CASE length_weeks
              WHEN 5 THEN '[3,2,1,1,4]'
              WHEN 6 THEN '[3,2,2,1,1,4]'
              WHEN 7 THEN '[3,2,2,1,1,1,4]'
              WHEN 8 THEN '[3,3,2,2,1,1,1,4]'
              ELSE rir_ramp_json
            END
            WHERE (length_weeks = 5 AND rir_ramp_json = '[3,2,1,0,4]')
               OR (length_weeks = 6 AND rir_ramp_json = '[3,2,2,1,0,4]')
               OR (length_weeks = 7 AND rir_ramp_json = '[3,2,2,1,1,0,4]')
               OR (length_weeks = 8 AND rir_ramp_json = '[3,3,2,2,1,1,0,4]')
          ''');
        }
        if (from < 6) {
          await migrator.addColumn(exercises, exercises.profileKind);
          await migrator.addColumn(
            exerciseProgressRows,
            exerciseProgressRows.rirOverride,
          );
        }
        if (from < 7) {
          await createPerfIndexes();
        }
        if (from < 8) {
          await migrator.addColumn(
            routineExercises,
            routineExercises.supersetGroup,
          );
          await migrator.addColumn(
            sessionExercises,
            sessionExercises.supersetGroup,
          );
        }
        if (from < 9) {
          await migrator.createTable(bodyweightEntries);
          await migrator.createTable(progressPhotos);
        }
        if (from < 10) {
          await migrator.addColumn(exercises, exercises.metricType);
          await migrator.addColumn(
            sessionExercises,
            sessionExercises.metricType,
          );
          await migrator.addColumn(
            routineExercises,
            routineExercises.autoWarmups,
          );
          await migrator.addColumn(routines, routines.folder);
          await migrator.addColumn(setLogs, setLogs.setType);
          await migrator.addColumn(setLogs, setLogs.leftWeight);
          await migrator.addColumn(setLogs, setLogs.rightWeight);
        }
        if (from < 11) {
          await migrator.addColumn(routines, routines.inRotation);
        }
        if (from < 12) {
          await migrator.addColumn(
            routineExercises,
            routineExercises.suggestedRestSeconds,
          );
          await migrator.addColumn(
            sessionExercises,
            sessionExercises.routineExerciseId,
          );
        }
        if (from < 13) {
          await migrator.addColumn(routines, routines.templateKey);
          await migrator.addColumn(
            workoutSessions,
            workoutSessions.routineName,
          );
          await customStatement('''
            UPDATE workout_sessions
            SET routine_name = (
              SELECT name FROM routines
              WHERE routines.id = workout_sessions.routine_id
            )
            WHERE routine_name IS NULL AND routine_id IS NOT NULL
          ''');
        }
        if (from < 14) {
          await migrator.addColumn(exercises, exercises.motionOverride);
        }
      },
      beforeOpen: (details) async {
        await customStatement('PRAGMA foreign_keys = ON');
        await customStatement('PRAGMA journal_mode = WAL');
        // WAL pairs with NORMAL: no fsync per transaction, still crash-safe.
        await customStatement('PRAGMA synchronous = NORMAL');
      },
    );
  }
}
