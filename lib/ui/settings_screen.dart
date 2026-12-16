import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';
import '../core/phosphor_icons.dart';

import '../core/format.dart';
import '../core/haptics.dart';
import '../core/health_connect_service.dart';
import '../core/theme.dart';
import '../state/providers.dart';
import 'equipment_screen.dart';
import 'exercise_library_screen.dart';
import 'plate_calculator_screen.dart';
import 'widgets/block_pill.dart';
import 'widgets/common.dart';
import 'widgets/tactile.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  Future<void> _setNotifications(
    BuildContext context,
    WidgetRef ref,
    bool enabled,
  ) async {
    Haptics.tap();
    final controller = ref.read(settingsProvider.notifier);
    await controller.setNotificationsEnabled(enabled);
    if (!enabled || !context.mounted) return;
    final notifications = ref.read(notificationServiceProvider);
    final granted = await notifications.requestPermission();
    if (!granted && context.mounted) {
      showAppSnackBar(
        context,
        const SnackBar(
          content: Text(
            'Android is blocking notifications. Allow them in system '
            'settings to hear the rest timer.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final settings = ref.watch(settingsProvider);

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: settings.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) => ErrorState(
            error: error,
            onRetry: () => ref.invalidate(settingsProvider),
          ),
          data: (state) {
            final controller = ref.read(settingsProvider.notifier);
            final inventory = state.inventory;
            final restOptions = <int>{60, 90, 120, 150, 180}
              ..add(state.defaultRestSeconds);
            final sortedRestOptions = restOptions.toList()..sort();
            final pairCount = inventory.plates.values.fold<int>(
              0,
              (sum, count) => sum + (count ~/ 2),
            );

            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
              children: [
                const ScreenHeader(
                  kicker: 'Hardware & preferences',
                  title: 'Settings',
                ),
                const SectionHeader(title: 'Appearance'),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Theme',
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Follow the phone, or keep Overload light or dark.',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 12),
                        _Segmented<ThemeMode>(
                          selected: state.themeMode,
                          options: [
                            for (final mode in ThemeMode.values)
                              _SegmentOption(
                                value: mode,
                                label: _themeLabel(mode),
                                icon: _themeIcon(mode),
                              ),
                          ],
                          onChanged: controller.setThemeMode,
                        ),
                      ],
                    ),
                  ),
                ),
                const SectionHeader(title: 'Workout defaults'),
                Card(
                  child: Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Default rest',
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Used as the starting rest for new exercises and '
                              'routines.',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: 12),
                            _Segmented<int>(
                              selected: state.defaultRestSeconds,
                              options: [
                                for (final seconds in sortedRestOptions)
                                  _SegmentOption(
                                    value: seconds,
                                    label: restLabel(seconds),
                                  ),
                              ],
                              onChanged: controller.setDefaultRestSeconds,
                            ),
                          ],
                        ),
                      ),
                      Divider(
                        height: 1,
                        color: theme.colorScheme.outlineVariant,
                      ),
                      SwitchListTile(
                        value: state.notificationsEnabled,
                        onChanged: (value) =>
                            _setNotifications(context, ref, value),
                        secondary: const Icon(PhosphorIconsRegular.bell),
                        title: const Text('Rest notifications'),
                        subtitle: const Text(
                          'Notify you when the rest timer finishes, even when '
                          'the phone is locked.',
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 4,
                        ),
                      ),
                    ],
                  ),
                ),
                const SectionHeader(title: 'Health Connect'),
                const _HealthConnectCard(),
                const SectionHeader(title: 'Training block'),
                const _TrainingBlockCard(),
                const SectionHeader(title: 'Gym'),
                Card(
                  child: Column(
                    children: [
                      ListTile(
                        leading: const Icon(PhosphorIconsRegular.barbell),
                        title: const Text('Equipment'),
                        subtitle: Text(
                          'Barbell up to ${formatWeight(inventory.barbellLadder.maxLoad)} kg '
                          'of plates · $pairCount pairs · '
                          '${inventory.dumbbells.length} dumbbell sizes',
                        ),
                        trailing: Icon(
                          PhosphorIconsRegular.caretRight,
                          size: 20,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const EquipmentScreen(),
                          ),
                        ),
                      ),
                      Divider(
                        height: 1,
                        color: theme.colorScheme.outlineVariant,
                      ),
                      ListTile(
                        leading: const Icon(PhosphorIconsRegular.bookOpen),
                        title: const Text('Exercise library'),
                        subtitle: const Text(
                          'Edit exercises, starting weights and archived items',
                        ),
                        trailing: Icon(
                          PhosphorIconsRegular.caretRight,
                          size: 20,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const ExerciseLibraryScreen(),
                          ),
                        ),
                      ),
                      Divider(
                        height: 1,
                        color: theme.colorScheme.outlineVariant,
                      ),
                      ListTile(
                        leading: const Icon(PhosphorIconsRegular.calculator),
                        title: const Text('Plate calculator'),
                        subtitle: const Text(
                          'Find the plates for any loadable weight',
                        ),
                        trailing: Icon(
                          PhosphorIconsRegular.caretRight,
                          size: 20,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const PlateCalculatorScreen(),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SectionHeader(title: 'About'),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 46,
                              height: 46,
                              decoration: BoxDecoration(
                                color: theme.colorScheme.primary,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Icon(
                                PhosphorIconsFill.lightning,
                                color: theme.colorScheme.onPrimary,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Overload',
                                    style: theme.textTheme.titleMedium
                                        ?.copyWith(fontWeight: FontWeight.w800),
                                  ),
                                  const _VersionIndicator(),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            LedDot(color: theme.colorScheme.secondary, size: 8),
                            const SizedBox(width: 8),
                            Text(
                              'LOCAL-FIRST · NO ACCOUNT · KG ONLY',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: theme.colorScheme.secondary,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.8,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Everything stays on this phone. No account, no cloud '
                          'and no manual target entry — your logged sets decide '
                          'the next load. Barbell weights are plates only; the '
                          'bar weight is ignored.',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                            height: 1.5,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'Equipment: flat bench, squat rack and pull-up/dip '
                          'station.',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  String _themeLabel(ThemeMode mode) {
    switch (mode) {
      case ThemeMode.system:
        return 'System';
      case ThemeMode.light:
        return 'Light';
      case ThemeMode.dark:
        return 'Dark';
    }
  }

  IconData _themeIcon(ThemeMode mode) {
    switch (mode) {
      case ThemeMode.system:
        return PhosphorIconsRegular.circleHalf;
      case ThemeMode.light:
        return PhosphorIconsRegular.sun;
      case ThemeMode.dark:
        return PhosphorIconsRegular.moon;
    }
  }
}

class _HealthConnectCard extends ConsumerStatefulWidget {
  const _HealthConnectCard();

  @override
  ConsumerState<_HealthConnectCard> createState() => _HealthConnectCardState();
}

class _HealthConnectCardState extends ConsumerState<_HealthConnectCard> {
  bool _busy = false;

  Future<void> _performSync(HealthConnectService service) async {
    try {
      final result = await service.syncNow(ref.read(repositoryProvider));
      await ref
          .read(settingsProvider.notifier)
          .setLastHealthSyncAt(result.syncedAt);
      if (!mounted) return;
      Haptics.success();
      showAppSnackBar(
        context,
        SnackBar(
          content: Text(
            'Synced ${result.weightsWritten} weigh-ins and '
            '${result.workoutsWritten} workouts.',
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      showAppSnackBar(context, SnackBar(content: Text('Sync failed: $error')));
    }
  }

  Future<void> _syncNowPressed() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await _performSync(HealthConnectService());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _handleToggle(bool enabled) async {
    if (_busy) return;
    if (!enabled) {
      Haptics.tap();
      await ref.read(settingsProvider.notifier).setHealthConnectEnabled(false);
      return;
    }

    Haptics.tap();
    setState(() => _busy = true);
    try {
      final service = HealthConnectService();
      final availability = await service.availability();
      if (!mounted) return;
      switch (availability) {
        case HealthConnectAvailability.unavailable:
        case HealthConnectAvailability.unsupported:
          showAppSnackBar(
            context,
            const SnackBar(
              content: Text('Health Connect is not available on this device.'),
            ),
          );
          return;
        case HealthConnectAvailability.needsInstall:
          showAppSnackBar(
            context,
            const SnackBar(
              content: Text(
                'Update Health Connect from the Play Store to enable sync.',
              ),
            ),
          );
          await service.promptInstall();
          return;
        case HealthConnectAvailability.available:
          final authorized = await service.ensureAuthorized();
          if (!mounted) return;
          if (!authorized) {
            showAppSnackBar(
              context,
              const SnackBar(
                content: Text(
                  'Permission denied. Allow Health Connect access to turn this on.',
                ),
              ),
            );
            return;
          }
          await ref
              .read(settingsProvider.notifier)
              .setHealthConnectEnabled(true);
          if (!mounted) return;
          await _performSync(service);
          return;
      }
    } catch (error) {
      if (!mounted) return;
      showAppSnackBar(context, SnackBar(content: Text('Sync failed: $error')));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final state = ref.watch(settingsProvider).value;
    final enabled = state?.healthConnectEnabled ?? false;
    final lastSync = state?.lastHealthSyncAt;

    return Card(
      child: Column(
        children: [
          SwitchListTile(
            value: enabled,
            onChanged: _busy ? null : _handleToggle,
            secondary: const Icon(PhosphorIconsRegular.chartLine),
            title: const Text('Sync to Health Connect'),
            subtitle: const Text(
              'Write bodyweight and finished workouts to Health Connect on '
              'this phone. Nothing is uploaded.',
            ),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 4,
            ),
          ),
          Divider(height: 1, color: theme.colorScheme.outlineVariant),
          ListTile(
            leading: const Icon(PhosphorIconsRegular.arrowCounterClockwise),
            title: const Text('Sync now'),
            subtitle: Text(
              lastSync == null
                  ? 'Not synced yet'
                  : 'Last synced ${formatDate(lastSync)}',
            ),
            trailing: _busy
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : null,
            enabled: enabled && !_busy,
            onTap: enabled && !_busy ? _syncNowPressed : null,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 4,
            ),
          ),
        ],
      ),
    );
  }
}

class _TrainingBlockCard extends ConsumerStatefulWidget {
  const _TrainingBlockCard();

  @override
  ConsumerState<_TrainingBlockCard> createState() => _TrainingBlockCardState();
}

class _TrainingBlockCardState extends ConsumerState<_TrainingBlockCard> {
  bool _busy = false;

  Future<void> _perform(Future<void> Function() action, String message) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
      if (!mounted) return;
      ref.read(blockVersionProvider.notifier).bump();
      showAppSnackBar(context, SnackBar(content: Text(message)));
    } catch (error) {
      if (!mounted) return;
      showAppSnackBar(
        context,
        SnackBar(content: Text('Could not update the training block: $error')),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _startNewBlock() async {
    final confirmed = await confirmAction(
      context,
      title: 'Start a new block?',
      message:
          'This ends the current block today. Your exercise weights and reps '
          'are kept, and the new block starts at week 1.',
      confirmLabel: 'Start new block',
    );
    if (!confirmed || !mounted) return;
    await _perform(
      () => ref.read(repositoryProvider).startNewBlock(),
      'New block started at week 1.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final block = ref.watch(activeBlockProvider);
    final scheme = theme.colorScheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 15, 16, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Current block',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                if (_busy)
                  const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            block.when(
              loading: () => Text(
                'Loading the current block…',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              error: (error, _) => Row(
                children: [
                  Expanded(
                    child: Text(
                      'Could not load the training block.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () => ref.invalidate(activeBlockProvider),
                    child: const Text('Retry'),
                  ),
                ],
              ),
              data: (value) {
                if (value == null) {
                  return Text(
                    'No active block yet.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  );
                }
                final tokens =
                    theme.extension<OverloadTokens>() ?? OverloadTokens.light;
                final (
                  statusLabel,
                  statusBackground,
                  statusForeground,
                ) = value.isPaused
                    ? ('Paused', tokens.fill, scheme.onSurfaceVariant)
                    : value.isDeload
                    ? ('Deload', tokens.warningContainer, tokens.warning)
                    : (
                        'Active',
                        scheme.primaryContainer,
                        scheme.onPrimaryContainer,
                      );
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        BlockPill(block: value),
                        _BlockStatusBadge(
                          label: statusLabel,
                          background: statusBackground,
                          foreground: statusForeground,
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      value.isPaused
                          ? 'Week ${value.week} of ${value.lengthWeeks} is '
                                'paused. Resume to keep the remaining days.'
                          : '${value.lengthWeeks}-week block · target RIR '
                                '${value.targetRir} · '
                                '${value.weeksUntilDeload} weeks to deload.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: value.isPaused
                              ? FilledButton.tonalIcon(
                                  onPressed: _busy
                                      ? null
                                      : () => _perform(
                                          () => ref
                                              .read(repositoryProvider)
                                              .resumeActiveBlock(),
                                          'Training block resumed.',
                                        ),
                                  icon: const Icon(PhosphorIconsFill.play),
                                  label: const Text('Resume'),
                                )
                              : FilledButton.tonalIcon(
                                  onPressed: _busy
                                      ? null
                                      : () => _perform(
                                          () => ref
                                              .read(repositoryProvider)
                                              .pauseActiveBlock(),
                                          'Training block paused.',
                                        ),
                                  style: FilledButton.styleFrom(
                                    backgroundColor:
                                        scheme.surfaceContainerHighest,
                                    foregroundColor: scheme.onSurface,
                                  ),
                                  icon: const Icon(PhosphorIconsFill.pause),
                                  label: const Text('Pause'),
                                ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _busy ? null : _startNewBlock,
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                              ),
                            ),
                            icon: const Icon(
                              PhosphorIconsRegular.arrowCounterClockwise,
                            ),
                            label: const Text('Start new block'),
                          ),
                        ),
                      ],
                    ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _BlockStatusBadge extends StatelessWidget {
  const _BlockStatusBadge({
    required this.label,
    required this.background,
    required this.foreground,
  });

  final String label;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        softWrap: false,
        style: theme.textTheme.labelSmall?.copyWith(
          color: foreground,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.4,
        ),
      ),
    );
  }
}

class _SegmentOption<T> {
  const _SegmentOption({required this.value, required this.label, this.icon});

  final T value;
  final String label;
  final IconData? icon;
}

class _Segmented<T> extends StatelessWidget {
  const _Segmented({
    required this.options,
    required this.selected,
    required this.onChanged,
  });

  final List<_SegmentOption<T>> options;
  final T selected;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final tokens = theme.extension<OverloadTokens>();
    // Segmented well (`.seg`): inset track, keycap segment when selected.
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: tactileWellDecoration(theme, radius: 8),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44),
        child: Row(
          children: [
            for (final option in options)
              Expanded(
                child: Semantics(
                  button: true,
                  selected: option.value == selected,
                  label: option.label,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () {
                      Haptics.tap();
                      onChanged(option.value);
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      curve: Curves.easeOutCubic,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 9,
                      ),
                      constraints: const BoxConstraints(minHeight: 44),
                      decoration: BoxDecoration(
                        color: option.value == selected
                            ? (tokens?.keycap ?? scheme.surfaceContainerHigh)
                            : Colors.transparent,
                        border: option.value == selected
                            ? Border.all(
                                color:
                                    tokens?.keycapBorder ??
                                    scheme.outlineVariant,
                              )
                            : null,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          if (option.icon != null) ...[
                            Icon(
                              option.icon,
                              size: 16,
                              color: option.value == selected
                                  ? scheme.onSurface
                                  : scheme.onSurfaceVariant,
                            ),
                            const SizedBox(width: 4),
                          ],
                          Flexible(
                            child: Text(
                              option.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: AppTheme.monoFontFamily,
                                fontSize: 11,
                                color: option.value == selected
                                    ? scheme.onSurface
                                    : scheme.onSurfaceVariant,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.4,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// The real version and build number, read from the installed package.
class _VersionIndicator extends StatefulWidget {
  const _VersionIndicator();

  @override
  State<_VersionIndicator> createState() => _VersionIndicatorState();
}

class _VersionIndicatorState extends State<_VersionIndicator> {
  String? _label;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final info = await PackageInfo.fromPlatform();
      if (!mounted) return;
      setState(() {
        _label = 'Version ${info.version} (${info.buildNumber}) · kg only';
      });
    } catch (_) {
      // Tests and unsupported platforms have no package metadata.
      if (!mounted) return;
      setState(() => _label = 'kg only');
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_label == null) return const SizedBox.shrink();
    return Text(
      _label!,
      style: Theme.of(context).textTheme.bodySmall?.copyWith(
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      ),
    );
  }
}
