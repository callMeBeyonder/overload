import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/phosphor_icons.dart';

import '../core/format.dart';
import '../core/haptics.dart';
import '../domain/autoprogression.dart';
import '../domain/equipment.dart';
import '../domain/models.dart';
import '../state/providers.dart';
import 'active_workout_screen.dart';
import 'progress_screen.dart';
import 'widgets/auto_explanation_sheet.dart';
import 'widgets/block_pill.dart';
import 'widgets/bottom_insets.dart';
import 'widgets/common.dart';
import 'widgets/focus_controls.dart';
import 'widgets/skeleton.dart';
import 'widgets/tactile.dart';

class SessionDetailScreen extends ConsumerWidget {
  const SessionDetailScreen({super.key, required this.sessionId});

  final int sessionId;

  String _setWeightLabel(EquipmentType equipment, SetLog set) {
    final weight = set.actualWeight ?? set.targetWeight;
    switch (equipment) {
      case EquipmentType.barbell:
        if (weight == null) return '—';
        if (weight <= 0) return 'Empty bar';
        return '${formatWeight(weight)} kg';
      case EquipmentType.dumbbell:
        if (weight == null) return '—';
        if (weight <= 0) return 'Bodyweight';
        return '${formatWeight(weight)} kg / hand';
      case EquipmentType.machine:
      case EquipmentType.cable:
        if (weight == null) return '—';
        return '${formatWeight(weight)} kg';
      case EquipmentType.bodyweight:
        if (weight == null || weight <= 0) return 'Bodyweight';
        return '+${formatWeight(weight)} kg';
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final detail = ref.watch(sessionDetailProvider(sessionId));
    final inventory =
        ref.watch(settingsProvider).value?.inventory ??
        EquipmentInventory.defaultInventory;

    return Scaffold(
      appBar: AppBar(title: Text(detail.value?.routineName ?? 'Workout')),
      body: detail.when(
        loading: () => const ScreenSkeleton(header: false, rows: 3),
        error: (error, _) => ErrorState(
          error: error,
          onRetry: () => ref.invalidate(sessionDetailProvider(sessionId)),
        ),
        data: (data) {
          if (data == null) {
            return const EmptyState(
              icon: PhosphorIconsRegular.clockCounterClockwise,
              title: 'Workout not found',
              message: 'This workout is no longer available.',
            );
          }

          var totalSets = 0;
          var completedSets = 0;
          var volume = 0.0;
          for (final exercise in data.exercises) {
            for (final set in exercise.sets) {
              if (set.isWarmup) continue;
              totalSets++;
              if (set.completed) {
                completedSets++;
                volume += (set.actualWeight ?? 0) * (set.actualReps ?? 0);
              }
            }
          }
          final session = data.session;
          final date = session.completedAt ?? session.startedAt;
          final duration = session.completedAt?.difference(session.startedAt);

          return ListView(
            padding: EdgeInsets.fromLTRB(
              16,
              6,
              16,
              BottomPadding.of(context, minimum: 28),
            ),
            children: [
              Container(
                padding: const EdgeInsets.all(18),
                // Standard panel like every other surface — not a tinted
                // orange slab. The orange check tile remains the accent.
                decoration: calmCardDecoration(theme),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Hero(
                          tag: 'session-badge-${session.id}',
                          child: Material(
                            color: Colors.transparent,
                            child: Container(
                              width: 46,
                              height: 46,
                              decoration: BoxDecoration(
                                color: theme.colorScheme.primary,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Icon(
                                session.isFinished
                                    ? PhosphorIconsBold.check
                                    : PhosphorIconsRegular.timer,
                                color: theme.colorScheme.onPrimary,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                formatWeekdayDate(date),
                                style: theme.textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w800,
                                  color: theme.colorScheme.onSurface,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                '${formatTime(session.startedAt)}'
                                '${duration == null ? ' · in progress' : ' · ${formatDuration(duration)}'}',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (!session.isFinished)
                          const InfoPill(label: 'In progress'),
                      ],
                    ),
                    if (data.block != null) ...[
                      const SizedBox(height: 10),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: BlockPill(block: data.block, compact: true),
                      ),
                    ],
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: StatTile(
                            label: 'Sets',
                            value: '$completedSets/$totalSets',
                            icon: PhosphorIconsRegular.listChecks,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: StatTile(
                            label: 'Volume',
                            value: formatVolume(volume),
                            icon: PhosphorIconsRegular.barbell,
                          ),
                        ),
                      ],
                    ),
                    if (session.isFinished && session.routineId != null) ...[
                      const SizedBox(height: 14),
                      SizedBox(
                        width: double.infinity,
                        child: _RepeatWorkoutButton(
                          routineId: session.routineId!,
                          routineName: data.routineName,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SectionHeader(title: 'Exercises'),
              for (var index = 0; index < data.exercises.length; index++) ...[
                if (index > 0) const SizedBox(height: 10),
                _SessionExerciseCard(
                  view: data.exercises[index],
                  inventory: inventory,
                  weightLabel: (set) => _setWeightLabel(
                    data.exercises[index].sessionExercise.equipment,
                    set,
                  ),
                  onOpenProgress: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => ProgressScreen(
                        initialExerciseId: data.exercises[index].exercise.id,
                      ),
                    ),
                  ),
                ),
              ],
              if (data.exercises.isEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  'No exercises were recorded in this workout.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

/// Starts a fresh session from the same routine as the workout being viewed.
/// If the routine was deleted or emptied, reports the reason instead of
/// navigating into a broken screen.
class _RepeatWorkoutButton extends ConsumerStatefulWidget {
  const _RepeatWorkoutButton({required this.routineId, this.routineName});

  final int routineId;
  final String? routineName;

  @override
  ConsumerState<_RepeatWorkoutButton> createState() =>
      _RepeatWorkoutButtonState();
}

class _RepeatWorkoutButtonState extends ConsumerState<_RepeatWorkoutButton> {
  bool _busy = false;

  Future<void> _start() async {
    if (_busy) return;
    Haptics.medium();
    setState(() => _busy = true);
    try {
      final sessionId = await ref
          .read(repositoryProvider)
          .startWorkout(widget.routineId);
      if (!mounted) return;
      ref.read(workoutVersionProvider.notifier).bump();
      await Navigator.of(context).push<bool>(
        MaterialPageRoute(
          builder: (_) => ActiveWorkoutScreen(sessionId: sessionId),
        ),
      );
      if (!mounted) return;
      ref.read(workoutVersionProvider.notifier).bump();
    } catch (error) {
      if (!mounted) return;
      showErrorSnackBar(
        context,
        SnackBar(content: Text('Could not start workout: $error')),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return FilledButton.tonalIcon(
      onPressed: _busy ? null : _start,
      style: FilledButton.styleFrom(minimumSize: const Size(48, 48)),
      icon: _busy
          ? const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Icon(PhosphorIconsRegular.repeat, size: 18),
      label: const Text('Repeat workout'),
    );
  }
}

class _SessionExerciseCard extends StatelessWidget {
  const _SessionExerciseCard({
    required this.view,
    required this.inventory,
    required this.weightLabel,
    required this.onOpenProgress,
  });

  final SessionExerciseView view;
  final EquipmentInventory inventory;
  final String Function(SetLog set) weightLabel;
  final VoidCallback onOpenProgress;

  bool get _atMaxLoad {
    final working = view.sets.where((set) => !set.isWarmup).toList();
    if (working.isEmpty) return false;
    final target = working.first.targetWeight;
    if (target == null) return false;
    if (view.sessionExercise.equipment == EquipmentType.bodyweight &&
        target <= 0) {
      return false;
    }
    return inventory
            .ladderFor(view.sessionExercise.equipment)
            .nextLoad(target) ==
        null;
  }

  Future<void> _showWhy(BuildContext context) async {
    final working = view.sets.where((set) => !set.isWarmup).toList();
    final first = working.isEmpty ? null : working.first;
    final atMax = _atMaxLoad;
    final explanation =
        AutoExplanation.decode(view.sessionExercise.whyJson) ??
        AutoExplanation(
          headline: first == null
              ? 'No working sets'
              : loadSummaryFor(
                  view.exercise.equipment,
                  first.targetWeight,
                  first.targetReps,
                  first.targetRir,
                ),
          summary:
              'This was the target Overload prescribed for this exercise. '
              'The next target is calculated from what you actually logged.',
          reasons: [
            AutoReason(
              title: 'Rep range',
              detail:
                  'The working range was ${view.sessionExercise.repMin}–'
                  '${view.sessionExercise.repMax} reps.',
            ),
            if (first != null)
              AutoReason(
                title: 'Effort',
                detail:
                    'Target effort was RIR ${first.targetRir} on the first '
                    'working set.',
              ),
            if (atMax)
              const AutoReason(
                title: 'Equipment maximum',
                detail:
                    'No heavier load was available, so progression moved '
                    'through reps and effort instead of load.',
                tone: AutoTone.equipment,
              ),
          ],
          equipmentNote: equipmentNote(view.sessionExercise.equipment),
        );
    await showAutoExplanationSheet(
      context,
      explanation: explanation,
      title: view.exercise.name,
      subtitle: 'Target used in this workout',
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final completed = view.sets
        .where((set) => !set.isWarmup && set.completed)
        .length;
    final workingSets = view.sets.where((set) => !set.isWarmup).toList();
    final atMaxLoad = _atMaxLoad;

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
      decoration: calmCardDecoration(theme),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: EquipmentGlyph(
                  equipment: view.sessionExercise.equipment,
                  size: 18,
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      view.exercise.name,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '$completed/${workingSets.length} sets · '
                      '${setsRepsLabel(view.sessionExercise.plannedSets, view.sessionExercise.repMin, view.sessionExercise.repMax)}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    if (atMaxLoad) ...[
                      const SizedBox(height: 5),
                      InfoPill(
                        label: 'Max load — progressing reps',
                        icon: PhosphorIconsRegular.trendUp,
                        color: scheme.primary,
                      ),
                    ],
                    const SizedBox(height: 8),
                    // Labeled keycaps in the meta line (were unlabeled
                    // icon buttons stealing header width from the name).
                    Row(
                      children: [
                        KeycapButton(
                          label: 'WHY?',
                          variant: KeycapVariant.mint,
                          icon: PhosphorIconsFill.sparkle,
                          semanticLabel: 'Why this target?',
                          onPressed: () => _showWhy(context),
                        ),
                        const SizedBox(width: 6),
                        KeycapButton(
                          label: '',
                          icon: PhosphorIconsRegular.chartLine,
                          semanticLabel: 'View progress',
                          onPressed: onOpenProgress,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          Divider(height: 18, color: scheme.outlineVariant),
          for (var index = 0; index < view.sets.length; index++) ...[
            if (index > 0) const SizedBox(height: 6),
            _SessionSetRow(
              set: view.sets[index],
              weightLabel: weightLabel(view.sets[index]),
              metricType: view.sessionExercise.metricType,
            ),
          ],
        ],
      ),
    );
  }
}

class _SessionSetRow extends StatelessWidget {
  const _SessionSetRow({
    required this.set,
    required this.weightLabel,
    required this.metricType,
  });

  final SetLog set;
  final String weightLabel;
  final String? metricType;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final reps = set.actualReps ?? set.targetReps;
    final rir = set.actualRir ?? set.targetRir;
    final done = set.completed;
    final repsSuffix = metricType == 'duration'
        ? 's'
        : metricType == 'distance'
        ? 'm'
        : ' reps';
    final String? typeLabel = set.isWarmup
        ? null
        : set.setType == 'failure'
        ? 'Failure'
        : set.setType == 'drop'
        ? 'Drop'
        : null;

    final valueColor = done ? scheme.onSurface : scheme.onSurfaceVariant;
    final valueWeight = done ? FontWeight.w700 : FontWeight.w600;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 44),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          SizedBox(
            width: 44,
            child: Text(
              set.isWarmup ? 'W' : '${set.setNumber}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelMedium?.copyWith(
                color: scheme.onSurfaceVariant,
                fontWeight: FontWeight.w800,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          Expanded(
            flex: 3,
            child: Text(
              weightLabel,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: valueWeight,
                color: valueColor,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          Expanded(
            flex: 2,
            child: Text(
              '$reps$repsSuffix',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: valueWeight,
                color: valueColor,
                // Incomplete sets show the *target* reps in this column —
                // italic keeps them from reading as logged actuals.
                fontStyle: done ? FontStyle.normal : FontStyle.italic,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          Expanded(
            flex: 2,
            child: set.isWarmup
                ? const SizedBox.shrink()
                : Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // The dot already carries the number (and its RIR
                      // semantics label); repeating "RIR n" beside it was
                      // duplicate information in the same row.
                      RirDot(rir: rir, size: 19),
                      if (typeLabel != null) ...[
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            typeLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
          ),
          if (set.isWarmup)
            const InfoPill(label: 'Warm-up')
          else
            Icon(
              done
                  ? PhosphorIconsFill.checkCircle
                  : PhosphorIconsRegular.circle,
              size: 20,
              // Done = mint everywhere else in the app (set pills, banners).
              color: done ? scheme.secondary : scheme.onSurfaceVariant,
            ),
        ],
      ),
    );
  }
}
