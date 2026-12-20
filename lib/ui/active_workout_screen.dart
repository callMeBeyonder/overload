import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/phosphor_icons.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../core/format.dart';
import '../data/cloud_backup_runner.dart';
import '../data/repository.dart';
import '../core/haptics.dart';
import '../core/notification_service.dart';
import '../core/theme.dart';
import '../domain/autoprogression.dart';
import '../domain/equipment.dart';
import '../domain/exercise_motion.dart';
import '../domain/exercise_profile.dart';
import '../domain/models.dart';
import '../state/providers.dart';
import 'widgets/app_sheet.dart';
import 'widgets/auto_explanation_sheet.dart';
import 'widgets/block_pill.dart';
import 'widgets/bottom_insets.dart';
import 'widgets/common.dart';
import 'widgets/focus_controls.dart';
import 'widgets/focus_sheets.dart';
import 'widgets/exercise_animation.dart';
import 'widgets/focus_workout_views.dart';
import 'widgets/plate_breakdown.dart';
import 'widgets/skeleton.dart';
import 'widgets/tactile.dart';

class ActiveWorkoutScreen extends ConsumerStatefulWidget {
  const ActiveWorkoutScreen({super.key, required this.sessionId});

  final int sessionId;

  @override
  ConsumerState<ActiveWorkoutScreen> createState() =>
      _ActiveWorkoutScreenState();
}

class _SetInput {
  _SetInput({
    this.weight,
    this.leftWeight,
    this.rightWeight,
    required this.reps,
    required this.rir,
  });

  factory _SetInput.fromSet(SetLog set) {
    return _SetInput(
      weight: set.actualWeight ?? set.targetWeight,
      leftWeight: set.leftWeight ?? set.actualWeight ?? set.targetWeight,
      rightWeight: set.rightWeight ?? set.actualWeight ?? set.targetWeight,
      reps: set.actualReps ?? set.targetReps,
      rir: set.actualRir ?? set.targetRir,
    );
  }

  double? weight;
  double? leftWeight;
  double? rightWeight;
  int reps;
  int rir;
}

class _ActiveWorkoutScreenState extends ConsumerState<ActiveWorkoutScreen>
    with WidgetsBindingObserver {
  final Map<int, _SetInput> _inputs = {};
  final Map<int, Timer> _saveTimers = {};

  SessionDetail? _detail;
  Object? _error;
  bool _loading = true;
  bool _finishing = false;
  bool _logging = false;
  bool _appInForeground = true;
  bool _allowPop = false;
  bool _leaveDialogOpen = false;
  bool _reviewMode = false;
  bool _movementCollapsed = false;
  double _tempoScale = 1;
  Set<int> _sessionPrExerciseIds = const <int>{};
  List<String> _sessionPrLabels = const <String>[];

  int? _currentSetId;
  int? _nextSetId;
  int? _lastLoggedSetId;

  AutoAdjustment? _adjustment;
  int? _adjustmentSetId;

  Timer? _elapsedTimer;

  /// Ticking workout clock. A notifier instead of `setState` so the once-a-
  /// second tick only rebuilds the clock readouts, not the whole screen.
  final ValueNotifier<Duration> _elapsedNotifier = ValueNotifier(Duration.zero);

  Timer? _restTimer;
  bool _restVisible = false;

  /// True while the lifter has peeked at the logging screen during an
  /// active rest (chevron on the rest view). The timer keeps running; the
  /// dock shows a compact rest chip until it expires or is skipped.
  bool _restMinimized = false;

  /// Whether the audible end-of-rest cue already fired for this rest. The
  /// cue starts at 1s remaining so the ~1s beep lands as the timer ends;
  /// extending the rest past 1s re-arms it.
  bool _restSoundPlayed = false;

  /// When the current rest started and which routine exercise it belongs
  /// to, for learning the adaptive rest suggestion. Observations below
  /// 20s (immediate skips) and warm-up rests are not recorded.
  DateTime? _restStartedAt;
  int? _restRoutineExerciseId;
  bool _restRecordable = true;
  bool _restDone = false;
  DateTime? _restEndsAt;
  int _restTotal = 0;
  int _restRemaining = 0;

  /// Mirrors [_restRemaining] for the 1 Hz rest countdown, so ticking only
  /// rebuilds the dial and peek chip instead of the whole workout screen.
  final ValueNotifier<int> _restRemainingNotifier = ValueNotifier(0);
  int _restSetNumber = 0;
  String _restExerciseName = '';
  int _restNotificationGeneration = 0;
  bool _permissionRequested = false;

  late final NotificationService _notifications;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    _appInForeground =
        lifecycle == null || lifecycle == AppLifecycleState.resumed;
    _notifications = ref.read(notificationServiceProvider);
    _notifications.setRestActionHandler(_handleRestNotificationAction);
    unawaited(_enableWakelock());
    _load();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final resumed = state == AppLifecycleState.resumed;
    if (resumed == _appInForeground) return;
    _appInForeground = resumed;
    final restActive = _restVisible || _restMinimized;
    if (resumed) {
      if (restActive && _restEndsAt != null && !_restDone) {
        // The OS notification (if any) already alerted while away; avoid a
        // duplicate foreground cue on return.
        if (!DateTime.now().isBefore(_restEndsAt!)) {
          _restSoundPlayed = true;
        }
        _restNotificationGeneration++;
        unawaited(_notifications.cancelRestDone());
      }
    } else if ((state == AppLifecycleState.paused ||
            state == AppLifecycleState.hidden) &&
        restActive &&
        !_restDone &&
        _restEndsAt != null) {
      final generation = ++_restNotificationGeneration;
      unawaited(_scheduleRestNotification(generation, _restExerciseName));
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _elapsedTimer?.cancel();
    _elapsedNotifier.dispose();
    _restRemainingNotifier.dispose();
    _restTimer?.cancel();
    for (final timer in _saveTimers.values) {
      timer.cancel();
    }
    _restNotificationGeneration++;
    unawaited(_notifications.cancelRestDone());
    unawaited(_disableWakelock());
    _notifications.setRestActionHandler(null);
    super.dispose();
  }

  EquipmentInventory get _inventory =>
      ref.read(settingsProvider).value?.inventory ??
      EquipmentInventory.defaultInventory;

  // Cache the engine per inventory instance: constructing a new engine (and
  // its barbell ladder) on every adjustment would discard the ladder's
  // memoized plate search. The settings provider hands out a stable
  // inventory instance until the lifter edits equipment.
  AutoProgressionEngine? _cachedEngine;
  EquipmentInventory? _cachedEngineInventory;

  AutoProgressionEngine get _engine {
    final inventory = _inventory;
    if (_cachedEngine != null && identical(_cachedEngineInventory, inventory)) {
      return _cachedEngine!;
    }
    final engine = AutoProgressionEngine(inventory);
    _cachedEngine = engine;
    _cachedEngineInventory = inventory;
    return engine;
  }

  Future<void> _enableWakelock() async {
    try {
      await WakelockPlus.enable();
    } catch (error) {
      debugPrint('Could not enable wakelock: $error');
    }
  }

  Future<void> _disableWakelock() async {
    try {
      await WakelockPlus.disable();
    } catch (error) {
      debugPrint('Could not disable wakelock: $error');
    }
  }

  Future<void> _load({bool showSpinner = true}) async {
    if (showSpinner) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final detail = await ref
          .read(repositoryProvider)
          .getSessionDetail(widget.sessionId);
      if (!mounted) return;
      _inputs.clear();
      for (final exercise in detail.exercises) {
        for (final set in exercise.sets) {
          _inputs[set.id] = _SetInput.fromSet(set);
        }
      }
      final current =
          _firstIncomplete(detail) ??
          _lastWorkingSet(detail) ??
          _firstAnySet(detail);
      final pendingNext = _nextSetId == null
          ? null
          : _findWorkingIncomplete(detail, _nextSetId!);
      setState(() {
        _detail = detail;
        _loading = false;
        _error = null;
        _currentSetId = current?.id;
        _nextSetId = pendingNext?.id ?? _firstIncomplete(detail)?.id;
        _reviewMode = false;
      });
      _startElapsed(detail.session.startedAt);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error;
        _loading = false;
      });
    }
  }

  void _startElapsed(DateTime startedAt) {
    _elapsedTimer?.cancel();
    _elapsedNotifier.value = DateTime.now().difference(startedAt);
    _elapsedTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      _elapsedNotifier.value = DateTime.now().difference(startedAt);
    });
  }

  // ---------------------------------------------------------------------------
  // Session data helpers
  // ---------------------------------------------------------------------------

  SessionExerciseView? _viewForSetId(int setId) {
    final detail = _detail;
    if (detail == null) return null;
    for (final exercise in detail.exercises) {
      for (final set in exercise.sets) {
        if (set.id == setId) return exercise;
      }
    }
    return null;
  }

  SetLog? _setForId(int setId) {
    final detail = _detail;
    if (detail == null) return null;
    for (final exercise in detail.exercises) {
      for (final set in exercise.sets) {
        if (set.id == setId) return set;
      }
    }
    return null;
  }

  SessionExerciseView? get _currentView {
    final id = _currentSetId;
    return id == null ? null : _viewForSetId(id);
  }

  SetLog? get _currentSet {
    final id = _currentSetId;
    return id == null ? null : _setForId(id);
  }

  Iterable<SetLog> _workingSets(SessionDetail detail) sync* {
    for (final exercise in detail.exercises) {
      for (final set in exercise.sets) {
        if (!set.isWarmup) yield set;
      }
    }
  }

  SetLog? _firstIncomplete(SessionDetail detail) {
    for (final set in _workingSets(detail)) {
      if (!set.completed) return set;
    }
    return null;
  }

  SetLog? _firstAnySet(SessionDetail detail) {
    for (final exercise in detail.exercises) {
      if (exercise.sets.isNotEmpty) return exercise.sets.first;
    }
    return null;
  }

  SetLog? _findWorkingIncomplete(SessionDetail detail, int setId) {
    for (final set in _workingSets(detail)) {
      if (set.id == setId && !set.completed) return set;
    }
    return null;
  }

  SetLog? _lastWorkingSet(SessionDetail detail) {
    SetLog? last;
    for (final set in _workingSets(detail)) {
      last = set;
    }
    return last;
  }

  /// 1-based ordinal among the exercise's working sets (warm-up rows keep
  /// their raw set number for display).
  int _displaySetNumber(SessionExerciseView view, SetLog set) {
    if (set.isWarmup) return set.setNumber;
    var ordinal = 0;
    for (final item in view.sets) {
      if (item.isWarmup) continue;
      ordinal++;
      if (item.id == set.id) return ordinal;
    }
    return set.setNumber;
  }

  SetLog? _validNextSetFrom(SessionDetail? detail, int? candidateId) {
    if (detail == null || candidateId == null) return null;
    return _findWorkingIncomplete(detail, candidateId);
  }

  SetLog? _nextIncompleteAfter(SessionDetail detail, int setId) {
    var seen = false;
    for (final set in _workingSets(detail)) {
      if (seen && !set.completed) return set;
      if (set.id == setId) seen = true;
    }
    return null;
  }

  /// First incomplete working set of the superset partner of [loggedView]
  /// (same superset group, different session exercise), or null when the
  /// logged exercise is not in a superset or no partner set remains.
  SetLog? _supersetPartnerNext(
    SessionDetail detail,
    SessionExerciseView loggedView,
  ) {
    final group = loggedView.sessionExercise.supersetGroup;
    if (group == null) return null;
    for (final exercise in detail.exercises) {
      if (exercise.sessionExercise.id == loggedView.sessionExercise.id) {
        continue;
      }
      if (exercise.sessionExercise.supersetGroup != group) continue;
      for (final set in exercise.sets) {
        if (!set.isWarmup && !set.completed) return set;
      }
    }
    return null;
  }

  bool _isUnilateral(SessionExerciseView view) =>
      ExerciseProfile.forExercise(view.exercise).unilateral;

  /// The load to save as `actualWeight`: for unilateral sets the mean of the
  /// per-side loads, otherwise the single entered weight.
  double? _savedWeightFor(SessionExerciseView? view, _SetInput input) {
    if (view != null &&
        _isUnilateral(view) &&
        input.leftWeight != null &&
        input.rightWeight != null) {
      return (input.leftWeight! + input.rightWeight!) / 2;
    }
    return input.weight;
  }

  void _syncUnilateralWeight(_SetInput input) {
    final left = input.leftWeight;
    final right = input.rightWeight;
    if (left != null && right != null) input.weight = (left + right) / 2;
  }

  void _selectSet(int setId, {bool review = false}) {
    Haptics.tap();
    setState(() {
      _currentSetId = setId;
      _reviewMode = review;
    });
  }

  int get _totalSets {
    final detail = _detail;
    if (detail == null) return 0;
    return _workingSets(detail).length;
  }

  int get _doneSets {
    final detail = _detail;
    if (detail == null) return 0;
    return _workingSets(detail).where((set) => set.completed).length;
  }

  bool get _allDone {
    final total = _totalSets;
    return total > 0 && _doneSets == total;
  }

  double get _volume {
    final detail = _detail;
    if (detail == null) return 0;
    var volume = 0.0;
    for (final set in _workingSets(detail)) {
      if (!set.completed) continue;
      final weight = set.actualWeight ?? set.targetWeight ?? 0;
      final reps = set.actualReps ?? set.targetReps;
      volume += weight * reps;
    }
    return volume;
  }

  double _sessionBestE1Rm(SessionExerciseView view) {
    var best = 0.0;
    for (final set in view.sets) {
      if (!set.completed || set.isWarmup) continue;
      final input = _inputs[set.id];
      final weight = set.actualWeight ?? input?.weight ?? set.targetWeight;
      if (weight == null || weight <= 0) continue;
      final reps = set.actualReps ?? input?.reps ?? set.targetReps;
      if (reps <= 0) continue;
      final e1rm = rirAdjustedE1Rm(
        weight: weight,
        reps: reps,
        rir: set.actualRir ?? input?.rir ?? set.targetRir,
      );
      if (e1rm > best) best = e1rm;
    }
    return best;
  }

  Map<String, double> _muscleVolumeByGroup(SessionDetail detail) {
    final result = <String, double>{};
    for (final exercise in detail.exercises) {
      for (final set in exercise.sets) {
        if (!set.completed || set.isWarmup) continue;
        final input = _inputs[set.id];
        final weight =
            set.actualWeight ?? input?.weight ?? set.targetWeight ?? 0;
        final reps = set.actualReps ?? input?.reps ?? set.targetReps;
        final group = exercise.exercise.muscleGroup;
        result[group] = (result[group] ?? 0) + weight * reps;
      }
    }
    result.removeWhere((_, value) => value <= 0);
    return result;
  }

  List<({String name, String summary})> _nextTargetInputs(
    SessionDetail detail,
  ) {
    final result = <({String name, String summary})>[];
    for (final view in detail.exercises) {
      String? bestSummary;
      var bestScore = -1.0;
      for (final set in view.sets) {
        if (!set.completed || set.isWarmup) continue;
        final input = _inputs[set.id];
        final weight = set.actualWeight ?? input?.weight ?? set.targetWeight;
        final reps = set.actualReps ?? input?.reps ?? set.targetReps;
        final rir = set.actualRir ?? input?.rir ?? set.targetRir;
        final score = weight != null && weight > 0
            ? rirAdjustedE1Rm(weight: weight, reps: reps, rir: rir)
            : reps.toDouble();
        if (score > bestScore) {
          bestScore = score;
          final summary = switch (view.exercise.equipment) {
            EquipmentType.bodyweight =>
              (weight ?? 0) > 0
                  ? 'BW +${formatWeight(weight)} kg × $reps'
                  : 'BW × $reps',
            EquipmentType.dumbbell =>
              weight == null
                  ? '× $reps'
                  : '${formatWeight(weight)} kg/hand × $reps',
            _ =>
              weight == null ? '× $reps' : '${formatWeight(weight)} kg × $reps',
          };
          bestSummary = summary;
        }
      }
      if (bestSummary != null) {
        result.add((name: view.exercise.name, summary: bestSummary));
      }
    }
    return result;
  }

  List<String> _summaryPrLabels(SessionDetail detail) {
    if (_sessionPrExerciseIds.isNotEmpty) return _sessionPrLabels;
    final labels = <String>[];
    for (final exercise in detail.exercises) {
      final records = ref
          .watch(personalRecordsProvider(exercise.exercise.id))
          .value;
      final best = _sessionBestE1Rm(exercise);
      if (records != null &&
          records.bestEstimated1Rm > 0 &&
          best > records.bestEstimated1Rm) {
        labels.add(exercise.exercise.name);
      }
    }
    return labels;
  }

  // ---------------------------------------------------------------------------
  // Input state and persistence
  // ---------------------------------------------------------------------------

  _SetInput _inputFor(SetLog set) {
    return _inputs.putIfAbsent(set.id, () => _SetInput.fromSet(set));
  }

  void _replaceSet(int setId, SetLog Function(SetLog set) update) {
    final detail = _detail;
    if (detail == null) return;
    setState(() {
      _detail = SessionDetail(
        session: detail.session,
        routineName: detail.routineName,
        block: detail.block,
        exercises: [
          for (final exercise in detail.exercises)
            SessionExerciseView(
              sessionExercise: exercise.sessionExercise,
              exercise: exercise.exercise,
              sets: [
                for (final set in exercise.sets)
                  if (set.id == setId) update(set) else set,
              ],
            ),
        ],
      );
    });
  }

  void _scheduleSave(int setId) {
    _saveTimers.remove(setId)?.cancel();
    _saveTimers[setId] = Timer(const Duration(milliseconds: 400), () {
      _saveTimers.remove(setId);
      unawaited(_persistInput(setId));
    });
  }

  Future<bool> _persistInput(int setId, {bool? completed}) async {
    final set = _setForId(setId);
    if (set == null) return false;
    final input = _inputFor(set);
    final view = _viewForSetId(setId);
    final unilateral = view != null && _isUnilateral(view);
    final isCompleted = completed ?? set.completed;
    try {
      await ref
          .read(repositoryProvider)
          .updateSet(
            setId,
            // Actuals belong to logged sets only; unlogged drafts stay in the
            // in-memory inputs and must not be persisted as performance.
            actualWeight: isCompleted
                ? _savedWeightFor(view, input)
                : set.actualWeight,
            actualReps: isCompleted ? input.reps : set.actualReps,
            actualRir: isCompleted ? input.rir : set.actualRir,
            completed: isCompleted,
            leftWeight: isCompleted && unilateral ? input.leftWeight : null,
            rightWeight: isCompleted && unilateral ? input.rightWeight : null,
            clearSideWeights: !unilateral,
          );
      return true;
    } catch (error) {
      if (!mounted) return false;
      _showError('Could not save this set: $error');
      return false;
    }
  }

  Future<bool> _persistAll() async {
    final detail = _detail;
    if (detail == null) return true;
    var saved = true;
    for (final set in _workingSets(detail)) {
      _saveTimers.remove(set.id)?.cancel();
      if (!await _persistInput(set.id)) saved = false;
    }
    return saved;
  }

  void _showMessage(String message) {
    if (!mounted) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    messenger?.hideCurrentSnackBar();
    Haptics.tap();
    messenger?.showSnackBar(SnackBar(content: Text(message)));
  }

  void _showError(String message) {
    if (!mounted) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    messenger?.hideCurrentSnackBar();
    Haptics.warning();
    messenger?.showSnackBar(SnackBar(content: Text(message)));
  }

  // ---------------------------------------------------------------------------
  // Steppers
  // ---------------------------------------------------------------------------

  void _stepWeight(int direction) {
    final view = _currentView;
    final set = _currentSet;
    if (view == null || set == null) return;
    final input = _inputFor(set);
    final equipment = view.exercise.equipment;

    if (equipment == EquipmentType.bodyweight) {
      final next = ((input.weight ?? 0) + direction * 2.5).clamp(0.0, 200.0);
      Haptics.tap();
      setState(() => input.weight = next.toDouble());
      _scheduleSave(set.id);
      return;
    }

    if (input.weight == null) {
      if (direction > 0) {
        Haptics.tap();
        unawaited(_promptStartingWeight());
      }
      return;
    }

    final ladder = _inventory.ladderFor(equipment);
    // The ladder decides: barbell previousLoad reaches 0 (empty bar) on its
    // own, while a dumbbell at its lightest pair has no lighter step and
    // must not step down to an unusable 0 kg.
    final next = direction > 0
        ? ladder.nextLoad(input.weight!)
        : ladder.previousLoad(input.weight!);
    if (next == null) return;
    Haptics.tap();
    setState(() => input.weight = next);
    _scheduleSave(set.id);
  }

  bool get _canStepWeightUp {
    final view = _currentView;
    final set = _currentSet;
    if (view == null || set == null) return false;
    final input = _inputFor(set);
    if (view.exercise.equipment == EquipmentType.bodyweight) return true;
    final ladder = _inventory.ladderFor(view.exercise.equipment);
    if (input.weight == null) return ladder.nextLoad(0) != null;
    return ladder.nextLoad(input.weight!) != null;
  }

  bool get _canStepWeightDown {
    final view = _currentView;
    final set = _currentSet;
    if (view == null || set == null) return false;
    final input = _inputFor(set);
    if (view.exercise.equipment == EquipmentType.bodyweight) {
      return (input.weight ?? 0) > 0;
    }
    if (input.weight == null) return false;
    return _inventory
            .ladderFor(view.exercise.equipment)
            .previousLoad(input.weight!) !=
        null;
  }

  void _stepReps(int direction) {
    final set = _currentSet;
    if (set == null) return;
    final input = _inputFor(set);
    Haptics.tap();
    setState(() => input.reps = math.max(1, input.reps + direction));
    _scheduleSave(set.id);
  }

  void _setRir(int rir) {
    final set = _currentSet;
    if (set == null) return;
    final input = _inputFor(set);
    setState(() => input.rir = rir);
    _scheduleSave(set.id);
  }

  /// Handles a Left/Right stepper tap for a unilateral set. [desired] is the
  /// weight the stepper asked for; like [_stepWeight], the actual step is
  /// taken on the equipment ladder (bodyweight steps by the asked amount),
  /// and the single weight kept in sync as the mean of the two sides.
  void _onSideWeightChanged(bool isLeft, double desired) {
    final view = _currentView;
    final set = _currentSet;
    if (view == null || set == null) return;
    final input = _inputFor(set);
    final equipment = view.exercise.equipment;
    final current = isLeft ? input.leftWeight : input.rightWeight;

    if (equipment == EquipmentType.bodyweight) {
      final next = desired.clamp(0.0, 200.0).toDouble();
      Haptics.tap();
      setState(() {
        if (isLeft) {
          input.leftWeight = next;
        } else {
          input.rightWeight = next;
        }
        _syncUnilateralWeight(input);
      });
      _scheduleSave(set.id);
      return;
    }

    if (current == null) {
      if (desired > 0) {
        Haptics.tap();
        unawaited(_promptStartingWeight());
      }
      return;
    }

    final ladder = _inventory.ladderFor(equipment);
    final next = desired >= current
        ? ladder.nextLoad(current)
        : ladder.previousLoad(current);
    if (next == null) return;
    Haptics.tap();
    setState(() {
      if (isLeft) {
        input.leftWeight = next;
      } else {
        input.rightWeight = next;
      }
      _syncUnilateralWeight(input);
    });
    _scheduleSave(set.id);
  }

  Future<void> _selectSetType(String value) async {
    final set = _currentSet;
    if (set == null) return;
    final input = _inputFor(set);
    Haptics.tap();
    try {
      await ref
          .read(repositoryProvider)
          .updateSet(
            set.id,
            actualWeight: set.completed ? input.weight : set.actualWeight,
            actualReps: set.completed ? input.reps : set.actualReps,
            actualRir: set.completed ? input.rir : set.actualRir,
            completed: set.completed,
            setType: value,
          );
    } catch (error) {
      if (!mounted) return;
      _showError('Could not save this set: $error');
      return;
    }
    if (!mounted) return;
    final detail = _detail;
    if (detail == null) return;
    final updated = SessionDetail(
      session: detail.session,
      routineName: detail.routineName,
      block: detail.block,
      exercises: [
        for (final exercise in detail.exercises)
          if (exercise.sessionExercise.id == set.sessionExerciseId)
            SessionExerciseView(
              sessionExercise: exercise.sessionExercise,
              exercise: exercise.exercise,
              sets: _renumberSets([
                for (final item in exercise.sets)
                  item.id == set.id
                      ? item.copyWith(
                          setType: value,
                          isWarmup: value == 'warmup',
                        )
                      : item,
              ]),
            )
          else
            exercise,
      ],
    );
    final pendingNext = _nextSetId == null
        ? null
        : _findWorkingIncomplete(updated, _nextSetId!);
    setState(() {
      _detail = updated;
      _nextSetId = pendingNext?.id ?? _firstIncomplete(updated)?.id;
    });
  }

  List<SetLog> _renumberSets(List<SetLog> sets) {
    final warmups = sets.where((set) => set.isWarmup).toList();
    final working = sets.where((set) => !set.isWarmup).toList();
    final ordered = [...warmups, ...working];
    return [
      for (var index = 0; index < ordered.length; index++)
        ordered[index].setNumber == index + 1
            ? ordered[index]
            : ordered[index].copyWith(setNumber: index + 1),
    ];
  }

  // ---------------------------------------------------------------------------
  // Starting weight and target edits
  // ---------------------------------------------------------------------------

  Future<bool> _promptStartingWeight() async {
    final view = _currentView;
    final set = _currentSet;
    if (view == null || set == null) return false;
    final input = _inputFor(set);
    final weight = await showStartingWeightSheet(
      context,
      exercise: view.exercise,
      inventory: _inventory,
      initialWeight: set.targetWeight ?? input.weight,
    );
    if (weight == null) return false;
    if (!mounted) return false;
    await _applyStartingWeight(view, weight);
    return true;
  }

  Future<void> _applyStartingWeight(
    SessionExerciseView view,
    double weight,
  ) async {
    for (final set in view.sets) {
      if (set.isWarmup || set.targetWeight != null) continue;
      final input = _inputFor(set);
      input.weight = weight;
      if (_isUnilateral(view)) {
        input
          ..leftWeight = weight
          ..rightWeight = weight;
      }
      _replaceSet(set.id, (current) => current.copyWith(targetWeight: weight));
      try {
        await ref
            .read(repositoryProvider)
            .updateSet(
              set.id,
              actualWeight: set.actualWeight,
              actualReps: set.actualReps,
              actualRir: set.actualRir,
              completed: set.completed,
              targetWeight: weight,
            );
      } catch (error) {
        if (!mounted) return;
        _showError('Could not save the starting weight: $error');
        return;
      }
    }
    if (view.exercise.startingWeight == null) {
      try {
        await ref
            .read(repositoryProvider)
            .setExerciseStartingWeight(view.exercise.id, weight);
      } catch (error) {
        debugPrint('Could not store the exercise starting weight: $error');
      }
    }
  }

  Future<void> _showTargetEditor() async {
    final view = _currentView;
    final set = _currentSet;
    if (view == null || set == null) return;
    if (set.completed) {
      _showMessage(
        'Logged sets keep their original target. Edit what you did instead.',
      );
      return;
    }
    if (set.targetWeight == null &&
        view.exercise.equipment != EquipmentType.bodyweight) {
      await _promptStartingWeight();
      return;
    }
    final result = await showTargetEditorSheet(
      context,
      exercise: view.exercise,
      inventory: _inventory,
      weight: set.targetWeight,
      reps: set.targetReps,
      rir: set.targetRir,
      repMin: view.sessionExercise.repMin,
      repMax: view.sessionExercise.repMax,
    );
    if (result == null) return;
    if (!mounted) return;
    await _applyTargetEdit(view, set, result);
  }

  Future<void> _applyTargetEdit(
    SessionExerciseView view,
    SetLog set,
    TargetEdit edit,
  ) async {
    final input = _inputFor(set);
    if (!set.completed) {
      input
        ..weight = edit.weight
        ..reps = edit.reps
        ..rir = edit.rir;
      if (_isUnilateral(view)) {
        input
          ..leftWeight = edit.weight
          ..rightWeight = edit.weight;
      }
    }
    // Actuals are only written when a set is logged. Preserve whatever was
    // already stored instead of copying the new target into the actual fields.
    final actualWeight = set.completed ? input.weight : set.actualWeight;
    final actualReps = set.completed ? input.reps : set.actualReps;
    final actualRir = set.completed ? input.rir : set.actualRir;
    _replaceSet(
      set.id,
      (current) => current.copyWith(
        targetWeight: edit.weight,
        targetReps: edit.reps,
        targetRir: edit.rir,
        // Original targets are deliberately NOT rewritten: they are the
        // immutable grading benchmark (see SetLog). Editing today's target
        // changes what the lifter aims at, not the yardstick the engine
        // grades the finished session against.
        actualWeight: actualWeight,
        actualReps: actualReps,
        actualRir: actualRir,
      ),
    );
    try {
      await ref
          .read(repositoryProvider)
          .updateSet(
            set.id,
            actualWeight: actualWeight,
            actualReps: actualReps,
            actualRir: actualRir,
            completed: set.completed,
            targetWeight: edit.weight,
            targetReps: edit.reps,
            targetRir: edit.rir,
          );
    } catch (error) {
      if (!mounted) return;
      _showError('Could not save the target: $error');
      return;
    }

    for (final sibling in view.sets) {
      if (sibling.id == set.id || sibling.completed || sibling.isWarmup) {
        continue;
      }
      final siblingInput = _inputFor(sibling);
      siblingInput.weight = edit.weight;
      if (_isUnilateral(view)) {
        siblingInput
          ..leftWeight = edit.weight
          ..rightWeight = edit.weight;
      }
      _replaceSet(
        sibling.id,
        (current) => current.copyWith(targetWeight: edit.weight),
      );
      try {
        await ref
            .read(repositoryProvider)
            .updateSet(
              sibling.id,
              actualWeight: sibling.actualWeight,
              actualReps: sibling.actualReps,
              actualRir: sibling.actualRir,
              completed: sibling.completed,
              targetWeight: edit.weight,
            );
      } catch (error) {
        debugPrint('Could not update a sibling target: $error');
      }
    }

    if (view.exercise.startingWeight == null &&
        edit.weight != null &&
        view.exercise.equipment != EquipmentType.bodyweight) {
      try {
        await ref
            .read(repositoryProvider)
            .setExerciseStartingWeight(view.exercise.id, edit.weight!);
      } catch (error) {
        debugPrint('Could not store the exercise starting weight: $error');
      }
    }

    if (_adjustmentSetId == set.id) {
      setState(() {
        _adjustment = null;
        _adjustmentSetId = null;
      });
    }
    if (mounted) {
      Haptics.success();
      _showMessage('Target updated.');
    }
  }

  // ---------------------------------------------------------------------------
  // Logging and live adjustment
  // ---------------------------------------------------------------------------

  Future<void> _logCurrentSet() async {
    if (_logging || _finishing) return;
    _logging = true;
    try {
      await _logCurrentSetBody();
    } finally {
      _logging = false;
    }
  }

  Future<void> _logCurrentSetBody() async {
    final view = _currentView;
    final set = _currentSet;
    if (view == null || set == null) return;
    final input = _inputFor(set);

    if (view.exercise.equipment != EquipmentType.bodyweight &&
        input.weight == null) {
      final saved = await _promptStartingWeight();
      if (!saved) return;
      if (!mounted) return;
    }

    final unilateral = _isUnilateral(view);
    if (unilateral) {
      input.leftWeight ??= input.weight;
      input.rightWeight ??= input.weight;
    }
    final weight = unilateral
        ? (_savedWeightFor(view, input) ??
              (view.exercise.equipment == EquipmentType.bodyweight
                  ? 0.0
                  : null))
        : view.exercise.equipment == EquipmentType.bodyweight
        ? (input.weight ?? 0)
        : input.weight;
    if (weight == null) return;
    if (input.reps <= 0) {
      _showError('Enter at least one rep before logging this set.');
      return;
    }

    if (set.completed) {
      await _saveEditedSet(set);
      return;
    }

    _saveTimers.remove(set.id)?.cancel();
    try {
      await ref
          .read(repositoryProvider)
          .updateSet(
            set.id,
            actualWeight: weight,
            actualReps: input.reps,
            actualRir: input.rir,
            completed: true,
            targetWeight: set.targetWeight == null ? weight : null,
            leftWeight: unilateral ? input.leftWeight : null,
            rightWeight: unilateral ? input.rightWeight : null,
            clearSideWeights: !unilateral,
          );
    } catch (error) {
      if (!mounted) return;
      _showError('Could not log this set: $error');
      return;
    }
    if (!mounted) return;

    _replaceSet(
      set.id,
      (current) => current.copyWith(
        actualWeight: weight,
        actualReps: input.reps,
        actualRir: input.rir,
        targetWeight: current.targetWeight ?? weight,
        completed: true,
        completedAt: DateTime.now(),
        leftWeight: unilateral ? input.leftWeight : current.leftWeight,
        rightWeight: unilateral ? input.rightWeight : current.rightWeight,
      ),
    );
    Haptics.success();

    if (_adjustmentSetId == set.id) {
      setState(() {
        _adjustment = null;
        _adjustmentSetId = null;
      });
    }

    final detail = _detail;
    // Supersets alternate: after logging one side of a superset, the partner
    // exercise's next set comes before this exercise's next set. Fall back
    // to the usual in-order advancement when no partner set remains.
    final partnerNext = detail == null
        ? null
        : _supersetPartnerNext(detail, view);
    final next =
        partnerNext ??
        (detail == null ? null : _nextIncompleteAfter(detail, set.id));
    final sameExerciseNext =
        next != null && next.sessionExerciseId == set.sessionExerciseId
        ? next
        : null;

    if (sameExerciseNext != null) {
      final nextInput = _inputFor(sameExerciseNext);
      // In-session adjustments chain off the *current* target (including any
      // adjustment the lifter already accepted for this set), because the
      // question is "how did this set compare with what was asked of it
      // just now". Whole-workout grading deliberately uses the immutable
      // original targets instead, so accepted adjustments cannot erase a
      // miss from the progression decision.
      final performed = AutoSetTarget(
        setNumber: _displaySetNumber(view, set),
        weight: weight,
        reps: set.targetReps,
        rir: set.targetRir,
      );
      final nextTarget = AutoSetTarget(
        setNumber: _displaySetNumber(view, sameExerciseNext),
        weight: nextInput.weight ?? sameExerciseNext.targetWeight,
        reps: sameExerciseNext.targetReps,
        rir: sameExerciseNext.targetRir,
      );
      final result = _engine.adjustNextSet(
        equipment: view.exercise.equipment,
        repMin: view.sessionExercise.repMin,
        repMax: view.sessionExercise.repMax,
        performed: performed,
        actualReps: input.reps,
        actualRir: input.rir,
        next: nextTarget,
        atMaxLoad: _isAtMaxLoad(view.exercise.equipment, weight),
        profile: ExerciseProfile.forExercise(view.exercise),
      );
      if (result.changed) {
        _offerAdjustment(sameExerciseNext, result);
      }
    }

    if (!mounted) return;
    setState(() {
      _lastLoggedSetId = set.id;
      _nextSetId = next?.id;
    });
    _startRest(
      view.sessionExercise.restSeconds,
      view.exercise.name,
      _displaySetNumber(view, set),
      next?.id,
      routineExerciseId: view.sessionExercise.routineExerciseId,
      recordObservation: !set.isWarmup,
    );
  }

  Future<void> _saveEditedSet(SetLog set) async {
    final input = _inputFor(set);
    final view = _viewForSetId(set.id);
    if (view == null) return;
    final unilateral = _isUnilateral(view);
    final savedWeight = _savedWeightFor(view, input);
    _saveTimers.remove(set.id)?.cancel();
    try {
      await ref
          .read(repositoryProvider)
          .updateSet(
            set.id,
            actualWeight: savedWeight,
            actualReps: input.reps,
            actualRir: input.rir,
            completed: true,
            leftWeight: unilateral ? input.leftWeight : null,
            rightWeight: unilateral ? input.rightWeight : null,
            clearSideWeights: !unilateral,
          );
    } catch (error) {
      if (!mounted) return;
      _showError('Could not update this set: $error');
      return;
    }
    if (!mounted) return;
    _replaceSet(
      set.id,
      (current) => current.copyWith(
        actualWeight: savedWeight,
        actualReps: input.reps,
        actualRir: input.rir,
        leftWeight: unilateral ? input.leftWeight : current.leftWeight,
        rightWeight: unilateral ? input.rightWeight : current.rightWeight,
      ),
    );
    Haptics.success();
    _showMessage('Set updated.');
    final detail = _detail;
    final next = detail == null ? null : _firstIncomplete(detail);
    if (next != null) {
      _selectSet(next.id);
    } else {
      setState(() => _reviewMode = false);
    }
  }

  void _offerAdjustment(SetLog nextSet, AutoAdjustment adjustment) {
    if (!mounted) return;
    setState(() {
      _adjustment = adjustment;
      _adjustmentSetId = nextSet.id;
    });
  }

  Future<void> _applyAdjustment(
    SetLog nextSet,
    AutoAdjustment adjustment,
  ) async {
    final input = _inputFor(nextSet);
    input.reps = adjustment.adjusted.reps;
    // Never copy a target into the actuals of a set that was not performed.
    final actualReps = nextSet.actualReps;
    _replaceSet(
      nextSet.id,
      (current) => current.copyWith(
        targetReps: adjustment.adjusted.reps,
        actualReps: actualReps,
      ),
    );
    try {
      await ref
          .read(repositoryProvider)
          .updateSet(
            nextSet.id,
            actualWeight: nextSet.actualWeight,
            actualReps: actualReps,
            actualRir: nextSet.actualRir,
            completed: nextSet.completed,
            targetReps: adjustment.adjusted.reps,
          );
    } catch (error) {
      debugPrint('Could not apply the live adjustment: $error');
    }
    if (!mounted) return;
    setState(() {
      _adjustment = adjustment;
      _adjustmentSetId = nextSet.id;
    });
  }

  Future<void> _showAdjustmentSheet() async {
    final adjustment = _adjustment;
    final view = _currentView;
    if (adjustment == null || view == null) return;
    final adjustedSet = _adjustmentSetId == null
        ? null
        : _setForId(_adjustmentSetId!);
    final adjustedView = adjustedSet == null
        ? null
        : _viewForSetId(adjustedSet.id);
    final nextSetNumber = adjustedSet != null && adjustedView != null
        ? _displaySetNumber(adjustedView, adjustedSet)
        : adjustment.adjusted.setNumber;
    final decision = await showAdjustmentSheet(
      context,
      adjustment: adjustment,
      exerciseName: view.exercise.name,
      repMin: view.sessionExercise.repMin,
      repMax: view.sessionExercise.repMax,
      nextSetNumber: nextSetNumber,
    );
    if (decision == null) return;
    if (!mounted) return;
    if (decision == AdjustmentDecision.accept) {
      final setId = _adjustmentSetId;
      final nextSet = setId == null ? null : _setForId(setId);
      if (nextSet != null) {
        await _applyAdjustment(nextSet, adjustment);
        if (!mounted) return;
        setState(() {
          _adjustment = null;
          _adjustmentSetId = null;
        });
      } else {
        setState(() {
          _adjustment = null;
          _adjustmentSetId = null;
        });
      }
    } else {
      await _overrideAdjustment();
    }
  }

  Future<void> _overrideAdjustment() async {
    final adjustment = _adjustment;
    final setId = _adjustmentSetId;
    if (adjustment == null || setId == null) return;
    final set = _setForId(setId);
    if (set == null) return;
    final input = _inputFor(set);
    input.reps = adjustment.original.reps;
    final actualWeight = set.actualWeight;
    final actualReps = set.actualReps;
    final actualRir = set.actualRir;
    _replaceSet(
      setId,
      (current) => current.copyWith(
        targetReps: adjustment.original.reps,
        actualWeight: actualWeight,
        actualReps: actualReps,
        actualRir: actualRir,
      ),
    );
    try {
      await ref
          .read(repositoryProvider)
          .updateSet(
            setId,
            actualWeight: actualWeight,
            actualReps: actualReps,
            actualRir: actualRir,
            completed: set.completed,
            targetReps: adjustment.original.reps,
          );
    } catch (error) {
      debugPrint('Could not restore the original target: $error');
    }
    if (!mounted) return;
    setState(() {
      _adjustment = null;
      _adjustmentSetId = null;
    });
    _showMessage('Keeping the original target.');
  }

  bool _isAtMaxLoad(EquipmentType equipment, double? weight) {
    if (weight == null) return false;
    return _inventory.ladderFor(equipment).nextLoad(weight) == null;
  }

  // ---------------------------------------------------------------------------
  // Rest timer
  // ---------------------------------------------------------------------------

  void _startRest(
    int seconds,
    String exerciseName,
    int setNumber,
    int? nextSetId, {
    int? routineExerciseId,
    bool recordObservation = true,
  }) {
    // Logging the next set early (while peeking) ends the previous rest
    // implicitly: record how long it actually lasted first.
    _recordRestObservationIfNeeded();
    _restTimer?.cancel();
    final endsAt = DateTime.now().add(Duration(seconds: seconds));
    setState(() {
      _restVisible = true;
      _restMinimized = false;
      _restSoundPlayed = false;
      _restStartedAt = seconds > 0 ? DateTime.now() : null;
      _restRoutineExerciseId = routineExerciseId;
      _restRecordable = recordObservation;
      _restDone = false;
      _restEndsAt = endsAt;
      _restTotal = seconds;
      _restRemaining = seconds;
      _restRemainingNotifier.value = seconds;
      _restExerciseName = exerciseName;
      _restSetNumber = setNumber;
      _nextSetId = nextSetId;
    });
    if (seconds <= 0) {
      _endRest(advance: true);
      return;
    }
    _restTimer = Timer.periodic(const Duration(seconds: 1), _tickRest);
    if (_appInForeground) {
      _maybeRequestNotificationPermission();
    } else {
      final generation = ++_restNotificationGeneration;
      unawaited(_scheduleRestNotification(generation, exerciseName));
    }
  }

  void _maybeRequestNotificationPermission() {
    final settings = ref.read(settingsProvider).value;
    if (settings != null && !settings.notificationsEnabled) return;
    if (_permissionRequested) return;
    _permissionRequested = true;
    unawaited(_notifications.requestPermission());
  }

  void _tickRest(Timer timer) {
    if (!mounted) {
      timer.cancel();
      _restTimer = null;
      return;
    }
    final endsAt = _restEndsAt;
    if (endsAt == null) {
      timer.cancel();
      _restTimer = null;
      return;
    }
    final remainingMs = endsAt.difference(DateTime.now()).inMilliseconds;
    if (remainingMs <= 0) {
      timer.cancel();
      _restTimer = null;
      _restEndsAt = null;
      _restNotificationGeneration++;
      unawaited(_notifications.cancelRestDone());
      final wasMinimized = _restMinimized;
      setState(() {
        _restRemaining = 0;
        _restRemainingNotifier.value = 0;
        if (wasMinimized) {
          // Already on the logging screen: just clear the peek state. The
          // previewed next set stays selected; no advance needed.
          _restMinimized = false;
          _restDone = false;
          _restTotal = 0;
          _restExerciseName = '';
        } else {
          _restDone = true;
        }
      });
      // Fallback: normally the cue already fired at 1s remaining (below);
      // if the timer jumped straight past the last second (e.g. the
      // process was suspended), play it now instead.
      if (!_restSoundPlayed) {
        _restSoundPlayed = true;
        _playRestDoneCue();
      }
      Haptics.warning();
      if (wasMinimized) _showMessage('Rest complete — start when ready.');
      return;
    }
    final remaining = (remainingMs / 1000).ceil();
    if (remaining != _restRemaining) {
      _restRemaining = remaining;
      _restRemainingNotifier.value = remaining;
    }
    // Start the ~1s beep at 1s remaining so it lands as the timer ends.
    if (remaining == 1 && !_restSoundPlayed) {
      _restSoundPlayed = true;
      _playRestDoneCue();
    }
  }

  /// Audible end-of-rest cue so the lifter knows without looking at the
  /// screen (fires in the full rest view and while peeking). Follows the
  /// same Rest notifications toggle as the locked-screen notification.
  void _playRestDoneCue() {
    final settings = ref.read(settingsProvider).value;
    if (settings?.notificationsEnabled ?? true) {
      unawaited(_notifications.playRestDoneSound());
    }
  }

  Future<void> _scheduleRestNotification(
    int generation,
    String exerciseName,
  ) async {
    final settings = ref.read(settingsProvider).value;
    if (settings != null && !settings.notificationsEnabled) return;
    if (!_permissionRequested) {
      _permissionRequested = true;
      final granted = await _notifications.requestPermission();
      if (!granted) return;
    }
    if (!mounted || generation != _restNotificationGeneration) return;
    final endsAt = _restEndsAt;
    if (endsAt == null) return;
    final remaining = endsAt.difference(DateTime.now());
    if (remaining <= Duration.zero) return;
    await _notifications.scheduleRestDone(
      duration: remaining,
      exerciseName: exerciseName,
    );
  }

  void _adjustRest(int seconds) {
    final endsAt = _restEndsAt;
    if (_restRemaining <= 0 || endsAt == null) return;
    Haptics.tap();
    final adjusted = endsAt.add(Duration(seconds: seconds));
    final remainingMs = adjusted.difference(DateTime.now()).inMilliseconds;
    if (remainingMs <= 0) {
      _skipRest();
      return;
    }
    final remaining = (remainingMs / 1000).ceil();
    setState(() {
      _restEndsAt = adjusted;
      _restRemaining = remaining;
      _restRemainingNotifier.value = remaining;
      _restTotal = _restTotal + (seconds > 0 ? seconds : 0);
      // Extending past the last second re-arms the end-of-rest cue.
      if (remaining > 1) _restSoundPlayed = false;
    });
    final settings = ref.read(settingsProvider).value;
    if (!_appInForeground &&
        (settings == null || settings.notificationsEnabled)) {
      final generation = ++_restNotificationGeneration;
      unawaited(_scheduleRestNotification(generation, _restExerciseName));
    }
  }

  void _skipRest() {
    Haptics.light();
    _endRest(advance: true);
  }

  /// Chevron on the rest view: preview the logging screen for the next set
  /// *without* ending the rest. The countdown keeps running and stays
  /// visible as a chip in the bottom dock (see [_buildRestPeekChip]).
  void _peekNextSetDuringRest() {
    Haptics.light();
    final next = _validNextSetFrom(_detail, _nextSetId);
    setState(() {
      _restVisible = false;
      _restMinimized = true;
    });
    if (next != null) {
      _selectSet(next.id);
      return;
    }
    final detail = _detail;
    final first = detail == null ? null : _firstIncomplete(detail);
    if (first != null) _selectSet(first.id);
  }

  /// Back to the full rest view from the dock chip.
  void _restoreRestView() {
    Haptics.light();
    setState(() {
      _restVisible = true;
      _restMinimized = false;
    });
  }

  /// Skip from the dock chip: the next set is already on screen, so ending
  /// the rest must not advance again.
  void _skipRestWhilePeeking() {
    Haptics.light();
    _endRest(advance: false);
  }

  void _handleRestNotificationAction(String actionId) {
    if (!mounted || (!_restVisible && !_restMinimized)) return;
    if (actionId == NotificationService.restActionStartNextSet) {
      _skipRest();
    } else if (actionId == NotificationService.restActionSnooze30) {
      if (_restDone) {
        _snoozeCompletedRest();
      } else {
        _adjustRest(30);
      }
    }
  }

  /// Snoozing a finished rest extends the same rest so the learned-rest
  /// observation stays one continuous duration instead of two records.
  void _snoozeCompletedRest() {
    if (!mounted) return;
    _restTimer?.cancel();
    final endsAt = DateTime.now().add(const Duration(seconds: 30));
    setState(() {
      _restVisible = true;
      _restMinimized = false;
      _restSoundPlayed = false;
      _restDone = false;
      _restEndsAt = endsAt;
      _restTotal = _restTotal + 30;
      _restRemaining = 30;
      _restRemainingNotifier.value = 30;
    });
    _restTimer = Timer.periodic(const Duration(seconds: 1), _tickRest);
    final generation = ++_restNotificationGeneration;
    unawaited(_notifications.cancelRestDone());
    if (!_appInForeground) {
      unawaited(_scheduleRestNotification(generation, _restExerciseName));
    }
  }

  /// Folds the just-ended rest into the learned suggestion (see
  /// [GymRepository.recordRestObservation]). No-op unless a rest is being
  /// tracked, was recordable, and actually lasted at least 20s.
  void _recordRestObservationIfNeeded() {
    final startedAt = _restStartedAt;
    final routineExerciseId = _restRoutineExerciseId;
    if (startedAt == null || routineExerciseId == null || !_restRecordable) {
      return;
    }
    final actual = DateTime.now().difference(startedAt).inSeconds;
    if (actual < 20) return;
    unawaited(
      ref
          .read(repositoryProvider)
          .recordRestObservation(routineExerciseId, actual),
    );
  }

  void _endRest({required bool advance}) {
    _restNotificationGeneration++;
    _restTimer?.cancel();
    _restTimer = null;
    _restEndsAt = null;
    unawaited(_notifications.cancelRestDone());
    if (!mounted) return;
    _recordRestObservationIfNeeded();
    final next = _validNextSetFrom(_detail, _nextSetId);
    setState(() {
      _restVisible = false;
      _restMinimized = false;
      _restStartedAt = null;
      _restRoutineExerciseId = null;
      _restDone = false;
      _restTotal = 0;
      _restRemaining = 0;
      _restRemainingNotifier.value = 0;
      _restExerciseName = '';
    });
    if (!advance) return;
    if (next != null) {
      _selectSet(next.id);
      return;
    }
    final detail = _detail;
    final first = detail == null ? null : _firstIncomplete(detail);
    if (first != null) {
      _selectSet(first.id);
    }
  }

  // ---------------------------------------------------------------------------
  // Finish, discard and leave
  // ---------------------------------------------------------------------------

  Future<void> _confirmFinish() async {
    if (_finishing || _detail == null) return;
    final total = _totalSets;
    final done = _doneSets;
    if (done == 0) {
      _showError(
        'Log at least one set before finishing. Use Discard to cancel this '
        'workout.',
      );
      return;
    }
    final allDone = total > 0 && done == total;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Finish workout?'),
        content: Text(
          allDone
              ? 'All $total sets are logged. Overload will update your targets '
                    'for the next session.'
              : 'You logged $done of $total sets. Exercises without all sets '
                    'completed keep their current targets. Finish anyway?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(allDone ? 'Finish' : 'Finish anyway'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await _finishWorkout();
  }

  Future<void> _captureSessionPrs() async {
    final detail = _detail;
    if (detail == null) return;
    final ids = <int>{};
    final labels = <String>[];
    for (final exercise in detail.exercises) {
      final best = _sessionBestE1Rm(exercise);
      if (best <= 0) continue;
      PersonalRecords? records;
      try {
        records = await ref.read(
          personalRecordsProvider(exercise.exercise.id).future,
        );
      } catch (error) {
        debugPrint('Could not load personal records: $error');
        continue;
      }
      if (records != null &&
          records.bestEstimated1Rm > 0 &&
          best > records.bestEstimated1Rm) {
        ids.add(exercise.exercise.id);
        labels.add(exercise.exercise.name);
      }
    }
    if (!mounted) return;
    setState(() {
      _sessionPrExerciseIds = ids;
      _sessionPrLabels = labels;
    });
  }

  Future<void> _finishWorkout() async {
    setState(() => _finishing = true);
    try {
      if (!await _persistAll()) {
        setState(() => _finishing = false);
        _showError('Some sets could not be saved. Workout was not finished.');
        return;
      }
      await _captureSessionPrs();
      await ref.read(repositoryProvider).finishWorkout(widget.sessionId);
      Haptics.success();
      ref.read(workoutVersionProvider.notifier).bump();
      await _notifications.cancelRestDone();
      // A finished workout is a natural checkpoint: the auto-backup runs if
      // its interval has elapsed.
      unawaited(
        runAutoCloudBackup(
          ref.read(databaseProvider),
          ref.read(repositoryProvider),
        ),
      );
      if (!mounted) return;
      _leaveScreen(true);
    } catch (error) {
      if (!mounted) return;
      setState(() => _finishing = false);
      _showError('Could not finish workout: $error');
    }
  }

  Future<void> _confirmDiscard() async {
    if (_finishing) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Discard workout?'),
        content: const Text(
          'Every set logged in this workout will be deleted and your targets '
          'will stay the same.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Discard'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _finishing = true);
    try {
      for (final timer in _saveTimers.values) {
        timer.cancel();
      }
      _saveTimers.clear();
      await _notifications.cancelRestDone();
      await ref.read(repositoryProvider).discardWorkout(widget.sessionId);
      ref.read(workoutVersionProvider.notifier).bump();
      if (!mounted) return;
      _leaveScreen(false);
    } catch (error) {
      if (!mounted) return;
      setState(() => _finishing = false);
      _showError('Could not discard workout: $error');
    }
  }

  Future<void> _confirmLeave() async {
    if (_finishing) return;
    if (_detail == null) {
      // Loading / error / not-found: nothing to persist, just leave.
      Navigator.of(context).maybePop();
      return;
    }
    if (_leaveDialogOpen) return;
    _leaveDialogOpen = true;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Leave workout?'),
        content: const Text(
          'Your logged sets are saved. Overload keeps the workout open on the '
          'Today screen so you can resume it later.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Stay'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Leave'),
          ),
        ],
      ),
    );
    _leaveDialogOpen = false;
    if (confirmed != true || !mounted) return;
    if (!await _persistAll()) {
      _showError('Some sets could not be saved. Please try leaving again.');
      return;
    }
    if (!mounted) return;
    ref.read(workoutVersionProvider.notifier).bump();
    _leaveScreen(false);
  }

  void _leaveScreen(bool finished) {
    setState(() => _allowPop = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Navigator.of(context).pop(finished);
    });
  }

  // ---------------------------------------------------------------------------
  // Build
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final detail = _detail;
    return PopScope(
      canPop: _allowPop || detail == null,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        unawaited(_confirmLeave());
      },
      child: Scaffold(
        appBar: _buildAppBar(theme, detail),
        body: _buildBody(theme, detail),
        bottomNavigationBar: _buildBottomBar(theme, detail),
      ),
    );
  }

  PreferredSizeWidget _buildAppBar(ThemeData theme, SessionDetail? detail) {
    final scheme = theme.colorScheme;
    final view = _currentView;
    final set = _currentSet;
    final rest = _restVisible && detail != null;

    String title;
    String subtitle;
    if (rest) {
      title = 'Resting';
      subtitle = '$_restExerciseName · set $_restSetNumber logged';
    } else if (_allDone && !_reviewMode) {
      title = detail?.routineName ?? 'Workout';
      subtitle = 'All $_totalSets sets logged';
    } else if (_reviewMode) {
      title = 'Review set';
      subtitle = view == null
          ? 'Logged set'
          : set == null
          ? view.exercise.name
          : '${view.exercise.name} · '
                '${set.isWarmup ? 'warm-up' : 'set ${_displaySetNumber(view, set)}'}';
    } else if (view != null && set != null) {
      final working = view.sets.where((item) => !item.isWarmup).length;
      title = view.exercise.name;
      // Keep the subtitle to the set counter: the block pill beside it
      // needs the width, and the routine name truncates badly on phones.
      subtitle = set.isWarmup
          ? 'Warm-up · $working working sets'
          : 'Set ${_displaySetNumber(view, set)} of $working';
    } else {
      title = detail?.routineName ?? 'Workout';
      subtitle = 'Workout';
    }

    return AppBar(
      backgroundColor: scheme.surface,
      shape: Border(bottom: BorderSide(color: scheme.outlineVariant, width: 1)),
      leading: IconButton(
        tooltip: rest
            ? 'Preview next set'
            : _reviewMode
            ? 'Back to summary'
            : 'Leave workout',
        onPressed: _finishing
            ? null
            : () {
                if (rest) {
                  _peekNextSetDuringRest();
                } else if (_reviewMode) {
                  setState(() => _reviewMode = false);
                } else {
                  unawaited(_confirmLeave());
                }
              },
        icon: Icon(
          rest
              ? PhosphorIconsRegular.caretDown
              : _reviewMode
              ? PhosphorIconsRegular.arrowLeft
              : PhosphorIconsRegular.x,
        ),
      ),
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Flexible(
                child: Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0,
                  ),
                ),
              ),
              if (detail?.block != null) ...[
                const SizedBox(width: 6),
                BlockPill(block: detail?.block, compact: true),
              ],
            ],
          ),
        ],
      ),
      actions: [
        PopupMenuButton<String>(
          enabled: !_finishing,
          icon: const Icon(PhosphorIconsRegular.dotsThreeVertical),
          tooltip: 'Workout options',
          onSelected: (value) {
            switch (value) {
              case 'overview':
                unawaited(_showOverview());
                break;
              case 'target':
                unawaited(_showTargetEditor());
                break;
              case 'replace':
                final view = _currentView;
                if (view != null) {
                  unawaited(_replaceExerciseFlow(view.sessionExercise.id));
                }
                break;
              case 'finish':
                unawaited(_confirmFinish());
                break;
              case 'discard':
                unawaited(_confirmDiscard());
                break;
            }
          },
          itemBuilder: (context) {
            final currentView = _currentView;
            final canReplace =
                currentView != null &&
                currentView.sets
                    .where((set) => !set.isWarmup)
                    .every((set) => !set.completed);
            return [
              const PopupMenuItem(
                value: 'overview',
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(PhosphorIconsRegular.listBullets, size: 20),
                  title: Text('Workout overview'),
                ),
              ),
              PopupMenuItem(
                value: 'target',
                enabled:
                    !_restVisible &&
                    _currentSet != null &&
                    _currentSet?.completed != true &&
                    (!_allDone || _reviewMode),
                child: const ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    PhosphorIconsRegular.slidersHorizontal,
                    size: 20,
                  ),
                  title: Text('Edit today\'s target'),
                ),
              ),
              PopupMenuItem(
                value: 'replace',
                enabled: canReplace,
                child: const ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(PhosphorIconsRegular.arrowsLeftRight, size: 20),
                  title: Text('Replace exercise'),
                ),
              ),
              const PopupMenuItem(
                value: 'finish',
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(PhosphorIconsRegular.checkCircle, size: 20),
                  title: Text('Finish workout'),
                ),
              ),
              const PopupMenuItem(
                value: 'discard',
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(PhosphorIconsRegular.trash, size: 20),
                  title: Text('Discard workout'),
                ),
              ),
            ];
          },
        ),
      ],
    );
  }

  Widget _buildBody(ThemeData theme, SessionDetail? detail) {
    if (_loading) {
      return const ScreenSkeleton(header: false, rows: 2);
    }
    if (_error != null) {
      return ErrorState(error: _error!, onRetry: _load);
    }
    if (detail == null) {
      return const EmptyState(
        icon: PhosphorIconsRegular.warningCircle,
        title: 'Workout not found',
        message: 'This workout is no longer available.',
      );
    }
    final Widget body;
    final String bodyKey;
    if (_restVisible) {
      body = _buildRestBody(theme, detail);
      bodyKey = 'rest';
    } else if (_allDone && !_reviewMode) {
      body = FocusCompletionView(
        routineName: detail.routineName,
        done: _doneSets,
        total: _totalSets,
        elapsed: _elapsedNotifier.value,
        volume: _volume,
        onReview: () => unawaited(_showOverview()),
        prExerciseNames: _summaryPrLabels(detail),
        muscleVolumeByGroup: _muscleVolumeByGroup(detail),
        targetInputs: _nextTargetInputs(detail),
      );
      bodyKey = 'complete';
    } else {
      final set = _currentSet;
      final view = _currentView;
      if (set == null || view == null) {
        return const EmptyState(
          icon: PhosphorIconsRegular.listChecks,
          title: 'No sets in this workout',
          message: 'This workout does not contain any working sets.',
        );
      }
      body = _buildSetBody(theme, view, set);
      bodyKey = 'set-${set.id}';
    }
    // Reduced-motion harnesses (and the platform setting) swap views
    // directly so taps resolve in a single frame without outgoing duplicates.
    if (MediaQuery.disableAnimationsOf(context)) return body;
    return AnimatedSwitcher(
      duration: AppMotion.slow,
      reverseDuration: AppMotion.base,
      switchInCurve: AppMotion.standard,
      switchOutCurve: AppMotion.exit,
      transitionBuilder: (child, animation) => FadeTransition(
        opacity: animation,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0, 0.025),
            end: Offset.zero,
          ).animate(animation),
          child: child,
        ),
      ),
      child: KeyedSubtree(key: ValueKey(bodyKey), child: body),
    );
  }

  Widget _buildSetBody(ThemeData theme, SessionExerciseView view, SetLog set) {
    final scheme = theme.colorScheme;
    final input = _inputFor(set);
    final lastAsync = ref.watch(lastSetsProvider(view.exercise.id));
    final last = lastAsync.value ?? const <SetLog>[];
    final previousSets = last
        .where((set) => set.completed && !set.isWarmup)
        .toList(growable: false);
    final records = ref.watch(personalRecordsProvider(view.exercise.id)).value;
    final currentE1rm = input.weight != null && input.reps > 0
        ? rirAdjustedE1Rm(
            weight: input.weight!,
            reps: input.reps,
            rir: input.rir,
          )
        : 0.0;
    final isPr =
        records != null &&
        records.bestEstimated1Rm > 0 &&
        currentE1rm > records.bestEstimated1Rm;
    final lastTimeLabel = _lastTimeLabel(view.exercise, last);
    final deltaLabel = _repDeltaLabel(last, set.targetReps);
    final targetAtMax = _isAtMaxLoad(view.exercise.equipment, set.targetWeight);
    final targetSummary = loadSummaryFor(
      view.exercise.equipment,
      set.targetWeight,
      set.targetReps,
      set.targetRir,
    );
    final inputSummary = loadSummaryFor(
      view.exercise.equipment,
      input.weight,
      input.reps,
      input.rir,
    );
    final targetDiffers =
        input.reps != set.targetReps ||
        input.rir != set.targetRir ||
        !_sameWeight(input.weight, set.targetWeight);
    final workingSets = view.sets
        .where((item) => !item.isWarmup)
        .toList(growable: false);
    final workingDisplaySets = [
      for (var index = 0; index < workingSets.length; index++)
        workingSets[index].setNumber == index + 1
            ? workingSets[index]
            : workingSets[index].copyWith(setNumber: index + 1),
    ];
    final detail = _detail;
    final plateCue =
        view.exercise.equipment == EquipmentType.barbell &&
            input.weight != null &&
            input.weight! > 0
        ? platesPerSideSummary(_inventory.barbellLadder, input.weight)
        : null;
    String? weightStepLabel;
    if (input.weight != null) {
      if (view.exercise.equipment == EquipmentType.bodyweight) {
        weightStepLabel = 'STEP ±2.5 KG';
      } else {
        final next = _inventory
            .ladderFor(view.exercise.equipment)
            .nextLoad(input.weight!);
        if (next != null && next > input.weight!) {
          weightStepLabel = 'STEP ±${formatWeight(next - input.weight!)} KG';
        }
      }
    }
    final targetExplanation = AutoExplanation.decode(
      view.sessionExercise.whyJson,
    );
    final hasWarnings = targetExplanation?.warnings.isNotEmpty ?? false;
    final repsLabel = switch (view.sessionExercise.metricType) {
      'duration' => 'Seconds',
      'distance' => 'Meters',
      _ => 'Reps',
    };
    final unilateral = _isUnilateral(view);
    final sideLadder = _inventory.ladderFor(view.exercise.equipment);
    bool canSideDown(double? value) {
      if (view.exercise.equipment == EquipmentType.bodyweight) {
        return (value ?? 0) > 0;
      }
      return value != null &&
          value > 0 &&
          sideLadder.previousLoad(value) != null;
    }

    bool canSideUp(double? value) {
      if (view.exercise.equipment == EquipmentType.bodyweight) {
        return (value ?? 0) < 200;
      }
      return sideLadder.nextLoad(value ?? 0) != null;
    }

    final hasExerciseNotes =
        view.exercise.notes != null && view.exercise.notes!.trim().isNotEmpty;
    final motionPattern = motionKindFor(
      name: view.exercise.name,
      equipment: view.exercise.equipment,
      muscleGroup: view.exercise.muscleGroup,
      override: view.exercise.motionOverride,
    ).label.toUpperCase();
    // Warm-up ramp sets carry setType 'warmup'; keep the chip selection
    // correct even for a warm-up set still flagged with the default type.
    final currentSetType =
        set.isWarmup &&
            set.setType != 'warmup' &&
            set.setType != 'failure' &&
            set.setType != 'drop'
        ? 'warmup'
        : set.setType;
    const setTypeOptions = <(String, String)>[
      ('normal', 'Normal'),
      ('warmup', 'Warm-up'),
      ('failure', 'Failure'),
      ('drop', 'Drop'),
    ];

    Widget setTypeChip(String value, String label) {
      final selected = currentSetType == value;
      final tokens = theme.extension<OverloadTokens>();
      // Keycap chip (`.keycap`): mint-tinted when selected, like the
      // concept's NORMAL/WARM-UP/FAILURE/DROP row.
      return Semantics(
        button: true,
        selected: selected,
        label: label,
        excludeSemantics: true,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: () => unawaited(_selectSetType(value)),
            child: Container(
              // No alignment: shrink-wraps to the label so the chips sit in
              // one compact horizontal row instead of stretching full-width.
              constraints: const BoxConstraints(minHeight: 44),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
              decoration: BoxDecoration(
                color: selected
                    ? tokens?.mintDim
                    : (tokens?.keycap ?? scheme.surfaceContainer),
                border: Border.all(
                  color: selected
                      ? scheme.secondary.withValues(alpha: 0.5)
                      : (tokens?.keycapBorder ?? scheme.outlineVariant),
                ),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                label.toUpperCase(),
                style: TextStyle(
                  fontFamily: AppTheme.monoFontFamily,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.5,
                  color: selected ? scheme.secondary : scheme.onSurface,
                ),
              ),
            ),
          ),
        ),
      );
    }

    Widget padded(Widget child) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: child,
    );

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(0, 6, 0, 26),
      children: [
        if (detail != null && detail.exercises.length > 1) ...[
          _ExerciseStrip(
            exercises: detail.exercises,
            currentExerciseId: view.sessionExercise.id,
            onSelect: (exercise) {
              final sets = exercise.sets
                  .where((item) => !item.isWarmup)
                  .toList();
              if (sets.isEmpty) return;
              final next = sets.firstWhere(
                (item) => !item.completed,
                orElse: () => sets.last,
              );
              _selectSet(next.id);
            },
          ),
          const SizedBox(height: 10),
        ],
        padded(
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: ValueListenableBuilder<Duration>(
              valueListenable: _elapsedNotifier,
              builder: (context, elapsed, _) => FocusProgressRow(
                done: _doneSets,
                total: _totalSets,
                elapsed: elapsed,
              ),
            ),
          ),
        ),
        if (detail?.block?.isDeload == true) ...[
          const SizedBox(height: 10),
          padded(const _DeloadBanner()),
        ],
        if (_reviewMode) ...[
          const SizedBox(height: 10),
          padded(
            ReviewBanner(
              allDone: _allDone,
              onBack: () => setState(() => _reviewMode = false),
            ),
          ),
        ],
        if (_adjustment != null && _adjustmentSetId == set.id) ...[
          const SizedBox(height: 12),
          padded(
            AdjustmentBanner(
              adjustment: _adjustment!,
              onReview: () => unawaited(_showAdjustmentSheet()),
            ),
          ),
        ],
        const SizedBox(height: 12),
        padded(
          FocusHero(
            equipment: view.exercise.equipment,
            weight: set.targetWeight,
            reps: set.targetReps,
            rir: set.targetRir,
            atMaxLoad: targetAtMax,
            lastTimeLabel: lastTimeLabel,
            deltaLabel: deltaLabel,
            plateCue: plateCue,
            hasWarnings: hasWarnings,
            isPr: isPr,
            onWhy: () => unawaited(_showWhy()),
            onEditTarget: () => unawaited(_showTargetEditor()),
          ),
        ),
        const SizedBox(height: 10),
        if (hasExerciseNotes) ...[
          padded(
            Container(
              padding: const EdgeInsets.all(13),
              decoration: tactileWellDecoration(theme, radius: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    PhosphorIconsRegular.note,
                    size: 16,
                    color: scheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      view.exercise.notes!.trim(),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                        height: 1.45,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
        ],
        padded(
          _MovementPanel(
            patternLabel: motionPattern,
            collapsed: _movementCollapsed,
            onToggle: () =>
                setState(() => _movementCollapsed = !_movementCollapsed),
            tempoScale: _tempoScale,
            onTempoChanged: (value) {
              Haptics.tap();
              setState(() => _tempoScale = value);
            },
            child: ExerciseAnimation(
              key: ValueKey('anim-${view.sessionExercise.id}-${set.id}'),
              exercise: view.exercise,
              tempoScale: _tempoScale,
              // Compact in the logger: the effort and stepper pods must stay
              // reachable above the fold. When the exercise carries its own
              // notes (shown in the well above), the generic cue line is
              // suppressed so instructions don't stack up twice.
              height: 104,
              showCue: !hasExerciseNotes,
            ),
          ),
        ),
        const SizedBox(height: 10),
        padded(
          FocusSetTable(
            equipment: view.exercise.equipment,
            sets: workingDisplaySets,
            currentSetId: set.id,
            currentWeight: input.weight,
            currentReps: input.reps,
            currentRir: input.rir,
            previousSets: previousSets,
            onSelect: (id) => _selectSet(id),
          ),
        ),
        const SizedBox(height: 10),
        padded(
          FocusEffortCard(
            rir: input.rir,
            targetRir: set.targetRir,
            onChanged: _setRir,
          ),
        ),
        const SizedBox(height: 10),
        padded(
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (value, label) in setTypeOptions)
                setTypeChip(value, label),
            ],
          ),
        ),
        const SizedBox(height: 10),
        padded(
          FocusSteppersCard(
            equipment: view.exercise.equipment,
            weightValue: input.weight == null
                ? '—'
                : formatWeight(input.weight),
            onWeightDown: () => _stepWeight(-1),
            onWeightUp: () => _stepWeight(1),
            canWeightDown: _canStepWeightDown,
            canWeightUp: _canStepWeightUp,
            reps: input.reps,
            repMin: view.sessionExercise.repMin,
            repMax: view.sessionExercise.repMax,
            onRepsDown: () => _stepReps(-1),
            onRepsUp: () => _stepReps(1),
            weightStepLabel: weightStepLabel,
            repsLabel: repsLabel,
            leftWeight: unilateral ? input.leftWeight : null,
            rightWeight: unilateral ? input.rightWeight : null,
            onLeftChanged: unilateral
                ? (value) => _onSideWeightChanged(true, value)
                : null,
            onRightChanged: unilateral
                ? (value) => _onSideWeightChanged(false, value)
                : null,
            canLeftDown: unilateral && canSideDown(input.leftWeight),
            canLeftUp: unilateral && canSideUp(input.leftWeight),
            canRightDown: unilateral && canSideDown(input.rightWeight),
            canRightUp: unilateral && canSideUp(input.rightWeight),
          ),
        ),
        const SizedBox(height: 7),
        padded(
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: PlateBreakdown(
              exercise: view.exercise,
              weight: input.weight,
              compact: true,
            ),
          ),
        ),
        if (targetDiffers) ...[
          const SizedBox(height: 10),
          padded(
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: tactileWellDecoration(theme, radius: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    PhosphorIconsRegular.notePencil,
                    size: 16,
                    color: scheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      'Logging $inputSummary · prescribed $targetSummary',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildRestBody(ThemeData theme, SessionDetail detail) {
    final loggedSetId = _lastLoggedSetId ?? _currentSetId;
    final loggedSet = loggedSetId == null ? null : _setForId(loggedSetId);
    final loggedView = loggedSetId == null ? null : _viewForSetId(loggedSetId);
    final next = _nextSetId == null ? null : _setForId(_nextSetId!);
    final nextView = _nextSetId == null ? null : _viewForSetId(_nextSetId!);
    final sameExercise =
        next != null &&
        loggedView != null &&
        next.sessionExerciseId == loggedView.sessionExercise.id;

    final loggedSummary = loggedSet == null || loggedView == null
        ? 'Set logged'
        : loadSummaryFor(
            loggedView.exercise.equipment,
            loggedSet.actualWeight ?? loggedSet.targetWeight,
            loggedSet.actualReps ?? loggedSet.targetReps,
            loggedSet.actualRir ?? loggedSet.targetRir,
          );
    final setTotal = loggedView == null
        ? _restSetNumber
        : loggedView.sets.where((item) => !item.isWarmup).length;
    final setDots = loggedView == null
        ? const <bool>[]
        : [
            for (final item in loggedView.sets)
              if (!item.isWarmup) item.completed,
          ];

    final title = next == null
        ? 'That was the last set.'
        : sameExercise
        ? 'Breathe. Set ${_displaySetNumber(nextView!, next)} is ready.'
        : 'Breathe. ${nextView!.exercise.name} is next.';
    final subtitle = _restDone
        ? 'Rest complete — start when you are ready.'
        : 'Rest is optional. Start early if you feel ready.';
    final pendingForNext = next != null && _adjustmentSetId == next.id
        ? _adjustment
        : null;
    final nextSummary = next == null || nextView == null
        ? null
        : loadSummaryFor(
            nextView.exercise.equipment,
            next.targetWeight,
            pendingForNext?.adjusted.reps ?? next.targetReps,
            pendingForNext?.adjusted.rir ?? next.targetRir,
          );
    final nextFooter = next == null || nextView == null
        ? null
        : '${nextView.exercise.name} · '
              '${restLabel(nextView.sessionExercise.restSeconds)} rest';
    final nextLabel = next == null
        ? null
        : sameExercise
        ? 'UP NEXT · SET ${_displaySetNumber(nextView!, next)}'
        : 'UP NEXT · ${nextView!.exercise.name.toUpperCase()}';

    return ValueListenableBuilder<int>(
      valueListenable: _restRemainingNotifier,
      builder: (context, remaining, _) => FocusRestView(
        exerciseName: _restExerciseName.isEmpty
            ? (loggedView?.exercise.name ?? 'Exercise')
            : _restExerciseName,
        setNumber: _restSetNumber,
        setTotal: setTotal,
        loggedSummary: loggedSummary,
        remaining: remaining,
        total: _restTotal,
        done: _restDone,
        setDots: setDots,
        title: title,
        subtitle: subtitle,
        nextSummary: nextSummary,
        nextFooter: nextFooter,
        nextLabel: nextLabel,
        nextExercise: next != null && nextView != null && !sameExercise
            ? nextView.exercise
            : null,
        adjustment: _adjustment,
        onReviewAdjustment: _adjustment == null
            ? null
            : () => unawaited(_showAdjustmentSheet()),
        onAddTime: () => _adjustRest(30),
        onSubtractTime: () => _adjustRest(-15),
        onSkipRest: _skipRest,
      ),
    );
  }

  Widget? _buildBottomBar(ThemeData theme, SessionDetail? detail) {
    if (_loading || _error != null || detail == null) return null;
    if (_restVisible) {
      final next = _nextSetId == null ? null : _setForId(_nextSetId!);
      final nextView = _nextSetId == null ? null : _viewForSetId(_nextSetId!);
      final sameExercise =
          next != null &&
          _currentSet != null &&
          next.sessionExerciseId == _currentSet!.sessionExerciseId;
      final label = next == null
          ? (_allDone ? 'View workout summary' : 'Continue workout')
          : sameExercise && nextView != null
          ? 'Start set ${_displaySetNumber(nextView, next)} now'
          : 'Start ${nextView?.exercise.name ?? 'next exercise'}';
      return _bottomShell(
        theme,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            EngageButton(
              label: label,
              icon: PhosphorIconsFill.play,
              busy: _finishing,
              onPressed: _finishing ? null : _skipRest,
            ),
            if (_restDone) ...[
              const SizedBox(height: 7),
              Text(
                'Rest complete — start when ready.',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ],
        ),
      );
    }

    if (_allDone && !_reviewMode) {
      return _bottomShell(
        theme,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            EngageButton(
              label: _finishing ? 'Finishing…' : 'Finish workout',
              icon: PhosphorIconsRegular.check,
              busy: _finishing,
              onPressed: _finishing ? null : _confirmFinish,
            ),
            const SizedBox(height: 7),
            Text(
              '$_doneSets sets logged · targets update on finish',
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      );
    }

    final view = _currentView;
    final set = _currentSet;
    if (view == null || set == null) return null;
    final input = _inputFor(set);
    final needsWeight =
        view.exercise.equipment != EquipmentType.bodyweight &&
        input.weight == null;
    final isEditing = set.completed;
    final restSeconds = view.sessionExercise.restSeconds;
    final label = needsWeight
        ? 'Set starting weight'
        : isEditing
        ? 'Save set changes'
        : restSeconds > 0
        ? 'Log set · rest ${restLabel(restSeconds)}'
        : 'Log set';
    final targetSummary = loadSummaryFor(
      view.exercise.equipment,
      set.targetWeight,
      set.targetReps,
      set.targetRir,
    );
    final inputSummary = loadSummaryFor(
      view.exercise.equipment,
      input.weight,
      input.reps,
      input.rir,
    );
    final differs =
        input.reps != set.targetReps ||
        input.rir != set.targetRir ||
        !_sameWeight(input.weight, set.targetWeight);
    final hint = needsWeight
        ? 'Enter it once — Overload remembers it.'
        : isEditing
        ? 'Changes update the saved set. Rest does not restart.'
        : differs
        ? 'Logging $inputSummary · prescribed $targetSummary'
        : null;

    return _bottomShell(
      theme,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          EngageButton(
            label: label,
            icon: isEditing
                ? PhosphorIconsRegular.floppyDisk
                : needsWeight
                ? PhosphorIconsRegular.slidersHorizontal
                : PhosphorIconsRegular.check,
            busy: _finishing,
            onPressed: _finishing ? null : () => unawaited(_logCurrentSet()),
          ),
          if (hint != null) ...[
            const SizedBox(height: 7),
            Text(
              hint,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _bottomShell(ThemeData theme, {required Widget child}) {
    // Workout dock (`.workout-dock`): panel surface, hairline top border.
    // While peeking at the logging screen during a rest, a compact rest
    // chip sits above the dock button so the countdown never disappears.
    final showRestChip = _restMinimized && _restEndsAt != null;
    return SafeArea(
      top: false,
      minimum: EdgeInsets.only(bottom: bottomControlInset(context)),
      child: Container(
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          border: Border(
            top: BorderSide(color: theme.colorScheme.outlineVariant, width: 1),
          ),
        ),
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (showRestChip) ...[
              _buildRestPeekChip(theme),
              const SizedBox(height: 10),
            ],
            child,
          ],
        ),
      ),
    );
  }

  /// Compact rest readout shown in the dock while the lifter is previewing
  /// the next set during an active rest. Tapping it returns to the full
  /// rest view; +30S extends and Skip ends the rest in place.
  Widget _buildRestPeekChip(ThemeData theme) {
    final scheme = theme.colorScheme;
    final tokens = theme.extension<OverloadTokens>();
    return ValueListenableBuilder<int>(
      valueListenable: _restRemainingNotifier,
      builder: (context, remaining, _) {
        final ratio = _restTotal <= 0
            ? 0.0
            : (remaining / _restTotal).clamp(0.0, 1.0);
        return Tooltip(
          message: 'Show rest timer',
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: _restoreRestView,
              child: Container(
                padding: const EdgeInsets.fromLTRB(12, 9, 10, 10),
                decoration: BoxDecoration(
                  color: tokens?.well ?? scheme.surfaceContainerLowest,
                  border: Border.all(
                    color: scheme.primary.withValues(alpha: 0.65),
                    width: 1,
                  ),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        LedDot(color: scheme.primary, size: 8),
                        const SizedBox(width: 8),
                        Text(
                          'REST ${formatClock(Duration(seconds: remaining))}',
                          style: TextStyle(
                            fontFamily: AppTheme.monoFontFamily,
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.4,
                            color: scheme.primary,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            '$_restExerciseName · set $_restSetNumber done',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 0.3,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        KeycapButton(
                          label: '+30S',
                          semanticLabel: 'Add 30 seconds to rest',
                          onPressed: () => _adjustRest(30),
                        ),
                        const SizedBox(width: 6),
                        KeycapButton(
                          label: 'Skip',
                          variant: KeycapVariant.orange,
                          semanticLabel: 'Skip rest',
                          onPressed: _skipRestWhilePeeking,
                        ),
                        const SizedBox(width: 8),
                        // Return-to-rest affordance (the whole chip is
                        // tappable; the caret says so). No caret-up glyph is
                        // vendored, so rotate caret-down.
                        Transform.rotate(
                          angle: math.pi,
                          child: Icon(
                            PhosphorIconsRegular.caretDown,
                            size: 16,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(2),
                      child: LinearProgressIndicator(
                        value: ratio,
                        minHeight: 3,
                        backgroundColor: scheme.surfaceContainerHighest,
                        color: scheme.primary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  bool _sameWeight(double? a, double? b) {
    if (a == null && b == null) return true;
    if (a == null || b == null) return false;
    return (a - b).abs() < 0.001;
  }

  String? _lastTimeLabel(Exercise exercise, List<SetLog> last) {
    final working = last
        .where((set) => set.completed && !set.isWarmup)
        .toList();
    if (working.isEmpty) return null;
    final first = working.first;
    final weight = first.actualWeight ?? first.targetWeight;
    if (weight == null && exercise.equipment != EquipmentType.bodyweight) {
      return 'Last time ${loadSummaryFor(exercise.equipment, weight, first.actualReps ?? first.targetReps, first.actualRir ?? first.targetRir)}';
    }
    // One compact previous-performance line for every set of the last
    // session (competitors show this at the point of logging, not buried):
    // "Last time 40 kg × 8, 8, 8 @RIR 2".
    final String weightText;
    final String unit;
    if (exercise.equipment == EquipmentType.bodyweight) {
      final added = weight ?? 0;
      weightText = added <= 0 ? 'BW' : '+${formatWeight(added)}';
      unit = added <= 0 ? '' : ' kg added';
    } else {
      weightText = formatWeight(weight);
      unit = exercise.equipment == EquipmentType.dumbbell ? ' kg/hand' : ' kg';
    }
    final reps = [for (final set in working) set.actualReps ?? set.targetReps];
    final rirs = [for (final set in working) set.actualRir ?? set.targetRir];
    final rirText = rirs.every((rir) => rir == rirs.first)
        ? ' @RIR ${rirs.first}'
        : '';
    return 'Last time $weightText$unit × ${reps.join(', ')}$rirText';
  }

  String? _repDeltaLabel(List<SetLog> last, int targetReps) {
    final working = last
        .where((set) => set.completed && !set.isWarmup)
        .toList();
    if (working.isEmpty) return null;
    final reps = working.first.actualReps ?? working.first.targetReps;
    final delta = targetReps - reps;
    if (delta == 0) return 'same reps';
    return delta > 0 ? '+$delta rep' : '$delta rep';
  }

  Future<void> _showWhy() async {
    final view = _currentView;
    final set = _currentSet;
    if (view == null || set == null) return;
    var explanation = AutoExplanation.decode(view.sessionExercise.whyJson);
    if (explanation == null) {
      final progress = ref
          .read(exerciseProgressProvider(view.exercise.id))
          .value;
      explanation = AutoExplanation.decode(progress?.whyJson);
    }
    explanation ??= AutoExplanation(
      headline: loadSummaryFor(
        view.exercise.equipment,
        set.targetWeight,
        set.targetReps,
        set.targetRir,
      ),
      summary:
          'This is the target Overload wrote for today. Log the set '
          'honestly and the next target is recalculated from the result.',
      reasons: [
        AutoReason(
          title: 'Rep range',
          detail:
              'Your working range is ${view.sessionExercise.repMin}–'
              '${view.sessionExercise.repMax} reps.',
        ),
        AutoReason(
          title: 'Effort',
          detail:
              'RIR ${set.targetRir} means stop with ${set.targetRir} '
              '${set.targetRir == 1 ? 'rep' : 'reps'} still in reserve.',
        ),
        if (_isAtMaxLoad(view.exercise.equipment, set.targetWeight))
          const AutoReason(
            title: 'Equipment maximum',
            detail:
                'No heavier load is available, so Overload progresses '
                'reps instead of load.',
            tone: AutoTone.equipment,
          ),
      ],
      equipmentNote: equipmentNote(view.exercise.equipment),
    );
    await showAutoExplanationSheet(
      context,
      explanation: explanation,
      title: view.exercise.name,
      subtitle:
          '${set.isWarmup ? 'Warm-up' : 'Set ${_displaySetNumber(view, set)}'} · ${loadSummaryFor(view.exercise.equipment, set.targetWeight, set.targetReps, set.targetRir)}',
    );
  }

  /// Smart mid-workout replacement: pick a substitute (ranked by muscle,
  /// movement similarity, history and owned equipment), then swap it into
  /// the session keeping set count/rest and using the substitute's own
  /// progression targets.
  Future<void> _replaceExerciseFlow(int sessionExerciseId) async {
    final detail = _detail;
    if (detail == null) return;
    SessionExerciseView? view;
    for (final exercise in detail.exercises) {
      if (exercise.sessionExercise.id == sessionExerciseId) {
        view = exercise;
        break;
      }
    }
    if (view == null) return;
    Haptics.light();
    final excludeIds = {for (final e in detail.exercises) e.exercise.id};
    // Sets already planned for each muscle in this session (excluding the
    // slot being replaced) so ranking can penalize piling onto a muscle
    // that is already heavily trained today.
    final setsByMuscle = <String, int>{};
    for (final e in detail.exercises) {
      if (e.sessionExercise.id == sessionExerciseId) continue;
      final count = e.sets.where((s) => !s.isWarmup).length;
      setsByMuscle[e.exercise.muscleGroup] =
          (setsByMuscle[e.exercise.muscleGroup] ?? 0) + count;
    }
    final picked = await Navigator.of(context).push<int>(
      _ReplaceExerciseSheet(
        currentExercise: view.exercise,
        excludeIds: excludeIds,
        sessionSetsByMuscle: setsByMuscle,
      ).asAppSheetRoute<int>(),
    );
    if (picked == null || !mounted) return;
    try {
      await ref
          .read(repositoryProvider)
          .replaceSessionExercise(sessionExerciseId, picked);
    } on StateError catch (error) {
      if (mounted) _showError(error.message);
      return;
    } catch (error) {
      if (mounted) _showError('Could not replace exercise: $error');
      return;
    }
    await _load(showSpinner: false);
    if (!mounted) return;
    Haptics.success();
    final refreshed = _detail;
    if (refreshed == null) return;
    for (final exercise in refreshed.exercises) {
      if (exercise.sessionExercise.id != sessionExerciseId) continue;
      for (final set in exercise.sets) {
        if (!set.isWarmup) {
          _selectSet(set.id);
          break;
        }
      }
      break;
    }
  }

  Future<void> _showOverview() async {
    final initialDetail = _detail;
    if (initialDetail == null) return;
    Haptics.light();
    await Navigator.of(context).push<void>(
      StatefulBuilder(
        builder: (sheetContext, setSheetState) {
          final detail = _detail ?? initialDetail;
          final maxHeight = MediaQuery.sizeOf(sheetContext).height * 0.9;
          return ConstrainedBox(
            constraints: BoxConstraints(maxHeight: maxHeight),
            child: ListView(
              padding: EdgeInsets.fromLTRB(
                20,
                2,
                20,
                24 + bottomControlInset(sheetContext),
              ),
              children: [
                Text(
                  'Workout overview',
                  style: Theme.of(
                    sheetContext,
                  ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 3),
                Text(
                  '${detail.routineName ?? 'Workout'} · ${formatClock(_elapsedNotifier.value)} · '
                  '$_doneSets / $_totalSets sets',
                  style: Theme.of(sheetContext).textTheme.bodySmall?.copyWith(
                    color: Theme.of(sheetContext).colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 12),
                FocusProgressRow(done: _doneSets, total: _totalSets),
                const SizedBox(height: 14),
                for (final exercise in detail.exercises) ...[
                  _overviewExercise(
                    sheetContext,
                    exercise,
                    onAddWarmupRamp: (sessionExerciseId) async {
                      try {
                        await ref
                            .read(repositoryProvider)
                            .addWarmupRamp(sessionExerciseId);
                      } catch (error) {
                        if (!mounted) return;
                        _showError('Could not add warm-up sets: $error');
                        return;
                      }
                      await _load(showSpinner: false);
                      if (!sheetContext.mounted) return;
                      setSheetState(() {});
                    },
                    onReplaceExercise: (sessionExerciseId) async {
                      await _replaceExerciseFlow(sessionExerciseId);
                      if (!sheetContext.mounted) return;
                      setSheetState(() {});
                    },
                  ),
                  const SizedBox(height: 10),
                ],
                const SizedBox(height: 4),
                EngageButton(
                  label: 'Finish workout',
                  icon: PhosphorIconsRegular.check,
                  onPressed: () {
                    Navigator.pop(sheetContext);
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      if (!mounted) return;
                      unawaited(_confirmFinish());
                    });
                  },
                ),
              ],
            ),
          );
        },
      ).asAppSheetRoute<void>(),
    );
  }

  Widget _overviewExercise(
    BuildContext sheetContext,
    SessionExerciseView view, {
    Future<void> Function(int sessionExerciseId)? onAddWarmupRamp,
    Future<void> Function(int sessionExerciseId)? onReplaceExercise,
  }) {
    final theme = Theme.of(sheetContext);
    final scheme = theme.colorScheme;
    final hasWarmup = view.sets.any((set) => set.isWarmup);
    final working = view.sets.where((set) => !set.isWarmup).toList();
    final done = working.where((set) => set.completed).length;
    final atMax = _isAtMaxLoad(
      view.exercise.equipment,
      working.isEmpty ? null : working.first.targetWeight,
    );
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 13, 14, 10),
      decoration: BoxDecoration(
        color: scheme.surfaceContainer,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: EquipmentGlyph(
                  equipment: view.exercise.equipment,
                  size: 19,
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            view.exercise.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        if (view.sessionExercise.supersetGroup != null) ...[
                          const SizedBox(width: 6),
                          const _SupersetLinkPill(),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '$done/${working.length} sets · '
                      '${view.sessionExercise.repMin}–'
                      '${view.sessionExercise.repMax} reps',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              if (atMax)
                InfoPill(
                  label: 'Max load',
                  icon: PhosphorIconsRegular.trendUp,
                  color: scheme.primary,
                ),
              if (done == 0 && onReplaceExercise != null) ...[
                const SizedBox(width: 4),
                IconButton(
                  tooltip: 'Replace exercise',
                  onPressed: () {
                    Haptics.light();
                    unawaited(onReplaceExercise(view.sessionExercise.id));
                  },
                  style: IconButton.styleFrom(
                    minimumSize: const Size(44, 44),
                    maximumSize: const Size(44, 44),
                    padding: EdgeInsets.zero,
                    foregroundColor: scheme.onSurfaceVariant,
                  ),
                  icon: const Icon(
                    PhosphorIconsRegular.arrowsLeftRight,
                    size: 18,
                  ),
                ),
              ],
              if (!hasWarmup && onAddWarmupRamp != null) ...[
                const SizedBox(width: 4),
                IconButton(
                  tooltip: 'Add warm-up sets',
                  onPressed: () {
                    Haptics.light();
                    unawaited(onAddWarmupRamp(view.sessionExercise.id));
                  },
                  style: IconButton.styleFrom(
                    minimumSize: const Size(44, 44),
                    maximumSize: const Size(44, 44),
                    padding: EdgeInsets.zero,
                    foregroundColor: scheme.onSurfaceVariant,
                  ),
                  icon: const Icon(PhosphorIconsRegular.timer, size: 18),
                ),
              ],
            ],
          ),
          if (view.exercise.notes != null &&
              view.exercise.notes!.trim().isNotEmpty) ...[
            const SizedBox(height: 7),
            Text(
              view.exercise.notes!.trim(),
              style: theme.textTheme.labelSmall?.copyWith(
                color: scheme.onSurfaceVariant,
                height: 1.35,
              ),
            ),
          ],
          const SizedBox(height: 8),
          Divider(height: 1, color: scheme.outlineVariant),
          const SizedBox(height: 5),
          if (view.sets.any((set) => set.isWarmup)) ...[
            for (final set in view.sets.where((set) => set.isWarmup))
              _overviewSetRow(sheetContext, view, set),
            const SizedBox(height: 4),
          ],
          for (final set in working) ...[
            _overviewSetRow(sheetContext, view, set),
          ],
        ],
      ),
    );
  }

  Widget _overviewSetRow(
    BuildContext sheetContext,
    SessionExerciseView view,
    SetLog set,
  ) {
    final theme = Theme.of(sheetContext);
    final scheme = theme.colorScheme;
    final current = set.id == _currentSetId;
    final summary = loadSummaryFor(
      view.exercise.equipment,
      set.targetWeight,
      set.targetReps,
      set.targetRir,
    );
    final actualSummary = set.completed
        ? loadSummaryFor(
            view.exercise.equipment,
            set.actualWeight ?? set.targetWeight,
            set.actualReps ?? set.targetReps,
            set.actualRir ?? set.targetRir,
          )
        : null;
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () {
        final review = _allDone;
        Navigator.of(sheetContext).pop();
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          _endRest(advance: false);
          _selectSet(set.id, review: review);
        });
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 2),
        child: Row(
          children: [
            Container(
              width: 26,
              height: 26,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: set.completed
                    ? scheme.primary
                    : current
                    ? scheme.primaryContainer
                    : scheme.surfaceContainerHighest,
                shape: BoxShape.circle,
              ),
              child: set.completed
                  ? Icon(
                      PhosphorIconsBold.check,
                      size: 14,
                      color: scheme.onPrimary,
                    )
                  : Text(
                      set.isWarmup ? 'W' : '${_displaySetNumber(view, set)}',
                      style: theme.textTheme.labelSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: current
                            ? scheme.onPrimaryContainer
                            : scheme.onSurfaceVariant,
                      ),
                    ),
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    summary,
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (actualSummary != null && actualSummary != summary) ...[
                    const SizedBox(height: 1),
                    Text(
                      'Logged $actualSummary',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (set.completed)
              Icon(
                PhosphorIconsFill.checkCircle,
                size: 17,
                color: scheme.primary,
              )
            else if (current)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: scheme.primaryContainer,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  'NEXT',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onPrimaryContainer,
                    fontWeight: FontWeight.w800,
                    fontSize: 10,
                    letterSpacing: 0,
                  ),
                ),
              )
            else
              Icon(
                PhosphorIconsRegular.caretRight,
                size: 18,
                color: scheme.onSurfaceVariant.withValues(alpha: 0.6),
              ),
          ],
        ),
      ),
    );
  }

  // __ACTIVE_WORKOUT_END__
}

class _SupersetLinkPill extends StatelessWidget {
  const _SupersetLinkPill();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      label: 'Superset',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
        decoration: BoxDecoration(
          color: scheme.primaryContainer,
          border: Border.all(color: scheme.outlineVariant, width: 1),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Icon(
          PhosphorIconsRegular.link,
          size: 10,
          color: scheme.onPrimaryContainer,
        ),
      ),
    );
  }
}

class _DeloadBanner extends StatelessWidget {
  const _DeloadBanner();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: scheme.tertiaryContainer,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            PhosphorIconsRegular.calendarBlank,
            size: 16,
            color: scheme.tertiary,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Planned deload — same load, rep min, RIR 4, no progression '
              'this week.',
              style: theme.textTheme.bodySmall?.copyWith(
                height: 1.4,
                fontWeight: FontWeight.w600,
                color: scheme.onTertiaryContainer,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Collapsible movement preview header for the logger. The animation itself
/// is the expensive visual; this keeps it one tap away when the lifter wants
/// more room for sets, effort and steppers on small phones.
class _MovementPanel extends StatelessWidget {
  const _MovementPanel({
    required this.patternLabel,
    required this.collapsed,
    required this.onToggle,
    required this.tempoScale,
    required this.onTempoChanged,
    required this.child,
  });

  final String patternLabel;
  final bool collapsed;
  final VoidCallback onToggle;
  final double tempoScale;
  final ValueChanged<double> onTempoChanged;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final header = Row(
      children: [
        Icon(
          PhosphorIconsRegular.eye,
          size: 14,
          color: scheme.onSurfaceVariant,
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            patternLabel.isEmpty ? 'MOVEMENT' : 'MOVEMENT · $patternLabel',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelSmall?.copyWith(
              color: scheme.onSurfaceVariant,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.9,
            ),
          ),
        ),
        const SizedBox(width: 8),
        KeycapButton(
          label: collapsed ? 'Show' : 'Hide',
          icon: collapsed
              ? PhosphorIconsRegular.arrowDown
              : PhosphorIconsRegular.arrowUp,
          semanticLabel: collapsed ? 'Show movement' : 'Hide movement',
          onPressed: onToggle,
        ),
      ],
    );
    final body = collapsed
        ? const SizedBox(width: double.infinity)
        : Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                child,
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'PLAYBACK',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.9,
                        ),
                      ),
                    ),
                    for (final option in const [
                      (0.5, '0.5×'),
                      (1.0, '1×'),
                      (2.0, '2×'),
                    ]) ...[
                      if (option.$1 != 0.5) const SizedBox(width: 6),
                      KeycapButton(
                        label: option.$2,
                        variant: tempoScale == option.$1
                            ? KeycapVariant.mint
                            : KeycapVariant.normal,
                        semanticLabel: 'Playback ${option.$2}',
                        onPressed: () => onTempoChanged(option.$1),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        header,
        if (reduceMotion)
          body
        else
          AnimatedSize(
            duration: AppMotion.base,
            curve: AppMotion.standard,
            alignment: Alignment.topCenter,
            child: body,
          ),
      ],
    );
  }
}

/// Mid-workout exercise picker: smart suggestions first (ranked by muscle
/// match, movement similarity, history and owned equipment, each with its
/// reasons), then the full library. Returns the picked exercise id.
class _ReplaceExerciseSheet extends ConsumerStatefulWidget {
  const _ReplaceExerciseSheet({
    required this.currentExercise,
    required this.excludeIds,
    this.sessionSetsByMuscle = const {},
  });

  final Exercise currentExercise;
  final Set<int> excludeIds;
  final Map<String, int> sessionSetsByMuscle;

  @override
  ConsumerState<_ReplaceExerciseSheet> createState() =>
      _ReplaceExerciseSheetState();
}

class _ReplaceExerciseSheetState extends ConsumerState<_ReplaceExerciseSheet> {
  final _searchController = TextEditingController();
  String _query = '';
  Set<int> _suggestedIds = {};
  late final Future<List<ReplacementSuggestion>> _suggestions;

  @override
  void initState() {
    super.initState();
    _suggestions = ref
        .read(repositoryProvider)
        .getReplacementSuggestions(
          widget.currentExercise.id,
          excludeExerciseIds: widget.excludeIds,
          sessionSetsByMuscle: widget.sessionSetsByMuscle,
        );
    _suggestions.then((list) {
      if (mounted) {
        setState(() => _suggestedIds = {for (final s in list) s.exercise.id});
      }
    }, onError: (Object _) {});
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Widget _exerciseRow(
    BuildContext context,
    Exercise exercise, {
    List<String> reasons = const [],
    bool recommended = false,
    String? targetSummary,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () {
            Haptics.tap();
            Navigator.pop(context, exercise.id);
          },
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: calmCardDecoration(theme),
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: muscleGroupTint(scheme, exercise.muscleGroup),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: EquipmentGlyph(
                    equipment: exercise.equipment,
                    size: 20,
                    color: scheme.onSurface,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              exercise.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          if (recommended) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: scheme.primary,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                'Recommended',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: scheme.onPrimary,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${equipmentLabel(exercise.equipment)} · '
                        '${exercise.muscleGroup}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                      if (targetSummary != null) ...[
                        const SizedBox(height: 3),
                        Text(
                          targetSummary,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.primary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                      if (reasons.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            for (final reason in reasons)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: scheme.primaryContainer,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  reason,
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: scheme.onPrimaryContainer,
                                    fontWeight: FontWeight.w600,
                                    letterSpacing: 0,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final query = _query.trim().toLowerCase();
    final all = ref.watch(allExercisesProvider).value ?? const <Exercise>[];
    final filtered = all
        .where(
          (exercise) =>
              !exercise.archived &&
              !widget.excludeIds.contains(exercise.id) &&
              !_suggestedIds.contains(exercise.id) &&
              (query.isEmpty ||
                  exercise.name.toLowerCase().contains(query) ||
                  exercise.muscleGroup.toLowerCase().contains(query) ||
                  exercise.equipment.label.toLowerCase().contains(query)),
        )
        .toList();

    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.85,
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Replace exercise',
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Smart picks match the muscle and movement with your '
                    'kit. Sets and rest stay the same; load and reps come '
                    'from the new exercise.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 12),
              child: TextField(
                controller: _searchController,
                autofocus: true,
                textInputAction: TextInputAction.search,
                onChanged: (value) => setState(() => _query = value),
                decoration: InputDecoration(
                  hintText: 'Search exercises',
                  prefixIcon: Icon(
                    PhosphorIconsRegular.magnifyingGlass,
                    size: 20,
                  ),
                ),
              ),
            ),
            Expanded(
              child: ListView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: EdgeInsets.fromLTRB(
                  20,
                  0,
                  20,
                  24 + bottomControlInset(context),
                ),
                children: [
                  FutureBuilder<List<ReplacementSuggestion>>(
                    future: _suggestions,
                    builder: (context, snapshot) {
                      final list = snapshot.data;
                      if (list == null || list.isEmpty) {
                        return const SizedBox.shrink();
                      }
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const SectionHeader(title: 'Suggested'),
                          for (var i = 0; i < list.length; i++)
                            _exerciseRow(
                              context,
                              list[i].exercise,
                              reasons: list[i].reasons,
                              recommended: i == 0,
                              targetSummary: list[i].targetWeight == null
                                  ? null
                                  : 'Next: ${loadSummaryFor(list[i].exercise.equipment, list[i].targetWeight, list[i].targetReps ?? list[i].exercise.repMin, list[i].targetRir ?? 3)}',
                            ),
                        ],
                      );
                    },
                  ),
                  const SectionHeader(title: 'All exercises'),
                  if (filtered.isEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Text(
                        'No exercises match your search.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    )
                  else
                    for (final exercise in filtered)
                      _exerciseRow(context, exercise),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ExerciseStrip extends StatefulWidget {
  const _ExerciseStrip({
    required this.exercises,
    required this.currentExerciseId,
    required this.onSelect,
  });

  final List<SessionExerciseView> exercises;
  final int currentExerciseId;
  final ValueChanged<SessionExerciseView> onSelect;

  @override
  State<_ExerciseStrip> createState() => _ExerciseStripState();
}

class _ExerciseStripState extends State<_ExerciseStrip> {
  late final List<GlobalKey> _keys = List<GlobalKey>.generate(
    widget.exercises.length,
    (_) => GlobalKey(),
  );

  int get _selectedIndex => widget.exercises.indexWhere(
    (exercise) => exercise.sessionExercise.id == widget.currentExerciseId,
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToSelected());
  }

  @override
  void didUpdateWidget(covariant _ExerciseStrip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.currentExerciseId != widget.currentExerciseId) {
      _scrollToSelected();
    }
  }

  void _scrollToSelected() {
    final index = _selectedIndex;
    if (index < 0) return;
    final cardContext = _keys[index].currentContext;
    if (cardContext == null) return;
    Scrollable.ensureVisible(
      cardContext,
      alignment: 0.5,
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeInOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final tokens = theme.extension<OverloadTokens>();
    final chassis = theme.scaffoldBackgroundColor;
    // Patch rail (`.patch-rail`): well patches, orange edge when active.
    return SizedBox(
      height: 56,
      child: ShaderMask(
        shaderCallback: (Rect bounds) {
          return LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: [Colors.transparent, chassis, chassis, Colors.transparent],
            stops: [0.0, 0.06, 0.94, 1.0],
          ).createShader(bounds);
        },
        blendMode: BlendMode.dstIn,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          itemCount: widget.exercises.length,
          separatorBuilder: (_, _) => const SizedBox(width: 6),
          itemBuilder: (context, index) {
            final exercise = widget.exercises[index];
            final current =
                exercise.sessionExercise.id == widget.currentExerciseId;
            final working = exercise.sets
                .where((set) => !set.isWarmup)
                .toList();
            final done = working.where((set) => set.completed).length;
            final allDone = working.isNotEmpty && done == working.length;
            final numColor = current ? scheme.primary : scheme.onSurfaceVariant;
            return Semantics(
              key: _keys[index],
              button: true,
              selected: current,
              label:
                  '${exercise.exercise.name}, $done of ${working.length} sets',
              excludeSemantics: true,
              child: InkWell(
                onTap: () => widget.onSelect(exercise),
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  width: 136,
                  padding: const EdgeInsets.fromLTRB(10, 7, 10, 7),
                  decoration: BoxDecoration(
                    color: current
                        ? tokens?.orangeDim
                        : (tokens?.well ?? scheme.surfaceContainerLowest),
                    border: Border.all(
                      color: current ? scheme.primary : scheme.outlineVariant,
                      width: 1,
                    ),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Text(
                            (index + 1).toString().padLeft(2, '0'),
                            style: TextStyle(
                              fontFamily: AppTheme.monoFontFamily,
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: numColor,
                            ),
                          ),
                          const Spacer(),
                          if (allDone) ...[
                            LedDot(color: scheme.secondary, size: 7),
                            const SizedBox(width: 4),
                          ],
                          Text(
                            '$done/${working.length}',
                            style: TextStyle(
                              fontFamily: AppTheme.monoFontFamily,
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: numColor,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ],
                      ),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              exercise.exercise.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: AppTheme.fontFamily,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: scheme.onSurface,
                                height: 1.2,
                              ),
                            ),
                          ),
                          if (exercise.sessionExercise.supersetGroup !=
                              null) ...[
                            const SizedBox(width: 4),
                            const _SupersetLinkPill(),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
