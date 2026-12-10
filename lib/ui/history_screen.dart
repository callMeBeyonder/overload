import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/phosphor_icons.dart';

import '../core/format.dart';
import '../core/haptics.dart';
import '../domain/models.dart';
import '../state/providers.dart';
import 'session_detail_screen.dart';
import 'widgets/bottom_insets.dart';
import 'widgets/common.dart';
import 'widgets/focus_controls.dart';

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
  bool _loadingMore = false;
  bool _loadAttempted = false;
  bool _hasMore = false;

  void _resetPages() {
    _older.clear();
    _loadAttempted = false;
    _hasMore = false;
  }

  Future<void> _loadMore(List<WorkoutSummary> current) async {
    if (_loadingMore || current.isEmpty) return;
    setState(() => _loadingMore = true);
    try {
      final page = await ref
          .read(repositoryProvider)
          .getRecentWorkouts(limit: 60, before: current.last.date);
      if (!mounted) return;
      setState(() {
        _older.addAll(page);
        _loadAttempted = true;
        _hasMore = page.length == 60;
      });
    } catch (error) {
      if (!mounted) return;
      showErrorSnackBar(
        context,
        SnackBar(content: Text('Could not load older workouts: $error')),
      );
    } finally {
      if (mounted) setState(() => _loadingMore = false);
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
      loading: () => const Center(child: CircularProgressIndicator()),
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
                  child: _HistorySummaryCard(sessions: sessions),
                ),
              ),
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
        borderRadius: BorderRadius.circular(16),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => SessionDetailScreen(sessionId: summary.sessionId),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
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
