import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/phosphor_icons.dart';

import '../core/format.dart';
import '../core/haptics.dart';
import '../core/theme.dart';
import '../domain/autoprogression.dart';
import '../domain/equipment.dart';
import '../domain/models.dart';
import '../domain/training_block.dart';
import '../state/providers.dart';
import 'active_workout_screen.dart';
import 'plate_calculator_screen.dart';
import 'session_detail_screen.dart';
import 'widgets/app_sheet.dart';
import 'widgets/auto_explanation_sheet.dart';
import 'widgets/block_pill.dart';
import 'widgets/bottom_insets.dart';
import 'widgets/common.dart';
import 'widgets/focus_controls.dart';
import 'widgets/horizontal_edge_fade.dart';
import 'widgets/program_groups.dart';
import 'widgets/tactile.dart';

class TodayScreen extends ConsumerStatefulWidget {
  const TodayScreen({super.key, required this.onManageRoutines});

  final VoidCallback onManageRoutines;

  @override
  ConsumerState<TodayScreen> createState() => _TodayScreenState();
}

class _TodayScreenState extends ConsumerState<TodayScreen> {
  int? _selectedRoutineId;
  bool _busy = false;

  Future<void> _refresh() async {
    ref.invalidate(todayProvider);
    ref.invalidate(weekHistoryProvider);
    ref.invalidate(activeBlockProvider);
    await ref.read(todayProvider.future);
  }

  Future<void> _startWorkout(WorkoutPreview preview) async {
    if (_busy) return;
    Haptics.medium();
    setState(() => _busy = true);
    try {
      final sessionId = await ref
          .read(repositoryProvider)
          .startWorkout(preview.routine.id);
      if (!mounted) return;
      final finished = await Navigator.of(context).push<bool>(
        MaterialPageRoute(
          builder: (_) => ActiveWorkoutScreen(sessionId: sessionId),
        ),
      );
      if (!mounted) return;
      ref.read(workoutVersionProvider.notifier).bump();
      setState(() => _selectedRoutineId = null);
      if (finished == true) {
        showAppSnackBar(
          context,
          const SnackBar(
            content: Text('Workout saved. Next targets are ready.'),
          ),
        );
      }
    } catch (error) {
      if (!mounted) return;
      showAppSnackBar(
        context,
        SnackBar(content: Text('Could not start workout: $error')),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resumeWorkout(WorkoutSession session) async {
    if (_busy) return;
    Haptics.medium();
    setState(() => _busy = true);
    try {
      await Navigator.of(context).push<bool>(
        MaterialPageRoute(
          builder: (_) => ActiveWorkoutScreen(sessionId: session.id),
        ),
      );
      if (!mounted) return;
      ref.read(workoutVersionProvider.notifier).bump();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _discardWorkout(WorkoutSession session) async {
    if (_busy) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Discard workout?'),
        content: const Text(
          'All sets logged in this workout will be lost and your targets will '
          'stay the same.',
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
    setState(() => _busy = true);
    try {
      await ref.read(repositoryProvider).discardWorkout(session.id);
      if (!mounted) return;
      ref.read(workoutVersionProvider.notifier).bump();
    } catch (error) {
      if (!mounted) return;
      showAppSnackBar(
        context,
        SnackBar(content: Text('Could not discard workout: $error')),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _changeRoutine(int? selectedId) async {
    try {
      await ref.read(routinesProvider.future);
    } catch (error) {
      if (!mounted) return;
      showAppSnackBar(
        context,
        SnackBar(content: Text('Could not load routines: $error')),
      );
      return;
    }
    if (!mounted) return;
    Haptics.light();
    final chosen = await Navigator.of(context).push<int>(
      _RoutinePickerSheet(selectedId: selectedId).asAppSheetRoute<int>(),
    );
    if (chosen != null) {
      setState(() => _selectedRoutineId = chosen);
    }
  }

  @override
  Widget build(BuildContext context) {
    final today = ref.watch(todayProvider);
    final block = ref.watch(activeBlockProvider).value;
    final inventory =
        ref.watch(settingsProvider).value?.inventory ??
        EquipmentInventory.defaultInventory;
    final history =
        ref.watch(weekHistoryProvider).value ?? const <WorkoutSummary>[];
    final muscleLastTrained =
        ref.watch(muscleLastTrainedProvider).value ??
        const <String, DateTime>{};
    final fullHistory =
        ref.watch(historyProvider).value ?? const <WorkoutSummary>[];
    final streakWeeks = _weeklyWorkoutStreak(fullHistory, DateTime.now());

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: today.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) => ErrorState(
            error: error,
            onRetry: () => ref.invalidate(todayProvider),
          ),
          data: (data) {
            WorkoutPreview? preview;
            var previewLoading = false;
            if (data.unfinished == null) {
              if (_selectedRoutineId == null) {
                preview = data.next;
              } else {
                final async = ref.watch(
                  workoutPreviewProvider(_selectedRoutineId!),
                );
                preview = async.value;
                previewLoading = async.isLoading && !async.hasValue;
                if (!previewLoading && preview == null) {
                  preview = data.next;
                }
              }
            }

            final background = Theme.of(context).scaffoldBackgroundColor;
            final String subtitle;
            if (data.unfinished != null) {
              subtitle = 'Workout in progress — pick up where you left off';
            } else if (history.isNotEmpty) {
              subtitle =
                  '${history.length} ${history.length == 1 ? 'session' : 'sessions'} '
                  'in the last 7 days — keep it rolling';
            } else {
              subtitle = 'Log your first session today';
            }

            Widget padded(Widget child) => Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: child,
            );

            return RefreshIndicator(
              onRefresh: () {
                Haptics.medium();
                return _refresh();
              },
              child: Stack(
                children: [
                  ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: EdgeInsets.fromLTRB(
                      0,
                      8,
                      0,
                      BottomPadding.of(context, minimum: 30),
                    ),
                    children: [
                      padded(_DashboardHeader(subtitle: subtitle)),
                      if (block != null) ...[
                        const SizedBox(height: 10),
                        padded(_BlockStrip(block: block)),
                      ],
                      _RecoveryStrip(lastTrained: muscleLastTrained),
                      const SizedBox(height: 18),
                      padded(
                        _WeekCard(history: history, streakWeeks: streakWeeks),
                      ),
                      padded(const _WeeklyRecapCard()),
                      const SizedBox(height: 20),
                      if (data.unfinished != null)
                        padded(
                          _ResumeCard(
                            session: data.unfinished!,
                            routineName: data.unfinishedRoutineName,
                            setsDone: data.unfinishedSetsDone ?? 0,
                            setsTotal: data.unfinishedSetsTotal ?? 0,
                            busy: _busy,
                            onResume: () => _resumeWorkout(data.unfinished!),
                            onDiscard: () => _discardWorkout(data.unfinished!),
                          ),
                        )
                      else if (previewLoading)
                        padded(const _PreviewLoadingCard())
                      else if (preview != null)
                        padded(
                          _NextWorkoutCard(
                            preview: preview,
                            busy: _busy,
                            inventory: inventory,
                            onChange: () => _changeRoutine(preview!.routine.id),
                            onStart: () => _startWorkout(preview!),
                          ),
                        )
                      else
                        padded(
                          _NoRoutinesCard(
                            onManageRoutines: widget.onManageRoutines,
                          ),
                        ),
                      if (data.last != null) ...[
                        padded(const SectionHeader(title: 'Last workout')),
                        padded(_LastWorkoutCard(summary: data.last!)),
                      ],
                      const SizedBox(height: 22),
                      padded(const _ProgressionTip()),
                    ],
                  ),
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    child: IgnorePointer(
                      child: Container(
                        height: 26,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              background,
                              background.withValues(alpha: 0),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _DashboardHeader extends StatelessWidget {
  const _DashboardHeader({required this.subtitle});

  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final now = DateTime.now();
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${formatWeekdayDate(now).toUpperCase()} · UNIT: KG',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.8,
                ),
              ),
              const SizedBox(height: 4),
              Text("Today's training", style: theme.textTheme.displaySmall),
              const SizedBox(height: 4),
              Text(
                subtitle,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        KeycapButton(
          label: 'PLATES',
          icon: PhosphorIconsRegular.calculator,
          semanticLabel: 'Plate calculator',
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const PlateCalculatorScreen()),
          ),
        ),
      ],
    );
  }
}

/// Block strip (`.block-strip`): recessed well with the block readout on
/// the left and week LEDs on the right.
class _BlockStrip extends StatelessWidget {
  const _BlockStrip({required this.block});

  final BlockContext block;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tokens = theme.extension<OverloadTokens>();
    final scheme = theme.colorScheme;
    final String headline;
    final String sub;
    if (block.isPaused) {
      headline = 'BLOCK PAUSED';
      sub = 'WEEK ${block.week}/${block.lengthWeeks} · RESUME ANYTIME';
    } else if (block.isDeload) {
      headline = 'DELOAD · WEEK ${block.week}/${block.lengthWeeks}';
      sub = 'TARGET RIR ${block.targetRir} · EASE OFF';
    } else {
      headline =
          'BLOCK ${block.blockId} · WEEK ${block.week}/${block.lengthWeeks}';
      sub = 'TARGET RIR ${block.targetRir} · DELOAD WK ${block.deloadWeek}';
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: tactileWellDecoration(theme),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  headline,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: AppTheme.monoFontFamily,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.4,
                    color: scheme.onSurface,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  sub,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: tokens?.warning ?? scheme.onSurfaceVariant,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.7,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          WeekLeds(
            lengthWeeks: block.lengthWeeks,
            week: block.week,
            deloadWeek: block.deloadWeek,
          ),
        ],
      ),
    );
  }
}

/// Whole days from [day]'s calendar date to [today]'s, DST-safe.
int _daysSince(DateTime day, DateTime today) {
  final from = DateTime.utc(day.year, day.month, day.day);
  final to = DateTime.utc(today.year, today.month, today.day);
  return to.difference(from).inDays;
}

/// Recovery percentage seven days after last training, clamped to 0–100.
int _recoveryPct(DateTime lastTrained, DateTime now) {
  final days = _daysSince(lastTrained, now);
  final clamped = days < 0 ? 0 : days;
  return (clamped * 100 / 7).round().clamp(0, 100);
}

/// Monday-start week containing [date], as a UTC date-only value so set
/// membership and week stepping are DST-safe.
DateTime _mondayOf(DateTime date) {
  final day = DateTime.utc(date.year, date.month, date.day);
  return day.subtract(Duration(days: day.weekday - 1));
}

/// Consecutive Monday-start weeks ending with the current week that each
/// contain at least one workout.
int _weeklyWorkoutStreak(List<WorkoutSummary> history, DateTime now) {
  final weeks = <DateTime>{
    for (final summary in history) _mondayOf(summary.date),
  };
  var streak = 0;
  var cursor = _mondayOf(now);
  while (weeks.contains(cursor)) {
    streak++;
    cursor = cursor.subtract(const Duration(days: 7));
  }
  return streak;
}

class _RecoveryStrip extends StatelessWidget {
  const _RecoveryStrip({required this.lastTrained});

  final Map<String, DateTime> lastTrained;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final sorted = lastTrained.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    // Prefer groups touched in the last two weeks; if none qualify (a
    // returning lifter), still show the most-recently trained groups at
    // full recovery instead of hiding the strip entirely.
    final recent = sorted
        .where((entry) => _daysSince(entry.value, now) <= 14)
        .toList();
    final entries = recent.isEmpty ? sorted.take(6).toList() : recent;
    if (entries.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: HorizontalEdgeFade(
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              for (var index = 0; index < entries.length; index++) ...[
                if (index > 0) const SizedBox(width: 8),
                _RecoveryChip(
                  label: entries[index].key,
                  pct: _recoveryPct(entries[index].value, now),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _RecoveryChip extends StatelessWidget {
  const _RecoveryChip({required this.label, required this.pct});

  final String label;
  final int pct;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final recovered = pct >= 80;
    final tokens = theme.extension<OverloadTokens>();
    final foreground = recovered ? scheme.secondary : scheme.onSurface;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
      decoration: BoxDecoration(
        color: recovered
            ? tokens?.mintDim
            : (tokens?.keycap ?? scheme.surfaceContainer),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: recovered
              ? scheme.secondary.withValues(alpha: 0.45)
              : (tokens?.keycapBorder ?? scheme.outlineVariant),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            PhosphorIconsRegular.timer,
            size: 14,
            color: recovered ? foreground : scheme.onSurfaceVariant,
          ),
          const SizedBox(width: 6),
          Text(
            '$label · ${pct > 0 ? '$pct%' : 'today'}',
            maxLines: 1,
            softWrap: false,
            style: theme.textTheme.labelMedium?.copyWith(
              color: foreground,
              fontWeight: FontWeight.w600,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class _WeekCard extends StatelessWidget {
  const _WeekCard({required this.history, this.streakWeeks = 0});

  final List<WorkoutSummary> history;
  final int streakWeeks;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final start = today.subtract(const Duration(days: 6));
    var workouts = 0;
    var sets = 0;
    var volume = 0.0;

    for (final summary in history) {
      final day = DateTime(
        summary.date.year,
        summary.date.month,
        summary.date.day,
      );
      if (day.isBefore(start) || day.isAfter(today)) continue;
      workouts += 1;
      sets += summary.setsDone;
      volume += summary.volume;
    }

    // Telemetry trio (`.telemetry-3`): three recessed wells.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Last 7 days',
          style: theme.textTheme.labelSmall?.copyWith(
            color: scheme.onSurfaceVariant,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.8,
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _WeekMetric(value: '$workouts', label: '7D SESSIONS'),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _WeekMetric(value: '$sets', label: 'SETS LOGGED'),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _WeekMetric(
                value: formatCompactNumber(volume.round()),
                label: 'VOLUME KG',
              ),
            ),
          ],
        ),
        if (sets == 0) ...[
          const SizedBox(height: 10),
          Text(
            'No sets logged in the last 7 days.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
        if (streakWeeks >= 2) ...[
          const SizedBox(height: 10),
          Row(
            children: [
              Icon(
                PhosphorIconsFill.lightning,
                size: 14,
                color: scheme.primary,
              ),
              const SizedBox(width: 6),
              Text(
                '$streakWeeks-week streak',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                  fontWeight: FontWeight.w500,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

class _WeekMetric extends StatelessWidget {
  const _WeekMetric({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: tactileWellDecoration(theme),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.7,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: AppTheme.monoFontFamily,
              fontSize: 20,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.3,
              color: theme.colorScheme.onSurface,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class _WeeklyRecapCard extends ConsumerWidget {
  const _WeeklyRecapCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final history =
        ref.watch(historyProvider).value ?? const <WorkoutSummary>[];
    final muscleStats = ref.watch(muscleWeekStatsProvider).value;

    final thisMonday = _mondayOf(DateTime.now());
    final lastMonday = thisMonday.subtract(const Duration(days: 7));

    var thisWorkouts = 0;
    var thisVolume = 0.0;
    var lastWorkouts = 0;
    var lastSets = 0;
    var lastVolume = 0.0;

    for (final summary in history) {
      final monday = _mondayOf(summary.date);
      if (monday == thisMonday) {
        thisWorkouts += 1;
        thisVolume += summary.volume;
      } else if (monday == lastMonday) {
        lastWorkouts += 1;
        lastSets += summary.setsDone;
        lastVolume += summary.volume;
      }
    }

    if (thisWorkouts == 0 && lastWorkouts == 0) {
      return const SizedBox.shrink();
    }

    // Most-trained muscle this week, ranked by volume.
    String? topMuscleLine;
    if (muscleStats != null && muscleStats.isNotEmpty) {
      var topVolume = double.negativeInfinity;
      var topSets = 0;
      String? topMuscle;
      for (final entry in muscleStats.entries) {
        if (entry.value.volume > topVolume) {
          topVolume = entry.value.volume.toDouble();
          topSets = entry.value.sets;
          topMuscle = entry.key;
        }
      }
      if (topMuscle != null) {
        topMuscleLine =
            'Most trained: $topMuscle · $topSets '
            '${topSets == 1 ? 'set' : 'sets'}';
      }
    }

    final showChip = lastVolume > 0;
    final pct = showChip
        ? ((thisVolume - lastVolume) / lastVolume * 100).round()
        : 0;
    final chipLabel = pct > 0
        ? '+$pct%'
        : pct < 0
        ? '$pct%'
        : '—';
    final chipColor = pct > 0 ? scheme.secondary : scheme.onSurfaceVariant;

    String metricLine(int workouts, int sets, double volume) =>
        '$workouts ${workouts == 1 ? 'workout' : 'workouts'} · '
        '$sets ${sets == 1 ? 'set' : 'sets'} · ${formatVolume(volume)}';

    Widget weekRow(String label, String metric, {required bool current}) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 92,
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: current ? scheme.onSurface : scheme.onSurfaceVariant,
                fontWeight: current ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ),
          Expanded(
            child: Text(
              metric,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: current ? scheme.onSurface : scheme.onSurfaceVariant,
                fontWeight: current ? FontWeight.w600 : FontWeight.w500,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          if (!current && showChip) ...[
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerLowest,
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                chipLabel,
                maxLines: 1,
                softWrap: false,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: chipColor,
                  fontWeight: FontWeight.w700,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ],
        ],
      );
    }

    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: calmCardDecoration(theme),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Weekly recap',
              style: theme.textTheme.labelSmall?.copyWith(
                color: scheme.onSurfaceVariant,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.8,
              ),
            ),
            const SizedBox(height: 12),
            // No "This week" row: the telemetry wells directly above this
            // card already show this week's sessions/sets/volume. This
            // card only adds what the wells don't: last week (with the
            // volume delta chip) and the most-trained muscle.
            weekRow(
              'Last week',
              metricLine(lastWorkouts, lastSets, lastVolume),
              current: false,
            ),
            if (topMuscleLine != null) ...[
              const SizedBox(height: 10),
              Text(
                topMuscleLine,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ResumeCard extends StatelessWidget {
  const _ResumeCard({
    required this.session,
    required this.routineName,
    required this.setsDone,
    required this.setsTotal,
    required this.busy,
    required this.onResume,
    required this.onDiscard,
  });

  final WorkoutSession session;
  final String? routineName;
  final int setsDone;
  final int setsTotal;
  final bool busy;
  final VoidCallback onResume;
  final VoidCallback onDiscard;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final progress = setsTotal <= 0 ? 0.0 : setsDone / setsTotal;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: calmCardDecoration(theme),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              LedDot(color: scheme.primary, size: 9),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'WORKOUT IN PROGRESS',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: scheme.primary,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.9,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      routineName ?? 'Workout',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.5,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                '$setsDone/$setsTotal',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.4,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(2),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 4,
              backgroundColor: scheme.surfaceContainerHighest,
              color: scheme.secondary,
            ),
          ),
          const SizedBox(height: 7),
          Text(
            'Started ${relativeDay(session.startedAt).toLowerCase()} · '
            '$setsDone of $setsTotal sets logged',
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: EngageButton(
                  label: 'Resume',
                  icon: PhosphorIconsFill.play,
                  busy: busy,
                  onPressed: busy ? null : onResume,
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton(
                onPressed: busy ? null : onDiscard,
                child: const Text('Discard'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _NextWorkoutCard extends StatelessWidget {
  const _NextWorkoutCard({
    required this.preview,
    required this.busy,
    required this.inventory,
    required this.onChange,
    required this.onStart,
  });

  final WorkoutPreview preview;
  final bool busy;
  final EquipmentInventory inventory;
  final VoidCallback onChange;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final totalSets = preview.exercises.fold<int>(
      0,
      (sum, item) => sum + item.routineExercise.sets,
    );
    final firstTimes = preview.exercises
        .where((item) => item.isFirstTime)
        .length;

    return Container(
      decoration: calmCardDecoration(theme),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 19, 18, 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        LedDot(color: scheme.secondary),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'NEXT IN ROTATION',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            softWrap: false,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: scheme.secondary,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.9,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        KeycapButton(
                          label: 'SWITCH',
                          semanticLabel: 'Change routine',
                          onPressed: onChange,
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      preview.routine.name,
                      style: theme.textTheme.headlineMedium,
                    ),
                    const SizedBox(height: 5),
                    Text(
                      '${preview.exercises.length} EXERCISES · $totalSets WORKING SETS',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.7,
                      ),
                    ),
                    const SizedBox(height: 14),
                    EngageButton(
                      label: totalSets == 0
                          ? 'Add exercises first'
                          : 'Start workout',
                      icon: PhosphorIconsFill.play,
                      busy: busy,
                      onPressed: busy || totalSets == 0 ? null : onStart,
                    ),
                    if (totalSets == 0) ...[
                      const SizedBox(height: 8),
                      Text(
                        'Open this routine from Routines and add at least one exercise.',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              Divider(height: 1, thickness: 1, color: scheme.outlineVariant),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (
                      var index = 0;
                      index < preview.exercises.length;
                      index++
                    ) ...[
                      if (index > 0)
                        Divider(
                          height: 1,
                          thickness: 1,
                          color: scheme.outlineVariant,
                        ),
                      _PreviewRow(
                        index: index,
                        item: preview.exercises[index],
                        block: preview.block,
                        inventory: inventory,
                      ),
                    ],
                    if (firstTimes > 0) ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 11,
                          vertical: 9,
                        ),
                        decoration: BoxDecoration(
                          color: theme.extension<OverloadTokens>()?.well,
                          border: Border.all(color: scheme.outlineVariant),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            LedDot(color: scheme.secondary, size: 8),
                            const SizedBox(width: 9),
                            Expanded(
                              child: Text(
                                firstTimes == 1
                                    ? 'One exercise is new. Set its starting weight during '
                                          'the workout and Overload remembers it.'
                                    : '$firstTimes exercises are new. Set each starting '
                                          'weight once during the workout.',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: scheme.onSurfaceVariant,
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
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PreviewRow extends StatelessWidget {
  const _PreviewRow({
    required this.index,
    required this.item,
    required this.block,
    required this.inventory,
  });

  final int index;
  final ExercisePreview item;
  final BlockContext? block;
  final EquipmentInventory inventory;

  Future<void> _showWhy(BuildContext context) async {
    final exercise = item.routineExercise.exercise;
    final routineExercise = item.routineExercise.routineExercise;
    final reps = item.nextReps.isEmpty
        ? ((routineExercise.repMin + routineExercise.repMax) ~/ 2)
        : item.nextReps.first;
    final rir = item.nextRirs.isEmpty ? 3 : item.nextRirs.first;
    final explanation = withBlockReason(
      AutoExplanation.decode(item.whyJson) ??
          AutoExplanation(
            headline: item.nextWeight == null
                ? 'Set a starting weight'
                : loadSummaryFor(
                    exercise.equipment,
                    item.nextWeight,
                    reps,
                    rir,
                  ),
            summary: item.nextWeight == null
                ? 'Enter the weight once during the workout. Overload remembers '
                      'it and builds every later target from the load you use.'
                : 'This is the target Overload wrote for your next session. Log '
                      'every set honestly and the next target is recalculated '
                      'from the result.',
            reasons: [
              AutoReason(
                title: 'Rep range',
                detail:
                    'Your working range is ${routineExercise.repMin}–'
                    '${routineExercise.repMax} reps.',
              ),
              AutoReason(
                title: 'Effort',
                detail:
                    'RIR $rir means stop with $rir '
                    '${rir == 1 ? 'rep' : 'reps'} still in reserve.',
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
    final exercise = item.routineExercise.exercise;
    final routineExercise = item.routineExercise.routineExercise;
    final weight = item.nextWeight;
    final reps = item.nextReps.isEmpty
        ? ((routineExercise.repMin + routineExercise.repMax) ~/ 2)
        : item.nextReps.first;
    final rir = item.nextRirs.isEmpty ? 3 : item.nextRirs.first;
    final atMax =
        item.nextWeight != null &&
        (exercise.equipment != EquipmentType.bodyweight ||
            item.nextWeight! > 0) &&
        inventory.ladderFor(exercise.equipment).nextLoad(item.nextWeight!) ==
            null;
    final hasWarnings =
        AutoExplanation.decode(item.whyJson)?.warnings.isNotEmpty ?? false;

    final load = switch (exercise.equipment) {
      EquipmentType.bodyweight =>
        (weight ?? 0) <= 0 ? 'BW' : '+${formatWeight(weight!)}',
      _ => weight == null ? '—' : formatWeight(weight),
    };
    final plates = exercise.equipment == EquipmentType.barbell && weight != null
        ? (inventory.barbellLadder.platesFor(weight) ?? const <double>[])
        : const <double>[];
    final metaSuffix = switch (exercise.equipment) {
      EquipmentType.barbell =>
        weight == null
            ? 'PLATES ONLY'
            : plates.isEmpty
            ? 'EMPTY BAR'
            : '${plates.map(formatWeight).join(' + ')} PER SIDE',
      EquipmentType.dumbbell => 'PER HAND',
      EquipmentType.machine || EquipmentType.cable => 'STACK',
      EquipmentType.bodyweight => 'BODYWEIGHT',
    };
    final tokens = theme.extension<OverloadTokens>();

    return InkWell(
      onTap: () => _showWhy(context),
      borderRadius: BorderRadius.circular(12),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            children: [
              SizedBox(
                width: 24,
                child: Text(
                  (index + 1).toString().padLeft(2, '0'),
                  style: TextStyle(
                    fontFamily: AppTheme.monoFontFamily,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Fixed two-line slot: one-line names don't shrink the
                    // row, so every row's meta line starts at the same
                    // height and the list rhythm stays even.
                    SizedBox(
                      height: 42,
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          exercise.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${setsRepsLabel(routineExercise.sets, routineExercise.repMin, routineExercise.repMax)}'
                      ' · REST ${restLabel(routineExercise.effectiveRestSeconds).toUpperCase()} · $metaSuffix',
                      // Two lines: on narrow phones the suffix ("PLATES
                      // ONLY", per-side breakdown) otherwise ellipsizes
                      // mid-word ("PLATES ON…").
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: AppTheme.monoFontFamily,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w500,
                        letterSpacing: 0.2,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    if (atMax) ...[
                      const SizedBox(height: 5),
                      InfoPill(
                        label: 'MAX LOAD · REPS',
                        icon: PhosphorIconsRegular.trendUp,
                        color: scheme.primary,
                      ),
                    ],
                    if (hasWarnings) ...[
                      const SizedBox(height: 5),
                      InfoPill(
                        label: 'CHECK TARGET',
                        icon: PhosphorIconsFill.sparkle,
                        color: adjustmentAmber(theme),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 10),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 150),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    if (weight == null &&
                        exercise.equipment != EquipmentType.bodyweight)
                      Text(
                        'SET AT WORKOUT',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        softWrap: false,
                        style: TextStyle(
                          fontFamily: AppTheme.monoFontFamily,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: tokens?.warning ?? scheme.onSurfaceVariant,
                        ),
                      )
                    else
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(
                            child: Text(
                              '$load kg',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              softWrap: false,
                              style: TextStyle(
                                fontFamily: AppTheme.monoFontFamily,
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                color: scheme.onSurface,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ),
                          if (plates.isNotEmpty) ...[
                            const SizedBox(width: 5),
                            PlateDots(plates: plates),
                          ],
                        ],
                      ),
                    const SizedBox(height: 4),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: tokens?.keycap ?? scheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        '× $reps · RIR $rir',
                        maxLines: 1,
                        softWrap: false,
                        style: TextStyle(
                          fontFamily: AppTheme.monoFontFamily,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: rirColor(rir),
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NoRoutinesCard extends StatelessWidget {
  const _NoRoutinesCard({required this.onManageRoutines});

  final VoidCallback onManageRoutines;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: calmCardDecoration(theme),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainer,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              PhosphorIconsRegular.barbell,
              size: 22,
              color: theme.colorScheme.primary,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'Build your first routine',
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Overload needs at least one routine before it can prescribe a '
            'workout. Start with the seeded Full Body A/B/C split or create '
            'your own.',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: onManageRoutines,
              icon: const Icon(PhosphorIconsRegular.plus),
              label: const Text('Open routines'),
            ),
          ),
        ],
      ),
    );
  }
}

class _PreviewLoadingCard extends StatelessWidget {
  const _PreviewLoadingCard();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    Widget bar(double widthFactor) {
      return FractionallySizedBox(
        widthFactor: widthFactor,
        child: Container(
          height: 14,
          decoration: BoxDecoration(
            color: scheme.surfaceContainer,
            borderRadius: BorderRadius.circular(7),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 18),
      decoration: calmCardDecoration(Theme.of(context)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          bar(0.55),
          const SizedBox(height: 10),
          bar(0.85),
          const SizedBox(height: 10),
          bar(0.7),
        ],
      ),
    );
  }
}

class _LastWorkoutCard extends StatelessWidget {
  const _LastWorkoutCard({required this.summary});

  final WorkoutSummary summary;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      decoration: calmCardDecoration(theme),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => SessionDetailScreen(sessionId: summary.sessionId),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(13, 12, 12, 12),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: scheme.surfaceContainer,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(
                  PhosphorIconsBold.check,
                  size: 20,
                  color: scheme.onSurface,
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      summary.routineName ?? 'Workout',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${relativeDay(summary.date)} · '
                      '${summary.setsDone}/${summary.totalSets} sets · '
                      '${formatVolume(summary.volume)} · '
                      '${formatDuration(summary.duration)}',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Icon(
                PhosphorIconsRegular.caretRight,
                size: 20,
                color: scheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProgressionTip extends StatelessWidget {
  const _ProgressionTip();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      decoration: tactileWellDecoration(theme, radius: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LedDot(color: scheme.secondary, size: 8),
          const SizedBox(width: 10),
          Expanded(
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: 'Auto-targets active: ',
                    style: TextStyle(
                      color: scheme.onSurface,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const TextSpan(
                    text:
                        'Hit reps at target RIR and Overload advances reps or '
                        'plates. Two genuine misses trigger a deload. Tap any '
                        'target to inspect math.',
                  ),
                ],
              ),
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
                height: 1.45,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RoutinePickerSheet extends ConsumerWidget {
  const _RoutinePickerSheet({this.selectedId});

  final int? selectedId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final routines = ref.watch(routinesProvider);
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 2, 18, 0),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Choose workout',
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w800,
              letterSpacing: -0.6,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Pick any routine for today. Progression is tracked per exercise, '
            'so the order does not matter.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 12),
          routines.when(
            loading: () => const Padding(
              padding: EdgeInsets.all(28),
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (error, _) => ErrorState(
              error: error,
              onRetry: () => ref.invalidate(routinesProvider),
            ),
            data: (items) {
              if (items.isEmpty) {
                return const EmptyState(
                  icon: PhosphorIconsRegular.barbell,
                  title: 'No routines',
                  message: 'Create a routine first.',
                );
              }
              final grouped = groupRoutines(items);
              Widget sectionHeader(String title) => Padding(
                padding: const EdgeInsets.fromLTRB(2, 14, 2, 8),
                child: Text(
                  title.toUpperCase(),
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              );
              Widget routineTile(Routine routine, {String? subtitle}) {
                final selected = routine.id == selectedId;
                return ListTile(
                  tileColor: selected
                      ? scheme.primaryContainer
                      : scheme.surfaceContainerLow,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  title: Text(
                    subtitle ?? routine.name,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  subtitle: subtitle == null ? null : Text(routine.name),
                  trailing: selected
                      ? Icon(
                          PhosphorIconsFill.checkCircle,
                          color: scheme.primary,
                          size: 20,
                        )
                      : Icon(
                          PhosphorIconsRegular.caretRight,
                          color: scheme.onSurfaceVariant,
                          size: 20,
                        ),
                  onTap: () => Navigator.pop(context, routine.id),
                );
              }

              final rows = <Widget>[];
              void addGap() {
                if (rows.isNotEmpty) rows.add(const SizedBox(height: 7));
              }

              if (grouped.personal.isNotEmpty) {
                if (grouped.programs.isNotEmpty) {
                  rows.add(sectionHeader('Your routines'));
                }
                for (final routine in grouped.personal) {
                  addGap();
                  rows.add(routineTile(routine));
                }
              }
              for (final program in grouped.programs) {
                rows.add(sectionHeader(program.name));
                for (final day in program.days) {
                  addGap();
                  rows.add(routineTile(day, subtitle: programDayLabel(day)));
                }
              }
              return Flexible(
                child: ListView(
                  shrinkWrap: true,
                  padding: EdgeInsets.only(
                    bottom: BottomPadding.of(context, minimum: 18),
                  ),
                  children: rows,
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}
