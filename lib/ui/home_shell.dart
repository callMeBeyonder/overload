import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/phosphor_icons.dart';

import '../core/haptics.dart';
import '../core/theme.dart';
import '../data/cloud_backup_runner.dart';
import '../state/providers.dart';
import 'active_workout_screen.dart';
import 'widgets/app_sheet.dart';
import 'progress_screen.dart';
import 'routines_screen.dart';
import 'settings_screen.dart';
import 'today_screen.dart';
import 'widgets/tactile.dart';

class HomeShell extends ConsumerStatefulWidget {
  const HomeShell({super.key});

  @override
  ConsumerState<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends ConsumerState<HomeShell>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  int _index = 0;
  int _direction = 1;
  late final AnimationController _tabFade = AnimationController(
    vsync: this,
    duration: AppMotion.base,
    value: 1,
  );

  /// Tabs are built the first time they are opened. IndexedStack keeps every
  /// child alive, so building all five up front made History, Progress and
  /// Settings run their database queries before the app had even shown Today.
  final Set<int> _visited = {0};

  /// One controller per tab so a second tap on the current tab can scroll it
  /// back to the top.
  late final List<ScrollController> _tabControllers =
      List<ScrollController>.generate(4, (_) => ScrollController());

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _showChangelog();
      _prewarmTabs();
      // Checks the auto-backup interval; a no-op most launches.
      unawaited(
        runAutoCloudBackup(
          ref.read(databaseProvider),
          ref.read(repositoryProvider),
        ),
      );
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _tabFade.dispose();
    for (final controller in _tabControllers) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Leaving the app is a natural checkpoint for the interval-gated backup,
    // so a long-running session still backs up once a day.
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      unawaited(
        runAutoCloudBackup(
          ref.read(databaseProvider),
          ref.read(repositoryProvider),
        ),
      );
    }
  }

  Future<void> _showChangelog() async {
    final repository = ref.read(repositoryProvider);
    final changes = await repository.getUnseenChangelog();
    if (!mounted || changes.isEmpty) return;
    Haptics.light();
    await Navigator.of(context).push<void>(
      Builder(
        builder: (sheetContext) {
          final theme = Theme.of(sheetContext);
          return Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              2,
              20,
              24 + MediaQuery.viewPaddingOf(sheetContext).bottom,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      PhosphorIconsFill.lightning,
                      size: 20,
                      color: theme.colorScheme.primary,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      "What's new",
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                for (final change in changes)
                  Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: theme.extension<OverloadTokens>()?.well,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: theme.colorScheme.outlineVariant,
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(top: 5),
                          child: LedDot(
                            color: theme.colorScheme.secondary,
                            size: 7,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            change,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              height: 1.4,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () => Navigator.of(sheetContext).pop(),
                    child: const Text('Got it'),
                  ),
                ),
              ],
            ),
          );
        },
      ).asAppSheetRoute<void>(),
    );
    await repository.markChangelogSeen();
  }

  void _select(int index) {
    if (index == _index) {
      final controller = _tabControllers[index];
      if (controller.hasClients && controller.offset > 0) {
        Haptics.tap();
        controller.animateTo(
          0,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOutCubic,
        );
      }
      return;
    }
    Haptics.tap();
    setState(() {
      _direction = index > _index ? 1 : -1;
      _visited.add(index);
      _index = index;
    });
    if (!MediaQuery.disableAnimationsOf(context)) {
      _tabFade.forward(from: 0);
    }
  }

  /// Builds offstage tabs one per frame, shortly after startup, so the
  /// first visit to a tab finds its widgets (and provider loads) already
  /// done instead of paying the whole build cost inside the tap frame.
  /// Spreading it across frames keeps the warm-up itself jank-free.
  void _prewarmTabs() {
    var next = 1;
    void step() {
      if (!mounted || next >= 4) return;
      setState(() => _visited.add(next));
      next++;
      Future<void>.delayed(const Duration(milliseconds: 150), () {
        if (!mounted) return;
        WidgetsBinding.instance.addPostFrameCallback((_) => step());
      });
    }

    Future<void>.delayed(const Duration(milliseconds: 500), () {
      if (!mounted) return;
      WidgetsBinding.instance.addPostFrameCallback((_) => step());
    });
  }

  Widget _screenAt(int index) {
    if (!_visited.contains(index)) return const SizedBox.shrink();
    final screen = switch (index) {
      0 => TodayScreen(onManageRoutines: () => _select(1)),
      1 => const RoutinesScreen(),
      2 => const ProgressScreen(),
      _ => const SettingsScreen(),
    };
    return PrimaryScrollController(
      controller: _tabControllers[index],
      // Isolate each tab's layer so provider-driven rebuilds of a hidden
      // tab never trigger repaints of the visible one.
      // TickerMode pauses the hidden tab's Riverpod subscriptions (and any
      // animations) instead of letting every data bump rebuild four screens.
      child: TickerMode(
        enabled: index == _index,
        child: RepaintBoundary(child: screen),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: theme.brightness == Brightness.dark
          ? SystemUiOverlayStyle.light
          : SystemUiOverlayStyle.dark,
      child: Scaffold(
        body: AnimatedBuilder(
          animation: _tabFade,
          builder: (context, child) {
            final eased = Curves.easeOutCubic.transform(_tabFade.value);
            // Slide only: fading the whole tab with Opacity forces a
            // full-screen saveLayer for the transition, which is the most
            // expensive thing that happens during navigation.
            return Transform.translate(
              // Directional tab transition: forward tabs arrive from the
              // right, back tabs from the left.
              offset: Offset(_direction * 18 * (1 - eased), 0),
              child: child,
            );
          },
          child: IndexedStack(
            index: _index,
            children: [
              for (var index = 0; index < 4; index++) _screenAt(index),
            ],
          ),
        ),
        // Docked hairline bar: full width, 1px top border, and the scaffold
        // reserves its height so content never slides underneath it. The
        // mini resume bar sits above it whenever a workout is left open
        // (minimize pattern), except on Today which has the full card.
        bottomNavigationBar: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedSize(
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 200),
              curve: Curves.easeOutCubic,
              alignment: Alignment.bottomCenter,
              child: _MiniResumeBar(hidden: _index == 0),
            ),
            Container(
              decoration: BoxDecoration(
                color: scheme.surface,
                border: Border(
                  top: BorderSide(color: scheme.outlineVariant, width: 1),
                ),
              ),
              child: SafeArea(
                top: false,
                child: NavigationBar(
                  selectedIndex: _index,
                  onDestinationSelected: _select,
                  destinations: const [
                    NavigationDestination(
                      icon: Icon(PhosphorIconsRegular.calendarDots),
                      selectedIcon: Icon(PhosphorIconsFill.calendarDots),
                      label: 'Today',
                    ),
                    NavigationDestination(
                      icon: Icon(PhosphorIconsRegular.barbell),
                      selectedIcon: Icon(PhosphorIconsFill.barbell),
                      label: 'Routines',
                    ),
                    NavigationDestination(
                      icon: Icon(PhosphorIconsRegular.chartLineUp),
                      selectedIcon: Icon(PhosphorIconsFill.chartLineUp),
                      label: 'Progress',
                    ),
                    NavigationDestination(
                      icon: Icon(PhosphorIconsRegular.gear),
                      selectedIcon: Icon(PhosphorIconsFill.gear),
                      label: 'Settings',
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Slim persistent bar shown while a workout is left open (the user tapped
/// Leave instead of finishing). Tapping it jumps straight back into the
/// session from any tab — the minimize pattern from MacroFactor/Strong.
class _MiniResumeBar extends ConsumerWidget {
  const _MiniResumeBar({required this.hidden});

  final bool hidden;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(todayProvider).value;
    final unfinished = today?.unfinished;
    if (hidden || unfinished == null) return const SizedBox.shrink();

    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final tokens = theme.extension<OverloadTokens>();
    final name = today?.unfinishedRoutineName ?? 'Workout in progress';
    final done = today?.unfinishedSetsDone ?? 0;
    final total = today?.unfinishedSetsTotal ?? 0;

    // Mini resume bar (`.mini-resume`): orange top edge, pulsing LED, mono
    // readout and an orange RESUME keycap.
    return Material(
      color: tokens?.surfaceElevated ?? scheme.surface,
      child: InkWell(
        onTap: () {
          Haptics.tap();
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => ActiveWorkoutScreen(sessionId: unfinished.id),
            ),
          );
        },
        child: Container(
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: scheme.primary, width: 1)),
          ),
          padding: const EdgeInsets.fromLTRB(16, 9, 16, 9),
          child: Row(
            children: [
              LedDot(color: scheme.primary, size: 8),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      name.toUpperCase(),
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
                      total > 0 ? '$done of $total sets logged' : 'In progress',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              KeycapButton(
                label: 'Resume',
                variant: KeycapVariant.orange,
                semanticLabel: 'Resume workout',
                onPressed: () {
                  Haptics.tap();
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) =>
                          ActiveWorkoutScreen(sessionId: unfinished.id),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
