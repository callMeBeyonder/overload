import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/phosphor_icons.dart';

import '../core/format.dart';
import '../core/haptics.dart';
import '../core/theme.dart';
import '../data/repository.dart';
import '../domain/autoprogression.dart';
import '../domain/equipment.dart';
import '../domain/models.dart';
import '../domain/training_block.dart';
import '../state/providers.dart';
import 'history_screen.dart';
import 'session_detail_screen.dart';
import 'widgets/auto_explanation_sheet.dart';
import 'widgets/block_pill.dart';
import 'widgets/bottom_insets.dart';
import 'widgets/common.dart';
import 'widgets/skeleton.dart';
import 'widgets/focus_controls.dart';
import 'widgets/tactile.dart';

enum _ProgressMetric {
  estimated1Rm(
    label: 'Estimated 1RM',
    shortLabel: '1RM',
    unit: 'kg',
    icon: PhosphorIconsRegular.trendUp,
  ),
  topWeight(
    label: 'Top weight',
    shortLabel: 'Weight',
    unit: 'kg',
    icon: PhosphorIconsRegular.barbell,
  ),
  volume(
    label: 'Volume',
    shortLabel: 'Volume',
    unit: 'kg',
    icon: PhosphorIconsRegular.chartBar,
  ),
  totalReps(
    label: 'Total reps',
    shortLabel: 'Reps',
    unit: 'reps',
    icon: PhosphorIconsRegular.repeat,
  );

  const _ProgressMetric({
    required this.label,
    required this.shortLabel,
    required this.unit,
    required this.icon,
  });

  final String label;
  final String shortLabel;
  final String unit;
  final IconData icon;

  double valueOf(ExerciseHistoryPoint point) {
    switch (this) {
      case _ProgressMetric.estimated1Rm:
        return point.estimated1Rm;
      case _ProgressMetric.topWeight:
        return point.topWeight;
      case _ProgressMetric.volume:
        return point.volume;
      case _ProgressMetric.totalReps:
        return point.totalReps.toDouble();
    }
  }

  String formatValue(double value) {
    switch (this) {
      case _ProgressMetric.estimated1Rm:
      case _ProgressMetric.topWeight:
        return '${formatWeight(value)} kg';
      case _ProgressMetric.volume:
        return '${formatCompactNumber(value)} kg';
      case _ProgressMetric.totalReps:
        return '${value.round()} reps';
    }
  }

  String formatAxis(double value) {
    final text = this == _ProgressMetric.totalReps
        ? '${value.round()}'
        : formatCompactNumber(value);
    return text.endsWith('.0') ? text.substring(0, text.length - 2) : text;
  }

  String formatDelta(double delta) {
    switch (this) {
      case _ProgressMetric.estimated1Rm:
      case _ProgressMetric.topWeight:
        return '${formatWeightDelta(delta)} kg';
      case _ProgressMetric.volume:
        final sign = delta >= 0 ? '+' : '';
        return '$sign${formatCompactNumber(delta)} kg';
      case _ProgressMetric.totalReps:
        return '${formatWeightDelta(delta)} reps';
    }
  }
}

class ProgressScreen extends ConsumerStatefulWidget {
  const ProgressScreen({super.key, this.initialExerciseId});

  final int? initialExerciseId;

  @override
  ConsumerState<ProgressScreen> createState() => _ProgressScreenState();
}

class _ProgressScreenState extends ConsumerState<ProgressScreen> {
  int? _exerciseId;
  _ProgressMetric? _metric;
  bool _showHistory = false;

  @override
  void initState() {
    super.initState();
    _exerciseId = widget.initialExerciseId;
  }

  @override
  void didUpdateWidget(covariant ProgressScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialExerciseId != oldWidget.initialExerciseId &&
        widget.initialExerciseId != null) {
      _exerciseId = widget.initialExerciseId;
    }
  }

  Future<void> _refresh(int exerciseId) async {
    ref.invalidate(trackedExercisesProvider);
    ref.invalidate(activeBlockProvider);
    ref.invalidate(exerciseHistoryProvider(exerciseId));
    ref.invalidate(exerciseProgressProvider(exerciseId));
    ref.invalidate(effectiveTargetProvider(exerciseId));
    ref.invalidate(personalRecordsProvider(exerciseId));
    ref.invalidate(bestSetsByRepsProvider(exerciseId));
    await ref.read(exerciseHistoryProvider(exerciseId).future);
  }

  Exercise _selectExercise(List<Exercise> items) {
    final desiredId = _exerciseId ?? widget.initialExerciseId;
    if (desiredId != null) {
      for (final exercise in items) {
        if (exercise.id == desiredId) return exercise;
      }
    }
    return items.first;
  }

  @override
  Widget build(BuildContext context) {
    final tracked = ref.watch(trackedExercisesProvider);
    final block = ref.watch(activeBlockProvider).value;
    final inventory =
        ref.watch(settingsProvider).value?.inventory ??
        EquipmentInventory.defaultInventory;

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
              child: Column(
                children: [
                  Row(
                    children: [
                      if (Navigator.of(context).canPop())
                        IconButton(
                          tooltip: 'Back',
                          onPressed: () => Navigator.of(context).maybePop(),
                          icon: const Icon(PhosphorIconsRegular.arrowLeft),
                        ),
                      const Expanded(
                        child: ScreenHeader(
                          kicker: 'Telemetry & records',
                          title: 'Progress',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TactileSegmented(
                    labels: const ['Progress', 'History'],
                    selectedIndex: _showHistory ? 1 : 0,
                    onChanged: (index) {
                      setState(() => _showHistory = index == 1);
                    },
                  ),
                ],
              ),
            ),
            Expanded(
              child: _showHistory
                  ? const HistoryBody()
                  : tracked.when(
                      loading: () => ListView(
                        padding: EdgeInsets.fromLTRB(
                          16,
                          6,
                          16,
                          BottomPadding.of(context, minimum: 28),
                        ),
                        children: [
                          Container(
                            height: 76,
                            decoration: BoxDecoration(
                              color: Theme.of(
                                context,
                              ).colorScheme.surfaceContainer,
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          const SizedBox(height: 12),
                          Container(
                            height: 220,
                            decoration: BoxDecoration(
                              color: Theme.of(
                                context,
                              ).colorScheme.surfaceContainer,
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: Container(
                                  height: 76,
                                  decoration: BoxDecoration(
                                    color: Theme.of(
                                      context,
                                    ).colorScheme.surfaceContainer,
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Container(
                                  height: 76,
                                  decoration: BoxDecoration(
                                    color: Theme.of(
                                      context,
                                    ).colorScheme.surfaceContainer,
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      error: (error, _) => ErrorState(
                        error: error,
                        onRetry: () => ref.invalidate(trackedExercisesProvider),
                      ),
                      data: (items) {
                        if (items.isEmpty) {
                          return ListView(
                            padding: EdgeInsets.fromLTRB(
                              16,
                              6,
                              16,
                              BottomPadding.of(context, minimum: 28),
                            ),
                            children: [
                              Stack(
                                children: [
                                  Positioned.fill(
                                    child: CustomPaint(
                                      painter: _GhostCurvePainter(
                                        Theme.of(context).colorScheme.primary,
                                      ),
                                    ),
                                  ),
                                  const EmptyState(
                                    icon: PhosphorIconsRegular.chartLine,
                                    title: 'No progress yet',
                                    message:
                                        'Finish a workout and this tab will chart your '
                                        'estimated 1RM, top weight, volume and reps over '
                                        'time.',
                                  ),
                                ],
                              ),
                            ],
                          );
                        }

                        final exercise = _selectExercise(items);
                        final history = ref.watch(
                          exerciseHistoryProvider(exercise.id),
                        );
                        final effective = ref.watch(
                          effectiveTargetProvider(exercise.id),
                        );
                        final records = ref.watch(
                          personalRecordsProvider(exercise.id),
                        );
                        final bestByReps = ref.watch(
                          bestSetsByRepsProvider(exercise.id),
                        );
                        final defaultMetric =
                            exercise.equipment == EquipmentType.bodyweight
                            ? _ProgressMetric.totalReps
                            : _ProgressMetric.estimated1Rm;
                        final metric = _metric ?? defaultMetric;

                        return RefreshIndicator(
                          onRefresh: () {
                            Haptics.medium();
                            return _refresh(exercise.id);
                          },
                          child: ListView(
                            physics: const AlwaysScrollableScrollPhysics(),
                            padding: EdgeInsets.fromLTRB(
                              16,
                              6,
                              16,
                              BottomPadding.of(context, minimum: 28),
                            ),
                            children: [
                              _ExerciseSelector(
                                exercises: items,
                                selectedId: exercise.id,
                                onChanged: (id) {
                                  if (id == null || id == exercise.id) return;
                                  setState(() {
                                    _exerciseId = id;
                                    _metric = null;
                                  });
                                },
                              ),
                              const SizedBox(height: 12),
                              _TargetCard(
                                exercise: exercise,
                                target: effective,
                                block: block,
                                inventory: inventory,
                                onRetry: () => ref.invalidate(
                                  effectiveTargetProvider(exercise.id),
                                ),
                              ),
                              if (block != null) ...[
                                const SizedBox(height: 8),
                                _BlockLine(block: block),
                              ],
                              const SizedBox(height: 14),
                              history.when(
                                loading: () => Column(
                                  children: [
                                    Container(
                                      height: 300,
                                      decoration: BoxDecoration(
                                        color: Theme.of(
                                          context,
                                        ).colorScheme.surfaceContainer,
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                    ),
                                    const SizedBox(height: 14),
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Container(
                                            height: 76,
                                            decoration: BoxDecoration(
                                              color: Theme.of(
                                                context,
                                              ).colorScheme.surfaceContainer,
                                              borderRadius:
                                                  BorderRadius.circular(16),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Container(
                                            height: 76,
                                            decoration: BoxDecoration(
                                              color: Theme.of(
                                                context,
                                              ).colorScheme.surfaceContainer,
                                              borderRadius:
                                                  BorderRadius.circular(16),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                                error: (error, _) => Card(
                                  child: ErrorState(
                                    error: error,
                                    onRetry: () => ref.invalidate(
                                      exerciseHistoryProvider(exercise.id),
                                    ),
                                  ),
                                ),
                                data: (data) {
                                  if (data.isEmpty) {
                                    return Card(
                                      child: Stack(
                                        children: [
                                          Positioned.fill(
                                            child: CustomPaint(
                                              painter: _GhostCurvePainter(
                                                Theme.of(
                                                  context,
                                                ).colorScheme.primary,
                                              ),
                                            ),
                                          ),
                                          const EmptyState(
                                            icon: PhosphorIconsRegular
                                                .chartBarHorizontal,
                                            title: 'No completed sessions',
                                            message:
                                                'Complete this exercise in a workout to '
                                                'start the trend line.',
                                          ),
                                        ],
                                      ),
                                    );
                                  }
                                  return Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      _TrendCard(
                                        metric: metric,
                                        points: data,
                                        equipment: exercise.equipment,
                                        onMetricChanged: (value) =>
                                            setState(() => _metric = value),
                                      ),
                                      const SizedBox(height: 14),
                                      _RecordsCard(
                                        records: records.value,
                                        equipment: exercise.equipment,
                                      ),
                                      if (bestByReps.value?.isNotEmpty ??
                                          false) ...[
                                        const SizedBox(height: 14),
                                        _BestByRepsCard(
                                          entries: bestByReps.value!,
                                          equipment: exercise.equipment,
                                        ),
                                      ],
                                      const SizedBox(height: 14),
                                      _RecentSessionsCard(
                                        points: data.reversed.take(6).toList(),
                                        equipment: exercise.equipment,
                                      ),
                                      const SizedBox(height: 14),
                                      const StrengthScoreTrendCard(),
                                    ],
                                  );
                                },
                              ),
                            ],
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ExerciseSelector extends StatelessWidget {
  const _ExerciseSelector({
    required this.exercises,
    required this.selectedId,
    required this.onChanged,
  });

  final List<Exercise> exercises;
  final int selectedId;
  final ValueChanged<int?> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color:
                    theme.extension<OverloadTokens>()?.keycap ??
                    scheme.surfaceContainer,
                border: Border.all(
                  color:
                      theme.extension<OverloadTokens>()?.keycapBorder ??
                      scheme.outlineVariant,
                ),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(
                PhosphorIconsRegular.chartLine,
                color: scheme.onSurface,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Container(
                constraints: const BoxConstraints(minHeight: 48),
                alignment: Alignment.centerLeft,
                child: DropdownButtonFormField<int>(
                  key: ValueKey(selectedId),
                  initialValue: selectedId,
                  isExpanded: true,
                  icon: const Icon(PhosphorIconsRegular.caretDown, size: 20),
                  decoration: const InputDecoration(
                    labelText: 'Exercise',
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    filled: false,
                    contentPadding: EdgeInsets.zero,
                  ),
                  items: [
                    for (final exercise in exercises)
                      DropdownMenuItem(
                        value: exercise.id,
                        child: Text(
                          exercise.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                  ],
                  onChanged: onChanged,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BlockLine extends StatelessWidget {
  const _BlockLine({required this.block});

  final BlockContext block;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Row(
        children: [
          BlockPill(block: block),
          const Spacer(),
          Text(
            block.isDeload
                ? 'Planned deload this week'
                : 'Deload in ${block.weeksUntilDeload} weeks',
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _TargetCard extends StatelessWidget {
  const _TargetCard({
    required this.exercise,
    required this.target,
    required this.block,
    required this.inventory,
    this.onRetry,
  });

  final Exercise exercise;
  final AsyncValue<ExercisePreview?> target;
  final BlockContext? block;
  final EquipmentInventory inventory;
  final VoidCallback? onRetry;

  ExercisePreview? get preview => target.value;

  String _weightText(double? weight) {
    switch (exercise.equipment) {
      case EquipmentType.barbell:
        if (weight == null) return 'Starting weight';
        if (weight <= 0) return 'Empty bar';
        return '${formatWeight(weight)} kg';
      case EquipmentType.dumbbell:
        if (weight == null) return 'Starting weight';
        if (weight <= 0) return 'Bodyweight';
        return '${formatWeight(weight)} kg per hand';
      case EquipmentType.machine:
      case EquipmentType.cable:
        if (weight == null) return 'Starting weight';
        return '${formatWeight(weight)} kg';
      case EquipmentType.bodyweight:
        final added = weight ?? 0;
        if (added <= 0) return 'Bodyweight';
        return 'Bodyweight + ${formatWeight(added)} kg';
    }
  }

  Future<void> _showWhy(
    BuildContext context, {
    required double? weight,
    required List<int> reps,
    required List<int> rirs,
    required bool atMaxLoad,
  }) async {
    final explanation = withBlockReason(
      AutoExplanation.decode(preview?.whyJson) ??
          AutoExplanation(
            headline: reps.isEmpty
                ? 'Starting weight'
                : '$reps reps @ ${rirs.isEmpty ? 3 : rirs.first} RIR',
            summary: reps.isEmpty
                ? 'Overload starts a new exercise in the middle of the rep '
                      'range at RIR 3. The first completed session builds the '
                      'next target.'
                : 'This is the target Overload wrote for your next session. It '
                      'was calculated from the sets you actually completed, not '
                      'from an assumed maximum.',
            reasons: [
              AutoReason(
                title: 'Rep range',
                detail:
                    'Your working range is ${exercise.repMin}–'
                    '${exercise.repMax} reps. Every planned set gets its own '
                    'rep target.',
              ),
              AutoReason(
                title: 'Effort',
                detail:
                    'RIR ${rirs.isEmpty ? 3 : rirs.first} means stop with '
                    'that many reps still in reserve.',
              ),
              if (atMaxLoad)
                const AutoReason(
                  title: 'Equipment maximum',
                  detail:
                      'No heavier load is available, so Overload progresses '
                      'reps and then effort instead of load.',
                  tone: AutoTone.equipment,
                ),
            ],
            equipmentNote: equipmentNote(exercise.equipment),
          ),
      block,
    );
    await showAutoExplanationSheet(
      context,
      explanation: explanation,
      title: exercise.name,
      subtitle: 'Next target',
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    if (!target.hasValue && target.isLoading) {
      return Container(
        height: 132,
        padding: const EdgeInsets.all(16),
        decoration: calmCardDecoration(theme),
        child: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SkeletonBox(width: 96, height: 12),
            SizedBox(height: 12),
            SkeletonBox(width: 150, height: 30),
            SizedBox(height: 10),
            SkeletonBox(width: 190, height: 12),
          ],
        ),
      );
    }
    if (!target.hasValue && target.hasError) {
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: calmCardDecoration(theme),
        child: Row(
          children: [
            Expanded(
              child: Text(
                'Could not load the next target.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
            if (onRetry != null)
              TextButton(onPressed: onRetry, child: const Text('Retry')),
          ],
        ),
      );
    }
    final weight =
        preview?.nextWeight ??
        AutoProgressionEngine(
          inventory,
        ).normalizeLoad(exercise.equipment, exercise.startingWeight);
    final reps = preview?.nextReps ?? const <int>[];
    final rirs = preview?.nextRirs ?? const <int>[];
    final atMaxLoad =
        weight != null &&
        (exercise.equipment != EquipmentType.bodyweight || weight > 0) &&
        inventory.ladderFor(exercise.equipment).nextLoad(weight) == null;
    final failureCount = preview?.progress?.failureCount ?? 0;
    final hasWarnings =
        AutoExplanation.decode(preview?.whyJson)?.warnings.isNotEmpty ?? false;
    int rirAt(int index) {
      if (rirs.isEmpty) return 3;
      return rirs[index < rirs.length ? index : rirs.length - 1];
    }

    // When every set shares the same reps/RIR, one compact summary row
    // replaces the repeated per-set rows; differing targets keep theirs.
    final uniformTarget =
        reps.isNotEmpty &&
        reps.every((value) => value == reps.first) &&
        [
          for (var i = 0; i < reps.length; i++) rirAt(i),
        ].every((value) => value == rirAt(0));

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: calmCardDecoration(theme),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              LedDot(color: scheme.secondary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'NEXT TARGET · AUTO',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.secondary,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.9,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              KeycapButton(
                label: 'WHY?',
                variant: KeycapVariant.mint,
                icon: PhosphorIconsFill.sparkle,
                semanticLabel: 'Why this target',
                onPressed: () => _showWhy(
                  context,
                  weight: weight,
                  reps: reps,
                  rirs: rirs,
                  atMaxLoad: atMaxLoad,
                ),
              ),
            ],
          ),
          if (atMaxLoad) ...[
            const SizedBox(height: 8),
            InfoPill(
              label: 'MAX LOAD · PROGRESSING REPS',
              icon: PhosphorIconsRegular.trendUp,
              color: scheme.primary,
            ),
          ],
          if (hasWarnings) ...[
            const SizedBox(height: 8),
            InfoPill(
              label: 'Check target',
              icon: PhosphorIconsFill.sparkle,
              color: adjustmentAmber(theme),
            ),
          ],
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Text(
                  _weightText(weight),
                  style: TextStyle(
                    fontFamily: AppTheme.monoFontFamily,
                    fontSize: 27,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.6,
                    height: 1.05,
                    color: scheme.onSurface,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              if (reps.isNotEmpty)
                Text(
                  '${reps.length} sets',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          if (reps.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: tactileWellDecoration(theme, radius: 8),
              child: Text(
                'Progression starts after the first completed session.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                ),
              ),
            )
          else if (uniformTarget)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
              decoration: tactileWellDecoration(theme, radius: 8),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 7),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${reps.first} reps @ ${rirAt(0)} RIR',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    Text(
                      'RIR',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.2,
                      ),
                    ),
                    const SizedBox(width: 5),
                    RirDot(rir: rirAt(0), size: 18),
                  ],
                ),
              ),
            )
          else
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
              decoration: tactileWellDecoration(theme, radius: 8),
              child: Column(
                children: [
                  for (var index = 0; index < reps.length; index++) ...[
                    if (index > 0)
                      Divider(height: 1, color: scheme.outlineVariant),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 7),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 38,
                            child: Text(
                              'SET ${index + 1}',
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ),
                          Expanded(
                            child: Text(
                              '${reps[index]} reps',
                              style: theme.textTheme.bodyMedium?.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          Text(
                            'RIR',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.2,
                            ),
                          ),
                          const SizedBox(width: 5),
                          RirDot(rir: rirAt(index), size: 18),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          if (failureCount > 0) ...[
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
              decoration: BoxDecoration(
                color: adjustmentAmber(theme).withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    PhosphorIconsRegular.warning,
                    size: 16,
                    color: adjustmentAmber(theme),
                  ),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      'Last session fell short. Repeat this target — one more '
                      'under-target session triggers a deload.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        height: 1.4,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _TrendCard extends StatefulWidget {
  const _TrendCard({
    required this.metric,
    required this.points,
    required this.equipment,
    required this.onMetricChanged,
  });

  final _ProgressMetric metric;
  final List<ExerciseHistoryPoint> points;
  final EquipmentType equipment;
  final ValueChanged<_ProgressMetric> onMetricChanged;

  @override
  State<_TrendCard> createState() => _TrendCardState();
}

class _TrendCardState extends State<_TrendCard> {
  late final List<GlobalKey> _metricKeys = List<GlobalKey>.generate(
    _ProgressMetric.values.length,
    (_) => GlobalKey(),
  );

  int? _touchedIndex;

  void _scrollToMetric(_ProgressMetric metric) {
    final index = _ProgressMetric.values.indexOf(metric);
    if (index < 0) return;
    final context = _metricKeys[index].currentContext;
    if (context == null) return;
    Scrollable.ensureVisible(
      context,
      alignment: 0.5,
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeInOut,
    );
  }

  @override
  void didUpdateWidget(covariant _TrendCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.metric != widget.metric ||
        !identical(oldWidget.points, widget.points)) {
      _touchedIndex = null;
    }
    if (oldWidget.metric != widget.metric) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _scrollToMetric(widget.metric);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final points = widget.points;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final tokens =
        Theme.of(context).extension<OverloadTokens>() ?? OverloadTokens.light;

    // Pure bodyweight has no external-load e1RM; only show added-load
    // metrics when the exercise actually has added load history.
    final hasAddedLoad = points.any((point) => point.topWeight > 0);
    final availableMetrics = widget.equipment == EquipmentType.bodyweight
        ? <_ProgressMetric>[
            _ProgressMetric.totalReps,
            if (hasAddedLoad) ...[
              _ProgressMetric.topWeight,
              _ProgressMetric.volume,
            ],
          ]
        : _ProgressMetric.values;
    final metric = availableMetrics.contains(widget.metric)
        ? widget.metric
        : availableMetrics.first;

    // Keep the chart readable on a phone; the recent list still shows more.
    final visible = points.length > 12
        ? points.sublist(points.length - 12)
        : points;
    final values = [for (final point in visible) metric.valueOf(point)];
    final rawMin = values.reduce(math.min);
    final rawMax = values.reduce(math.max);
    var minY = rawMin;
    var maxY = rawMax;
    if (maxY - minY < 1) {
      minY -= 1;
      maxY += 1;
    } else {
      final padding = (maxY - minY) * 0.18;
      minY -= padding;
      maxY += padding;
    }
    if (minY < 0) minY = 0;
    if (maxY <= minY) maxY = minY + 1;
    final interval = (maxY - minY) / 4;
    final step = math.max(1, (visible.length / 4).ceil());
    final lastIndex = visible.length - 1;
    final touchedIndex =
        (_touchedIndex != null && _touchedIndex! < visible.length)
        ? _touchedIndex
        : null;
    final displayIndex = touchedIndex ?? lastIndex;
    final displayValue = values[displayIndex];
    final delta = displayIndex >= 1
        ? values[displayIndex] - values[displayIndex - 1]
        : null;

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(metric.icon, size: 16, color: scheme.primary),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              metric.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          if (touchedIndex != null) ...[
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                formatShortDate(visible[touchedIndex].date),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                  fontWeight: FontWeight.w600,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 4),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Flexible(
                            child: Text(
                              metric.formatValue(displayValue),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: AppTheme.monoFontFamily,
                                fontSize: 27,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.5,
                                height: 1.05,
                                color: scheme.onSurface,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ),
                          if (delta != null && delta != 0) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: delta >= 0
                                    ? scheme.secondaryContainer
                                    : scheme.surfaceContainer,
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                metric.formatDelta(delta),
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: delta >= 0
                                      ? scheme.secondary
                                      : scheme.onSurfaceVariant,
                                  fontWeight: FontWeight.w700,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  visible.length == 1
                      ? '1 session'
                      : '${visible.length} sessions',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(3),
              decoration: tactileWellDecoration(theme, radius: 8),
              // No HorizontalEdgeFade here: it fades both edges even at
              // scroll position zero, which visibly clips the selected
              // (orange) metric pill on phones where the row fits anyway.
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (
                      var pillIndex = 0;
                      pillIndex < availableMetrics.length;
                      pillIndex++
                    ) ...[
                      if (pillIndex > 0) const SizedBox(width: 4),
                      Semantics(
                        key:
                            _metricKeys[_ProgressMetric.values.indexOf(
                              availableMetrics[pillIndex],
                            )],
                        button: true,
                        selected: availableMetrics[pillIndex] == metric,
                        label: availableMetrics[pillIndex].label,
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () {
                            Haptics.tap();
                            final selected = availableMetrics[pillIndex];
                            widget.onMetricChanged(selected);
                            WidgetsBinding.instance.addPostFrameCallback((_) {
                              _scrollToMetric(selected);
                            });
                          },
                          child: AnimatedContainer(
                            duration: MediaQuery.disableAnimationsOf(context)
                                ? Duration.zero
                                : const Duration(milliseconds: 160),
                            curve: Curves.easeOutCubic,
                            constraints: const BoxConstraints(minHeight: 44),
                            alignment: Alignment.center,
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            decoration: BoxDecoration(
                              color: availableMetrics[pillIndex] == metric
                                  ? scheme.primary
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  availableMetrics[pillIndex].icon,
                                  size: 14,
                                  color: availableMetrics[pillIndex] == metric
                                      ? scheme.onPrimary
                                      : scheme.onSurfaceVariant,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  availableMetrics[pillIndex].shortLabel,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: availableMetrics[pillIndex] == metric
                                        ? scheme.onPrimary
                                        : scheme.onSurfaceVariant,
                                    fontFamily: AppTheme.monoFontFamily,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.3,
                                    fontSize: 11,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            if (visible.length == 1)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainer,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: scheme.primaryContainer,
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: Icon(
                        metric.icon,
                        size: 20,
                        color: scheme.onPrimaryContainer,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'First session logged',
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Log one more session to start the trend line.',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                              height: 1.4,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              )
            else
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 200),
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeOutCubic,
                child: SizedBox(
                  key: ValueKey(metric),
                  height: 200,
                  child: LineChart(
                    LineChartData(
                      minX: visible.length == 1 ? -0.5 : 0,
                      maxX: visible.length == 1
                          ? 0.5
                          : (visible.length - 1).toDouble(),
                      minY: minY,
                      maxY: maxY,
                      lineTouchData: LineTouchData(
                        enabled: true,
                        touchCallback: (event, response) {
                          final spots = response?.lineBarSpots;
                          if (spots != null &&
                              spots.isNotEmpty &&
                              event.isInterestedForInteractions) {
                            final index = spots.first.spotIndex;
                            if (index != _touchedIndex) {
                              setState(() => _touchedIndex = index);
                            }
                          } else if (!event.isInterestedForInteractions &&
                              _touchedIndex != null) {
                            setState(() => _touchedIndex = null);
                          }
                        },
                        getTouchedSpotIndicator: (barData, spotIndexes) =>
                            spotIndexes
                                .map(
                                  (_) => TouchedSpotIndicatorData(
                                    FlLine(
                                      color: scheme.onSurfaceVariant.withValues(
                                        alpha: 0.45,
                                      ),
                                      strokeWidth: 1,
                                      dashArray: const [4, 4],
                                    ),
                                    FlDotData(
                                      getDotPainter:
                                          (spot, percent, bar, index) =>
                                              FlDotCirclePainter(
                                                radius: 6,
                                                color: scheme.primary,
                                                strokeWidth: 2,
                                                strokeColor: scheme.surface,
                                              ),
                                    ),
                                  ),
                                )
                                .toList(),
                        touchTooltipData: LineTouchTooltipData(
                          tooltipBorderRadius: BorderRadius.circular(12),
                          tooltipBorder: BorderSide(
                            color: scheme.outlineVariant,
                            width: 1,
                          ),
                          tooltipPadding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          getTooltipColor: (_) => tokens.surfaceElevated,
                          getTooltipItems: (spots) {
                            return [
                              for (final spot in spots)
                                LineTooltipItem(
                                  '${formatShortDate(visible[spot.x.round()].date)}\n'
                                  '${metric.formatValue(spot.y)}',
                                  TextStyle(
                                    color: scheme.onSurface,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    height: 1.35,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                            ];
                          },
                        ),
                      ),
                      gridData: FlGridData(
                        drawVerticalLine: false,
                        horizontalInterval: interval,
                        getDrawingHorizontalLine: (value) => FlLine(
                          color: scheme.outlineVariant.withValues(alpha: 0.6),
                          strokeWidth: 1,
                          dashArray: const [4, 4],
                        ),
                      ),
                      borderData: FlBorderData(show: false),
                      titlesData: FlTitlesData(
                        topTitles: const AxisTitles(),
                        leftTitles: const AxisTitles(),
                        rightTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            reservedSize: 40,
                            interval: interval,
                            getTitlesWidget: (value, meta) => SideTitleWidget(
                              meta: meta,
                              space: 6,
                              child: Text(
                                metric.formatAxis(value),
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 11,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                        bottomTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            reservedSize: 28,
                            interval: 1,
                            getTitlesWidget: (value, meta) {
                              final index = value.round();
                              if (index < 0 || index > lastIndex) {
                                return const SizedBox.shrink();
                              }
                              final show =
                                  index == 0 ||
                                  index == lastIndex ||
                                  index % step == 0;
                              if (!show) return const SizedBox.shrink();
                              return SideTitleWidget(
                                meta: meta,
                                space: 8,
                                child: Text(
                                  formatDay(visible[index].date),
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: scheme.onSurfaceVariant,
                                    fontWeight: FontWeight.w600,
                                    fontSize: 11,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                      lineBarsData: [
                        LineChartBarData(
                          spots: [
                            for (var index = 0; index < visible.length; index++)
                              FlSpot(index.toDouble(), values[index]),
                          ],
                          isCurved: true,
                          curveSmoothness: 0.25,
                          preventCurveOverShooting: true,
                          color: scheme.primary,
                          barWidth: 2.5,
                          isStrokeCapRound: true,
                          dotData: FlDotData(
                            show: visible.length <= 12,
                            getDotPainter: (spot, percent, barData, index) =>
                                FlDotCirclePainter(
                                  radius: 3.5,
                                  color: scheme.primary,
                                  strokeWidth: 2,
                                  strokeColor: scheme.surface,
                                ),
                          ),
                          belowBarData: BarAreaData(
                            show: true,
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                scheme.primary.withValues(alpha: 0.20),
                                scheme.primary.withValues(alpha: 0.0),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    // No mount animation: first visit to this tab shouldn't
                    // spend its first frames interpolating from empty data.
                    duration: Duration.zero,
                  ),
                ),
              ),
            const SizedBox(height: 4),
            Align(
              alignment: Alignment.centerRight,
              child: Text(
                metric.unit == 'reps'
                    ? 'Total working reps per session'
                    : 'All values in kg',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RecordsCard extends StatelessWidget {
  const _RecordsCard({required this.records, required this.equipment});

  final PersonalRecords? records;
  final EquipmentType equipment;

  String _heaviest() {
    final value = records?.heaviestWeight ?? 0;
    if (equipment == EquipmentType.bodyweight && value <= 0) {
      return 'Bodyweight';
    }
    return '${formatWeight(value)} kg';
  }

  String _bestVolume() {
    final value = records?.bestVolume ?? 0;
    if (value <= 0) return '—';
    return '${formatCompactNumber(value)} kg';
  }

  String _best1Rm() {
    final value = records?.bestEstimated1Rm ?? 0;
    if (equipment == EquipmentType.bodyweight || value <= 0) return '—';
    return '${formatWeight(value)} kg';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final loaded = records != null;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: calmCardDecoration(theme),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: StatTile(
                  label: equipment == EquipmentType.bodyweight
                      ? 'Most added'
                      : 'Heaviest',
                  value: loaded ? _heaviest() : '—',
                  icon: PhosphorIconsRegular.barbell,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: StatTile(
                  label: 'Best 1RM',
                  value: loaded ? _best1Rm() : '—',
                  icon: PhosphorIconsRegular.trendUp,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: StatTile(
                  label: 'Most reps',
                  value: loaded ? '${records!.mostReps}' : '—',
                  icon: PhosphorIconsRegular.repeat,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: StatTile(
                  label: 'Best volume',
                  value: loaded ? _bestVolume() : '—',
                  icon: PhosphorIconsRegular.chartBar,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _BestByRepsCard extends StatelessWidget {
  const _BestByRepsCard({required this.entries, required this.equipment});

  final List<BestSetByReps> entries;
  final EquipmentType equipment;

  @override
  Widget build(BuildContext context) {
    if (entries.isEmpty) return const SizedBox.shrink();

    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    String weightLabel(BestSetByReps entry) {
      if (equipment == EquipmentType.bodyweight) {
        return entry.weight <= 0
            ? 'Bodyweight'
            : '+${formatWeight(entry.weight)} kg';
      }
      return '${formatWeight(entry.weight)} kg';
    }

    String e1rmLabel(BestSetByReps entry) {
      if (entry.e1rm <= 0 || equipment == EquipmentType.bodyweight) return '—';
      return '~${formatWeight(entry.e1rm)} kg';
    }

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
      decoration: calmCardDecoration(theme),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Best by reps',
            style: theme.textTheme.labelSmall?.copyWith(
              color: scheme.onSurfaceVariant,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.8,
            ),
          ),
          const SizedBox(height: 4),
          for (var index = 0; index < entries.length; index++) ...[
            if (index > 0) Divider(height: 1, color: scheme.outlineVariant),
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 44),
              child: Row(
                children: [
                  SizedBox(
                    width: 52,
                    child: Text(
                      '${entries[index].reps}RM',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      weightLabel(entries[index]),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  SizedBox(
                    width: 96,
                    child: Text(
                      e1rmLabel(entries[index]),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.end,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _RecentSessionsCard extends StatelessWidget {
  const _RecentSessionsCard({required this.points, required this.equipment});

  final List<ExerciseHistoryPoint> points;
  final EquipmentType equipment;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Recent sessions',
              style: theme.textTheme.labelSmall?.copyWith(
                color: scheme.onSurfaceVariant,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.8,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              'Tap a session to see every set.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 6),
            for (var index = 0; index < points.length; index++) ...[
              if (index > 0) Divider(height: 1, color: scheme.outlineVariant),
              _RecentSessionRow(point: points[index], equipment: equipment),
            ],
          ],
        ),
      ),
    );
  }
}

class _RecentSessionRow extends StatelessWidget {
  const _RecentSessionRow({required this.point, required this.equipment});

  final ExerciseHistoryPoint point;
  final EquipmentType equipment;

  String get _weightLabel {
    if (equipment == EquipmentType.bodyweight) {
      return point.topWeight <= 0
          ? 'Bodyweight'
          : '+${formatWeight(point.topWeight)} kg';
    }
    return '${formatWeight(point.topWeight)} kg';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => SessionDetailScreen(sessionId: point.sessionId),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                '${point.date.day}',
                style: theme.textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    formatShortDate(point.date),
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    '${point.setsDone} sets · ${point.totalReps} reps · '
                    '${formatVolume(point.volume)}',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  _weightLabel,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  '× ${point.topReps}',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            const SizedBox(width: 4),
            Icon(
              PhosphorIconsRegular.caretRight,
              size: 20,
              color: scheme.onSurfaceVariant,
            ),
          ],
        ),
      ),
    );
  }
}

/// Muted trend-line drawn behind empty states so the blank chart area still
/// reads as a chart placeholder.
class _GhostCurvePainter extends CustomPainter {
  const _GhostCurvePainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final paint = Paint()
      ..color = color.withValues(alpha: 0.25)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final path = Path()
      ..moveTo(0, size.height * 0.74)
      ..cubicTo(
        size.width * 0.28,
        size.height * 0.58,
        size.width * 0.42,
        size.height * 0.82,
        size.width * 0.62,
        size.height * 0.52,
      )
      ..cubicTo(
        size.width * 0.78,
        size.height * 0.32,
        size.width * 0.9,
        size.height * 0.44,
        size.width,
        size.height * 0.3,
      );
    canvas.drawPath(path, paint);
    final dotPaint = Paint()
      ..color = color.withValues(alpha: 0.25)
      ..style = PaintingStyle.fill;
    for (final point in [
      Offset(size.width * 0.62, size.height * 0.52),
      Offset(size.width * 0.85, size.height * 0.38),
    ]) {
      canvas.drawCircle(point, 3.5, dotPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _GhostCurvePainter oldDelegate) =>
      oldDelegate.color != color;
}
