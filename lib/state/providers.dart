import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/notification_service.dart';
import '../data/database.dart';
import '../data/repository.dart';
import '../domain/equipment.dart';
import '../domain/models.dart';
import '../domain/training_block.dart';

/// Overridden in `main()` with the opened database.
final databaseProvider = Provider<AppDatabase>((ref) {
  throw StateError('databaseProvider must be overridden');
});

final repositoryProvider = Provider<GymRepository>((ref) {
  return GymRepository(ref.watch(databaseProvider));
});

/// Overridden in `main()`.
final notificationServiceProvider = Provider<NotificationService>((ref) {
  throw StateError('notificationServiceProvider must be overridden');
});

/// A small invalidation counter shared by the independent data domains below.
class DataVersion extends Notifier<int> {
  @override
  int build() => 0;

  void bump() => state = state + 1;
}

final workoutVersionProvider = NotifierProvider<DataVersion, int>(
  DataVersion.new,
);
final routineVersionProvider = NotifierProvider<DataVersion, int>(
  DataVersion.new,
);
final exerciseVersionProvider = NotifierProvider<DataVersion, int>(
  DataVersion.new,
);
final equipmentVersionProvider = NotifierProvider<DataVersion, int>(
  DataVersion.new,
);
final blockVersionProvider = NotifierProvider<DataVersion, int>(
  DataVersion.new,
);

/// The next time-based refresh needed by calendar blocks.
///
/// The app also refreshes this clock immediately when it resumes. A paused
/// block has no scheduled week boundary; the explicit block-version bump on
/// resume will recreate the stream and schedule its next boundary.
DateTime nextCalendarRefresh(
  DateTime now,
  TrainingBlock? block, {
  DateTime? reentryBoundary,
}) {
  var next = DateTime(now.year, now.month, now.day + 1);
  if (block != null && !block.isPaused) {
    for (var week = 1; week <= block.lengthWeeks; week++) {
      final boundary = block.weekBoundary(week);
      if (boundary.isAfter(now) && boundary.isBefore(next)) {
        next = boundary;
      }
    }
  }
  if (reentryBoundary != null &&
      reentryBoundary.isAfter(now) &&
      reentryBoundary.isBefore(next)) {
    next = reentryBoundary;
  }
  return next;
}

/// Keeps calendar-based block and preview state fresh at meaningful
/// boundaries, instead of polling every minute.
final appClockProvider = StreamProvider<DateTime>((ref) {
  final controller = StreamController<DateTime>();
  final repository = ref.read(repositoryProvider);
  ref.watch(blockVersionProvider);
  ref.watch(workoutVersionProvider);
  Timer? timer;
  var disposed = false;
  var scheduleGeneration = 0;
  late void Function() emit;

  Future<void> scheduleNextRefresh() async {
    final generation = ++scheduleGeneration;
    timer?.cancel();
    final block = await repository.getActiveBlock();
    final reentryBoundary = await repository.getNextReentryBoundary();
    if (disposed || generation != scheduleGeneration) return;
    final now = DateTime.now();
    final boundary = nextCalendarRefresh(
      now,
      block,
      reentryBoundary: reentryBoundary,
    );
    timer = Timer(boundary.difference(now), emit);
  }

  emit = () {
    if (disposed) return;
    final now = DateTime.now();
    controller.add(now);
    unawaited(scheduleNextRefresh());
  };

  final lifecycleListener = AppLifecycleListener(onResume: emit);
  controller.add(DateTime.now());
  unawaited(scheduleNextRefresh());
  ref.onDispose(() {
    disposed = true;
    scheduleGeneration++;
    timer?.cancel();
    lifecycleListener.dispose();
    unawaited(controller.close());
  });
  return controller.stream;
});

final activeBlockProvider = FutureProvider<BlockContext?>((ref) async {
  ref.watch(blockVersionProvider);
  ref.watch(appClockProvider);
  return ref.watch(repositoryProvider).currentBlockContext();
});

class SettingsState {
  const SettingsState({
    required this.themeMode,
    required this.notificationsEnabled,
    required this.defaultRestSeconds,
    required this.inventory,
    required this.healthConnectEnabled,
    required this.lastHealthSyncAt,
  });

  final ThemeMode themeMode;
  final bool notificationsEnabled;
  final int defaultRestSeconds;
  final EquipmentInventory inventory;
  final bool healthConnectEnabled;
  final DateTime? lastHealthSyncAt;

  SettingsState copyWith({
    ThemeMode? themeMode,
    bool? notificationsEnabled,
    int? defaultRestSeconds,
    EquipmentInventory? inventory,
    bool? healthConnectEnabled,
    DateTime? lastHealthSyncAt,
    bool clearLastHealthSyncAt = false,
  }) {
    return SettingsState(
      themeMode: themeMode ?? this.themeMode,
      notificationsEnabled: notificationsEnabled ?? this.notificationsEnabled,
      defaultRestSeconds: defaultRestSeconds ?? this.defaultRestSeconds,
      inventory: inventory ?? this.inventory,
      healthConnectEnabled: healthConnectEnabled ?? this.healthConnectEnabled,
      lastHealthSyncAt: clearLastHealthSyncAt
          ? null
          : (lastHealthSyncAt ?? this.lastHealthSyncAt),
    );
  }
}

class SettingsController extends AsyncNotifier<SettingsState> {
  @override
  Future<SettingsState> build() async {
    final repo = ref.watch(repositoryProvider);
    // Fire all four reads concurrently instead of chaining four round trips.
    final themeFuture = repo.getThemeMode();
    final notificationsFuture = repo.getNotificationsEnabled();
    final restFuture = repo.getDefaultRestSeconds();
    final inventoryFuture = repo.getInventory();
    final healthFuture = repo.getHealthConnectEnabled();
    final healthSyncFuture = repo.getHealthLastSyncAt();
    final theme = await themeFuture;
    final notifications = await notificationsFuture;
    final rest = await restFuture;
    final inventory = await inventoryFuture;
    final healthEnabled = await healthFuture;
    final lastHealthSync = await healthSyncFuture;
    return SettingsState(
      themeMode: _themeModeFrom(theme),
      notificationsEnabled: notifications,
      defaultRestSeconds: rest,
      inventory: inventory,
      healthConnectEnabled: healthEnabled,
      lastHealthSyncAt: lastHealthSync,
    );
  }

  static ThemeMode _themeModeFrom(String raw) {
    switch (raw) {
      case 'light':
        return ThemeMode.light;
      case 'dark':
        return ThemeMode.dark;
      default:
        return ThemeMode.system;
    }
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    await ref.read(repositoryProvider).setThemeMode(mode.name);
    _mutate((current) => current.copyWith(themeMode: mode));
  }

  Future<void> setNotificationsEnabled(bool enabled) async {
    await ref.read(repositoryProvider).setNotificationsEnabled(enabled);
    _mutate((current) => current.copyWith(notificationsEnabled: enabled));
  }

  Future<void> setHealthConnectEnabled(bool enabled) async {
    await ref.read(repositoryProvider).setHealthConnectEnabled(enabled);
    _mutate((current) => current.copyWith(healthConnectEnabled: enabled));
  }

  Future<void> setLastHealthSyncAt(DateTime at) async {
    await ref.read(repositoryProvider).setHealthLastSyncAt(at);
    _mutate((current) => current.copyWith(lastHealthSyncAt: at));
  }

  Future<void> setDefaultRestSeconds(int seconds) async {
    await ref.read(repositoryProvider).setDefaultRestSeconds(seconds);
    _mutate((current) => current.copyWith(defaultRestSeconds: seconds));
  }

  Future<void> saveInventory(EquipmentInventory inventory) async {
    await ref.read(repositoryProvider).saveInventory(inventory);
    _mutate((current) => current.copyWith(inventory: inventory));
    ref.read(equipmentVersionProvider.notifier).bump();
  }

  /// Applies a mutation to the latest state after the await so concurrent
  /// setters do not overwrite each other's in-memory updates.
  void _mutate(SettingsState Function(SettingsState current) update) {
    final current = state.value;
    if (current == null) return;
    state = AsyncData(update(current));
  }
}

final settingsProvider =
    AsyncNotifierProvider<SettingsController, SettingsState>(
      SettingsController.new,
    );

class TodayData {
  const TodayData({
    this.unfinished,
    this.unfinishedRoutineName,
    this.unfinishedSetsDone,
    this.unfinishedSetsTotal,
    this.next,
    this.last,
  });

  final WorkoutSession? unfinished;
  final String? unfinishedRoutineName;
  final int? unfinishedSetsDone;
  final int? unfinishedSetsTotal;
  final WorkoutPreview? next;
  final WorkoutSummary? last;
}

final todayProvider = FutureProvider<TodayData>((ref) async {
  ref.watch(workoutVersionProvider);
  ref.watch(routineVersionProvider);
  ref.watch(exerciseVersionProvider);
  ref.watch(equipmentVersionProvider);
  ref.watch(blockVersionProvider);
  ref.watch(appClockProvider);
  final repo = ref.watch(repositoryProvider);

  final unfinished = await repo.getUnfinishedSession();
  String? unfinishedRoutineName;
  int? setsDone;
  int? setsTotal;
  if (unfinished != null) {
    if (unfinished.routineId != null) {
      final routine = await repo.getRoutine(unfinished.routineId!);
      unfinishedRoutineName = routine?.name;
    }
    final detail = await repo.getSessionDetail(unfinished.id);
    var done = 0;
    var total = 0;
    for (final exercise in detail.exercises) {
      for (final set in exercise.sets) {
        if (set.isWarmup) continue;
        total++;
        if (set.completed) done++;
      }
    }
    setsDone = done;
    setsTotal = total;
  }
  final next = unfinished == null ? await repo.getNextWorkoutPreview() : null;
  final recent = await repo.getRecentWorkouts(limit: 1);
  return TodayData(
    unfinished: unfinished,
    unfinishedRoutineName: unfinishedRoutineName,
    unfinishedSetsDone: setsDone,
    unfinishedSetsTotal: setsTotal,
    next: next,
    last: recent.isEmpty ? null : recent.first,
  );
});

final workoutPreviewProvider = FutureProvider.family<WorkoutPreview?, int>((
  ref,
  routineId,
) async {
  ref.watch(workoutVersionProvider);
  ref.watch(routineVersionProvider);
  ref.watch(exerciseVersionProvider);
  ref.watch(equipmentVersionProvider);
  ref.watch(blockVersionProvider);
  ref.watch(appClockProvider);
  return ref.watch(repositoryProvider).getWorkoutPreview(routineId);
});

/// The effective next target for one exercise, resolved through the same
/// preview path Today uses so both surfaces always agree.
final effectiveTargetProvider = FutureProvider.family<ExercisePreview?, int>((
  ref,
  exerciseId,
) async {
  ref.watch(workoutVersionProvider);
  ref.watch(routineVersionProvider);
  ref.watch(exerciseVersionProvider);
  ref.watch(equipmentVersionProvider);
  ref.watch(blockVersionProvider);
  ref.watch(appClockProvider);
  final block = await ref.watch(activeBlockProvider.future);
  return ref
      .watch(repositoryProvider)
      .getEffectiveTarget(exerciseId, block: block);
});

final routinesProvider = FutureProvider<List<Routine>>((ref) async {
  ref.watch(routineVersionProvider);
  return ref.watch(repositoryProvider).getRoutines();
});

/// Batch summaries (exercise names + counts) for every routine in one
/// query, so list rows don't each spin up a detail provider on first open.
final routineSummariesProvider = FutureProvider<Map<int, RoutineSummaryData>>((
  ref,
) async {
  ref.watch(routineVersionProvider);
  ref.watch(exerciseVersionProvider);
  return ref.watch(repositoryProvider).getRoutineSummaries();
});

class RoutineDetail {
  const RoutineDetail({required this.routine, required this.exercises});

  final Routine routine;
  final List<RoutineExerciseView> exercises;

  int get totalSets => exercises.fold(0, (sum, item) => sum + item.sets);
}

final routineDetailProvider = FutureProvider.family<RoutineDetail?, int>((
  ref,
  routineId,
) async {
  ref.watch(routineVersionProvider);
  ref.watch(exerciseVersionProvider);
  final repo = ref.watch(repositoryProvider);
  final routine = await repo.getRoutine(routineId);
  if (routine == null) return null;
  final exercises = await repo.getRoutineExercises(routineId);
  return RoutineDetail(routine: routine, exercises: exercises);
});

final exercisesProvider = FutureProvider<List<Exercise>>((ref) async {
  ref.watch(exerciseVersionProvider);
  return ref.watch(repositoryProvider).getExercises();
});

final allExercisesProvider = FutureProvider<List<Exercise>>((ref) async {
  ref.watch(exerciseVersionProvider);
  return ref.watch(repositoryProvider).getExercises(includeArchived: true);
});

final trackedExercisesProvider = FutureProvider<List<Exercise>>((ref) async {
  ref.watch(exerciseVersionProvider);
  ref.watch(workoutVersionProvider);
  return ref.watch(repositoryProvider).getExercisesWithHistory();
});

final historyProvider = FutureProvider<List<WorkoutSummary>>((ref) async {
  ref.watch(workoutVersionProvider);
  ref.watch(routineVersionProvider);
  return ref.watch(repositoryProvider).getRecentWorkouts();
});

/// Every completed session's date for the History calendar grid.
final workoutDateIndexProvider = FutureProvider<List<WorkoutDateEntry>>((
  ref,
) async {
  ref.watch(workoutVersionProvider);
  ref.watch(routineVersionProvider);
  return ref.watch(repositoryProvider).getWorkoutDateIndex();
});

/// The sessions Today's rolling seven-day card needs.
///
/// History keeps [historyProvider]; loading its full first page on the Today
/// tab was pure startup cost.
final weekHistoryProvider = FutureProvider<List<WorkoutSummary>>((ref) async {
  ref.watch(workoutVersionProvider);
  ref.watch(routineVersionProvider);
  ref.watch(appClockProvider);
  final since = DateTime.now().subtract(const Duration(days: 7));
  return ref
      .watch(repositoryProvider)
      .getRecentWorkouts(limit: 60, since: since);
});

final sessionDetailProvider = FutureProvider.family<SessionDetail?, int>((
  ref,
  sessionId,
) async {
  ref.watch(workoutVersionProvider);
  ref.watch(routineVersionProvider);
  ref.watch(exerciseVersionProvider);
  final repo = ref.watch(repositoryProvider);
  final session = await repo.getSession(sessionId);
  if (session == null) return null;
  try {
    return await repo.getSessionDetail(sessionId);
  } on StateError catch (error) {
    if (error.message == 'Session not found') return null;
    rethrow;
  }
});

final exerciseProgressProvider = FutureProvider.family<ExerciseProgress?, int>((
  ref,
  exerciseId,
) async {
  ref.watch(workoutVersionProvider);
  ref.watch(exerciseVersionProvider);
  return ref.watch(repositoryProvider).getProgress(exerciseId);
});

/// The working sets from the last completed session for one exercise.
final lastSetsProvider = FutureProvider.family<List<SetLog>, int>((
  ref,
  exerciseId,
) async {
  ref.watch(workoutVersionProvider);
  return ref.watch(repositoryProvider).getLastCompletedSets(exerciseId);
});

final exerciseHistoryProvider =
    FutureProvider.family<List<ExerciseHistoryPoint>, int>((
      ref,
      exerciseId,
    ) async {
      ref.watch(workoutVersionProvider);
      ref.watch(exerciseVersionProvider);
      return ref.watch(repositoryProvider).getExerciseHistory(exerciseId);
    });

final personalRecordsProvider = FutureProvider.family<PersonalRecords, int>((
  ref,
  exerciseId,
) async {
  ref.watch(workoutVersionProvider);
  ref.watch(exerciseVersionProvider);
  return ref.watch(repositoryProvider).getPersonalRecords(exerciseId);
});

final muscleLastTrainedProvider = FutureProvider<Map<String, DateTime>>((
  ref,
) async {
  ref.watch(workoutVersionProvider);
  ref.watch(exerciseVersionProvider);
  return ref.watch(repositoryProvider).getMuscleLastTrained();
});

final bestSetsByRepsProvider = FutureProvider.family<List<BestSetByReps>, int>((
  ref,
  exerciseId,
) async {
  ref.watch(workoutVersionProvider);
  ref.watch(exerciseVersionProvider);
  return ref.watch(repositoryProvider).getBestSetsByReps(exerciseId);
});

final bodyweightProvider = FutureProvider<List<BodyweightEntry>>((ref) async {
  ref.watch(workoutVersionProvider);
  return ref.watch(repositoryProvider).getBodyweightEntries();
});

final progressPhotosProvider = FutureProvider<List<ProgressPhoto>>((ref) async {
  ref.watch(workoutVersionProvider);
  return ref.watch(repositoryProvider).getProgressPhotos();
});

final progressPhotosDirectoryProvider = FutureProvider<Directory>((ref) {
  return ref.watch(repositoryProvider).progressPhotosDirectory;
});

final muscleWeekStatsProvider = FutureProvider<Map<String, MuscleWeekStats>>((
  ref,
) async {
  ref.watch(workoutVersionProvider);
  ref.watch(exerciseVersionProvider);
  ref.watch(appClockProvider);
  final now = DateTime.now();
  // Calendar week (Monday start), matching the Today recap's Last week row.
  final monday = DateTime(now.year, now.month, now.day - (now.weekday - 1));
  return ref.watch(repositoryProvider).getMuscleWeekStats(since: monday);
});
