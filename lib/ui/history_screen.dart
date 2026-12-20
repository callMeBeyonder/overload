import 'dart:io';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../core/phosphor_icons.dart';

import '../core/format.dart';
import '../core/haptics.dart';
import '../core/theme.dart';
import '../data/repository.dart';
import '../domain/body_stats.dart';
import '../domain/models.dart';
import '../state/providers.dart';
import 'session_detail_screen.dart';
import 'widgets/bottom_insets.dart';
import 'widgets/common.dart';
import 'widgets/skeleton.dart';
import 'widgets/focus_controls.dart';
import 'widgets/horizontal_edge_fade.dart';
import 'widgets/tactile.dart';

class HistoryScreen extends StatelessWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('History')),
      body: const HistoryBody(),
    );
  }
}

/// The history list without its own AppBar, so the Progress tab can host
/// it behind its Progress | History segment.
class HistoryBody extends ConsumerStatefulWidget {
  const HistoryBody({super.key});

  @override
  ConsumerState<HistoryBody> createState() => _HistoryBodyState();
}

class _HistoryBodyState extends ConsumerState<HistoryBody> {
  final List<WorkoutSummary> _older = [];
  bool _calendar = false;
  bool _loadingMore = false;
  bool _loadAttempted = false;
  bool _hasMore = false;
  int _loadGeneration = 0;

  void _resetPages() {
    _loadGeneration++;
    _older.clear();
    _loadAttempted = false;
    _hasMore = false;
    _loadingMore = false;
  }

  Future<void> _loadMore(List<WorkoutSummary> current) async {
    if (_loadingMore || current.isEmpty) return;
    final generation = _loadGeneration;
    setState(() => _loadingMore = true);
    try {
      final page = await ref
          .read(repositoryProvider)
          .getRecentWorkouts(limit: 60, before: current.last.date);
      if (!mounted || generation != _loadGeneration) return;
      setState(() {
        _older.addAll(page);
        _loadAttempted = true;
        _hasMore = page.length == 60;
      });
    } catch (error) {
      if (!mounted || generation != _loadGeneration) return;
      showErrorSnackBar(
        context,
        SnackBar(content: Text('Could not load older workouts: $error')),
      );
    } finally {
      if (mounted && generation == _loadGeneration) {
        setState(() => _loadingMore = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final history = ref.watch(historyProvider);
    ref.listen(historyProvider, (previous, next) {
      if (previous?.value != next.value) _resetPages();
    });
    final firstPage = history.value ?? const <WorkoutSummary>[];
    final sessions = [...firstPage, ..._older];
    final hasMore = _loadAttempted ? _hasMore : firstPage.length >= 60;

    return history.when(
      loading: () => const ScreenSkeleton(header: false, rows: 6),
      error: (error, _) => ErrorState(
        error: error,
        onRetry: () => ref.invalidate(historyProvider),
      ),
      data: (_) {
        if (sessions.isEmpty) {
          return ListView(
            padding: EdgeInsets.only(
              left: 16,
              right: 16,
              top: 6,
              bottom: BottomPadding.of(context, minimum: 28),
            ),
            children: const [
              EmptyState(
                icon: PhosphorIconsRegular.clockCounterClockwise,
                title: 'No completed workouts yet',
                message:
                    'Finish a workout from the Today screen and it will show '
                    'up here with all of its sets.',
              ),
            ],
          );
        }

        final groups = <String, List<WorkoutSummary>>{};
        for (final session in sessions) {
          groups.putIfAbsent(formatMonth(session.date), () => []).add(session);
        }

        return RefreshIndicator(
          onRefresh: () async {
            Haptics.medium();
            _resetPages();
            ref.invalidate(historyProvider);
            await ref.read(historyProvider.future);
          },
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
                sliver: SliverToBoxAdapter(
                  // Small keycaps, demoted vs the full-width outer
                  // Progress|History segment above them: this toggle only
                  // switches the view of the same history content.
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      KeycapButton(
                        label: 'List',
                        variant: _calendar
                            ? KeycapVariant.normal
                            : KeycapVariant.mint,
                        semanticLabel: 'List view',
                        onPressed: () => setState(() => _calendar = false),
                      ),
                      const SizedBox(width: 6),
                      KeycapButton(
                        label: 'Calendar',
                        variant: _calendar
                            ? KeycapVariant.mint
                            : KeycapVariant.normal,
                        semanticLabel: 'Calendar view',
                        onPressed: () => setState(() => _calendar = true),
                      ),
                    ],
                  ),
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                sliver: SliverToBoxAdapter(
                  child: _HistorySummaryCard(sessions: sessions),
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                sliver: SliverToBoxAdapter(child: _BodyCard()),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                sliver: SliverToBoxAdapter(child: _VolumeLandmarksCard()),
              ),
              if (_calendar)
                _HistoryCalendar(
                  dates: ref.watch(workoutDateIndexProvider).value ?? const [],
                )
              else
                for (final entry in groups.entries) ...[
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: SectionHeader(title: entry.key),
                    ),
                  ),
                  SliverPadding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    sliver: SliverList.builder(
                      itemCount: entry.value.length,
                      itemBuilder: (context, i) => Padding(
                        padding: EdgeInsets.only(
                          bottom: i < entry.value.length - 1 ? 8 : 0,
                        ),
                        child: _HistoryTile(summary: entry.value[i]),
                      ),
                    ),
                  ),
                ],
              if (hasMore)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Center(
                      child: OutlinedButton.icon(
                        onPressed: _loadingMore
                            ? null
                            : () => _loadMore(sessions),
                        icon: _loadingMore
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(
                                PhosphorIconsRegular.clockCounterClockwise,
                              ),
                        label: Text(
                          _loadingMore ? 'Loading…' : 'Load older workouts',
                        ),
                      ),
                    ),
                  ),
                ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    16,
                    18,
                    16,
                    BottomPadding.of(context, minimum: 28),
                  ),
                  child: Text(
                    'History is stored only on this phone. Nothing is uploaded.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _HistoryCalendar extends StatefulWidget {
  const _HistoryCalendar({required this.dates});

  final List<WorkoutDateEntry> dates;

  @override
  State<_HistoryCalendar> createState() => _HistoryCalendarState();
}

class _HistoryCalendarState extends State<_HistoryCalendar> {
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final isCurrentMonth = _month.year == now.year && _month.month == now.month;

    final byDay = <String, List<WorkoutDateEntry>>{};
    for (final entry in widget.dates) {
      final key = '${entry.date.year}-${entry.date.month}-${entry.date.day}';
      byDay.putIfAbsent(key, () => []).add(entry);
    }

    final leadingBlanks = DateTime(_month.year, _month.month, 1).weekday - 1;
    final daysInMonth = DateTime(_month.year, _month.month + 1, 0).day;

    return SliverMainAxisGroup(
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
            child: Row(
              children: [
                IconButton(
                  tooltip: 'Previous month',
                  onPressed: () {
                    Haptics.tap();
                    setState(
                      () => _month = DateTime(_month.year, _month.month - 1),
                    );
                  },
                  icon: const Icon(PhosphorIconsRegular.arrowLeft),
                ),
                Expanded(
                  child: Text(
                    formatMonth(_month),
                    textAlign: TextAlign.center,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Next month',
                  onPressed: isCurrentMonth
                      ? null
                      : () {
                          Haptics.tap();
                          setState(
                            () => _month = DateTime(
                              _month.year,
                              _month.month + 1,
                            ),
                          );
                        },
                  icon: const Icon(PhosphorIconsRegular.arrowRight),
                ),
              ],
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Row(
              children: [
                for (var i = 0; i < 7; i++) ...[
                  if (i > 0) const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      const ['M', 'T', 'W', 'T', 'F', 'S', 'S'][i],
                      textAlign: TextAlign.center,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          sliver: SliverGrid.builder(
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              mainAxisSpacing: 4,
              crossAxisSpacing: 4,
              childAspectRatio: 1,
            ),
            itemCount: leadingBlanks + daysInMonth,
            itemBuilder: (context, index) {
              if (index < leadingBlanks) return const SizedBox.shrink();
              final day = index - leadingBlanks + 1;
              final date = DateTime(_month.year, _month.month, day);
              final key = '${date.year}-${date.month}-${date.day}';
              final dayEntries = byDay[key] ?? const <WorkoutDateEntry>[];
              final isWorkout = dayEntries.isNotEmpty;
              final isToday = date == today;
              final circle = Container(
                width: 44,
                height: 44,
                alignment: Alignment.center,
                decoration: isWorkout
                    ? BoxDecoration(
                        color: scheme.primary,
                        shape: BoxShape.circle,
                      )
                    : isToday
                    ? BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: scheme.outlineVariant,
                          width: 1.5,
                        ),
                      )
                    : null,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Text(
                      '$day',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: isWorkout ? Colors.white : scheme.onSurface,
                        fontWeight: FontWeight.w600,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    if (dayEntries.length > 1)
                      Positioned(
                        right: 1,
                        bottom: 0,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 3),
                          constraints: const BoxConstraints(minWidth: 14),
                          height: 14,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: scheme.onPrimary,
                            borderRadius: BorderRadius.circular(7),
                          ),
                          child: Text(
                            '${dayEntries.length}',
                            style: TextStyle(
                              fontFamily: AppTheme.monoFontFamily,
                              fontSize: 9,
                              fontWeight: FontWeight.w800,
                              color: scheme.primary,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              );
              if (!isWorkout) return Center(child: circle);
              void openEntry(WorkoutDateEntry entry) {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) =>
                        SessionDetailScreen(sessionId: entry.sessionId),
                  ),
                );
              }

              return Semantics(
                button: true,
                label: dayEntries.length == 1
                    ? 'Open workout on day $day'
                    : 'Open ${dayEntries.length} workouts on day $day',
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: () {
                    if (dayEntries.length == 1) {
                      openEntry(dayEntries.first);
                      return;
                    }
                    showModalBottomSheet<void>(
                      context: context,
                      builder: (sheetContext) => SafeArea(
                        child: ListView(
                          shrinkWrap: true,
                          children: [
                            Padding(
                              padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                              child: Text(
                                '${dayEntries.length} workouts on '
                                '${formatDay(date)}',
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            for (final entry in dayEntries)
                              ListTile(
                                leading: const Icon(
                                  PhosphorIconsRegular.clockCounterClockwise,
                                ),
                                title: Text(formatTime(entry.date)),
                                subtitle: const Text('Open workout'),
                                onTap: () {
                                  Navigator.pop(sheetContext);
                                  openEntry(entry);
                                },
                              ),
                          ],
                        ),
                      ),
                    );
                  },
                  child: Center(child: circle),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

/// Guide landmarks (MEV, MRV) in weekly sets, keyed by muscle group.
const _muscleLandmarks = <String, (int, int)>{
  'Quads': (8, 20),
  'Hamstrings': (6, 20),
  'Glutes': (8, 20),
  'Calves': (8, 16),
  'Chest': (10, 22),
  'Back': (10, 22),
  'Shoulders': (8, 20),
  'Rear Delts': (8, 20),
  'Biceps': (8, 20),
  'Triceps': (6, 18),
  'Traps': (8, 20),
  'Core': (8, 16),
};

class _VolumeLandmarksCard extends ConsumerWidget {
  const _VolumeLandmarksCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stats = ref.watch(muscleWeekStatsProvider).value;
    if (stats == null) return const SizedBox.shrink();

    final entries =
        stats.entries.where((entry) => entry.value.sets > 0).toList()
          ..sort((a, b) {
            final bySets = b.value.sets.compareTo(a.value.sets);
            return bySets != 0 ? bySets : a.key.compareTo(b.key);
          });
    if (entries.isEmpty) return const SizedBox.shrink();

    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final rows = entries;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: calmCardDecoration(theme),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Weekly volume by muscle',
            style: theme.textTheme.labelSmall?.copyWith(
              color: scheme.onSurfaceVariant,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.8,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            'Sets this week vs guide landmarks (MEV–MRV).',
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 12),
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) const SizedBox(height: 10),
            _landmarkRow(context, rows[i].key, rows[i].value.sets),
          ],
        ],
      ),
    );
  }

  Widget _landmarkRow(BuildContext context, String muscle, int sets) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final (mev, mrv) = _muscleLandmarks[muscle] ?? (8, 20);
    final fraction = (sets / mrv).clamp(0.0, 1.0);
    final fillColor = sets < mev ? scheme.onSurfaceVariant : scheme.secondary;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                muscle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Text(
              // Labels the bar's two ticks: the white tick is MEV, the bar
              // end is MRV (subtitle above names the landmarks).
              '$sets sets · goal $mev–$mrv',
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
                fontWeight: FontWeight.w600,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        SizedBox(
          height: 8,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final width = constraints.maxWidth;
              return Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: scheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(99),
                      ),
                    ),
                  ),
                  if (fraction > 0)
                    Positioned(
                      left: 0,
                      top: 0,
                      bottom: 0,
                      width: width * fraction,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: fillColor,
                          borderRadius: BorderRadius.circular(99),
                        ),
                      ),
                    ),
                  Positioned(
                    left: ((mev / mrv) * width - 0.75).clamp(0.0, width - 1.5),
                    top: 0,
                    bottom: 0,
                    width: 1.5,
                    child: ColoredBox(color: scheme.onSurface),
                  ),
                  Positioned(
                    left: width - 1.5,
                    top: 0,
                    bottom: 0,
                    width: 1.5,
                    child: ColoredBox(color: scheme.onSurface),
                  ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}

class _LogWeightDialog extends ConsumerStatefulWidget {
  const _LogWeightDialog({required this.latestWeight});

  final double? latestWeight;

  @override
  ConsumerState<_LogWeightDialog> createState() => _LogWeightDialogState();
}

class _LogWeightDialogState extends ConsumerState<_LogWeightDialog> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.latestWeight == null ? '' : formatWeight(widget.latestWeight),
  );
  bool _saving = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    final parsed = double.tryParse(
      _controller.text.trim().replaceAll(',', '.'),
    );
    if (parsed == null || parsed < 20 || parsed > 500) {
      if (mounted) {
        showErrorSnackBar(
          context,
          const SnackBar(
            content: Text('Enter a weight between 20 and 500 kg.'),
          ),
        );
      }
      return;
    }
    setState(() => _saving = true);
    try {
      await ref
          .read(repositoryProvider)
          .addBodyweightEntry(date: DateTime.now(), weightKg: parsed);
      if (!mounted) return;
      ref.invalidate(bodyweightProvider);
      Haptics.success();
      Navigator.pop(context);
    } catch (error) {
      if (mounted) {
        setState(() => _saving = false);
        showErrorSnackBar(
          context,
          SnackBar(content: Text('Could not save weight: $error')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Log weight'),
      content: TextField(
        controller: _controller,
        autofocus: true,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        textInputAction: TextInputAction.done,
        decoration: const InputDecoration(hintText: 'kg'),
        onSubmitted: (_) => _save(),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: const Text('Save'),
        ),
      ],
    );
  }
}

class _BodyCard extends ConsumerWidget {
  const _BodyCard();

  String _band(double score) {
    if (score < 2) return 'Beginner';
    if (score < 3) return 'Novice';
    if (score < 4) return 'Intermediate';
    if (score < 5) return 'Advanced';
    return 'Elite';
  }

  String _joinPath(Directory directory, String fileName) {
    final separator =
        (directory.path.endsWith('/') || directory.path.endsWith('\\'))
        ? ''
        : '/';
    return '${directory.path}$separator$fileName';
  }

  Future<void> _logWeight(
    BuildContext context,
    WidgetRef ref,
    double? latestWeight,
  ) {
    return showDialog<void>(
      context: context,
      builder: (_) => _LogWeightDialog(latestWeight: latestWeight),
    );
  }

  Future<void> _addPhoto(
    BuildContext context,
    WidgetRef ref,
    double? latestWeight,
  ) async {
    try {
      final picked = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        // Photos are only ever shown at card size: cap the stored file so a
        // 12 MP camera shot never lands in the image cache at full size.
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 88,
      );
      if (picked == null || !context.mounted) return;
      await ref
          .read(repositoryProvider)
          .addProgressPhoto(
            sourcePath: picked.path,
            date: DateTime.now(),
            weightKg: latestWeight,
          );
      if (!context.mounted) return;
      ref.invalidate(progressPhotosProvider);
    } catch (error) {
      if (context.mounted) {
        showErrorSnackBar(
          context,
          SnackBar(content: Text('Could not add photo: $error')),
        );
      }
    }
  }

  Future<void> _showPhoto(
    BuildContext context,
    WidgetRef ref,
    ProgressPhoto photo,
    Directory directory,
  ) async {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final path = _joinPath(directory, photo.fileName);
    final details = photo.weightKg == null
        ? formatDate(photo.date)
        : '${formatDate(photo.date)} · ${formatWeight(photo.weightKg)} kg';

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(context).height * 0.6,
              ),
              child: Image.file(
                File(path),
                cacheWidth: 1080,
                fit: BoxFit.contain,
                errorBuilder: (context, error, stackTrace) => Container(
                  height: 120,
                  alignment: Alignment.center,
                  color: scheme.surfaceContainer,
                  child: Text(
                    '—',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              details,
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: scheme.error,
              foregroundColor: scheme.onError,
            ),
            onPressed: () async {
              final confirmed = await confirmAction(
                dialogContext,
                title: 'Delete photo?',
                message:
                    'This permanently removes the progress photo from this '
                    'device.',
                confirmLabel: 'Delete',
                destructive: true,
              );
              if (confirmed != true || !dialogContext.mounted) return;
              try {
                await ref
                    .read(repositoryProvider)
                    .deleteProgressPhoto(photo.id);
                if (context.mounted) ref.invalidate(progressPhotosProvider);
                if (dialogContext.mounted) Navigator.pop(dialogContext);
              } catch (error) {
                if (dialogContext.mounted) {
                  showErrorSnackBar(
                    dialogContext,
                    SnackBar(content: Text('Could not delete photo: $error')),
                  );
                }
              }
            },
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  Widget _photosStrip(
    BuildContext context,
    WidgetRef ref,
    List<ProgressPhoto> photos,
  ) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    if (photos.isEmpty) {
      return Text(
        'No progress photos yet.',
        style: theme.textTheme.bodySmall?.copyWith(
          color: scheme.onSurfaceVariant,
        ),
      );
    }

    final sorted = [...photos]..sort((a, b) => b.date.compareTo(a.date));
    return FutureBuilder<Directory>(
      future: ref.watch(progressPhotosDirectoryProvider.future),
      builder: (context, snapshot) {
        final directory = snapshot.data;
        if (snapshot.hasError) return const SizedBox.shrink();
        if (directory == null) {
          return const SizedBox(
            height: 72,
            child: Center(
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
          );
        }
        final ascending = [...sorted]..sort((a, b) => a.date.compareTo(b.date));
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            HorizontalEdgeFade(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (var i = 0; i < sorted.length; i++) ...[
                      if (i > 0) const SizedBox(width: 8),
                      GestureDetector(
                        onTap: () =>
                            _showPhoto(context, ref, sorted[i], directory),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Image.file(
                            File(_joinPath(directory, sorted[i].fileName)),
                            width: 72,
                            height: 72,
                            cacheWidth:
                                (72 * MediaQuery.devicePixelRatioOf(context))
                                    .round(),
                            fit: BoxFit.cover,
                            errorBuilder: (context, error, stackTrace) =>
                                Container(
                                  width: 72,
                                  height: 72,
                                  alignment: Alignment.center,
                                  color: scheme.surfaceContainer,
                                  child: Text(
                                    '—',
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                      color: scheme.onSurfaceVariant,
                                    ),
                                  ),
                                ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            if (sorted.length >= 2) ...[
              const SizedBox(height: 4),
              TextButton(
                onPressed: () => showDialog<void>(
                  context: context,
                  builder: (_) => _PhotoCompareDialog(
                    photos: ascending,
                    directory: directory,
                  ),
                ),
                child: const Text('Compare photos'),
              ),
            ],
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    final entries = ref.watch(bodyweightProvider).value ?? const [];
    final photos = ref.watch(progressPhotosProvider).value ?? const [];
    final exercises = ref.watch(trackedExercisesProvider).value ?? const [];

    final sortedEntries = [...entries]
      ..sort((a, b) => b.date.compareTo(a.date));
    final latest = sortedEntries.isEmpty ? null : sortedEntries.first;
    final latestWeight = latest?.weightKg;

    final byName = [...exercises]
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

    Exercise? findLift(bool Function(String name) matches) {
      for (final exercise in byName) {
        if (exercise.equipment == EquipmentType.barbell &&
            matches(exercise.name.toLowerCase())) {
          return exercise;
        }
      }
      return null;
    }

    final squat = findLift(
      (name) => name.contains('squat') && !name.contains('split'),
    );
    final bench = findLift((name) => name.contains('bench'));
    final deadlift = findLift(
      (name) =>
          name.contains('deadlift') &&
          !name.contains('romanian') &&
          !name.contains('stiff'),
    );

    final lifts = <({String label, Exercise exercise, double best})>[];
    for (final (label, exercise) in <(String, Exercise?)>[
      ('Squat', squat),
      ('Bench', bench),
      ('Deadlift', deadlift),
    ]) {
      if (exercise == null) continue;
      final best =
          ref
              .watch(personalRecordsProvider(exercise.id))
              .value
              ?.bestEstimated1Rm ??
          0;
      lifts.add((label: label, exercise: exercise, best: best));
    }
    final liftsWithBest = lifts.where((lift) => lift.best > 0).toList();

    final showScore =
        latestWeight != null && latestWeight > 0 && liftsWithBest.isNotEmpty;
    final score = showScore
        ? liftsWithBest.fold<double>(0, (sum, lift) => sum + lift.best) /
              latestWeight
        : 0.0;

    // Null when nothing is logged: the "Log bodyweight…" hint below says
    // the same thing, so a "No entries yet" line would just stack a
    // duplicate empty-state message on top of it.
    final String? subtext;
    if (latest == null) {
      subtext = null;
    } else {
      final now = DateTime.now();
      final today = DateTime.utc(now.year, now.month, now.day);
      final loggedDay = DateTime.utc(
        latest.date.year,
        latest.date.month,
        latest.date.day,
      );
      final days = today.difference(loggedDay).inDays;
      subtext = 'last logged ${days < 0 ? 0 : days}d ago';
    }

    final weeks = weeklyBodyweightAverages(entries);
    var weeksMinY = 0.0;
    var weeksMaxY = 0.0;
    if (weeks.isNotEmpty) {
      final values = weeks.map((week) => week.avgKg);
      weeksMinY = (values.reduce((a, b) => a < b ? a : b) - 1).clamp(
        0.1,
        double.infinity,
      );
      weeksMaxY = values.reduce((a, b) => a > b ? a : b) + 1;
    }

    final historiesByExerciseId = <int, List<ExerciseHistoryPoint>>{
      for (final lift in liftsWithBest)
        lift.exercise.id:
            ref.watch(exerciseHistoryProvider(lift.exercise.id)).value ??
            const [],
    };
    final strengthSeries = strengthScoreSeries(
      entries: entries,
      historiesByExerciseId: historiesByExerciseId,
    );
    var strengthMinY = 0.0;
    var strengthMaxY = 0.0;
    if (strengthSeries.isNotEmpty) {
      final values = strengthSeries.map((point) => point.score);
      strengthMinY = (values.reduce((a, b) => a < b ? a : b) - 1).clamp(
        0.1,
        double.infinity,
      );
      strengthMaxY = values.reduce((a, b) => a > b ? a : b) + 1;
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: calmCardDecoration(theme),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'BODY & STRENGTH SCORE',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.8,
                  ),
                ),
              ),
              Text(
                latestWeight == null ? '—' : '${formatWeight(latestWeight)} kg',
                style: TextStyle(
                  fontFamily: AppTheme.monoFontFamily,
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.4,
                  color: scheme.onSurface,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          if (subtext != null) ...[
            const SizedBox(height: 3),
            Text(
              subtext,
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
          if (showScore) ...[
            const SizedBox(height: 12),
            Text(
              'Strength score ${score.toStringAsFixed(1)}× · ${_band(score)}',
              style: TextStyle(
                fontFamily: AppTheme.monoFontFamily,
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.2,
                color: scheme.secondary,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(height: 3),
            Text(
              liftsWithBest
                  .map(
                    (lift) =>
                        '${lift.label} ${(lift.best / latestWeight).toStringAsFixed(1)}×',
                  )
                  .join(' · '),
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ] else if ((latestWeight == null || latestWeight <= 0) &&
              lifts.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              'Log bodyweight to see your strength score',
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
          if (weeks.length >= 2) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Weekly average bodyweight',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
                Text(
                  '${weeks.last.avgKg - weeks.first.avgKg >= 0 ? '+' : ''}'
                  '${(weeks.last.avgKg - weeks.first.avgKg).toStringAsFixed(1)} kg',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            SizedBox(
              height: 110,
              child: LineChart(
                LineChartData(
                  minX: 0,
                  maxX: (weeks.length - 1).toDouble(),
                  minY: weeksMinY,
                  maxY: weeksMaxY,
                  lineTouchData: const LineTouchData(enabled: false),
                  gridData: const FlGridData(show: false),
                  borderData: FlBorderData(show: false),
                  titlesData: FlTitlesData(
                    topTitles: const AxisTitles(),
                    leftTitles: const AxisTitles(),
                    rightTitles: const AxisTitles(),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 22,
                        interval: 1,
                        getTitlesWidget: (value, meta) {
                          final index = value.round();
                          final middle = weeks.length ~/ 2;
                          if (index < 0 ||
                              index >= weeks.length ||
                              (index != 0 &&
                                  index != middle &&
                                  index != weeks.length - 1)) {
                            return const SizedBox.shrink();
                          }
                          return SideTitleWidget(
                            meta: meta,
                            space: 4,
                            child: Text(
                              formatMonth(weeks[index].weekStart),
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: scheme.onSurfaceVariant,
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
                        for (var i = 0; i < weeks.length; i++)
                          FlSpot(i.toDouble(), weeks[i].avgKg),
                      ],
                      isCurved: true,
                      preventCurveOverShooting: true,
                      isStrokeCapRound: true,
                      color: scheme.primary,
                      barWidth: 2,
                      dotData: FlDotData(
                        getDotPainter: (spot, percent, barData, index) =>
                            FlDotCirclePainter(
                              radius: 2.5,
                              color: scheme.primary,
                              strokeWidth: 1.5,
                              strokeColor: scheme.surface,
                            ),
                      ),
                    ),
                  ],
                ),
                duration: Duration.zero,
              ),
            ),
          ],
          if (strengthSeries.length >= 2) ...[
            const SizedBox(height: 12),
            Text(
              'Strength score trend',
              style: theme.textTheme.labelSmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 6),
            SizedBox(
              height: 90,
              child: LineChart(
                LineChartData(
                  minX: 0,
                  maxX: (strengthSeries.length - 1).toDouble(),
                  minY: strengthMinY,
                  maxY: strengthMaxY,
                  lineTouchData: const LineTouchData(enabled: false),
                  gridData: const FlGridData(show: false),
                  borderData: FlBorderData(show: false),
                  titlesData: FlTitlesData(
                    topTitles: const AxisTitles(),
                    leftTitles: const AxisTitles(),
                    rightTitles: const AxisTitles(),
                    bottomTitles: const AxisTitles(),
                  ),
                  lineBarsData: [
                    LineChartBarData(
                      spots: [
                        for (var i = 0; i < strengthSeries.length; i++)
                          FlSpot(i.toDouble(), strengthSeries[i].score),
                      ],
                      isCurved: true,
                      preventCurveOverShooting: true,
                      isStrokeCapRound: true,
                      color: scheme.primary,
                      barWidth: 2,
                      dotData: FlDotData(
                        getDotPainter: (spot, percent, barData, index) =>
                            FlDotCirclePainter(
                              radius: 2.5,
                              color: scheme.primary,
                              strokeWidth: 1.5,
                              strokeColor: scheme.surface,
                            ),
                      ),
                    ),
                  ],
                ),
                duration: Duration.zero,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              '${strengthSeries.first.score.toStringAsFixed(1)}× → '
              '${strengthSeries.last.score.toStringAsFixed(1)}×',
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: FilledButton.tonal(
                  onPressed: () => _logWeight(context, ref, latestWeight),
                  child: const Text('Log weight'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton(
                  onPressed: () => _addPhoto(context, ref, latestWeight),
                  child: const Text('Add photo'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _photosStrip(context, ref, photos),
        ],
      ),
    );
  }
}

/// Whole-body strength-score summary + trend chart for the Progress tab.
/// Mirrors the score math in [_BodyCard] (squat/bench/deadlift best 1RMs
/// over bodyweight) so both surfaces agree; History keeps its full body
/// card (photos, logging) while Progress gets the chart next to the
/// per-exercise trend.
class StrengthScoreTrendCard extends ConsumerWidget {
  const StrengthScoreTrendCard({super.key});

  String _band(double score) {
    if (score < 2) return 'Beginner';
    if (score < 3) return 'Novice';
    if (score < 4) return 'Intermediate';
    if (score < 5) return 'Advanced';
    return 'Elite';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    final entries = ref.watch(bodyweightProvider).value ?? const [];
    final exercises = ref.watch(trackedExercisesProvider).value ?? const [];
    final sortedEntries = [...entries]
      ..sort((a, b) => b.date.compareTo(a.date));
    final latestWeight = sortedEntries.isEmpty
        ? null
        : sortedEntries.first.weightKg;

    final byName = [...exercises]
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    Exercise? findLift(bool Function(String name) matches) {
      for (final exercise in byName) {
        if (exercise.equipment == EquipmentType.barbell &&
            matches(exercise.name.toLowerCase())) {
          return exercise;
        }
      }
      return null;
    }

    final squat = findLift(
      (name) => name.contains('squat') && !name.contains('split'),
    );
    final bench = findLift((name) => name.contains('bench'));
    final deadlift = findLift(
      (name) =>
          name.contains('deadlift') &&
          !name.contains('romanian') &&
          !name.contains('stiff'),
    );

    final lifts = <({String label, Exercise exercise, double best})>[];
    for (final (label, exercise) in <(String, Exercise?)>[
      ('Squat', squat),
      ('Bench', bench),
      ('Deadlift', deadlift),
    ]) {
      if (exercise == null) continue;
      final best =
          ref
              .watch(personalRecordsProvider(exercise.id))
              .value
              ?.bestEstimated1Rm ??
          0;
      lifts.add((label: label, exercise: exercise, best: best));
    }
    final liftsWithBest = lifts.where((lift) => lift.best > 0).toList();

    final series =
        (latestWeight != null && latestWeight > 0 && liftsWithBest.isNotEmpty)
        ? strengthScoreSeries(
            entries: entries,
            historiesByExerciseId: {
              for (final lift in liftsWithBest)
                lift.exercise.id:
                    ref
                        .watch(exerciseHistoryProvider(lift.exercise.id))
                        .value ??
                    const [],
            },
          )
        : const <StrengthScorePoint>[];
    final score = series.isEmpty ? null : series.last.score;

    double minY = 0;
    double maxY = 1;
    if (series.isNotEmpty) {
      final values = series.map((point) => point.score);
      minY = (values.reduce((a, b) => a < b ? a : b) - 1).clamp(
        0.1,
        double.infinity,
      );
      maxY = values.reduce((a, b) => a > b ? a : b) + 1;
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: calmCardDecoration(theme),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                PhosphorIconsRegular.chartLineUp,
                size: 16,
                color: scheme.secondary,
              ),
              const SizedBox(width: 6),
              Text(
                'Strength score',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              if (series.isNotEmpty)
                Text(
                  '${series.length} ${series.length == 1 ? 'entry' : 'entries'}',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          if (score != null) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  '${score.toStringAsFixed(1)}×',
                  style: TextStyle(
                    fontFamily: AppTheme.monoFontFamily,
                    fontSize: 27,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5,
                    color: scheme.onSurface,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  _band(score).toUpperCase(),
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.secondary,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.8,
                  ),
                ),
              ],
            ),
          ] else
            Text(
              entries.isEmpty
                  ? 'Log bodyweight in History to unlock your strength score.'
                  : 'Keep logging lifts and bodyweight to chart the trend.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
                height: 1.4,
              ),
            ),
          if (series.length >= 2) ...[
            const SizedBox(height: 10),
            SizedBox(
              height: 90,
              child: LineChart(
                LineChartData(
                  minX: 0,
                  maxX: (series.length - 1).toDouble(),
                  minY: minY,
                  maxY: maxY,
                  lineTouchData: const LineTouchData(enabled: false),
                  gridData: const FlGridData(show: false),
                  borderData: FlBorderData(show: false),
                  titlesData: FlTitlesData(
                    topTitles: const AxisTitles(),
                    leftTitles: const AxisTitles(),
                    rightTitles: const AxisTitles(),
                    bottomTitles: const AxisTitles(),
                  ),
                  lineBarsData: [
                    LineChartBarData(
                      spots: [
                        for (var i = 0; i < series.length; i++)
                          FlSpot(i.toDouble(), series[i].score),
                      ],
                      isCurved: true,
                      preventCurveOverShooting: true,
                      isStrokeCapRound: true,
                      color: scheme.secondary,
                      barWidth: 2,
                      dotData: FlDotData(
                        getDotPainter: (spot, percent, barData, index) =>
                            FlDotCirclePainter(
                              radius: 2.5,
                              color: scheme.secondary,
                              strokeWidth: 1.5,
                              strokeColor: scheme.surface,
                            ),
                      ),
                    ),
                  ],
                ),
                duration: Duration.zero,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              '${series.first.score.toStringAsFixed(1)}× → '
              '${series.last.score.toStringAsFixed(1)}×',
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

String _joinPhotoPath(Directory directory, String fileName) {
  final separator =
      (directory.path.endsWith('/') || directory.path.endsWith('\\'))
      ? ''
      : '/';
  return '${directory.path}$separator$fileName';
}

class _PhotoCompareDialog extends StatefulWidget {
  const _PhotoCompareDialog({required this.photos, required this.directory});

  final List<ProgressPhoto> photos;
  final Directory directory;

  @override
  State<_PhotoCompareDialog> createState() => _PhotoCompareDialogState();
}

class _PhotoCompareDialogState extends State<_PhotoCompareDialog> {
  late int _leftIndex = 0;
  late int _rightIndex = widget.photos.length - 1;
  bool _assignToLeft = true;

  String _caption(ProgressPhoto photo) => photo.weightKg == null
      ? formatDate(photo.date)
      : '${formatDate(photo.date)} · ${formatWeight(photo.weightKg)} kg';

  void _pick(int index) {
    if (index == _leftIndex || index == _rightIndex) return;
    Haptics.tap();
    setState(() {
      if (_assignToLeft) {
        _leftIndex = index;
        _assignToLeft = false;
      } else {
        _rightIndex = index;
        _assignToLeft = true;
      }
    });
  }

  Widget _side(int index, ThemeData theme, ColorScheme scheme) {
    final photo = widget.photos[index];
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: SizedBox(
              height: 200,
              width: double.infinity,
              child: Image.file(
                File(_joinPhotoPath(widget.directory, photo.fileName)),
                cacheWidth: 720,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) => Container(
                  height: 200,
                  alignment: Alignment.center,
                  color: scheme.surfaceContainer,
                  child: Text(
                    '—',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            _caption(photo),
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return AlertDialog(
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _side(_leftIndex, theme, scheme),
              const SizedBox(width: 12),
              _side(_rightIndex, theme, scheme),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'Tap thumbnails to choose the pair',
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 8),
          HorizontalEdgeFade(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (var i = 0; i < widget.photos.length; i++) ...[
                    if (i > 0) const SizedBox(width: 8),
                    GestureDetector(
                      onTap: () => _pick(i),
                      child: Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(12),
                          border: (i == _leftIndex || i == _rightIndex)
                              ? Border.all(color: scheme.primary, width: 2)
                              : null,
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: SizedBox(
                            width: 56,
                            height: 56,
                            child: Image.file(
                              File(
                                _joinPhotoPath(
                                  widget.directory,
                                  widget.photos[i].fileName,
                                ),
                              ),
                              cacheWidth:
                                  (56 * MediaQuery.devicePixelRatioOf(context))
                                      .round(),
                              fit: BoxFit.cover,
                              errorBuilder: (context, error, stackTrace) =>
                                  Container(
                                    width: 56,
                                    height: 56,
                                    alignment: Alignment.center,
                                    color: scheme.surfaceContainer,
                                    child: Text(
                                      '—',
                                      style: theme.textTheme.bodySmall
                                          ?.copyWith(
                                            color: scheme.onSurfaceVariant,
                                          ),
                                    ),
                                  ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Done'),
        ),
      ],
    );
  }
}

class _HistorySummaryCard extends StatelessWidget {
  const _HistorySummaryCard({required this.sessions});

  final List<WorkoutSummary> sessions;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final totalVolume = sessions.fold<double>(
      0,
      (sum, session) => sum + session.volume,
    );
    final totalSets = sessions.fold<int>(
      0,
      (sum, session) => sum + session.setsDone,
    );

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: calmCardDecoration(theme),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: scheme.primary,
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(
              PhosphorIconsRegular.chartLineUp,
              color: scheme.onPrimary,
              size: 22,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'RECENT TRAINING',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.primary,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  sessions.length == 1
                      ? '1 workout'
                      : '${sessions.length} workouts',
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '$totalSets completed sets · ${formatVolume(totalVolume)} '
                  'volume',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HistoryTile extends StatelessWidget {
  const _HistoryTile({required this.summary});

  final WorkoutSummary summary;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: calmCardDecoration(theme),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => SessionDetailScreen(sessionId: summary.sessionId),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Hero(
                tag: 'session-badge-${summary.sessionId}',
                child: Material(
                  color: Colors.transparent,
                  child: Container(
                    width: 44,
                    constraints: const BoxConstraints(minHeight: 44),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: scheme.surfaceContainer,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          formatMonth(
                            summary.date,
                          ).split(' ').first.substring(0, 3),
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                            fontWeight: FontWeight.w700,
                            height: 1.1,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                        Text(
                          '${summary.date.day}',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                            height: 1.1,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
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
                      summary.routineName ?? 'Workout',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${summary.setsDone} of ${summary.totalSets} sets · '
                      '${formatVolume(summary.volume)} · '
                      '${formatDuration(summary.duration)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 4),
              if (summary.prCount > 0) ...[
                InfoPill(
                  label: summary.prCount == 1
                      ? '1 PR'
                      : '${summary.prCount} PRs',
                  icon: PhosphorIconsRegular.trophy,
                  color: scheme.primary,
                ),
                const SizedBox(width: 4),
              ],
              Icon(
                PhosphorIconsRegular.caretRight,
                color: scheme.onSurfaceVariant,
                size: 20,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
