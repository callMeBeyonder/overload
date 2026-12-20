import 'package:equatable/equatable.dart';

import 'training_block.dart';

enum EquipmentType {
  barbell('Barbell'),
  dumbbell('Dumbbell'),
  machine('Machine'),
  cable('Cable'),
  bodyweight('Bodyweight');

  const EquipmentType(this.label);

  final String label;

  static EquipmentType fromName(String value) {
    return values.firstWhere(
      (type) => type.name == value,
      orElse: () => EquipmentType.bodyweight,
    );
  }
}

abstract final class MetricType {
  static const loadReps = 'loadReps';
  static const duration = 'duration';
  static const distance = 'distance';
}

class Exercise extends Equatable {
  const Exercise({
    required this.id,
    required this.name,
    required this.equipment,
    this.muscleGroup = 'Full body',
    this.defaultSets = 3,
    this.repMin = 8,
    this.repMax = 12,
    this.restSeconds = 120,
    this.startingWeight,
    this.notes,
    this.archived = false,
    this.profileKind,
    this.metricType = MetricType.loadReps,
    this.motionOverride,
  });

  final int id;
  final String name;
  final EquipmentType equipment;
  final String muscleGroup;
  final int defaultSets;
  final int repMin;
  final int repMax;
  final int restSeconds;
  final double? startingWeight;
  final String? notes;
  final bool archived;
  final String metricType;

  /// Explicit progression classification (see `ExerciseProfileKind`), or
  /// null to infer it from the exercise name.
  final String? profileKind;

  /// Explicit animation template (an `ExerciseMotionKind` name), or null to
  /// infer the motion from the name and muscle group.
  final String? motionOverride;

  Exercise copyWith({
    int? id,
    String? name,
    EquipmentType? equipment,
    String? muscleGroup,
    int? defaultSets,
    int? repMin,
    int? repMax,
    int? restSeconds,
    double? startingWeight,
    bool clearStartingWeight = false,
    String? notes,
    bool? archived,
    String? profileKind,
    bool clearProfileKind = false,
    String? metricType,
    String? motionOverride,
    bool clearMotionOverride = false,
  }) {
    return Exercise(
      id: id ?? this.id,
      name: name ?? this.name,
      equipment: equipment ?? this.equipment,
      muscleGroup: muscleGroup ?? this.muscleGroup,
      defaultSets: defaultSets ?? this.defaultSets,
      repMin: repMin ?? this.repMin,
      repMax: repMax ?? this.repMax,
      restSeconds: restSeconds ?? this.restSeconds,
      startingWeight: clearStartingWeight
          ? null
          : (startingWeight ?? this.startingWeight),
      notes: notes ?? this.notes,
      archived: archived ?? this.archived,
      profileKind: clearProfileKind ? null : (profileKind ?? this.profileKind),
      metricType: metricType ?? this.metricType,
      motionOverride: clearMotionOverride
          ? null
          : (motionOverride ?? this.motionOverride),
    );
  }

  @override
  List<Object?> get props => [
    id,
    name,
    equipment,
    muscleGroup,
    defaultSets,
    repMin,
    repMax,
    restSeconds,
    startingWeight,
    notes,
    archived,
    profileKind,
    metricType,
    motionOverride,
  ];
}

class Routine extends Equatable {
  const Routine({
    required this.id,
    required this.name,
    this.position = 0,
    this.folder,
    this.inRotation = true,
  });

  final int id;
  final String name;
  final int position;
  final String? folder;

  /// Whether Today’s automatic rotation may pick this routine next.
  /// Excluded routines remain manually startable everywhere.
  final bool inRotation;

  Routine copyWith({
    int? id,
    String? name,
    int? position,
    String? folder,
    bool clearFolder = false,
    bool? inRotation,
  }) {
    return Routine(
      id: id ?? this.id,
      name: name ?? this.name,
      position: position ?? this.position,
      folder: clearFolder ? null : (folder ?? this.folder),
      inRotation: inRotation ?? this.inRotation,
    );
  }

  @override
  List<Object?> get props => [id, name, position, folder, inRotation];
}

class RoutineExercise extends Equatable {
  const RoutineExercise({
    required this.id,
    required this.routineId,
    required this.exerciseId,
    required this.position,
    required this.sets,
    required this.repMin,
    required this.repMax,
    required this.restSeconds,
    this.supersetGroup,
    this.autoWarmups = false,
    this.suggestedRestSeconds,
  });

  final int id;
  final int routineId;
  final int exerciseId;
  final int position;
  final int sets;
  final int repMin;
  final int repMax;
  final int restSeconds;
  final int? supersetGroup;
  final bool autoWarmups;

  /// Rest learned from actual rests taken on this routine exercise
  /// (EMA snapped to 15s). Null until observed — or after the prescription
  /// is edited by hand. Effective rest is this ?? [restSeconds].
  final int? suggestedRestSeconds;

  int get effectiveRestSeconds => suggestedRestSeconds ?? restSeconds;

  RoutineExercise copyWith({
    int? id,
    int? routineId,
    int? exerciseId,
    int? position,
    int? sets,
    int? repMin,
    int? repMax,
    int? restSeconds,
    int? supersetGroup,
    bool clearSupersetGroup = false,
    bool? autoWarmups,
    int? suggestedRestSeconds,
    bool clearSuggestedRest = false,
  }) {
    return RoutineExercise(
      id: id ?? this.id,
      routineId: routineId ?? this.routineId,
      exerciseId: exerciseId ?? this.exerciseId,
      position: position ?? this.position,
      sets: sets ?? this.sets,
      repMin: repMin ?? this.repMin,
      repMax: repMax ?? this.repMax,
      restSeconds: restSeconds ?? this.restSeconds,
      supersetGroup: clearSupersetGroup
          ? null
          : (supersetGroup ?? this.supersetGroup),
      autoWarmups: autoWarmups ?? this.autoWarmups,
      suggestedRestSeconds: clearSuggestedRest
          ? null
          : (suggestedRestSeconds ?? this.suggestedRestSeconds),
    );
  }

  @override
  List<Object?> get props => [
    id,
    routineId,
    exerciseId,
    position,
    sets,
    repMin,
    repMax,
    restSeconds,
    supersetGroup,
    autoWarmups,
    suggestedRestSeconds,
  ];
}

class RoutineExerciseView extends Equatable {
  const RoutineExerciseView({
    required this.routineExercise,
    required this.exercise,
  });

  final RoutineExercise routineExercise;
  final Exercise exercise;

  int get sets => routineExercise.sets;
  int get repMin => routineExercise.repMin;
  int get repMax => routineExercise.repMax;
  int get restSeconds => routineExercise.restSeconds;
  int get effectiveRestSeconds => routineExercise.effectiveRestSeconds;
  int? get suggestedRestSeconds => routineExercise.suggestedRestSeconds;
  int? get supersetGroup => routineExercise.supersetGroup;
  bool get autoWarmups => routineExercise.autoWarmups;

  @override
  List<Object?> get props => [routineExercise, exercise];
}

class WorkoutSession extends Equatable {
  const WorkoutSession({
    required this.id,
    this.routineId,
    this.routineName,
    this.blockId,
    this.blockWeek,
    required this.startedAt,
    this.completedAt,
    this.notes,
  });

  final int id;
  final int? routineId;

  /// Routine name snapshot captured when the session starts, so history keeps
  /// showing it after the routine is deleted.
  final String? routineName;
  final int? blockId;
  final int? blockWeek;
  final DateTime startedAt;
  final DateTime? completedAt;
  final String? notes;

  bool get isFinished => completedAt != null;

  @override
  List<Object?> get props => [
    id,
    routineId,
    routineName,
    blockId,
    blockWeek,
    startedAt,
    completedAt,
    notes,
  ];
}

class SessionExercise extends Equatable {
  const SessionExercise({
    required this.id,
    required this.sessionId,
    required this.exerciseId,
    required this.position,
    required this.plannedSets,
    required this.repMin,
    required this.repMax,
    required this.restSeconds,
    required this.equipment,
    this.rirTarget = 2,
    this.whyJson,
    this.supersetGroup,
    this.metricType = MetricType.loadReps,
    this.routineExerciseId,
  });

  final int id;
  final int sessionId;
  final int exerciseId;
  final int position;
  final int plannedSets;
  final int repMin;
  final int repMax;
  final int restSeconds;
  final EquipmentType equipment;
  final int rirTarget;
  final String? whyJson;
  final int? supersetGroup;
  final String metricType;

  /// The routine-exercise row this session exercise was snapshotted from
  /// (null for sessions started before it was recorded).
  final int? routineExerciseId;

  SessionExercise copyWith({
    int? id,
    int? sessionId,
    int? exerciseId,
    int? position,
    int? plannedSets,
    int? repMin,
    int? repMax,
    int? restSeconds,
    EquipmentType? equipment,
    int? rirTarget,
    String? whyJson,
    int? supersetGroup,
    bool clearSupersetGroup = false,
    String? metricType,
    int? routineExerciseId,
  }) {
    return SessionExercise(
      id: id ?? this.id,
      sessionId: sessionId ?? this.sessionId,
      exerciseId: exerciseId ?? this.exerciseId,
      position: position ?? this.position,
      plannedSets: plannedSets ?? this.plannedSets,
      repMin: repMin ?? this.repMin,
      repMax: repMax ?? this.repMax,
      restSeconds: restSeconds ?? this.restSeconds,
      equipment: equipment ?? this.equipment,
      rirTarget: rirTarget ?? this.rirTarget,
      whyJson: whyJson ?? this.whyJson,
      supersetGroup: clearSupersetGroup
          ? null
          : (supersetGroup ?? this.supersetGroup),
      metricType: metricType ?? this.metricType,
      routineExerciseId: routineExerciseId ?? this.routineExerciseId,
    );
  }

  @override
  List<Object?> get props => [
    id,
    sessionId,
    exerciseId,
    position,
    plannedSets,
    repMin,
    repMax,
    restSeconds,
    equipment,
    rirTarget,
    whyJson,
    supersetGroup,
    metricType,
    routineExerciseId,
  ];
}

class SetLog extends Equatable {
  const SetLog({
    required this.id,
    required this.sessionExerciseId,
    required this.setNumber,
    required this.targetReps,
    this.targetWeight,
    this.targetRir = 2,
    this.originalTargetReps,
    this.originalTargetRir,
    this.actualWeight,
    this.actualReps,
    this.actualRir,
    this.completed = false,
    this.isWarmup = false,
    this.completedAt,
    this.setType = 'normal',
    this.leftWeight,
    this.rightWeight,
  });

  final int id;
  final int sessionExerciseId;
  final int setNumber;
  final double? targetWeight;
  final int targetReps;
  final int targetRir;

  /// The immutable prescription used for workout-level grading. In-session
  /// adjustments may change [targetReps]/[targetRir], but not these values.
  final int? originalTargetReps;
  final int? originalTargetRir;
  final double? actualWeight;
  final int? actualReps;
  final int? actualRir;
  final bool completed;
  final bool isWarmup;
  final DateTime? completedAt;
  final String setType;
  final double? leftWeight;
  final double? rightWeight;

  bool get isDone => completed && !isWarmup;

  SetLog copyWith({
    int? setNumber,
    double? targetWeight,
    int? targetReps,
    int? targetRir,
    int? originalTargetReps,
    int? originalTargetRir,
    double? actualWeight,
    bool clearActualWeight = false,
    int? actualReps,
    bool clearActualReps = false,
    int? actualRir,
    bool clearActualRir = false,
    bool? completed,
    bool? isWarmup,
    DateTime? completedAt,
    bool clearCompletedAt = false,
    String? setType,
    double? leftWeight,
    bool clearLeftWeight = false,
    double? rightWeight,
    bool clearRightWeight = false,
  }) {
    return SetLog(
      id: id,
      sessionExerciseId: sessionExerciseId,
      setNumber: setNumber ?? this.setNumber,
      targetWeight: targetWeight ?? this.targetWeight,
      targetReps: targetReps ?? this.targetReps,
      targetRir: targetRir ?? this.targetRir,
      originalTargetReps: originalTargetReps ?? this.originalTargetReps,
      originalTargetRir: originalTargetRir ?? this.originalTargetRir,
      actualWeight: clearActualWeight
          ? null
          : (actualWeight ?? this.actualWeight),
      actualReps: clearActualReps ? null : (actualReps ?? this.actualReps),
      actualRir: clearActualRir ? null : (actualRir ?? this.actualRir),
      completed: completed ?? this.completed,
      isWarmup: isWarmup ?? this.isWarmup,
      completedAt: clearCompletedAt ? null : (completedAt ?? this.completedAt),
      setType: setType ?? this.setType,
      leftWeight: clearLeftWeight ? null : (leftWeight ?? this.leftWeight),
      rightWeight: clearRightWeight ? null : (rightWeight ?? this.rightWeight),
    );
  }

  @override
  List<Object?> get props => [
    id,
    sessionExerciseId,
    setNumber,
    targetWeight,
    targetReps,
    targetRir,
    originalTargetReps,
    originalTargetRir,
    actualWeight,
    actualReps,
    actualRir,
    completed,
    isWarmup,
    completedAt,
    setType,
    leftWeight,
    rightWeight,
  ];
}

class ExerciseProgress extends Equatable {
  const ExerciseProgress({
    required this.exerciseId,
    this.nextWeight,
    this.nextReps = const [],
    this.nextRirs = const [],
    this.failureCount = 0,
    this.atMaxLoad = false,
    this.effortPhase = 0,
    this.deloadCooldown = 0,
    this.reentrySessionsRemaining = 0,
    this.rirOverride,
    this.whyJson,
    this.updatedAt,
  });

  final int exerciseId;
  final double? nextWeight;
  final List<int> nextReps;
  final List<int> nextRirs;
  final int failureCount;
  final bool atMaxLoad;
  final int effortPhase;
  final int deloadCooldown;
  final int reentrySessionsRemaining;

  /// One-session RIR target that replaces the block ramp for the next
  /// session (set by a large-miss repeat that eases effort to RIR 2).
  /// Cleared by the next finished session.
  final int? rirOverride;
  final String? whyJson;
  final DateTime? updatedAt;

  @override
  List<Object?> get props => [
    exerciseId,
    nextWeight,
    nextReps,
    nextRirs,
    failureCount,
    atMaxLoad,
    effortPhase,
    deloadCooldown,
    reentrySessionsRemaining,
    rirOverride,
    whyJson,
    updatedAt,
  ];
}

class SessionExerciseView extends Equatable {
  const SessionExerciseView({
    required this.sessionExercise,
    required this.exercise,
    required this.sets,
  });

  final SessionExercise sessionExercise;
  final Exercise exercise;
  final List<SetLog> sets;

  int? get supersetGroup => sessionExercise.supersetGroup;

  @override
  List<Object?> get props => [sessionExercise, exercise, sets];
}

class SessionDetail extends Equatable {
  const SessionDetail({
    required this.session,
    required this.routineName,
    this.block,
    required this.exercises,
  });

  final WorkoutSession session;
  final String? routineName;
  final BlockContext? block;
  final List<SessionExerciseView> exercises;

  @override
  List<Object?> get props => [session, routineName, block, exercises];
}

class ExercisePreview extends Equatable {
  const ExercisePreview({
    required this.routineExercise,
    this.progress,
    this.nextWeight,
    this.nextReps = const [],
    this.nextRirs = const [],
    this.whyJson,
  });

  final RoutineExerciseView routineExercise;
  final ExerciseProgress? progress;
  final double? nextWeight;
  final List<int> nextReps;
  final List<int> nextRirs;
  final String? whyJson;

  bool get isFirstTime =>
      nextWeight == null &&
      routineExercise.exercise.equipment != EquipmentType.bodyweight;

  @override
  List<Object?> get props => [
    routineExercise,
    progress,
    nextWeight,
    nextReps,
    nextRirs,
    whyJson,
  ];
}

class WorkoutPreview extends Equatable {
  const WorkoutPreview({
    required this.routine,
    this.block,
    required this.exercises,
  });

  final Routine routine;
  final BlockContext? block;
  final List<ExercisePreview> exercises;

  @override
  List<Object?> get props => [routine, block, exercises];
}

class WorkoutSummary extends Equatable {
  const WorkoutSummary({
    required this.sessionId,
    required this.date,
    required this.routineName,
    required this.setsDone,
    required this.totalSets,
    required this.volume,
    required this.duration,
    this.prCount = 0,
  });

  final int sessionId;
  final DateTime date;
  final String? routineName;
  final int setsDone;
  final int totalSets;
  final double volume;
  final Duration duration;

  /// Number of exercises that beat an earlier estimated 1RM in this session.
  final int prCount;

  @override
  List<Object?> get props => [
    sessionId,
    date,
    routineName,
    setsDone,
    totalSets,
    volume,
    duration,
    prCount,
  ];
}

class ExerciseHistoryPoint extends Equatable {
  const ExerciseHistoryPoint({
    required this.sessionId,
    required this.date,
    required this.topWeight,
    required this.topReps,
    required this.estimated1Rm,
    required this.volume,
    required this.setsDone,
    required this.totalReps,
    required this.mostReps,
  });

  final int sessionId;
  final DateTime date;
  final double topWeight;
  final int topReps;
  final double estimated1Rm;
  final double volume;
  final int setsDone;
  final int totalReps;
  final int mostReps;

  @override
  List<Object?> get props => [
    sessionId,
    date,
    topWeight,
    topReps,
    estimated1Rm,
    volume,
    setsDone,
    totalReps,
    mostReps,
  ];
}

class PersonalRecords extends Equatable {
  const PersonalRecords({
    this.heaviestWeight = 0,
    this.mostReps = 0,
    this.bestEstimated1Rm = 0,
    this.bestVolume = 0,
  });

  final double heaviestWeight;
  final int mostReps;
  final double bestEstimated1Rm;
  final double bestVolume;

  @override
  List<Object?> get props => [
    heaviestWeight,
    mostReps,
    bestEstimated1Rm,
    bestVolume,
  ];
}

class BodyweightEntry extends Equatable {
  const BodyweightEntry({
    required this.id,
    required this.date,
    required this.weightKg,
  });

  final int id;
  final DateTime date;
  final double weightKg;

  @override
  List<Object?> get props => [id, date, weightKg];
}

class ProgressPhoto extends Equatable {
  const ProgressPhoto({
    required this.id,
    required this.fileName,
    required this.date,
    this.weightKg,
  });

  final int id;
  final String fileName;
  final DateTime date;
  final double? weightKg;

  @override
  List<Object?> get props => [id, fileName, date, weightKg];
}
