import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:drift/drift.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';

import '../core/changelog.dart';
import '../core/performance_trace.dart';
import '../domain/autoprogression.dart';
import '../domain/equipment.dart';
import '../domain/training_block.dart';
import '../domain/exercise_profile.dart';
import '../domain/models.dart';
import 'database.dart';
import 'seed.dart';

class ExerciseDraft {
  const ExerciseDraft({
    required this.name,
    required this.equipment,
    this.muscleGroup = 'Full body',
    this.defaultSets = 3,
    this.repMin = 8,
    this.repMax = 12,
    this.restSeconds = 120,
    this.startingWeight,
    this.notes,
    this.profileKind,
    this.metricType = MetricType.loadReps,
    this.motionOverride,
  });

  final String name;
  final EquipmentType equipment;
  final String muscleGroup;
  final int defaultSets;
  final int repMin;
  final int repMax;
  final int restSeconds;
  final double? startingWeight;
  final String? notes;

  /// Explicit progression classification, or null for name inference.
  final String? profileKind;
  final String metricType;

  /// Explicit animation template, or null for name inference.
  final String? motionOverride;
}

/// Display summary for one routine in list rows: exercise names in order
/// plus aggregate counts. Built by [GymRepository.getRoutineSummaries].
class RoutineSummaryData {
  final List<String> exerciseNames = [];
  int totalSets = 0;

  int get exerciseCount => exerciseNames.length;
}

/// Best completed working set for one exact rep count; see
/// [GymRepository.getBestSetsByReps].
class BestSetByReps {
  const BestSetByReps({
    required this.reps,
    required this.weight,
    required this.e1rm,
  });

  final int reps;
  final double weight;
  final double e1rm;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is BestSetByReps &&
          reps == other.reps &&
          weight == other.weight &&
          e1rm == other.e1rm;

  @override
  int get hashCode => Object.hash(reps, weight, e1rm);

  @override
  String toString() =>
      'BestSetByReps(reps: $reps, weight: $weight, e1rm: $e1rm)';
}

/// Weekly set count and volume for one muscle group; see
/// [GymRepository.getMuscleWeekStats].
class MuscleWeekStats {
  const MuscleWeekStats({required this.sets, required this.volume});

  final int sets;
  final double volume;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is MuscleWeekStats && sets == other.sets && volume == other.volume;

  @override
  int get hashCode => Object.hash(sets, volume);

  @override
  String toString() => 'MuscleWeekStats(sets: $sets, volume: $volume)';
}

/// Lightweight (session id, completion date) pair for the History calendar,
/// which needs every workout day without loading full summaries.
class WorkoutDateEntry {
  const WorkoutDateEntry({required this.sessionId, required this.date});

  final int sessionId;
  final DateTime date;

  @override
  bool operator ==(Object other) =>
      other is WorkoutDateEntry &&
      other.sessionId == sessionId &&
      other.date == date;

  @override
  int get hashCode => Object.hash(sessionId, date);
}

/// A ranked mid-workout replacement candidate with human-readable reasons
/// (built by [GymRepository.getReplacementSuggestions]).
class ReplacementSuggestion {
  const ReplacementSuggestion({
    required this.exercise,
    required this.score,
    required this.reasons,
    this.targetWeight,
    this.targetReps,
    this.targetRir,
  });

  final Exercise exercise;
  final int score;
  final List<String> reasons;

  /// The candidate's own next prescription (from its progression record or
  /// starting weight), so the picker can show the actual target alongside
  /// the ranking reasons. Null when no loadable target exists yet.
  final double? targetWeight;
  final int? targetReps;
  final int? targetRir;
}

class GymRepository {
  GymRepository(this.db);

  final AppDatabase db;

  static const themeModeKey = 'theme_mode';
  static const notificationsKey = 'notifications_enabled';
  static const equipmentKey = 'equipment';
  static const defaultRestKey = 'default_rest_seconds';
  static const changelogSeenVersionKey = 'changelog_seen_version';
  static const onboardingSeenKey = 'onboarding_v1_seen';
  static const healthConnectKey = 'health_connect_enabled';
  static const healthLastSyncKey = 'health_last_sync_at';
  static const healthSyncedWeightIdsKey = 'health_synced_weight_ids';
  static const healthSyncedSessionIdsKey = 'health_synced_session_ids';
  static const cloudBackupHoursKey = 'cloud_backup_interval_hours';
  static const cloudBackupLastAtKey = 'cloud_backup_last_at';
  static const cloudBackupLastErrorKey = 'cloud_backup_last_error';

  Future<void> initialize() async {
    await seedIfNeeded(db);
    await ensureRoutineTemplateKeysIfNeeded(db);
    await ensurePlanIfNeeded(db);
    await ensurePlanV2IfNeeded(db);
    await ensurePlanV3IfNeeded(db);
    await ensureNippardProgramsIfNeeded(db);
    await ensureFitnessFaqProgramsIfNeeded(db);
  }

  // ---------------------------------------------------------------------------
  // Settings
  // ---------------------------------------------------------------------------

  Future<String?> _getSetting(String key) async {
    final row = await (db.select(
      db.appSettings,
    )..where((table) => table.key.equals(key))).getSingleOrNull();
    return row?.value;
  }

  Future<void> _setSetting(String key, String value) async {
    await db
        .into(db.appSettings)
        .insertOnConflictUpdate(
          AppSettingsCompanion.insert(key: key, value: value),
        );
  }

  // Cache the decoded inventory (and with it the enumerated barbell ladder)
  // per repository instance, keyed by the raw stored string. Any write
  // changes the raw value and naturally invalidates the cache.
  EquipmentInventory? _inventoryCache;

  Future<EquipmentInventory> getInventory() async {
    // Fast path: the inventory only changes through saveInventory() in this
    // process, which updates the cache, so repeat calls skip the DB entirely.
    final cached = _inventoryCache;
    if (cached != null) return cached;
    final raw = await _getSetting(equipmentKey);
    final inventory = EquipmentInventory.decode(raw);
    _inventoryCache = inventory;
    return inventory;
  }

  Future<void> saveInventory(EquipmentInventory inventory) async {
    await _setSetting(equipmentKey, inventory.encode());
    _inventoryCache = inventory;
  }

  Future<String> getThemeMode() async {
    return await _getSetting(themeModeKey) ?? 'system';
  }

  Future<void> setThemeMode(String mode) async {
    await _setSetting(themeModeKey, mode);
  }

  Future<bool> getNotificationsEnabled() async {
    return (await _getSetting(notificationsKey)) != 'false';
  }

  Future<void> setNotificationsEnabled(bool enabled) async {
    await _setSetting(notificationsKey, enabled ? 'true' : 'false');
  }

  /// Whether the first-run welcome card on Today has been dismissed.
  Future<bool> getOnboardingSeen() async {
    return (await _getSetting(onboardingSeenKey)) == 'true';
  }

  Future<void> setOnboardingSeen() async {
    await _setSetting(onboardingSeenKey, 'true');
  }

  /// Hours between automatic cloud backups: 0 disables them (daily by
  /// default).
  Future<int> getCloudBackupAutoHours() async {
    final raw = await _getSetting(cloudBackupHoursKey);
    return int.tryParse(raw ?? '') ?? 24;
  }

  Future<void> setCloudBackupAutoHours(int hours) async {
    await _setSetting(cloudBackupHoursKey, hours.toString());
  }

  Future<DateTime?> getCloudBackupLastAt() async {
    final millis = int.tryParse(await _getSetting(cloudBackupLastAtKey) ?? '');
    return millis == null ? null : DateTime.fromMillisecondsSinceEpoch(millis);
  }

  Future<void> setCloudBackupLastAt(DateTime at) async {
    await _setSetting(cloudBackupLastAtKey, '${at.millisecondsSinceEpoch}');
  }

  /// The last automatic-backup failure, or null when the last run succeeded.
  Future<String?> getCloudBackupLastError() async {
    final raw = await _getSetting(cloudBackupLastErrorKey);
    return raw == null || raw.isEmpty ? null : raw;
  }

  Future<void> setCloudBackupLastError(String? message) async {
    final text = (message ?? '').trim();
    await _setSetting(
      cloudBackupLastErrorKey,
      text.length > 300 ? text.substring(0, 300) : text,
    );
  }

  Future<bool> getHealthConnectEnabled() async {
    return (await _getSetting(healthConnectKey)) == 'true';
  }

  Future<void> setHealthConnectEnabled(bool enabled) async {
    await _setSetting(healthConnectKey, enabled ? 'true' : 'false');
  }

  Future<DateTime?> getHealthLastSyncAt() async {
    final raw = await _getSetting(healthLastSyncKey);
    final millis = int.tryParse(raw ?? '');
    return millis == null ? null : DateTime.fromMillisecondsSinceEpoch(millis);
  }

  Future<void> setHealthLastSyncAt(DateTime at) async {
    await _setSetting(healthLastSyncKey, '${at.millisecondsSinceEpoch}');
  }

  Future<Set<int>> _getIntSetSetting(String key) async {
    final raw = await _getSetting(key);
    if (raw == null || raw.isEmpty) return <int>{};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        return {
          for (final value in decoded)
            if (value is num) value.toInt(),
        };
      }
    } catch (_) {
      // Treat corrupt state as empty; idempotent client record ids make a
      // full resync safe.
    }
    return <int>{};
  }

  Future<void> _setIntSetSetting(String key, Set<int> values) async {
    final sorted = values.toList()..sort();
    await _setSetting(key, jsonEncode(sorted));
  }

  Future<Set<int>> getHealthSyncedWeightIds() =>
      _getIntSetSetting(healthSyncedWeightIdsKey);

  Future<void> setHealthSyncedWeightIds(Set<int> ids) =>
      _setIntSetSetting(healthSyncedWeightIdsKey, ids);

  Future<Set<int>> getHealthSyncedSessionIds() =>
      _getIntSetSetting(healthSyncedSessionIdsKey);

  Future<void> setHealthSyncedSessionIds(Set<int> ids) =>
      _setIntSetSetting(healthSyncedSessionIdsKey, ids);

  Future<int> getDefaultRestSeconds() async {
    final raw = await _getSetting(defaultRestKey);
    return int.tryParse(raw ?? '') ?? 120;
  }

  Future<void> setDefaultRestSeconds(int seconds) async {
    await _setSetting(defaultRestKey, seconds.toString());
  }

  Future<String?> _appVersion() async {
    try {
      return (await PackageInfo.fromPlatform()).version;
    } catch (_) {
      // Plenty of tests and desktop runs have no platform plugin. The
      // changelog is optional, so never block the app on it.
      return null;
    }
  }

  /// Notes for versions newer than the last one the user dismissed.
  ///
  /// First install saves the current version and returns nothing.
  Future<List<String>> getUnseenChangelog() async {
    final current = await _appVersion();
    if (current == null) return const [];
    final lastSeen = await _getSetting(changelogSeenVersionKey);
    if (lastSeen == null) {
      await _setSetting(changelogSeenVersionKey, current);
      return const [];
    }
    if (lastSeen == current) return const [];
    final changes = unseenChanges(lastSeen: lastSeen, current: current);
    if (changes.isEmpty) {
      await _setSetting(changelogSeenVersionKey, current);
    }
    return changes;
  }

  Future<void> markChangelogSeen() async {
    final current = await _appVersion();
    if (current != null) {
      await _setSetting(changelogSeenVersionKey, current);
    }
  }

  // ---------------------------------------------------------------------------
  // Mapping
  // ---------------------------------------------------------------------------

  Exercise _mapExercise(ExerciseRow row) {
    return Exercise(
      id: row.id,
      name: row.name,
      equipment: EquipmentType.fromName(row.equipment),
      muscleGroup: row.muscleGroup,
      defaultSets: row.defaultSets,
      repMin: row.repMin,
      repMax: row.repMax,
      restSeconds: row.restSeconds,
      startingWeight: row.startingWeight,
      notes: row.notes,
      archived: row.archived,
      profileKind: row.profileKind,
      motionOverride: row.motionOverride,
      // Normalize the DB default ('load_reps') to the domain constant.
      metricType: row.metricType == 'load_reps'
          ? MetricType.loadReps
          : row.metricType,
    );
  }

  Routine _mapRoutine(RoutineRow row) {
    return Routine(
      id: row.id,
      name: row.name,
      position: row.position,
      folder: row.folder,
      inRotation: row.inRotation,
    );
  }

  RoutineExercise _mapRoutineExercise(RoutineExerciseRow row) {
    return RoutineExercise(
      id: row.id,
      routineId: row.routineId,
      exerciseId: row.exerciseId,
      position: row.position,
      sets: row.sets,
      repMin: row.repMin,
      repMax: row.repMax,
      restSeconds: row.restSeconds,
      supersetGroup: row.supersetGroup,
      autoWarmups: row.autoWarmups,
      suggestedRestSeconds: row.suggestedRestSeconds,
    );
  }

  WorkoutSession _mapSession(WorkoutSessionRow row) {
    return WorkoutSession(
      id: row.id,
      routineId: row.routineId,
      routineName: row.routineName,
      blockId: row.blockId,
      blockWeek: row.blockWeek,
      startedAt: row.startedAt,
      completedAt: row.completedAt,
      notes: row.notes,
    );
  }

  SessionExercise _mapSessionExercise(SessionExerciseRow row) {
    return SessionExercise(
      id: row.id,
      sessionId: row.sessionId,
      exerciseId: row.exerciseId,
      position: row.position,
      plannedSets: row.plannedSets,
      repMin: row.repMin,
      repMax: row.repMax,
      restSeconds: row.restSeconds,
      equipment: EquipmentType.fromName(row.equipment),
      rirTarget: row.rirTarget,
      whyJson: row.whyJson,
      supersetGroup: row.supersetGroup,
      // Normalize the DB default ('load_reps') to the domain constant.
      metricType: row.metricType == 'load_reps'
          ? MetricType.loadReps
          : row.metricType,
      routineExerciseId: row.routineExerciseId,
    );
  }

  SetLog _mapSetLog(SetLogRow row) {
    return SetLog(
      id: row.id,
      sessionExerciseId: row.sessionExerciseId,
      setNumber: row.setNumber,
      targetWeight: row.targetWeight,
      targetReps: row.targetReps,
      targetRir: row.targetRir,
      originalTargetReps: row.originalTargetReps,
      originalTargetRir: row.originalTargetRir,
      actualWeight: row.actualWeight,
      actualReps: row.actualReps,
      actualRir: row.actualRir,
      completed: row.completed,
      isWarmup: row.isWarmup,
      completedAt: row.completedAt,
      setType: row.setType,
      leftWeight: row.leftWeight,
      rightWeight: row.rightWeight,
    );
  }

  List<int> _decodeInts(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        return decoded.whereType<num>().map((value) => value.toInt()).toList();
      }
    } catch (_) {
      // Keep an empty list.
    }
    return const [];
  }

  ExerciseProgress _mapProgress(ExerciseProgressRow row) {
    return ExerciseProgress(
      exerciseId: row.exerciseId,
      nextWeight: row.nextWeight,
      nextReps: _decodeInts(row.nextRepsJson),
      nextRirs: _decodeInts(row.nextRirJson),
      failureCount: row.failureCount,
      atMaxLoad: row.atMaxLoad,
      effortPhase: row.effortPhase,
      deloadCooldown: row.deloadCooldown,
      reentrySessionsRemaining: row.reentrySessionsRemaining,
      rirOverride: row.rirOverride,
      whyJson: row.whyJson,
      updatedAt: row.updatedAt,
    );
  }

  TrainingBlock _mapTrainingBlock(TrainingBlockRow row) {
    return TrainingBlock(
      id: row.id,
      name: row.name,
      startedAt: row.startedAt,
      lengthWeeks: row.lengthWeeks,
      deloadWeek: row.deloadWeek,
      rirRamp: normalizeRirRamp(
        _decodeInts(row.rirRampJson),
        row.lengthWeeks,
        deloadWeek: row.deloadWeek,
      ),
      pausedAt: row.pausedAt,
      pausedWeek: row.pausedWeek,
      completedAt: row.completedAt,
    );
  }

  List<int> _fitReps(
    List<int> reps,
    int sets,
    int repMin,
    int repMax, {
    int maxRepExtension = AutoProgressionEngine.maxRepExtension,
  }) {
    final cap = repMax + maxRepExtension;
    final result = <int>[];
    for (var index = 0; index < sets; index++) {
      var value = reps.isEmpty
          ? ((repMin + repMax) / 2).round()
          : (index < reps.length ? reps[index] : reps.last);
      value = math.max(repMin, math.min(cap, value));
      result.add(value);
    }
    return result;
  }

  List<int> _fitRirs(List<int> rirs, int sets, {int fallback = 2}) {
    final result = <int>[];
    for (var index = 0; index < sets; index++) {
      final value = rirs.isEmpty
          ? fallback
          : (index < rirs.length ? rirs[index] : rirs.last);
      result.add(math.max(0, math.min(6, value)));
    }
    return result;
  }

  // ---------------------------------------------------------------------------
  // Exercises
  // ---------------------------------------------------------------------------

  Future<List<Exercise>> getExercises({bool includeArchived = false}) async {
    final query = db.select(db.exercises);
    if (!includeArchived) {
      query.where((table) => table.archived.equals(false));
    }
    query.orderBy([(table) => OrderingTerm.asc(table.name)]);
    final rows = await query.get();
    return rows.map(_mapExercise).toList();
  }

  Future<Exercise?> getExercise(int id) async {
    final row = await (db.select(
      db.exercises,
    )..where((table) => table.id.equals(id))).getSingleOrNull();
    return row == null ? null : _mapExercise(row);
  }

  Future<ExerciseProgress?> getProgress(int exerciseId) async {
    final row = await (db.select(
      db.exerciseProgressRows,
    )..where((table) => table.exerciseId.equals(exerciseId))).getSingleOrNull();
    return row == null ? null : _mapProgress(row);
  }

  Future<TrainingBlock?> getBlock(int id) async {
    final row = await (db.select(
      db.trainingBlocks,
    )..where((table) => table.id.equals(id))).getSingleOrNull();
    return row == null ? null : _mapTrainingBlock(row);
  }

  Future<TrainingBlock?> getActiveBlock() async {
    final row =
        await (db.select(db.trainingBlocks)
              ..where((table) => table.completedAt.isNull())
              ..orderBy([
                (table) => OrderingTerm.desc(table.startedAt),
                (table) => OrderingTerm.desc(table.id),
              ])
              ..limit(1))
            .getSingleOrNull();
    return row == null ? null : _mapTrainingBlock(row);
  }

  Future<TrainingBlock> ensureActiveBlock({DateTime? now}) {
    return db.transaction(() => _ensureActiveBlock(now: now));
  }

  Future<TrainingBlock> _ensureActiveBlock({DateTime? now}) async {
    final at = now ?? DateTime.now();
    final initial = await getActiveBlock();
    if (initial == null) {
      return _insertBlock(
        startedAt: at,
        lengthWeeks: defaultBlockLengthWeeks,
        name: await _nextBlockName(),
      );
    }
    if (initial.pausedAt != null) return initial;

    var active = initial;
    var guard = 0;
    while (!at.isBefore(active.scheduledEnd)) {
      guard++;
      if (guard > 520) {
        throw StateError('Block rotation exceeded 520 iterations');
      }
      final ended = active;
      await (db.update(
        db.trainingBlocks,
      )..where((table) => table.id.equals(ended.id))).write(
        TrainingBlocksCompanion(completedAt: Value(ended.scheduledEnd)),
      );
      active = await _insertBlock(
        startedAt: ended.scheduledEnd,
        lengthWeeks: ended.lengthWeeks,
        deloadWeek: ended.deloadWeek,
        name: await _nextBlockName(),
        rirRamp: ended.rirRamp,
      );
    }
    return active;
  }

  Future<BlockContext?> currentBlockContext({DateTime? now}) async {
    final at = now ?? DateTime.now();
    final block = await ensureActiveBlock(now: at);
    return block.contextFor(block.weekFor(at));
  }

  Future<TrainingBlock> startNewBlock({int lengthWeeks = 6, DateTime? now}) {
    final at = now ?? DateTime.now();
    final length = lengthWeeks.clamp(4, 8).toInt();
    return db.transaction(() async {
      final previous = await getActiveBlock();
      if (previous != null) {
        await (db.update(db.trainingBlocks)
              ..where((table) => table.id.equals(previous.id)))
            .write(TrainingBlocksCompanion(completedAt: Value(at)));
      }
      return _insertBlock(
        startedAt: at,
        lengthWeeks: length,
        name: await _nextBlockName(),
      );
    });
  }

  Future<void> pauseActiveBlock({DateTime? now}) async {
    final at = now ?? DateTime.now();
    await db.transaction(() async {
      final block = await _ensureActiveBlock(now: at);
      if (block.pausedAt != null) return;
      await (db.update(
        db.trainingBlocks,
      )..where((table) => table.id.equals(block.id))).write(
        TrainingBlocksCompanion(
          pausedAt: Value(at),
          pausedWeek: Value(block.weekFor(at)),
        ),
      );
    });
  }

  Future<void> resumeActiveBlock({DateTime? now}) async {
    final at = now ?? DateTime.now();
    await db.transaction(() async {
      final block = await getActiveBlock();
      final pausedAt = block?.pausedAt;
      if (block == null || pausedAt == null) return;
      final shiftedStart = block.startedAt.add(at.difference(pausedAt));
      await (db.update(
        db.trainingBlocks,
      )..where((table) => table.id.equals(block.id))).write(
        TrainingBlocksCompanion(
          startedAt: Value(shiftedStart),
          pausedAt: const Value(null),
          pausedWeek: const Value(null),
        ),
      );
    });
  }

  Future<String> _nextBlockName() async {
    final rows = await db.select(db.trainingBlocks).get();
    return 'Block ${rows.length + 1}';
  }

  Future<TrainingBlock> _insertBlock({
    required DateTime startedAt,
    required int lengthWeeks,
    required String name,
    int? deloadWeek,
    List<int>? rirRamp,
  }) async {
    final length = lengthWeeks.clamp(4, 8).toInt();
    final ramp = rirRamp ?? defaultRirRamps[length]!;
    final id = await db
        .into(db.trainingBlocks)
        .insert(
          TrainingBlocksCompanion.insert(
            name: Value(name),
            startedAt: startedAt,
            lengthWeeks: Value(length),
            deloadWeek: Value(deloadWeek ?? length),
            rirRampJson: Value(jsonEncode(ramp)),
          ),
        );
    final block = await getBlock(id);
    if (block == null) {
      throw StateError('Could not create training block');
    }
    return block;
  }

  Future<int> createExercise(ExerciseDraft draft) async {
    return db
        .into(db.exercises)
        .insert(
          ExercisesCompanion.insert(
            name: draft.name.trim(),
            equipment: draft.equipment.name,
            muscleGroup: Value(draft.muscleGroup.trim()),
            defaultSets: Value(draft.defaultSets),
            repMin: Value(draft.repMin),
            repMax: Value(draft.repMax),
            restSeconds: Value(draft.restSeconds),
            startingWeight: Value(draft.startingWeight),
            profileKind: Value(draft.profileKind),
            motionOverride: Value(draft.motionOverride),
            notes: Value(draft.notes?.trim()),
            metricType: Value(draft.metricType),
          ),
        );
  }

  Future<void> updateExercise(int id, ExerciseDraft draft) async {
    final existing = await getExercise(id);
    await db.transaction(() async {
      await (db.update(
        db.exercises,
      )..where((table) => table.id.equals(id))).write(
        ExercisesCompanion(
          name: Value(draft.name.trim()),
          equipment: Value(draft.equipment.name),
          muscleGroup: Value(draft.muscleGroup.trim()),
          defaultSets: Value(draft.defaultSets),
          repMin: Value(draft.repMin),
          repMax: Value(draft.repMax),
          restSeconds: Value(draft.restSeconds),
          startingWeight: Value(draft.startingWeight),
          profileKind: Value(draft.profileKind),
          motionOverride: Value(draft.motionOverride),
          notes: Value(draft.notes?.trim()),
          metricType: Value(draft.metricType),
        ),
      );
      if (existing != null && existing.equipment != draft.equipment) {
        await _resetProgress(id);
      }
    });
  }

  Future<void> setExerciseArchived(int id, bool archived) async {
    await (db.update(db.exercises)..where((table) => table.id.equals(id)))
        .write(ExercisesCompanion(archived: Value(archived)));
  }

  /// Remember the first weight the lifter used for an exercise, even if the
  /// workout is later discarded.
  Future<void> setExerciseStartingWeight(int id, double weight) async {
    await (db.update(db.exercises)..where((table) => table.id.equals(id)))
        .write(ExercisesCompanion(startingWeight: Value(weight)));
  }

  Future<void> resetProgress(int exerciseId) async {
    await db.transaction(() => _resetProgress(exerciseId));
  }

  Future<void> _resetProgress(int exerciseId) async {
    await (db.update(db.exercises)
          ..where((table) => table.id.equals(exerciseId)))
        .write(ExercisesCompanion(progressionResetAt: Value(DateTime.now())));
    await (db.delete(
      db.exerciseProgressRows,
    )..where((table) => table.exerciseId.equals(exerciseId))).go();
  }

  // ---------------------------------------------------------------------------
  // Routines
  // ---------------------------------------------------------------------------

  Future<List<Routine>> getRoutines() async {
    final rows =
        await (db.select(db.routines)..orderBy([
              (table) => OrderingTerm.asc(table.position),
              (table) => OrderingTerm.asc(table.id),
            ]))
            .get();
    return rows.map(_mapRoutine).toList();
  }

  Future<Routine?> getRoutine(int id) async {
    final row = await (db.select(
      db.routines,
    )..where((table) => table.id.equals(id))).getSingleOrNull();
    return row == null ? null : _mapRoutine(row);
  }

  Future<int> createRoutine(String name) async {
    return db.transaction(() async {
      final rows = await db.select(db.routines).get();
      var position = 0;
      for (final row in rows) {
        if (row.position >= position) position = row.position + 1;
      }
      return db
          .into(db.routines)
          .insert(
            RoutinesCompanion.insert(
              name: name.trim(),
              position: Value(position),
            ),
          );
    });
  }

  Future<void> renameRoutine(int id, String name) async {
    await (db.update(db.routines)..where((table) => table.id.equals(id))).write(
      RoutinesCompanion(name: Value(name.trim())),
    );
  }

  Future<void> setRoutineFolder(int routineId, String? folder) async {
    final trimmed = folder?.trim();
    final value = (trimmed == null || trimmed.isEmpty) ? null : trimmed;
    await (db.update(db.routines)..where((table) => table.id.equals(routineId)))
        .write(RoutinesCompanion(folder: Value(value)));
  }

  /// Includes or excludes [routineId] from Today’s automatic rotation.
  /// The routine itself is untouched and stays manually startable.
  Future<void> setRoutineInRotation(int routineId, bool inRotation) async {
    await (db.update(db.routines)..where((table) => table.id.equals(routineId)))
        .write(RoutinesCompanion(inRotation: Value(inRotation)));
  }

  Future<void> deleteRoutine(int id) async {
    await db.transaction(() async {
      final routineExercises = await (db.select(
        db.routineExercises,
      )..where((table) => table.routineId.equals(id))).get();
      final routineExerciseIds = [for (final row in routineExercises) row.id];
      if (routineExerciseIds.isNotEmpty) {
        await (db.update(db.sessionExercises)..where(
              (table) => table.routineExerciseId.isIn(routineExerciseIds),
            ))
            .write(
              const SessionExercisesCompanion(routineExerciseId: Value(null)),
            );
      }
      await (db.update(db.workoutSessions)
            ..where((table) => table.routineId.equals(id)))
          .write(const WorkoutSessionsCompanion(routineId: Value(null)));
      await (db.delete(
        db.routineExercises,
      )..where((table) => table.routineId.equals(id))).go();
      await (db.delete(
        db.routines,
      )..where((table) => table.id.equals(id))).go();
    });
  }

  /// Restores the built-in starter routines to their shipped templates,
  /// re-creating deleted ones. History and progression are kept.
  Future<void> resetDefaultRoutines() => restoreDefaultRoutines(db);

  Future<List<RoutineExerciseView>> getRoutineExercises(int routineId) async {
    final query =
        db.select(db.routineExercises).join([
            innerJoin(
              db.exercises,
              db.exercises.id.equalsExp(db.routineExercises.exerciseId),
            ),
          ])
          ..where(db.routineExercises.routineId.equals(routineId))
          ..orderBy([
            OrderingTerm.asc(db.routineExercises.position),
            OrderingTerm.asc(db.routineExercises.id),
          ]);
    final rows = await query.get();
    return rows.map((row) {
      final routineExercise = row.readTable(db.routineExercises);
      final exercise = row.readTable(db.exercises);
      return RoutineExerciseView(
        routineExercise: _mapRoutineExercise(routineExercise),
        exercise: _mapExercise(exercise),
      );
    }).toList();
  }

  /// Per-routine display summary (exercise names + counts) for every routine
  /// in ONE join query. The routines list used to watch a detail provider
  /// per row (2 queries × ~10 routines on first tab open).
  Future<Map<int, RoutineSummaryData>> getRoutineSummaries() async {
    final query =
        db.select(db.routineExercises).join([
          innerJoin(
            db.exercises,
            db.exercises.id.equalsExp(db.routineExercises.exerciseId),
          ),
        ])..orderBy([
          OrderingTerm.asc(db.routineExercises.routineId),
          OrderingTerm.asc(db.routineExercises.position),
          OrderingTerm.asc(db.routineExercises.id),
        ]);
    final rows = await query.get();
    final byRoutine = <int, RoutineSummaryData>{};
    for (final row in rows) {
      final routineExercise = row.readTable(db.routineExercises);
      final exercise = row.readTable(db.exercises);
      final summary = byRoutine.putIfAbsent(
        routineExercise.routineId,
        RoutineSummaryData.new,
      );
      summary.exerciseNames.add(exercise.name);
      summary.totalSets += routineExercise.sets;
    }
    return byRoutine;
  }

  /// All routine-exercise rows for one exercise in a single join, ordered by
  /// routine position. Replaces looping getRoutineExercises over routines.
  Future<List<RoutineExerciseView>> getViewsForExercise(int exerciseId) async {
    final query =
        db.select(db.routineExercises).join([
            innerJoin(
              db.exercises,
              db.exercises.id.equalsExp(db.routineExercises.exerciseId),
            ),
            innerJoin(
              db.routines,
              db.routines.id.equalsExp(db.routineExercises.routineId),
            ),
          ])
          ..where(db.routineExercises.exerciseId.equals(exerciseId))
          ..orderBy([
            OrderingTerm.asc(db.routines.position),
            OrderingTerm.asc(db.routines.id),
            OrderingTerm.asc(db.routineExercises.position),
            OrderingTerm.asc(db.routineExercises.id),
          ]);
    final rows = await query.get();
    return rows.map((row) {
      final routineExercise = row.readTable(db.routineExercises);
      final exercise = row.readTable(db.exercises);
      return RoutineExerciseView(
        routineExercise: _mapRoutineExercise(routineExercise),
        exercise: _mapExercise(exercise),
      );
    }).toList();
  }

  /// Batch version of getLastCompletedSessionDate: one join for many
  /// exercises instead of one query per preview row.
  Future<Map<int, DateTime>> getLastCompletedSessionDates(
    List<int> exerciseIds,
  ) async {
    if (exerciseIds.isEmpty) return const {};
    final query =
        db.select(db.setLogs).join([
          innerJoin(
            db.sessionExercises,
            db.sessionExercises.id.equalsExp(db.setLogs.sessionExerciseId),
          ),
          innerJoin(
            db.workoutSessions,
            db.workoutSessions.id.equalsExp(db.sessionExercises.sessionId),
          ),
        ])..where(
          db.sessionExercises.exerciseId.isIn(exerciseIds) &
              db.setLogs.completed.equals(true) &
              db.setLogs.isWarmup.equals(false) &
              db.workoutSessions.completedAt.isNotNull(),
        );
    final rows = await query.get();
    final exerciseRows = await (db.select(
      db.exercises,
    )..where((table) => table.id.isIn(exerciseIds))).get();
    final equipmentById = {
      for (final exercise in exerciseRows) exercise.id: exercise.equipment,
    };
    final result = <int, DateTime>{};
    for (final row in rows) {
      final sessionExercise = row.readTable(db.sessionExercises);
      final currentEquipment = equipmentById[sessionExercise.exerciseId];
      if (currentEquipment != null &&
          currentEquipment != sessionExercise.equipment) {
        continue;
      }
      final session = row.readTable(db.workoutSessions);
      final completedAt = session.completedAt;
      if (completedAt == null) continue;
      final existing = result[sessionExercise.exerciseId];
      if (existing == null || completedAt.isAfter(existing)) {
        result[sessionExercise.exerciseId] = completedAt;
      }
    }
    return result;
  }

  /// Latest completed session per muscle group, from completed
  /// non-warmup sets. One join (setLogs ⋈ sessionExercises ⋈ exercises ⋈
  /// workoutSessions), grouped by muscle group in Dart.
  Future<Map<String, DateTime>> getMuscleLastTrained() async {
    final query =
        db.select(db.setLogs).join([
          innerJoin(
            db.sessionExercises,
            db.sessionExercises.id.equalsExp(db.setLogs.sessionExerciseId),
          ),
          innerJoin(
            db.exercises,
            db.exercises.id.equalsExp(db.sessionExercises.exerciseId),
          ),
          innerJoin(
            db.workoutSessions,
            db.workoutSessions.id.equalsExp(db.sessionExercises.sessionId),
          ),
        ])..where(
          db.setLogs.completed.equals(true) &
              db.setLogs.isWarmup.equals(false) &
              db.workoutSessions.completedAt.isNotNull(),
        );
    final rows = await query.get();
    final result = <String, DateTime>{};
    for (final row in rows) {
      final exercise = row.readTable(db.exercises);
      final muscleGroup = exercise.muscleGroup.trim();
      if (muscleGroup.isEmpty) continue;
      final completedAt = row.readTable(db.workoutSessions).completedAt;
      if (completedAt == null) continue;
      final existing = result[muscleGroup];
      if (existing == null || completedAt.isAfter(existing)) {
        result[muscleGroup] = completedAt;
      }
    }
    return result;
  }

  Future<int> addExerciseToRoutine(
    int routineId,
    int exerciseId, {
    int? sets,
    int? repMin,
    int? repMax,
    int? restSeconds,
    bool autoWarmups = false,
  }) async {
    final exercise = await getExercise(exerciseId);
    if (exercise == null) throw StateError('Exercise not found');
    return db.transaction(() async {
      final existing = await (db.select(
        db.routineExercises,
      )..where((table) => table.routineId.equals(routineId))).get();
      if (existing.any((row) => row.exerciseId == exerciseId)) {
        throw StateError('That exercise is already in this routine.');
      }
      var position = 0;
      for (final row in existing) {
        if (row.position >= position) position = row.position + 1;
      }
      return db
          .into(db.routineExercises)
          .insert(
            RoutineExercisesCompanion.insert(
              routineId: routineId,
              exerciseId: exerciseId,
              position: Value(position),
              sets: Value(sets ?? exercise.defaultSets),
              repMin: Value(repMin ?? exercise.repMin),
              repMax: Value(repMax ?? exercise.repMax),
              restSeconds: Value(restSeconds ?? exercise.restSeconds),
              autoWarmups: Value(autoWarmups),
            ),
          );
    });
  }

  static const Object _supersetUnset = Object();

  /// Updates a routine exercise row. [supersetGroup] is tri-state via the
  /// [_supersetUnset] sentinel: omit it to keep the current pairing, pass
  /// an int to (re)pair, or pass null to clear the pairing.
  Future<void> updateRoutineExercise(
    int id, {
    required int sets,
    required int repMin,
    required int repMax,
    required int restSeconds,
    Object? supersetGroup = _supersetUnset,
    bool? autoWarmups,
  }) async {
    // A hand-edited rest prescription invalidates the learned suggestion:
    // it was learned against the old prescription.
    final current = await (db.select(
      db.routineExercises,
    )..where((table) => table.id.equals(id))).getSingleOrNull();
    final restChanged = current != null && current.restSeconds != restSeconds;
    await (db.update(
      db.routineExercises,
    )..where((table) => table.id.equals(id))).write(
      RoutineExercisesCompanion(
        sets: Value(sets),
        repMin: Value(repMin),
        repMax: Value(repMax),
        restSeconds: Value(restSeconds),
        suggestedRestSeconds: restChanged
            ? const Value(null)
            : const Value.absent(),
        supersetGroup: supersetGroup == _supersetUnset
            ? const Value.absent()
            : Value(supersetGroup as int?),
        autoWarmups: autoWarmups == null
            ? const Value.absent()
            : Value(autoWarmups),
      ),
    );
  }

  /// Records one actually-taken rest and folds it into the learned
  /// suggestion for this routine exercise: an exponential average slowly
  /// pulled toward observed rests, snapped to 15s steps and clamped to
  /// 30–360s. Observations are clamped to 15–600s before blending.
  Future<void> recordRestObservation(
    int routineExerciseId,
    int actualSeconds,
  ) async {
    final clamped = actualSeconds.clamp(15, 600);
    int snap(int value) => (value / 15).round().clamp(2, 24) * 15;
    await db.transaction(() async {
      final row =
          await (db.select(db.routineExercises)
                ..where((table) => table.id.equals(routineExerciseId)))
              .getSingleOrNull();
      if (row == null) return;
      final current = row.suggestedRestSeconds;
      final next = current == null
          ? snap(clamped)
          : snap((current * 0.7 + clamped * 0.3).round());
      await (db.update(db.routineExercises)
            ..where((table) => table.id.equals(routineExerciseId)))
          .write(RoutineExercisesCompanion(suggestedRestSeconds: Value(next)));
    });
  }

  Future<void> removeRoutineExercise(int id) async {
    await db.transaction(() async {
      await (db.update(
        db.sessionExercises,
      )..where((table) => table.routineExerciseId.equals(id))).write(
        const SessionExercisesCompanion(routineExerciseId: Value(null)),
      );
      await (db.delete(
        db.routineExercises,
      )..where((table) => table.id.equals(id))).go();
    });
  }

  Future<void> moveRoutineExercise(
    int routineId,
    int routineExerciseId,
    int delta,
  ) async {
    await db.transaction(() async {
      final rows =
          await (db.select(db.routineExercises)
                ..where((table) => table.routineId.equals(routineId))
                ..orderBy([
                  (table) => OrderingTerm.asc(table.position),
                  (table) => OrderingTerm.asc(table.id),
                ]))
              .get();
      final index = rows.indexWhere((row) => row.id == routineExerciseId);
      if (index < 0) return;
      final target = index + delta;
      if (target < 0 || target >= rows.length) return;
      final reordered = List<RoutineExerciseRow>.from(rows);
      final item = reordered.removeAt(index);
      reordered.insert(target, item);
      for (var i = 0; i < reordered.length; i++) {
        await (db.update(db.routineExercises)
              ..where((table) => table.id.equals(reordered[i].id)))
            .write(RoutineExercisesCompanion(position: Value(i)));
      }
    });
  }

  // ---------------------------------------------------------------------------
  // Today / preview
  // ---------------------------------------------------------------------------

  Future<WorkoutSession?> getUnfinishedSession() async {
    final row =
        await (db.select(db.workoutSessions)
              ..where((table) => table.completedAt.isNull())
              ..orderBy([(table) => OrderingTerm.desc(table.startedAt)])
              ..limit(1))
            .getSingleOrNull();
    return row == null ? null : _mapSession(row);
  }

  Future<WorkoutSession?> getLastCompletedSession() async {
    final row =
        await (db.select(db.workoutSessions)
              ..where((table) => table.completedAt.isNotNull())
              ..orderBy([(table) => OrderingTerm.desc(table.completedAt)])
              ..limit(1))
            .getSingleOrNull();
    return row == null ? null : _mapSession(row);
  }

  Future<WorkoutSession?> getSession(int id) async {
    final row = await (db.select(
      db.workoutSessions,
    )..where((table) => table.id.equals(id))).getSingleOrNull();
    return row == null ? null : _mapSession(row);
  }

  /// The routine Today offers next: the first routine after the last
  /// completed one (wrapping around) that is marked in-rotation. If every
  /// routine is excluded, falls back to the plain rotation over all
  /// routines so Today never dead-ends on an empty pick.
  Future<Routine?> _nextRoutine(List<Routine> routines) async {
    if (routines.isEmpty) return null;
    final last = await getLastCompletedSession();
    if (last?.routineId == null) {
      return routines.firstWhere(
        (routine) => routine.inRotation,
        orElse: () => routines.first,
      );
    }
    final lastIndex = routines.indexWhere(
      (routine) => routine.id == last!.routineId,
    );
    if (lastIndex < 0) {
      return routines.firstWhere(
        (routine) => routine.inRotation,
        orElse: () => routines.first,
      );
    }
    for (var step = 1; step <= routines.length; step++) {
      final candidate = routines[(lastIndex + step) % routines.length];
      if (candidate.inRotation) return candidate;
    }
    // Every routine is excluded: plain rotation fallback.
    return routines[(lastIndex + 1) % routines.length];
  }

  Future<WorkoutPreview?> getNextWorkoutPreview({DateTime? now}) async {
    final routines = await getRoutines();
    final next = await _nextRoutine(routines);
    if (next == null) return null;
    return getWorkoutPreview(next.id, now: now);
  }

  Future<WorkoutPreview?> getWorkoutPreview(
    int routineId, {
    DateTime? now,
  }) async {
    return traceAsync(
      'database.getWorkoutPreview',
      () => _getWorkoutPreview(routineId, now: now),
    );
  }

  Future<WorkoutPreview?> _getWorkoutPreview(
    int routineId, {
    DateTime? now,
  }) async {
    final routine = await getRoutine(routineId);
    if (routine == null) return null;
    final block = await currentBlockContext(now: now);
    final routineExercises = await getRoutineExercises(routineId);
    final exerciseIds = [for (final view in routineExercises) view.exercise.id];
    final progressRows = exerciseIds.isEmpty
        ? const <ExerciseProgressRow>[]
        : await (db.select(
            db.exerciseProgressRows,
          )..where((table) => table.exerciseId.isIn(exerciseIds))).get();
    final progressByExercise = {
      for (final row in progressRows) row.exerciseId: _mapProgress(row),
    };
    final engine = AutoProgressionEngine(await getInventory());
    final lastCompletedByExercise = await getLastCompletedSessionDates([
      for (final view in routineExercises) view.exercise.id,
    ]);
    final exercises = <ExercisePreview>[];
    for (final view in routineExercises) {
      final lastCompleted = lastCompletedByExercise[view.exercise.id];
      exercises.add(
        _previewForExercise(
          view: view,
          progress: progressByExercise[view.exercise.id],
          block: block,
          engine: engine,
          lastCompleted: lastCompleted,
          now: now,
        ),
      );
    }

    return WorkoutPreview(routine: routine, block: block, exercises: exercises);
  }

  /// The effective next target for one exercise, resolved through the same
  /// preview path Today uses.
  ///
  /// Prefers the routine Today will show next; otherwise the first routine
  /// (by position) that contains the exercise; otherwise the exercise's own
  /// defaults. This keeps Progress aligned with Today instead of re-deriving
  /// deload reps from the wrong rep range or set count.
  Future<ExercisePreview?> getEffectiveTarget(
    int exerciseId, {
    BlockContext? block,
    DateTime? now,
  }) async {
    final exercise = await getExercise(exerciseId);
    if (exercise == null) return null;
    final context = block ?? await currentBlockContext(now: now);
    final engine = AutoProgressionEngine(await getInventory());
    final progress = await getProgress(exerciseId);
    final routines = await getRoutines();

    final nextRoutine = await _nextRoutine(routines);
    final views = await getViewsForExercise(exerciseId);
    RoutineExerciseView? view;
    for (final candidate in views) {
      if (candidate.routineExercise.routineId == nextRoutine?.id) {
        view = candidate;
        break;
      }
    }
    view ??= views.isEmpty ? null : views.first;

    view ??= RoutineExerciseView(
      routineExercise: RoutineExercise(
        id: -1,
        routineId: -1,
        exerciseId: exercise.id,
        position: 0,
        sets: exercise.defaultSets,
        repMin: exercise.repMin,
        repMax: exercise.repMax,
        restSeconds: exercise.restSeconds,
      ),
      exercise: exercise,
    );

    return _previewForExercise(
      view: view,
      progress: progress,
      block: context,
      engine: engine,
      lastCompleted: await getLastCompletedSessionDate(exerciseId),
      now: now,
    );
  }

  ExercisePreview _previewForExercise({
    required RoutineExerciseView view,
    required ExerciseProgress? progress,
    required BlockContext? block,
    required AutoProgressionEngine engine,
    required DateTime? lastCompleted,
    DateTime? now,
  }) {
    final effectiveNow = now ?? DateTime.now();
    final daysSince = lastCompleted == null
        ? 0
        : wallClockDaysBetween(effectiveNow, lastCompleted);
    final reentryByCounter = (progress?.reentrySessionsRemaining ?? 0) > 0;
    final reentryByDate = lastCompleted != null && daysSince >= 8;
    final reentryMode = reentryByCounter || reentryByDate;
    final profile = ExerciseProfile.forExercise(view.exercise);

    // The re-entry load step-down applies exactly once: when a break of
    // 8+ days triggers re-entry by date. The following counter-driven
    // session reuses the already-reduced stored weight instead of stepping
    // down a second time. Planned deload weeks never reduce load here.
    final reduceLoadForReentry =
        reentryByDate && !reentryByCounter && block?.isDeload != true;
    double? reentryReducedWeight(double? candidate) {
      if (candidate == null || !reduceLoadForReentry) return candidate;
      return engine.inventory
              .ladderFor(view.exercise.equipment)
              .deloadLoad(candidate, factor: profile.deloadFactor) ??
          candidate;
    }

    if (progress != null && progress.nextReps.isNotEmpty) {
      final weight = reentryReducedWeight(
        engine.normalizeLoad(
          view.exercise.equipment,
          progress.nextWeight ??
              (view.exercise.equipment == EquipmentType.bodyweight
                  ? 0.0
                  : view.exercise.startingWeight),
        ),
      );
      var reps = _fitReps(
        progress.nextReps,
        view.sets,
        view.repMin,
        view.repMax,
        maxRepExtension: profile.maxRepExtension,
      );
      var rirs = block == null
          ? _fitRirs(progress.nextRirs, view.sets)
          : List<int>.filled(
              view.sets,
              // An explicit one-session override (large-miss easing) wins
              // over the deload cooldown and the weekly ramp.
              progress.rirOverride ??
                  (progress.deloadCooldown > 0 ? 3 : block.targetRir),
            );
      var whyJson = progress.whyJson;
      if (block?.isDeload == true) {
        reps = List<int>.filled(view.sets, view.repMin);
        rirs = List<int>.filled(view.sets, 4);
        final deload = engine.initialPrescription(
          equipment: view.exercise.equipment,
          plannedSets: view.sets,
          repMin: view.repMin,
          repMax: view.repMax,
          startingWeight: weight,
          block: block,
          profile: profile,
        );
        whyJson = deload.explanation.encode();
      } else if (reentryMode) {
        reps = List<int>.filled(
          view.sets,
          math.max(view.repMin, math.min(view.repMax, 8)),
        );
        rirs = List<int>.filled(view.sets, 4);
        final reentry = engine.initialPrescription(
          equipment: view.exercise.equipment,
          plannedSets: view.sets,
          repMin: view.repMin,
          repMax: view.repMax,
          startingWeight: weight,
          block: block,
          reentryMode: true,
          profile: profile,
        );
        whyJson = reentry.explanation.encode();
      } else if (block != null &&
          progress.nextRirs.isNotEmpty &&
          rirs.isNotEmpty &&
          rirs.first != progress.nextRirs.first) {
        // The block moved to a new RIR target since the stored decision was
        // written. Refresh the explanation so it cannot describe last week's
        // effort while the card shows this week's.
        whyJson = _blockAwareWhyJson(
          previous: AutoExplanation.decode(whyJson),
          block: block,
          weight: weight,
          reps: reps,
          rirs: rirs,
        );
      }
      return ExercisePreview(
        routineExercise: view,
        progress: progress,
        nextWeight: weight,
        nextReps: reps,
        nextRirs: rirs,
        whyJson: whyJson,
      );
    }

    final prescription = engine.initialPrescription(
      equipment: view.exercise.equipment,
      plannedSets: view.sets,
      repMin: view.repMin,
      repMax: view.repMax,
      startingWeight: reentryReducedWeight(
        engine.normalizeLoad(
          view.exercise.equipment,
          progress?.nextWeight ?? view.exercise.startingWeight,
        ),
      ),
      targetRir: block?.targetRir,
      block: block,
      reentryMode: reentryMode,
      profile: profile,
    );
    return ExercisePreview(
      routineExercise: view,
      progress: progress,
      nextWeight: prescription.nextWeight,
      nextReps: prescription.nextReps,
      nextRirs: prescription.nextRirs,
      whyJson: prescription.explanation.encode(),
    );
  }

  /// Refresh a stored target explanation for the block's current RIR.
  ///
  /// The previous decision's reasons are kept for context, but its headline
  /// and summary are replaced so the why sheet matches the target actually
  /// shown for this week.
  String _blockAwareWhyJson({
    required AutoExplanation? previous,
    required BlockContext block,
    required double? weight,
    required List<int> reps,
    required List<int> rirs,
  }) {
    final rir = rirs.isEmpty ? block.targetRir : rirs.first;
    final rep = reps.isEmpty ? null : reps.first;
    final load = weight == null
        ? null
        : weight == weight.roundToDouble()
        ? '${weight.round()} kg'
        : '${weight.toStringAsFixed(1)} kg';
    return AutoExplanation(
      headline: load == null || rep == null
          ? 'Week ${block.week} target · RIR $rir'
          : '$load × $rep @ $rir RIR',
      summary:
          'Week ${block.week} of ${block.lengthWeeks} targets RIR $rir. '
          'The load and rep targets come from your last completed session.',
      reasons: [
        AutoReason(
          title: 'Block',
          detail:
              'Week ${block.week} of ${block.lengthWeeks}. '
              'Target RIR $rir. Deload in ${block.weeksUntilDeload} weeks.',
        ),
        ...?previous?.reasons.where(
          (reason) =>
              reason.title != 'Block' && reason.title != 'Planned deload',
        ),
      ],
      warnings: previous?.warnings ?? const [],
      benchmark: previous?.benchmark,
      equipmentNote: previous?.equipmentNote,
    ).encode();
  }

  // ---------------------------------------------------------------------------
  // Workout sessions
  // ---------------------------------------------------------------------------

  Future<int> startWorkout(int routineId) async {
    final existing = await getUnfinishedSession();
    if (existing != null) return existing.id;

    final preview = await getWorkoutPreview(routineId);
    if (preview == null) throw StateError('Routine not found');
    if (preview.exercises.isEmpty ||
        preview.exercises.every((item) => item.routineExercise.sets <= 0)) {
      throw StateError('Add at least one exercise before starting a workout.');
    }

    return db.transaction(() async {
      final racingSession = await getUnfinishedSession();
      if (racingSession != null) return racingSession.id;
      final sessionId = await db
          .into(db.workoutSessions)
          .insert(
            WorkoutSessionsCompanion.insert(
              routineId: Value(routineId),
              routineName: Value(preview.routine.name),
              blockId: Value<int?>(preview.block?.blockId),
              blockWeek: Value<int?>(preview.block?.week),
              startedAt: DateTime.now(),
            ),
          );

      for (var index = 0; index < preview.exercises.length; index++) {
        final item = preview.exercises[index];
        final routineExercise = item.routineExercise.routineExercise;
        final sessionExerciseId = await db
            .into(db.sessionExercises)
            .insert(
              SessionExercisesCompanion.insert(
                sessionId: sessionId,
                exerciseId: item.routineExercise.exercise.id,
                position: Value(index),
                plannedSets: Value(routineExercise.sets),
                repMin: Value(routineExercise.repMin),
                repMax: Value(routineExercise.repMax),
                restSeconds: Value(routineExercise.effectiveRestSeconds),
                routineExerciseId: Value(routineExercise.id),
                equipment: Value(item.routineExercise.exercise.equipment.name),
                rirTarget: Value(
                  item.nextRirs.isEmpty ? 2 : item.nextRirs.first,
                ),
                whyJson: Value(item.whyJson),
                supersetGroup: Value(routineExercise.supersetGroup),
                metricType: Value(item.routineExercise.exercise.metricType),
              ),
            );

        final workingSetIds = <int>[];
        for (var setIndex = 0; setIndex < routineExercise.sets; setIndex++) {
          final reps = item.nextReps[setIndex];
          final rir = item.nextRirs.isEmpty
              ? 2
              : item.nextRirs[setIndex < item.nextRirs.length
                    ? setIndex
                    : item.nextRirs.length - 1];
          final insertedId = await db
              .into(db.setLogs)
              .insert(
                SetLogsCompanion.insert(
                  sessionExerciseId: sessionExerciseId,
                  setNumber: setIndex + 1,
                  targetWeight: Value(item.nextWeight),
                  targetReps: reps,
                  targetRir: Value(rir),
                  originalTargetReps: Value(reps),
                  originalTargetRir: Value(rir),
                ),
              );
          workingSetIds.add(insertedId);
        }

        if (routineExercise.autoWarmups) {
          final weight = item.nextWeight;
          if (weight != null && weight > 0 && workingSetIds.isNotEmpty) {
            final firstWorkingRir = item.nextRirs.isEmpty
                ? 2
                : item.nextRirs.first;
            final inventory = await getInventory();
            final ramp = _warmupRamp(
              inventory: inventory,
              equipment: item.routineExercise.exercise.equipment,
              weight: weight,
              firstWorkingRir: firstWorkingRir,
            );
            final k = ramp.pairs.length;
            if (k > 0) {
              for (var i = 0; i < workingSetIds.length; i++) {
                await (db.update(db.setLogs)
                      ..where((table) => table.id.equals(workingSetIds[i])))
                    .write(SetLogsCompanion(setNumber: Value(i + 1 + k)));
              }
              for (var i = 0; i < k; i++) {
                await db
                    .into(db.setLogs)
                    .insert(
                      SetLogsCompanion.insert(
                        sessionExerciseId: sessionExerciseId,
                        setNumber: i + 1,
                        targetWeight: Value(ramp.pairs[i].$1),
                        targetReps: ramp.pairs[i].$2,
                        targetRir: Value(ramp.targetRir),
                        originalTargetReps: Value(ramp.pairs[i].$2),
                        originalTargetRir: Value(ramp.targetRir),
                        isWarmup: const Value(true),
                        setType: const Value('warmup'),
                      ),
                    );
              }
            }
          }
        }
      }

      return sessionId;
    });
  }

  Future<void> updateSet(
    int setId, {
    required double? actualWeight,
    required int? actualReps,
    required int? actualRir,
    required bool completed,
    double? targetWeight,
    int? targetReps,
    int? targetRir,
    int? originalTargetReps,
    int? originalTargetRir,
    String? setType,
    double? leftWeight,
    double? rightWeight,
    bool clearSideWeights = false,
  }) async {
    final existing = await (db.select(
      db.setLogs,
    )..where((table) => table.id.equals(setId))).getSingleOrNull();
    if (existing == null) return;
    final now = DateTime.now();
    // Keep the original completion timestamp when an already-logged set is
    // edited; only stamp a time when the set transitions to completed.
    final DateTime? completedAt = !completed
        ? null
        : (existing.completed && existing.completedAt != null
              ? existing.completedAt
              : now);
    await (db.update(
      db.setLogs,
    )..where((table) => table.id.equals(setId))).write(
      SetLogsCompanion(
        actualWeight: Value(actualWeight),
        actualReps: Value(actualReps),
        actualRir: Value(actualRir),
        targetWeight: targetWeight == null
            ? const Value.absent()
            : Value(targetWeight),
        targetReps: targetReps == null
            ? const Value.absent()
            : Value(targetReps),
        targetRir: targetRir == null ? const Value.absent() : Value(targetRir),
        originalTargetReps: originalTargetReps == null
            ? const Value.absent()
            : Value(originalTargetReps),
        originalTargetRir: originalTargetRir == null
            ? const Value.absent()
            : Value(originalTargetRir),
        completed: Value(completed),
        completedAt: Value<DateTime?>(completedAt),
        setType: setType == null ? const Value.absent() : Value(setType),
        isWarmup: setType == null
            ? const Value.absent()
            : Value(setType == 'warmup'),
        leftWeight: clearSideWeights
            ? const Value(null)
            : (leftWeight == null ? const Value.absent() : Value(leftWeight)),
        rightWeight: clearSideWeights
            ? const Value(null)
            : (rightWeight == null ? const Value.absent() : Value(rightWeight)),
      ),
    );
    if (setType != null) {
      // Keep warm-up sets numbered 1..k below the working block k+1..n so
      // retyping a set never leaves gaps in working-set numbering.
      final all =
          await (db.select(db.setLogs)
                ..where(
                  (table) => table.sessionExerciseId.equals(
                    existing.sessionExerciseId,
                  ),
                )
                ..orderBy([
                  (table) => OrderingTerm.asc(table.setNumber),
                  (table) => OrderingTerm.asc(table.id),
                ]))
              .get();
      final ordered = [
        ...all.where((row) => row.isWarmup),
        ...all.where((row) => !row.isWarmup),
      ];
      for (var index = 0; index < ordered.length; index++) {
        final row = ordered[index];
        if (row.setNumber == index + 1) continue;
        await (db.update(db.setLogs)..where((table) => table.id.equals(row.id)))
            .write(SetLogsCompanion(setNumber: Value(index + 1)));
      }
    }
  }

  ({List<(double, int)> pairs, int targetRir}) _warmupRamp({
    required EquipmentInventory inventory,
    required EquipmentType equipment,
    required double weight,
    required int firstWorkingRir,
  }) {
    final targetRir = (firstWorkingRir + 2).clamp(0, 6).toInt();
    if (weight <= 0) return (pairs: const [], targetRir: targetRir);
    final ladder = inventory.ladderFor(equipment);
    const fractions = [0.4, 0.6, 0.8];
    const reps = [8, 5, 3];
    final pairs = <(double, int)>[];
    for (var i = 0; i < fractions.length; i++) {
      final normalized = ladder.normalizeLoad(weight * fractions[i]);
      if (normalized == null || normalized <= 0) continue;
      if (pairs.isNotEmpty && pairs.last.$1 == normalized) continue;
      pairs.add((normalized, reps[i]));
    }
    return (pairs: pairs, targetRir: targetRir);
  }

  /// Inserts a 40%/60%/80% warmup ramp before the working sets of
  /// [sessionExerciseId]. Idempotent (no-op when a warmup already exists),
  /// and a no-op without a positive working target weight.
  Future<void> addWarmupRamp(int sessionExerciseId) async {
    final inventory = await getInventory();
    await db.transaction(() async {
      final sessionExercise =
          await (db.select(db.sessionExercises)
                ..where((table) => table.id.equals(sessionExerciseId)))
              .getSingleOrNull();
      if (sessionExercise == null) return;
      final setRows =
          await (db.select(db.setLogs)
                ..where(
                  (table) => table.sessionExerciseId.equals(sessionExerciseId),
                )
                ..orderBy([(table) => OrderingTerm.asc(table.setNumber)]))
              .get();
      if (setRows.any((row) => row.isWarmup)) return;
      final workingRows = setRows.where((row) => !row.isWarmup).toList();
      final firstWorking = workingRows.isEmpty ? null : workingRows.first;
      final weight = firstWorking?.targetWeight;
      if (firstWorking == null || weight == null || weight <= 0) return;

      final ramp = _warmupRamp(
        inventory: inventory,
        equipment: EquipmentType.fromName(sessionExercise.equipment),
        weight: weight,
        firstWorkingRir: firstWorking.targetRir,
      );
      final k = ramp.pairs.length;
      if (k == 0) return;

      final targetRir = ramp.targetRir;
      for (final row in setRows) {
        await (db.update(db.setLogs)..where((table) => table.id.equals(row.id)))
            .write(SetLogsCompanion(setNumber: Value(row.setNumber + k)));
      }
      for (var i = 0; i < k; i++) {
        await db
            .into(db.setLogs)
            .insert(
              SetLogsCompanion.insert(
                sessionExerciseId: sessionExerciseId,
                setNumber: i + 1,
                targetWeight: Value(ramp.pairs[i].$1),
                targetReps: ramp.pairs[i].$2,
                targetRir: Value(targetRir),
                originalTargetReps: Value(ramp.pairs[i].$2),
                originalTargetRir: Value(targetRir),
                isWarmup: const Value(true),
                setType: const Value('warmup'),
              ),
            );
      }
    });
  }

  /// Smart replacement candidates for a mid-workout swap, ranked by same
  /// muscle group, similar movement profile, existing history or starting
  /// weight, equipment actually owned, and routine use. Each suggestion
  /// carries the reasons it ranked there so the picker can show them.
  Future<List<ReplacementSuggestion>> getReplacementSuggestions(
    int currentExerciseId, {
    Set<int> excludeExerciseIds = const {},
    int limit = 5,
    Map<String, int> sessionSetsByMuscle = const {},
  }) async {
    final current = await getExercise(currentExerciseId);
    if (current == null) return const [];
    final inventory = await getInventory();
    final candidates = await getExercises();
    final progressRows = await db.select(db.exerciseProgressRows).get();
    final progressByExercise = {
      for (final row in progressRows) row.exerciseId: _mapProgress(row),
    };
    final sessionCountQuery = db.selectOnly(db.sessionExercises)
      ..addColumns([
        db.sessionExercises.exerciseId,
        db.sessionExercises.id.count(),
      ])
      ..groupBy([db.sessionExercises.exerciseId]);
    final sessionCounts = <int, int>{
      for (final row in await sessionCountQuery.get())
        row.read(db.sessionExercises.exerciseId)!: row.read(
          db.sessionExercises.id.count(),
        )!,
    };
    final routineQuery = db.selectOnly(db.routineExercises, distinct: true)
      ..addColumns([db.routineExercises.exerciseId]);
    final inRoutine = <int>{
      for (final row in await routineQuery.get())
        row.read(db.routineExercises.exerciseId)!,
    };
    final currentProfile = ExerciseProfile.forExercise(current);

    // Most recent completed session per exercise, for recency scoring.
    final recentQuery = db.selectOnly(db.sessionExercises)
      ..addColumns([
        db.sessionExercises.exerciseId,
        db.workoutSessions.completedAt.max(),
      ])
      ..join([
        innerJoin(
          db.workoutSessions,
          db.workoutSessions.id.equalsExp(db.sessionExercises.sessionId),
        ),
      ])
      ..where(db.workoutSessions.completedAt.isNotNull())
      ..groupBy([db.sessionExercises.exerciseId]);
    final lastTrainedByExercise = <int, DateTime>{};
    for (final row in await recentQuery.get()) {
      final exerciseId = row.read(db.sessionExercises.exerciseId)!;
      final completedAt = row.read(db.workoutSessions.completedAt.max());
      if (completedAt != null) lastTrainedByExercise[exerciseId] = completedAt;
    }
    final now = DateTime.now();

    bool equipmentUsable(EquipmentType equipment) => switch (equipment) {
      EquipmentType.barbell => inventory.barbellLadder.maxLoad > 0,
      EquipmentType.dumbbell => inventory.dumbbells.isNotEmpty,
      _ => true,
    };

    String muscleFamily(String group) {
      final g = group.trim().toLowerCase();
      if (g.contains('quad') ||
          g.contains('hamstring') ||
          g.contains('glut') ||
          g.contains('calf') ||
          g.contains('adductor') ||
          g.contains('leg')) {
        return 'legs';
      }
      if (g.contains('rear') ||
          g.contains('back') ||
          g.contains('bicep') ||
          g.contains('trap') ||
          g.contains('lat')) {
        return 'pull';
      }
      if (g.contains('chest') ||
          g.contains('shoulder') ||
          g.contains('tricep') ||
          g.contains('delt')) {
        return 'push';
      }
      if (g.contains('core') || g.contains('ab')) return 'core';
      return g;
    }

    String patternFamily(MovementPattern pattern) => switch (pattern) {
      MovementPattern.squat || MovementPattern.hinge => 'lower',
      MovementPattern.horizontalPush || MovementPattern.verticalPush => 'push',
      MovementPattern.horizontalPull || MovementPattern.verticalPull => 'pull',
      _ => pattern.name,
    };

    double? estimatedE1rm(Exercise exercise, ExerciseProgress? progress) {
      final weight = progress?.nextWeight ?? exercise.startingWeight;
      if (weight == null || weight <= 0) return null;
      final reps = progress != null && progress.nextReps.isNotEmpty
          ? progress.nextReps.first
          : ((exercise.repMin + exercise.repMax) / 2).round();
      final rir = progress != null && progress.nextRirs.isNotEmpty
          ? progress.nextRirs.first
          : 3;
      final e1rm = rirAdjustedE1Rm(weight: weight, reps: reps, rir: rir);
      return e1rm > 0 ? e1rm : null;
    }

    final currentE1rm = estimatedE1rm(current, progressByExercise[current.id]);
    final currentFamily = muscleFamily(current.muscleGroup);
    final currentPatternFamily = patternFamily(currentProfile.pattern);

    final scored = <ReplacementSuggestion>[];
    for (final exercise in candidates) {
      if (exercise.id == current.id ||
          excludeExerciseIds.contains(exercise.id) ||
          exercise.archived) {
        continue;
      }
      var score = 0;
      final reasons = <String>[];
      final sameMuscle =
          exercise.muscleGroup.trim().toLowerCase() ==
          current.muscleGroup.trim().toLowerCase();
      if (sameMuscle) {
        score += 40;
        reasons.add('Same muscle');
      } else if (muscleFamily(exercise.muscleGroup) == currentFamily &&
          currentFamily.isNotEmpty) {
        score += 18;
        reasons.add('Close muscle group');
      }
      final profile = ExerciseProfile.forExercise(exercise);
      if (profile.pattern == currentProfile.pattern &&
          profile.pattern != MovementPattern.unknown) {
        score += 15;
        reasons.add('Similar movement');
      } else if (patternFamily(profile.pattern) == currentPatternFamily &&
          profile.pattern != MovementPattern.unknown) {
        score += 8;
      } else if (profile.compound == currentProfile.compound &&
          profile.unilateral == currentProfile.unilateral) {
        score += 5;
      }
      final progress = progressByExercise[exercise.id];
      if (progress != null) {
        score += 25;
        reasons.add('You have history');
      } else if ((sessionCounts[exercise.id] ?? 0) > 0) {
        score += 15;
        reasons.add('Logged before');
      }
      if (exercise.startingWeight != null) {
        score += 10;
        reasons.add('Starting weight set');
      }
      if (equipmentUsable(exercise.equipment)) {
        score += 10;
        reasons.add('Your equipment');
      } else {
        score -= 20;
      }
      if (exercise.equipment == current.equipment) score += 5;
      if (inRoutine.contains(exercise.id)) {
        score += 5;
      }
      // Stimulus equivalence: candidates whose estimated strength signal
      // is close to the exercise being replaced need the least guessing.
      final candidateE1rm = estimatedE1rm(exercise, progress);
      if (currentE1rm != null && candidateE1rm != null) {
        final ratio = candidateE1rm / currentE1rm;
        if (ratio >= 0.8 && ratio <= 1.25) {
          score += 15;
          reasons.add('Similar load');
        } else if (ratio >= 0.65 && ratio <= 1.5) {
          score += 8;
        } else if (ratio < 0.5 || ratio > 2) {
          score -= 10;
        }
      }
      // Recency: something trained in the last month needs no re-learning.
      final lastTrained = lastTrainedByExercise[exercise.id];
      if (lastTrained != null) {
        final days = now.difference(lastTrained).inDays;
        if (days <= 30) {
          score += days <= 7 ? 15 : 10;
          if (reasons.length < 4) reasons.add('Trained recently');
        }
      }
      // Rep-range overlap keeps the stimulus in the same zone.
      final overlap =
          math.min(exercise.repMax, current.repMax) -
          math.max(exercise.repMin, current.repMin) +
          1;
      if (overlap >= 3) score += 8;
      // Fatigued-muscle penalty: if today's other exercises already hammer
      // this muscle, prefer something fresher (but never penalize filling
      // the exact slot being replaced).
      if (!sameMuscle &&
          (sessionSetsByMuscle[exercise.muscleGroup] ?? 0) >= 6) {
        score -= 10;
      }
      // The candidate's own next target, shown in the picker.
      double? targetWeight;
      int? targetReps;
      int? targetRir;
      if (progress?.nextWeight != null) {
        targetWeight = progress!.nextWeight;
        targetReps = progress.nextReps.isEmpty ? null : progress.nextReps.first;
        targetRir = progress.nextRirs.isEmpty ? null : progress.nextRirs.first;
      } else if (exercise.startingWeight != null) {
        targetWeight = exercise.startingWeight;
        targetReps = ((exercise.repMin + exercise.repMax) / 2).round();
        targetRir = 3;
      }
      scored.add(
        ReplacementSuggestion(
          exercise: exercise,
          score: score,
          reasons: reasons.length > 5 ? reasons.take(5).toList() : reasons,
          targetWeight: targetWeight,
          targetReps: targetReps,
          targetRir: targetRir,
        ),
      );
    }
    scored.sort((a, b) {
      final byScore = b.score.compareTo(a.score);
      return byScore != 0
          ? byScore
          : a.exercise.name.compareTo(b.exercise.name);
    });
    return scored.take(limit).toList();
  }

  /// Replaces an unstarted exercise in an open workout with another library
  /// exercise. Set count, rest and superset pairing carry over; load, reps
  /// and RIR come from the replacement's own progression preview (falling
  /// back to the old targets snapped to the new ladder). Throws [StateError]
  /// with a user-facing message when replacement is not allowed.
  Future<void> replaceSessionExercise(
    int sessionExerciseId,
    int newExerciseId,
  ) async {
    final sessionExercise = await (db.select(
      db.sessionExercises,
    )..where((table) => table.id.equals(sessionExerciseId))).getSingleOrNull();
    if (sessionExercise == null) {
      throw StateError('Exercise not found in this workout.');
    }
    if (sessionExercise.exerciseId == newExerciseId) return;
    final session = await getSession(sessionExercise.sessionId);
    if (session == null || session.isFinished) {
      throw StateError('This workout is already finished.');
    }
    final replacement = await getExercise(newExerciseId);
    if (replacement == null) {
      throw StateError('Replacement exercise not found.');
    }
    if (replacement.archived) {
      throw StateError('That exercise is archived.');
    }
    final oldSets =
        await (db.select(db.setLogs)
              ..where(
                (table) => table.sessionExerciseId.equals(sessionExerciseId),
              )
              ..orderBy([(table) => OrderingTerm.asc(table.setNumber)]))
            .get();
    if (oldSets.any((set) => set.completed)) {
      throw StateError(
        'Sets are already logged for this exercise. Pick an exercise '
        'you have not started yet.',
      );
    }

    final preview = await getEffectiveTarget(newExerciseId);
    final inventory = await getInventory();
    final ladder = inventory.ladderFor(replacement.equipment);
    final plannedSets = sessionExercise.plannedSets;
    final hadWarmups = oldSets.any((set) => set.isWarmup);
    final workingOld = oldSets.where((set) => !set.isWarmup).toList();
    int? replacementRoutineExerciseId;
    if (session.routineId != null) {
      final routineExercise =
          await (db.select(db.routineExercises)..where(
                (table) =>
                    table.routineId.equals(session.routineId!) &
                    table.exerciseId.equals(newExerciseId),
              ))
              .getSingleOrNull();
      replacementRoutineExerciseId = routineExercise?.id;
    }

    await db.transaction(() async {
      await (db.update(
        db.sessionExercises,
      )..where((table) => table.id.equals(sessionExerciseId))).write(
        SessionExercisesCompanion(
          exerciseId: Value(newExerciseId),
          equipment: Value(replacement.equipment.name),
          metricType: Value(replacement.metricType),
          repMin: Value(replacement.repMin),
          repMax: Value(replacement.repMax),
          rirTarget: Value(
            preview == null || preview.nextRirs.isEmpty
                ? 2
                : preview.nextRirs.first,
          ),
          whyJson: Value(preview?.whyJson),
          routineExerciseId: Value(replacementRoutineExerciseId),
        ),
      );
      await (db.delete(db.setLogs)..where(
            (table) => table.sessionExerciseId.equals(sessionExerciseId),
          ))
          .go();
      final workingIds = <int>[];
      double? firstWeight;
      var firstRir = 2;
      for (var i = 0; i < plannedSets; i++) {
        final old = i < workingOld.length
            ? workingOld[i]
            : (workingOld.isEmpty ? null : workingOld.last);
        double? weight;
        if (preview?.nextWeight != null) {
          weight = preview!.nextWeight;
        } else if (old?.targetWeight != null) {
          weight = ladder.normalizeLoad(old!.targetWeight!) ?? old.targetWeight;
        }
        final reps = preview != null && i < preview.nextReps.length
            ? preview.nextReps[i]
            : (old?.targetReps ?? replacement.repMin);
        final rir = preview != null && i < preview.nextRirs.length
            ? preview.nextRirs[i]
            : (old?.targetRir ?? 2);
        if (i == 0) {
          firstWeight = weight;
          firstRir = rir;
        }
        final insertedId = await db
            .into(db.setLogs)
            .insert(
              SetLogsCompanion.insert(
                sessionExerciseId: sessionExerciseId,
                setNumber: i + 1,
                targetWeight: Value(weight),
                targetReps: reps,
                targetRir: Value(rir),
                originalTargetReps: Value(reps),
                originalTargetRir: Value(rir),
              ),
            );
        workingIds.add(insertedId);
      }
      if (hadWarmups &&
          firstWeight != null &&
          firstWeight > 0 &&
          workingIds.isNotEmpty) {
        final ramp = _warmupRamp(
          inventory: inventory,
          equipment: replacement.equipment,
          weight: firstWeight,
          firstWorkingRir: firstRir,
        );
        final k = ramp.pairs.length;
        if (k > 0) {
          for (var i = 0; i < workingIds.length; i++) {
            await (db.update(db.setLogs)
                  ..where((table) => table.id.equals(workingIds[i])))
                .write(SetLogsCompanion(setNumber: Value(i + 1 + k)));
          }
          for (var i = 0; i < k; i++) {
            await db
                .into(db.setLogs)
                .insert(
                  SetLogsCompanion.insert(
                    sessionExerciseId: sessionExerciseId,
                    setNumber: i + 1,
                    targetWeight: Value(ramp.pairs[i].$1),
                    targetReps: ramp.pairs[i].$2,
                    targetRir: Value(ramp.targetRir),
                    originalTargetReps: Value(ramp.pairs[i].$2),
                    originalTargetRir: Value(ramp.targetRir),
                    isWarmup: const Value(true),
                    setType: const Value('warmup'),
                  ),
                );
          }
        }
      }
    });
  }

  Future<void> finishWorkout(int sessionId) async {
    await db.transaction(() async {
      final session = await getSession(sessionId);
      if (session == null || session.isFinished) return;

      TrainingBlock? block;
      if (session.blockId != null) {
        block = await getBlock(session.blockId!);
      }
      block ??= await getActiveBlock();
      BlockContext? blockContext;
      if (block != null) {
        final week = session.blockWeek ?? block.weekFor(session.startedAt);
        blockContext = block.contextFor(week);
      }

      final sessionExercises =
          await (db.select(db.sessionExercises)
                ..where((table) => table.sessionId.equals(sessionId))
                ..orderBy([(table) => OrderingTerm.asc(table.position)]))
              .get();

      final sessionExerciseIds = [
        for (final row in sessionExercises) row.exerciseId,
      ];
      final progressRows = sessionExerciseIds.isEmpty
          ? const <ExerciseProgressRow>[]
          : await (db.select(db.exerciseProgressRows)
                  ..where((table) => table.exerciseId.isIn(sessionExerciseIds)))
                .get();
      final progressByExercise = {
        for (final row in progressRows) row.exerciseId: _mapProgress(row),
      };
      final engine = AutoProgressionEngine(await getInventory());

      for (final sessionExercise in sessionExercises) {
        final exercise = await getExercise(sessionExercise.exerciseId);
        if (exercise == null ||
            exercise.equipment !=
                EquipmentType.fromName(sessionExercise.equipment)) {
          continue;
        }
        final setRows =
            await (db.select(db.setLogs)
                  ..where(
                    (table) =>
                        table.sessionExerciseId.equals(sessionExercise.id),
                  )
                  ..orderBy([(table) => OrderingTerm.asc(table.setNumber)]))
                .get();
        final sets = setRows.map(_mapSetLog).toList();
        // An exercise the lifter skipped (zero completed working sets) must
        // not overwrite its existing progression, re-entry, or cooldown state.
        final hasCompletedWorkingSet = sets.any(
          (set) => set.completed && !set.isWarmup,
        );
        if (!hasCompletedWorkingSet) continue;
        final exerciseRow = await (db.select(
          db.exercises,
        )..where((table) => table.id.equals(exercise.id))).getSingleOrNull();
        final resetAt = exerciseRow?.progressionResetAt;
        // A session that was already in progress when progression was reset
        // must not write a new progress row on finish. Otherwise resetting
        // before the first set is logged is silently undone.
        if (resetAt != null && !session.startedAt.isAfter(resetAt)) {
          continue;
        }
        if (resetAt != null &&
            sets.any(
              (set) =>
                  set.completed &&
                  set.completedAt != null &&
                  !set.completedAt!.isAfter(resetAt),
            )) {
          continue;
        }
        final progress = progressByExercise[exercise.id];
        final history = await getPerformanceHistory(exercise.id);
        final lastCompleted = await getLastCompletedSessionDate(
          exercise.id,
          before: session.startedAt,
        );
        final daysSince = lastCompleted == null
            ? 0
            : wallClockDaysBetween(session.startedAt, lastCompleted);
        final currentReentrySessions = progress?.reentrySessionsRemaining ?? 0;
        // Re-entry has two triggers with different bookkeeping:
        // - by date: 8+ days since the last completed session. This session
        //   is the first re-entry session; finishing it graded arms the
        //   counter so exactly one more counter-driven session follows.
        // - by counter: a previous date-triggered session armed the counter.
        final reentryByCounter = currentReentrySessions > 0;
        final reentryByDate = lastCompleted != null && daysSince >= 8;
        final reentryMode = reentryByCounter || reentryByDate;

        final outcome = engine.nextPrescription(
          equipment: EquipmentType.fromName(sessionExercise.equipment),
          plannedSets: sets.where((set) => !set.isWarmup).length,
          repMin: sessionExercise.repMin,
          repMax: sessionExercise.repMax,
          previousWeight: sets
              .where((set) => !set.isWarmup)
              .map((set) => set.targetWeight)
              .firstWhere((weight) => weight != null, orElse: () => null),
          previousTargetReps: sets.map((set) => set.targetReps).toList(),
          previousTargetRirs: sets.map((set) => set.targetRir).toList(),
          lastSets: sets,
          failureCount: progress?.failureCount ?? 0,
          effortPhase: progress?.effortPhase ?? 0,
          history: history,
          profile: ExerciseProfile.fromName(
            name: exercise.name,
            equipment: EquipmentType.fromName(sessionExercise.equipment),
            muscleGroup: exercise.muscleGroup,
            profileKind: exercise.profileKind,
          ),
          block: blockContext,
          deloadCooldown: progress?.deloadCooldown ?? 0,
          reentryMode: reentryMode,
        );

        final currentCooldown = progress?.deloadCooldown ?? 0;
        final isRepeatHold =
            outcome.action == AutoAction.repeatIncomplete ||
            outcome.action == AutoAction.repeatMissingData ||
            outcome.action == AutoAction.repeatMixedWeights;
        // Ungraded (repeat) sessions do not consume re-entry: preserve the
        // counter, and if re-entry was date-triggered, arm one session so
        // the next graded session still counts as the second re-entry
        // session (the finished-but-incomplete workout updates the
        // last-completed date, so the date trigger alone would not refire).
        // A graded date-triggered session arms 1; a graded counter-driven
        // session decrements toward 0. Outside re-entry the counter is 0.
        final int nextReentrySessions;
        if (isRepeatHold) {
          nextReentrySessions = reentryMode
              ? math.max(currentReentrySessions, 1)
              : currentReentrySessions;
        } else if (reentryByCounter) {
          nextReentrySessions = currentReentrySessions - 1;
        } else if (reentryByDate) {
          nextReentrySessions = 1;
        } else {
          nextReentrySessions = 0;
        }
        final int nextCooldown;
        if (outcome.action == AutoAction.deload) {
          nextCooldown = 1;
        } else if (outcome.action == AutoAction.plannedDeload) {
          nextCooldown = 0;
        } else if (isRepeatHold) {
          nextCooldown = blockContext?.isDeload == true ? 0 : currentCooldown;
        } else {
          nextCooldown = currentCooldown > 0 ? currentCooldown - 1 : 0;
        }

        final updatedAt = DateTime.now();
        final encodedWhy = outcome.explanation.encode();
        await db
            .into(db.exerciseProgressRows)
            .insertOnConflictUpdate(
              ExerciseProgressRowsCompanion.insert(
                exerciseId: Value(exercise.id),
                nextWeight: Value(outcome.nextWeight),
                nextRepsJson: Value(jsonEncode(outcome.nextReps)),
                nextRirJson: Value(jsonEncode(outcome.nextRirs)),
                failureCount: Value(outcome.failureCount),
                atMaxLoad: Value(outcome.atMaxLoad),
                effortPhase: Value(outcome.effortPhase),
                deloadCooldown: Value(nextCooldown),
                reentrySessionsRemaining: Value(nextReentrySessions),
                rirOverride: Value<int?>(outcome.rirOverride),
                whyJson: Value(encodedWhy),
                updatedAt: updatedAt,
              ),
            );
        // Duplicate exercise rows in one session must chain off the latest
        // progress rather than the stale pre-loop snapshot.
        progressByExercise[exercise.id] = ExerciseProgress(
          exerciseId: exercise.id,
          nextWeight: outcome.nextWeight,
          nextReps: outcome.nextReps,
          nextRirs: outcome.nextRirs,
          failureCount: outcome.failureCount,
          atMaxLoad: outcome.atMaxLoad,
          effortPhase: outcome.effortPhase,
          deloadCooldown: nextCooldown,
          reentrySessionsRemaining: nextReentrySessions,
          rirOverride: outcome.rirOverride,
          whyJson: encodedWhy,
          updatedAt: updatedAt,
        );
      }

      await (db.update(db.workoutSessions)
            ..where((table) => table.id.equals(sessionId)))
          .write(WorkoutSessionsCompanion(completedAt: Value(DateTime.now())));
    });
  }

  Future<void> discardWorkout(int sessionId) async {
    await db.transaction(() async {
      final sessionExercises = await (db.select(
        db.sessionExercises,
      )..where((table) => table.sessionId.equals(sessionId))).get();
      final ids = sessionExercises.map((row) => row.id).toList();
      if (ids.isNotEmpty) {
        await (db.delete(
          db.setLogs,
        )..where((table) => table.sessionExerciseId.isIn(ids))).go();
      }
      await (db.delete(
        db.sessionExercises,
      )..where((table) => table.sessionId.equals(sessionId))).go();
      await (db.delete(
        db.workoutSessions,
      )..where((table) => table.id.equals(sessionId))).go();
    });
  }

  Future<List<SessionExerciseView>> getSessionExercises(int sessionId) async {
    final query =
        db.select(db.sessionExercises).join([
            innerJoin(
              db.exercises,
              db.exercises.id.equalsExp(db.sessionExercises.exerciseId),
            ),
          ])
          ..where(db.sessionExercises.sessionId.equals(sessionId))
          ..orderBy([OrderingTerm.asc(db.sessionExercises.position)]);
    final rows = await query.get();
    final result = <SessionExerciseView>[];

    for (final row in rows) {
      final sessionExercise = row.readTable(db.sessionExercises);
      final exercise = row.readTable(db.exercises);
      final setRows =
          await (db.select(db.setLogs)
                ..where(
                  (table) => table.sessionExerciseId.equals(sessionExercise.id),
                )
                ..orderBy([(table) => OrderingTerm.asc(table.setNumber)]))
              .get();
      result.add(
        SessionExerciseView(
          sessionExercise: _mapSessionExercise(sessionExercise),
          exercise: _mapExercise(exercise),
          sets: setRows.map(_mapSetLog).toList(),
        ),
      );
    }
    return result;
  }

  Future<SessionDetail> getSessionDetail(int sessionId) async {
    final session = await getSession(sessionId);
    if (session == null) throw StateError('Session not found');
    String? routineName = session.routineName;
    if (session.routineId != null) {
      final routine = await getRoutine(session.routineId!);
      routineName = routine?.name ?? routineName;
    }
    final exercises = await getSessionExercises(sessionId);
    final block = session.blockId == null
        ? null
        : await getBlock(session.blockId!);
    BlockContext? blockContext;
    if (block != null) {
      final week = session.blockWeek ?? block.weekFor(session.startedAt);
      blockContext = block.contextFor(week, isPaused: false);
    }
    return SessionDetail(
      session: session,
      routineName: routineName,
      block: blockContext,
      exercises: exercises,
    );
  }

  /// Latest completed session that has at least one completed non-warm-up
  /// working set for [exerciseId], with matching equipment.
  Future<DateTime?> getLastCompletedSessionDate(
    int exerciseId, {
    DateTime? before,
  }) async {
    final exercise = await getExercise(exerciseId);
    if (exercise == null) return null;
    final query =
        db.select(db.setLogs).join([
            innerJoin(
              db.sessionExercises,
              db.sessionExercises.id.equalsExp(db.setLogs.sessionExerciseId),
            ),
            innerJoin(
              db.workoutSessions,
              db.workoutSessions.id.equalsExp(db.sessionExercises.sessionId),
            ),
          ])
          ..where(
            db.sessionExercises.exerciseId.equals(exerciseId) &
                db.setLogs.completed.equals(true) &
                db.setLogs.isWarmup.equals(false) &
                db.workoutSessions.completedAt.isNotNull(),
          )
          ..orderBy([OrderingTerm.desc(db.workoutSessions.completedAt)]);
    final rows = await query.get();
    for (final row in rows) {
      final sessionExercise = row.readTable(db.sessionExercises);
      if (EquipmentType.fromName(sessionExercise.equipment) !=
          exercise.equipment) {
        continue;
      }
      final completedAt = row.readTable(db.workoutSessions).completedAt;
      if (completedAt == null) continue;
      if (before != null && !completedAt.isBefore(before)) continue;
      return completedAt;
    }
    return null;
  }

  /// The next instant any exercise can enter date-based re-entry mode.
  ///
  /// Uses one grouped database query rather than reading each exercise's
  /// history separately. The app clock uses this to schedule a single refresh
  /// at the threshold instead of polling every minute.
  Future<DateTime?> getNextReentryBoundary({DateTime? now}) async {
    final at = now ?? DateTime.now();
    final latestCompletedAt = db.workoutSessions.completedAt.max();
    final query =
        db.selectOnly(db.setLogs).join([
            innerJoin(
              db.sessionExercises,
              db.sessionExercises.id.equalsExp(db.setLogs.sessionExerciseId),
            ),
            innerJoin(
              db.workoutSessions,
              db.workoutSessions.id.equalsExp(db.sessionExercises.sessionId),
            ),
          ])
          ..addColumns([db.sessionExercises.exerciseId, latestCompletedAt])
          ..where(
            db.setLogs.completed.equals(true) &
                db.setLogs.isWarmup.equals(false) &
                db.workoutSessions.completedAt.isNotNull(),
          )
          ..groupBy([db.sessionExercises.exerciseId]);

    DateTime? next;
    for (final row in await query.get()) {
      final completedAt = row.read(latestCompletedAt);
      if (completedAt == null) continue;
      final boundary = wallClockAddDays(completedAt, 8);
      if (boundary.isAfter(at) && (next == null || boundary.isBefore(next))) {
        next = boundary;
      }
    }
    return next;
  }

  Future<List<SetLog>> getLastCompletedSets(int exerciseId) async {
    final exercise = await getExercise(exerciseId);
    if (exercise == null) return const [];
    final query =
        db.select(db.setLogs).join([
            innerJoin(
              db.sessionExercises,
              db.sessionExercises.id.equalsExp(db.setLogs.sessionExerciseId),
            ),
            innerJoin(
              db.workoutSessions,
              db.workoutSessions.id.equalsExp(db.sessionExercises.sessionId),
            ),
          ])
          ..where(
            db.sessionExercises.exerciseId.equals(exerciseId) &
                db.setLogs.completed.equals(true) &
                db.setLogs.isWarmup.equals(false) &
                db.workoutSessions.completedAt.isNotNull(),
          )
          ..orderBy([
            OrderingTerm.desc(db.workoutSessions.completedAt),
            OrderingTerm.asc(db.setLogs.setNumber),
          ]);
    final rows = await query.get();
    int? latestExerciseId;
    for (final row in rows) {
      final sessionExercise = row.readTable(db.sessionExercises);
      if (EquipmentType.fromName(sessionExercise.equipment) !=
          exercise.equipment) {
        continue;
      }
      latestExerciseId = sessionExercise.id;
      break;
    }
    if (latestExerciseId == null) return const [];
    final latestId = latestExerciseId;
    final setRows =
        await (db.select(db.setLogs)
              ..where(
                (table) =>
                    table.sessionExerciseId.equals(latestId) &
                    table.completed.equals(true) &
                    table.isWarmup.equals(false),
              )
              ..orderBy([(table) => OrderingTerm.asc(table.setNumber)]))
            .get();
    return setRows.map(_mapSetLog).toList();
  }

  /// Every completed session's (id, date), newest first, for calendar grids.
  Future<List<WorkoutDateEntry>> getWorkoutDateIndex() async {
    final rows =
        await (db.select(db.workoutSessions)
              ..where((table) => table.completedAt.isNotNull())
              ..orderBy([(table) => OrderingTerm.desc(table.completedAt)]))
            .get();
    return rows
        .map(
          (row) => WorkoutDateEntry(sessionId: row.id, date: row.completedAt!),
        )
        .toList();
  }

  Future<List<WorkoutSummary>> getRecentWorkouts({
    int limit = 60,
    DateTime? before,
    DateTime? since,
  }) {
    return traceAsync(
      'database.getRecentWorkouts',
      () => _getRecentWorkouts(limit: limit, before: before, since: since),
    );
  }

  Future<List<WorkoutSummary>> _getRecentWorkouts({
    required int limit,
    DateTime? before,
    DateTime? since,
  }) async {
    final query = db.select(db.workoutSessions)
      ..where((table) => table.completedAt.isNotNull())
      ..orderBy([(table) => OrderingTerm.desc(table.completedAt)])
      ..limit(limit);
    if (before != null) {
      query.where(
        (table) => table.completedAt.isSmallerThan(Variable<DateTime>(before)),
      );
    }
    if (since != null) {
      query.where((table) => table.completedAt.isBiggerOrEqualValue(since));
    }
    final sessionRows = await query.get();
    if (sessionRows.isEmpty) return const [];

    // Batch the routine, exercise and set lookups instead of issuing per-row
    // queries for every session. On the History tab this was hundreds of
    // round trips before the first page could render.
    final sessionIds = sessionRows.map((row) => row.id).toList();
    final routineIds = sessionRows
        .map((row) => row.routineId)
        .whereType<int>()
        .toSet()
        .toList();
    final routineRows = routineIds.isEmpty
        ? <RoutineRow>[]
        : await (db.select(
            db.routines,
          )..where((table) => table.id.isIn(routineIds))).get();
    final routineNames = {for (final row in routineRows) row.id: row.name};

    final exerciseRows = await (db.select(
      db.sessionExercises,
    )..where((table) => table.sessionId.isIn(sessionIds))).get();
    final exerciseIds = exerciseRows.map((row) => row.id).toList();
    final setRows = exerciseIds.isEmpty
        ? <SetLogRow>[]
        : await (db.select(
            db.setLogs,
          )..where((table) => table.sessionExerciseId.isIn(exerciseIds))).get();

    final exercisesBySession = <int, List<SessionExerciseRow>>{};
    for (final row in exerciseRows) {
      exercisesBySession.putIfAbsent(row.sessionId, () => []).add(row);
    }
    final setsByExercise = <int, List<SetLogRow>>{};
    for (final row in setRows) {
      setsByExercise.putIfAbsent(row.sessionExerciseId, () => []).add(row);
    }

    final result = <WorkoutSummary>[];
    final bestE1RmByExercise = <int, double>{};
    // Sessions arrive newest-first; walk oldest-first so PR badges compare
    // each session against everything that came before it.
    for (final sessionRow in sessionRows.reversed) {
      final session = _mapSession(sessionRow);
      var setsDone = 0;
      var totalSets = 0;
      var volume = 0.0;
      var prCount = 0;
      for (final sessionExercise
          in exercisesBySession[session.id] ?? const <SessionExerciseRow>[]) {
        var sessionBest = 0.0;
        for (final set
            in setsByExercise[sessionExercise.id] ?? const <SetLogRow>[]) {
          if (set.isWarmup) continue;
          totalSets++;
          if (set.completed) {
            setsDone++;
            final weight = set.actualWeight ?? 0;
            final reps = set.actualReps ?? 0;
            volume += weight * reps;
            if (weight > 0 && reps > 0) {
              final e1rm = rirAdjustedE1Rm(
                weight: weight,
                reps: reps,
                rir: set.actualRir ?? set.targetRir,
              );
              if (e1rm > sessionBest) sessionBest = e1rm;
            }
          }
        }
        if (sessionBest > 0) {
          final previous = bestE1RmByExercise[sessionExercise.exerciseId] ?? 0;
          if (previous > 0 && sessionBest > previous) prCount++;
          if (sessionBest > previous) {
            bestE1RmByExercise[sessionExercise.exerciseId] = sessionBest;
          }
        }
      }
      final completedAt = session.completedAt ?? session.startedAt;
      result.add(
        WorkoutSummary(
          sessionId: session.id,
          date: completedAt,
          routineName:
              (session.routineId == null
                  ? null
                  : routineNames[session.routineId]) ??
              session.routineName,
          setsDone: setsDone,
          totalSets: totalSets,
          volume: volume,
          duration: completedAt.difference(session.startedAt),
          prCount: prCount,
        ),
      );
    }
    return result.reversed.toList();
  }

  /// Ids of the most recent sessions containing [exerciseId], newest first.
  /// Session ids are auto-increment, so descending id is chronological.
  Future<List<int>> _recentSessionIdsForExercise(
    int exerciseId,
    int limit,
  ) async {
    final query = db.selectOnly(db.sessionExercises, distinct: true)
      ..addColumns([db.sessionExercises.sessionId])
      ..where(db.sessionExercises.exerciseId.equals(exerciseId))
      ..orderBy([OrderingTerm.desc(db.sessionExercises.sessionId)])
      ..limit(limit);
    final rows = await query.get();
    return [for (final row in rows) row.read(db.sessionExercises.sessionId)!];
  }

  Future<List<ExerciseHistoryPoint>> getExerciseHistory(int exerciseId) async {
    final exercise = await getExercise(exerciseId);
    if (exercise == null) return const [];
    // Charts only need a bounded window; without this the join scans every
    // set ever logged for the exercise.
    final sessionIds = await _recentSessionIdsForExercise(exerciseId, 365);
    if (sessionIds.isEmpty) return const [];
    final query =
        db.select(db.setLogs).join([
          innerJoin(
            db.sessionExercises,
            db.sessionExercises.id.equalsExp(db.setLogs.sessionExerciseId),
          ),
          innerJoin(
            db.workoutSessions,
            db.workoutSessions.id.equalsExp(db.sessionExercises.sessionId),
          ),
        ])..where(
          db.sessionExercises.exerciseId.equals(exerciseId) &
              db.setLogs.completed.equals(true) &
              db.setLogs.isWarmup.equals(false) &
              db.workoutSessions.completedAt.isNotNull() &
              db.workoutSessions.id.isIn(sessionIds),
        );
    final rows = await query.get();
    final groups = <int, _HistoryGroup>{};

    for (final row in rows) {
      final set = row.readTable(db.setLogs);
      final session = row.readTable(db.workoutSessions);
      final sessionExercise = row.readTable(db.sessionExercises);
      if (EquipmentType.fromName(sessionExercise.equipment) !=
          exercise.equipment) {
        continue;
      }
      final weight = set.actualWeight;
      final reps = set.actualReps;
      final rir = set.actualRir;
      if (weight == null ||
          !weight.isFinite ||
          weight < 0 ||
          reps == null ||
          reps <= 0 ||
          rir == null) {
        continue;
      }
      final group = groups.putIfAbsent(
        session.id,
        () => _HistoryGroup(
          sessionId: session.id,
          date: session.completedAt ?? session.startedAt,
        ),
      );
      group.add(
        weight: weight,
        reps: reps,
        rir: rir,
        estimate1Rm: exercise.equipment != EquipmentType.bodyweight,
      );
    }

    final points = groups.values.map((group) => group.toPoint()).toList()
      ..sort((a, b) => a.date.compareTo(b.date));
    return points;
  }

  /// The RIR-adjusted strength trend inputs for the autoprogression engine.
  ///
  /// Reuses the completed set logs, so there is no duplicate performance table
  /// and no migration. Points are returned oldest first and capped to the most
  /// recent [limit] sessions.
  Future<List<PerformancePoint>> getPerformanceHistory(
    int exerciseId, {
    int limit = 8,
  }) async {
    final exercise = await getExercise(exerciseId);
    if (exercise == null || exercise.equipment == EquipmentType.bodyweight) {
      return const [];
    }
    final exerciseRow = await (db.select(
      db.exercises,
    )..where((table) => table.id.equals(exerciseId))).getSingleOrNull();
    final resetAt = exerciseRow?.progressionResetAt;
    final blocks = await db.select(db.trainingBlocks).get();
    final deloadSessions = <String>{
      for (final block in blocks)
        for (var week = 1; week <= block.lengthWeeks; week++)
          if (week == block.deloadWeek) '${block.id}:$week',
    };
    final sessionIds = await _recentSessionIdsForExercise(
      exerciseId,
      limit * 3,
    );
    if (sessionIds.isEmpty) return const [];
    final query =
        db.select(db.setLogs).join([
          innerJoin(
            db.sessionExercises,
            db.sessionExercises.id.equalsExp(db.setLogs.sessionExerciseId),
          ),
          innerJoin(
            db.workoutSessions,
            db.workoutSessions.id.equalsExp(db.sessionExercises.sessionId),
          ),
        ])..where(
          db.sessionExercises.exerciseId.equals(exerciseId) &
              db.setLogs.completed.equals(true) &
              db.setLogs.isWarmup.equals(false) &
              db.workoutSessions.completedAt.isNotNull() &
              db.workoutSessions.id.isIn(sessionIds),
        );
    final rows = await query.get();
    final groups = <int, _PerformanceGroup>{};

    for (final row in rows) {
      final set = row.readTable(db.setLogs);
      final session = row.readTable(db.workoutSessions);
      final sessionExercise = row.readTable(db.sessionExercises);
      if (EquipmentType.fromName(sessionExercise.equipment) !=
          exercise.equipment) {
        continue;
      }
      final weight = set.actualWeight;
      final reps = set.actualReps;
      final rir = set.actualRir;
      if (weight == null ||
          !weight.isFinite ||
          weight <= 0 ||
          reps == null ||
          reps <= 0 ||
          rir == null ||
          rir < 0 ||
          rir > AutoProgressionEngine.maxRir) {
        continue;
      }
      final date = session.completedAt ?? session.startedAt;
      // Sessions that began before the reset belong to the old progression,
      // even when they finish after it.
      if (resetAt != null && !session.startedAt.isAfter(resetAt)) continue;
      if (resetAt != null && !date.isAfter(resetAt)) continue;
      if (resetAt != null &&
          set.completedAt != null &&
          !set.completedAt!.isAfter(resetAt)) {
        continue;
      }
      final group = groups.putIfAbsent(
        sessionExercise.id,
        () => _PerformanceGroup(
          sessionExerciseId: sessionExercise.id,
          date: date,
          plannedSets: sessionExercise.plannedSets,
          blockId: session.blockId,
          blockWeek: session.blockWeek,
        ),
      );
      group.add(weight: weight, reps: reps, rir: rir, setNumber: set.setNumber);
    }

    final points =
        groups.values
            .where(
              (group) =>
                  group.isCompleteAndConsistent &&
                  !deloadSessions.contains(
                    '${group.blockId}:${group.blockWeek}',
                  ),
            )
            .map((group) => group.toPoint())
            .toList()
          ..sort((a, b) => a.date.compareTo(b.date));
    if (points.length > limit) {
      return points.sublist(points.length - limit);
    }
    return points;
  }

  Future<List<Exercise>> getExercisesWithHistory() async {
    // Distinct ids in SQL instead of joining and materialising every session
    // exercise row ever logged.
    final query = db.selectOnly(db.sessionExercises)
      ..addColumns([db.sessionExercises.exerciseId])
      ..join([
        innerJoin(
          db.workoutSessions,
          db.workoutSessions.id.equalsExp(db.sessionExercises.sessionId),
        ),
      ])
      ..where(db.workoutSessions.completedAt.isNotNull())
      ..groupBy([db.sessionExercises.exerciseId]);
    final ids = [
      for (final row in await query.get())
        row.read(db.sessionExercises.exerciseId)!,
    ];
    if (ids.isEmpty) return const [];
    final rows = await (db.select(
      db.exercises,
    )..where((table) => table.id.isIn(ids))).get();
    final result = rows.map(_mapExercise).toList()
      ..sort((a, b) => a.name.compareTo(b.name));
    return result;
  }

  Future<PersonalRecords> getPersonalRecords(int exerciseId) async {
    final points = await getExerciseHistory(exerciseId);
    var heaviest = 0.0;
    var mostReps = 0;
    var best1Rm = 0.0;
    var bestVolume = 0.0;
    for (final point in points) {
      heaviest = math.max(heaviest, point.topWeight);
      mostReps = math.max(mostReps, point.mostReps);
      best1Rm = math.max(best1Rm, point.estimated1Rm);
      bestVolume = math.max(bestVolume, point.volume);
    }
    return PersonalRecords(
      heaviestWeight: heaviest,
      mostReps: mostReps,
      bestEstimated1Rm: best1Rm,
      bestVolume: bestVolume,
    );
  }

  /// Best completed non-warmup set per exact rep count (1..15) for
  /// [exerciseId]: max actual weight, ties broken by max RIR-adjusted e1RM.
  Future<List<BestSetByReps>> getBestSetsByReps(int exerciseId) async {
    final exercise = await getExercise(exerciseId);
    if (exercise == null) return const [];
    final query =
        db.select(db.setLogs).join([
          innerJoin(
            db.sessionExercises,
            db.sessionExercises.id.equalsExp(db.setLogs.sessionExerciseId),
          ),
          innerJoin(
            db.workoutSessions,
            db.workoutSessions.id.equalsExp(db.sessionExercises.sessionId),
          ),
        ])..where(
          db.sessionExercises.exerciseId.equals(exerciseId) &
              db.setLogs.completed.equals(true) &
              db.setLogs.isWarmup.equals(false) &
              db.workoutSessions.completedAt.isNotNull(),
        );
    final rows = await query.get();
    final bestByReps = <int, BestSetByReps>{};
    for (final row in rows) {
      final sessionExercise = row.readTable(db.sessionExercises);
      if (EquipmentType.fromName(sessionExercise.equipment) !=
          exercise.equipment) {
        continue;
      }
      final set = row.readTable(db.setLogs);
      final weight = set.actualWeight;
      final reps = set.actualReps;
      if (weight == null ||
          !weight.isFinite ||
          weight < 0 ||
          reps == null ||
          reps < 1 ||
          reps > 15) {
        continue;
      }
      final e1rm = rirAdjustedE1Rm(
        weight: weight,
        reps: reps,
        rir: set.actualRir ?? 0,
      );
      final existing = bestByReps[reps];
      if (existing == null ||
          weight > existing.weight ||
          (weight == existing.weight && e1rm > existing.e1rm)) {
        bestByReps[reps] = BestSetByReps(
          reps: reps,
          weight: weight,
          e1rm: e1rm,
        );
      }
    }
    final result = bestByReps.values.toList()
      ..sort((a, b) => a.reps.compareTo(b.reps));
    return result;
  }

  // ---------------------------------------------------------------------------
  // Analytics: bodyweight, progress photos, weekly muscle stats
  // ---------------------------------------------------------------------------

  BodyweightEntry _mapBodyweightEntry(BodyweightEntryRow row) {
    return BodyweightEntry(id: row.id, date: row.date, weightKg: row.weightKg);
  }

  ProgressPhoto _mapProgressPhoto(ProgressPhotoRow row) {
    return ProgressPhoto(
      id: row.id,
      fileName: row.fileName,
      date: row.date,
      weightKg: row.weightKg,
    );
  }

  Future<List<BodyweightEntry>> getBodyweightEntries() async {
    final rows =
        await (db.select(db.bodyweightEntries)..orderBy([
              (table) => OrderingTerm.desc(table.date),
              (table) => OrderingTerm.desc(table.id),
            ]))
            .get();
    return rows.map(_mapBodyweightEntry).toList();
  }

  Future<int> addBodyweightEntry({
    required DateTime date,
    required double weightKg,
  }) {
    return db
        .into(db.bodyweightEntries)
        .insert(
          BodyweightEntriesCompanion.insert(date: date, weightKg: weightKg),
        );
  }

  Future<void> deleteBodyweightEntry(int id) async {
    await (db.delete(
      db.bodyweightEntries,
    )..where((table) => table.id.equals(id))).go();
  }

  Future<List<ProgressPhoto>> getProgressPhotos() async {
    final rows =
        await (db.select(db.progressPhotos)..orderBy([
              (table) => OrderingTerm.desc(table.date),
              (table) => OrderingTerm.desc(table.id),
            ]))
            .get();
    return rows.map(_mapProgressPhoto).toList();
  }

  Future<Directory> get progressPhotosDirectory async {
    final docs = await getApplicationDocumentsDirectory();
    final dir = Directory('${docs.path}/progress_photos');
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  Future<String> progressPhotoPath(ProgressPhoto photo) async {
    final dir = await progressPhotosDirectory;
    return '${dir.path}/${photo.fileName}';
  }

  Future<ProgressPhoto> addProgressPhoto({
    required String sourcePath,
    required DateTime date,
    double? weightKg,
  }) async {
    final dir = await progressPhotosDirectory;
    final baseName = sourcePath.split(RegExp(r'[\\/]')).last;
    final fileName = '${DateTime.now().millisecondsSinceEpoch}_$baseName';
    await File(sourcePath).copy('${dir.path}/$fileName');
    final id = await db
        .into(db.progressPhotos)
        .insert(
          ProgressPhotosCompanion.insert(
            fileName: fileName,
            date: date,
            weightKg: Value(weightKg),
          ),
        );
    return ProgressPhoto(
      id: id,
      fileName: fileName,
      date: date,
      weightKg: weightKg,
    );
  }

  Future<void> deleteProgressPhoto(int id) async {
    final row = await (db.select(
      db.progressPhotos,
    )..where((table) => table.id.equals(id))).getSingleOrNull();
    if (row != null) {
      final dir = await progressPhotosDirectory;
      final file = File('${dir.path}/${row.fileName}');
      if (await file.exists()) {
        await file.delete();
      }
    }
    await (db.delete(
      db.progressPhotos,
    )..where((table) => table.id.equals(id))).go();
  }

  /// Weekly sets and volume per muscle group from completed non-warmup
  /// sets in sessions completed at or after [since] (default: 7 days ago).
  /// Only sets with both actual weight and actual reps contribute.
  Future<Map<String, MuscleWeekStats>> getMuscleWeekStats({
    DateTime? since,
  }) async {
    DateTime effectiveSince;
    if (since != null) {
      effectiveSince = since;
    } else {
      final now = DateTime.now();
      effectiveSince = DateTime(
        now.year,
        now.month,
        now.day - (now.weekday - 1),
      );
    }
    final query =
        db.select(db.setLogs).join([
          innerJoin(
            db.sessionExercises,
            db.sessionExercises.id.equalsExp(db.setLogs.sessionExerciseId),
          ),
          innerJoin(
            db.exercises,
            db.exercises.id.equalsExp(db.sessionExercises.exerciseId),
          ),
          innerJoin(
            db.workoutSessions,
            db.workoutSessions.id.equalsExp(db.sessionExercises.sessionId),
          ),
        ])..where(
          db.setLogs.completed.equals(true) &
              db.setLogs.isWarmup.equals(false) &
              db.workoutSessions.completedAt.isNotNull() &
              db.workoutSessions.completedAt.isBiggerOrEqualValue(
                effectiveSince,
              ),
        );
    final rows = await query.get();
    final setsByMuscle = <String, int>{};
    final volumeByMuscle = <String, double>{};
    for (final row in rows) {
      final muscleGroup = row.readTable(db.exercises).muscleGroup.trim();
      if (muscleGroup.isEmpty) continue;
      final set = row.readTable(db.setLogs);
      final weight = set.actualWeight;
      final reps = set.actualReps;
      if (weight == null || reps == null) continue;
      setsByMuscle[muscleGroup] = (setsByMuscle[muscleGroup] ?? 0) + 1;
      volumeByMuscle[muscleGroup] =
          (volumeByMuscle[muscleGroup] ?? 0) + weight * reps;
    }
    return {
      for (final entry in setsByMuscle.entries)
        entry.key: MuscleWeekStats(
          sets: entry.value,
          volume: volumeByMuscle[entry.key] ?? 0,
        ),
    };
  }
}

class _HistoryGroup {
  _HistoryGroup({required this.sessionId, required this.date});

  final int sessionId;
  final DateTime date;
  double _topWeight = 0;
  int _topReps = 0;
  double _best1Rm = 0;
  double _volume = 0;
  int _sets = 0;
  int _totalReps = 0;
  int _mostReps = 0;

  void add({
    required double weight,
    required int reps,
    required int rir,
    bool estimate1Rm = true,
  }) {
    _sets++;
    _totalReps += reps;
    _mostReps = math.max(_mostReps, reps);
    _volume += weight * reps;
    final double e1rm = estimate1Rm
        ? displayE1Rm(weight: weight, reps: reps, rir: rir)
        : 0;
    if (e1rm > _best1Rm) _best1Rm = e1rm;
    if (weight > _topWeight || (weight == _topWeight && reps > _topReps)) {
      _topWeight = weight;
      _topReps = reps;
    }
  }

  ExerciseHistoryPoint toPoint() {
    return ExerciseHistoryPoint(
      sessionId: sessionId,
      date: date,
      topWeight: _topWeight,
      topReps: _topReps,
      estimated1Rm: _best1Rm,
      volume: _volume,
      setsDone: _sets,
      totalReps: _totalReps,
      mostReps: _mostReps,
    );
  }
}

class _PerformanceGroup {
  _PerformanceGroup({
    required this.sessionExerciseId,
    required this.date,
    required this.plannedSets,
    required this.blockId,
    required this.blockWeek,
  });

  final int sessionExerciseId;
  final DateTime date;
  final int plannedSets;
  final int? blockId;
  final int? blockWeek;
  final List<double> _e1rms = [];
  final Set<int> _setNumbers = {};
  double? _firstWeight;
  bool _consistentLoad = true;
  double _topE1rm = 0;
  double _topWeight = 0;
  int _topReps = 0;
  int _topRir = 0;

  bool get isCompleteAndConsistent {
    if (_e1rms.length != plannedSets || _setNumbers.length != plannedSets) {
      return false;
    }
    if (!_consistentLoad) return false;
    final sorted = _setNumbers.toList()..sort();
    for (var index = 1; index < sorted.length; index++) {
      if (sorted[index] != sorted[index - 1] + 1) return false;
    }
    return true;
  }

  void add({
    required double weight,
    required int reps,
    required int rir,
    required int setNumber,
  }) {
    _setNumbers.add(setNumber);
    final e1rm = rirAdjustedE1Rm(weight: weight, reps: reps, rir: rir);
    if (e1rm <= 0) return;
    if (_firstWeight == null) {
      _firstWeight = weight;
    } else if ((_firstWeight! - weight).abs() > 0.0001) {
      _consistentLoad = false;
    }
    _e1rms.add(e1rm);
    if (e1rm > _topE1rm) {
      _topE1rm = e1rm;
      _topWeight = weight;
      _topReps = reps;
      _topRir = rir;
    }
  }

  PerformancePoint toPoint() {
    final sorted = [..._e1rms]..sort();
    double median = 0;
    if (sorted.isNotEmpty) {
      final middle = sorted.length ~/ 2;
      median = sorted.length.isOdd
          ? sorted[middle]
          : (sorted[middle - 1] + sorted[middle]) / 2;
    }
    return PerformancePoint(
      date: date,
      bestE1rm: _topE1rm,
      medianE1rm: median,
      topWeight: _topWeight,
      topReps: _topReps,
      topRir: _topRir,
      sets: sorted.length,
    );
  }
}
