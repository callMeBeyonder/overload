import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';
import '../core/phosphor_icons.dart';

import '../core/format.dart';
import '../core/haptics.dart';
import '../core/health_connect_service.dart';
import '../core/theme.dart';
import '../data/backup.dart';
import '../state/providers.dart';
import 'equipment_screen.dart';
import 'exercise_library_screen.dart';
import 'plate_calculator_screen.dart';
import 'widgets/app_sheet.dart';
import 'widgets/block_pill.dart';
import 'widgets/bottom_insets.dart';
import 'widgets/cloud_backup_sheet.dart';
import 'widgets/common.dart';
import 'widgets/skeleton.dart';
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
          loading: () => const ScreenSkeleton(rows: 4),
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
              padding: EdgeInsets.fromLTRB(
                16,
                10,
                16,
                BottomPadding.of(context, minimum: 32),
              ),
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
                      Divider(
                        height: 1,
                        color: theme.colorScheme.outlineVariant,
                      ),
                      const _ResetDefaultRoutinesTile(),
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
                const SectionHeader(title: 'Your data'),
                Card(
                  child: Column(
                    children: [
                      ListTile(
                        leading: const Icon(PhosphorIconsRegular.checkCircle),
                        title: const Text('Local-first storage'),
                        subtitle: const Text(
                          'Routines, sets and settings live only on this '
                          'phone. Cloud backup is optional and encrypted.',
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 4,
                        ),
                      ),
                      Divider(
                        height: 1,
                        color: theme.colorScheme.outlineVariant,
                      ),
                      const _BackupTile(),
                      Divider(
                        height: 1,
                        color: theme.colorScheme.outlineVariant,
                      ),
                      const _RestoreTile(),
                      Divider(
                        height: 1,
                        color: theme.colorScheme.outlineVariant,
                      ),
                      ListTile(
                        leading: const Icon(PhosphorIconsRegular.tray),
                        title: const Text('Cloud backup'),
                        subtitle: const Text(
                          'Encrypted snapshots on your own Supabase project',
                        ),
                        trailing: Icon(
                          PhosphorIconsRegular.caretRight,
                          size: 20,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 4,
                        ),
                        onTap: () => Navigator.of(context).push<void>(
                          const CloudBackupSheet().asAppSheetRoute<void>(),
                        ),
                      ),
                    ],
                  ),
                ),
                const SectionHeader(title: 'Help'),
                Card(
                  child: ListTile(
                    leading: const Icon(PhosphorIconsRegular.info),
                    title: const Text('How Overload works'),
                    subtitle: const Text(
                      'Pick a workout, log sets, targets update',
                    ),
                    trailing: Icon(
                      PhosphorIconsRegular.caretRight,
                      size: 20,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 4,
                    ),
                    onTap: () {
                      Haptics.light();
                      Navigator.of(context).push<void>(
                        const _HowItWorksSheet().asAppSheetRoute<void>(),
                      );
                    },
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
                              'LOCAL-FIRST · NO ACCOUNT · ENCRYPTED BACKUP',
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
                          'Your data stays on this phone unless you turn on '
                          'encrypted cloud backup. No account and no manual '
                          'target entry — your logged sets decide the next '
                          'load. Barbell weights are plates only; the bar '
                          'weight is ignored.',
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

/// Copies a complete JSON snapshot of the local database to the clipboard.
class _BackupTile extends ConsumerStatefulWidget {
  const _BackupTile();

  @override
  ConsumerState<_BackupTile> createState() => _BackupTileState();
}

class _BackupTileState extends ConsumerState<_BackupTile> {
  bool _busy = false;

  Future<void> _export() async {
    if (_busy) return;
    Haptics.tap();
    setState(() => _busy = true);
    try {
      final json = await buildBackupJson(ref.read(databaseProvider));
      await Clipboard.setData(ClipboardData(text: json));
      if (!mounted) return;
      Haptics.success();
      final kb = (json.length / 1024).toStringAsFixed(1);
      showAppSnackBar(
        context,
        SnackBar(content: Text('Backup copied to clipboard ($kb KB JSON).')),
      );
    } catch (error) {
      if (!mounted) return;
      showErrorSnackBar(
        context,
        SnackBar(content: Text('Could not build backup: $error')),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: const Icon(PhosphorIconsRegular.archive),
      title: const Text('Export backup'),
      subtitle: const Text(
        'Copy a full JSON snapshot of routines, history and settings to the '
        'clipboard.',
      ),
      trailing: _busy
          ? const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : Icon(
              PhosphorIconsRegular.arrowDown,
              size: 18,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
      enabled: !_busy,
      onTap: _busy ? null : _export,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
    );
  }
}

/// Replaces the local database with a JSON backup pasted from the clipboard.
class _RestoreTile extends ConsumerStatefulWidget {
  const _RestoreTile();

  @override
  ConsumerState<_RestoreTile> createState() => _RestoreTileState();
}

class _RestoreTileState extends ConsumerState<_RestoreTile> {
  bool _busy = false;

  Future<void> _restore() async {
    if (_busy) return;
    Haptics.tap();
    final clipboard = await Clipboard.getData(Clipboard.kTextPlain);
    final text = clipboard?.text?.trim() ?? '';
    if (!mounted) return;
    if (text.isEmpty) {
      showErrorSnackBar(
        context,
        const SnackBar(
          content: Text('Clipboard is empty. Copy a backup first.'),
        ),
      );
      return;
    }
    final confirmed = await confirmAction(
      context,
      title: 'Restore this backup?',
      message:
          'Every routine, workout, exercise and setting on this phone is '
          'replaced by the backup. This cannot be undone unless you exported '
          'the current data first.',
      confirmLabel: 'Restore',
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    setState(() => _busy = true);
    try {
      final count = await restoreBackupJson(ref.read(databaseProvider), text);
      if (!mounted) return;
      ref.invalidate(settingsProvider);
      ref.read(workoutVersionProvider.notifier).bump();
      ref.read(routineVersionProvider.notifier).bump();
      ref.read(exerciseVersionProvider.notifier).bump();
      ref.read(equipmentVersionProvider.notifier).bump();
      ref.read(blockVersionProvider.notifier).bump();
      Haptics.success();
      showAppSnackBar(
        context,
        SnackBar(content: Text('Backup restored ($count rows).')),
      );
    } on BackupFormatException catch (error) {
      if (!mounted) return;
      showErrorSnackBar(
        context,
        SnackBar(content: Text('Could not restore: $error')),
      );
    } catch (error) {
      if (!mounted) return;
      showErrorSnackBar(
        context,
        SnackBar(content: Text('Could not restore backup: $error')),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: const Icon(PhosphorIconsRegular.arrowCounterClockwise),
      title: const Text('Restore backup'),
      subtitle: const Text(
        'Replace this phone\'s data with a JSON backup copied to the '
        'clipboard.',
      ),
      trailing: _busy
          ? const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : Icon(
              PhosphorIconsRegular.arrowUp,
              size: 18,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
      enabled: !_busy,
      onTap: _busy ? null : _restore,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
    );
  }
}

/// Restores the shipped starter routines without touching history.
class _ResetDefaultRoutinesTile extends ConsumerStatefulWidget {
  const _ResetDefaultRoutinesTile();

  @override
  ConsumerState<_ResetDefaultRoutinesTile> createState() =>
      _ResetDefaultRoutinesTileState();
}

class _ResetDefaultRoutinesTileState
    extends ConsumerState<_ResetDefaultRoutinesTile> {
  bool _busy = false;

  Future<void> _reset() async {
    if (_busy) return;
    Haptics.tap();
    final confirmed = await confirmAction(
      context,
      title: 'Reset default routines?',
      message:
          'The starter routines (Full Body A–C and Session P/Q) go back to '
          'their shipped exercises, sets and rest; deleted ones are re-created. '
          'Routines you made are untouched, and workout history and exercise '
          'progression are kept.',
      confirmLabel: 'Reset',
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    setState(() => _busy = true);
    try {
      await ref.read(repositoryProvider).resetDefaultRoutines();
      if (!mounted) return;
      ref.read(routineVersionProvider.notifier).bump();
      ref.read(exerciseVersionProvider.notifier).bump();
      Haptics.success();
      showAppSnackBar(
        context,
        const SnackBar(content: Text('Default routines restored.')),
      );
    } catch (error) {
      if (!mounted) return;
      showErrorSnackBar(
        context,
        SnackBar(content: Text('Could not reset routines: $error')),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: const Icon(PhosphorIconsRegular.arrowCounterClockwise),
      title: const Text('Reset default routines'),
      subtitle: const Text(
        'Restore the starter routines and Session P/Q templates. Your own '
        'routines and history stay as they are.',
      ),
      trailing: _busy
          ? const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : null,
      enabled: !_busy,
      onTap: _busy ? null : _reset,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
    );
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
      final retryNote = result.failedCount > 0
          ? ' ${result.failedCount} failed and will retry next sync.'
          : '';
      showAppSnackBar(
        context,
        SnackBar(
          content: Text(
            'Synced ${result.weightsWritten} weigh-ins and '
            '${result.workoutsWritten} workouts.$retryNote',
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
                      duration: MediaQuery.disableAnimationsOf(context)
                          ? Duration.zero
                          : const Duration(milliseconds: 160),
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
class _HowItWorksSheet extends StatelessWidget {
  const _HowItWorksSheet();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final tokens = theme.extension<OverloadTokens>();
    final steps = <({IconData icon, String title, String body})>[
      (
        icon: PhosphorIconsFill.play,
        title: 'Pick a workout',
        body:
            'Today recommends the next routine in your rotation and shows '
            'the target load, reps and effort for every set.',
      ),
      (
        icon: PhosphorIconsRegular.listChecks,
        title: 'Log each set',
        body:
            'Enter the weight once. Log the reps you actually did and how '
            'many reps you left in reserve (RIR).',
      ),
      (
        icon: PhosphorIconsRegular.trendUp,
        title: 'Targets update',
        body:
            'Finish the workout and Overload recalculates the next load from '
            'what you lifted — no manual target entry.',
      ),
    ];
    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          8,
          20,
          20 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    PhosphorIconsFill.lightning,
                    size: 20,
                    color: scheme.primary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'How Overload works',
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              for (final step in steps)
                Container(
                  margin: const EdgeInsets.only(bottom: 9),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: tokens?.well ?? scheme.surfaceContainerLowest,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: scheme.outlineVariant),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(step.icon, size: 18, color: scheme.secondary),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              step.title,
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              step.body,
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
                ),
              const SizedBox(height: 4),
              Text(
                'Weights are in kilograms. Barbell weights count plates only; '
                'the bar is ignored.',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Got it'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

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
