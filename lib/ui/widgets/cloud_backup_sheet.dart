import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/phosphor_icons.dart';

import '../../core/haptics.dart';
import '../../core/theme.dart';
import '../../data/backup.dart';
import '../../data/cloud_backup.dart';
import '../../state/providers.dart';
import 'common.dart';
import 'tactile.dart';

/// Personal cloud backup: encrypted snapshots on the built-in Supabase
/// project. The URL, key and passphrase are compiled in (single-user app), so
/// this sheet only offers sync, verify, restore and the automatic interval.
class CloudBackupSheet extends ConsumerStatefulWidget {
  const CloudBackupSheet({super.key});

  @override
  ConsumerState<CloudBackupSheet> createState() => _CloudBackupSheetState();
}

class _CloudBackupSheetState extends ConsumerState<CloudBackupSheet> {
  bool _loading = true;
  bool _busy = false;
  String? _status;
  bool _statusError = false;
  int _autoHours = 24;
  DateTime? _lastAt;
  String? _lastError;
  List<CloudSnapshot> _snapshots = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final repository = ref.read(repositoryProvider);
    final hours = await repository.getCloudBackupAutoHours();
    final lastAt = await repository.getCloudBackupLastAt();
    final lastError = await repository.getCloudBackupLastError();
    final snapshots = await _fetchSnapshots();
    if (!mounted) return;
    setState(() {
      _autoHours = hours;
      _lastAt = lastAt;
      _lastError = lastError;
      _snapshots = snapshots;
      _loading = false;
    });
  }

  /// Best effort: a network failure just hides the list.
  Future<List<CloudSnapshot>> _fetchSnapshots() async {
    try {
      final service = CloudBackupService(config: defaultCloudBackupConfig);
      try {
        return await service.listSnapshots(limit: 6);
      } finally {
        service.close();
      }
    } catch (_) {
      return const [];
    }
  }

  Future<void> _reloadSnapshots() async {
    final snapshots = await _fetchSnapshots();
    if (mounted) setState(() => _snapshots = snapshots);
  }

  void _setStatus(String message, {bool error = false}) {
    if (!mounted) return;
    setState(() {
      _status = message;
      _statusError = error;
    });
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _busy = true;
      _status = null;
    });
    try {
      await action();
    } on CloudBackupException catch (error) {
      _setStatus(error.message, error: true);
    } catch (error) {
      _setStatus('$error', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _describe(CloudBackupInfo info) {
    final date = info.exportedAt;
    final dateLabel = date == null
        ? 'unknown date'
        : '${date.day}/${date.month}/${date.year}';
    return [
      dateLabel,
      'schema v${info.schemaVersion ?? '?'}',
      '${info.sessions} workout${info.sessions == 1 ? '' : 's'}',
      '${info.routines} routines',
      '${info.exercises} exercises',
      '${info.setLogs} sets',
      '${(info.payloadChars / 1024).round()} KB',
    ].join(' · ');
  }

  Future<String?> _downloadLatest() async {
    final service = CloudBackupService(config: defaultCloudBackupConfig);
    try {
      return await service.downloadLatest();
    } finally {
      service.close();
    }
  }

  Future<String?> _downloadSnapshot(int id) async {
    final service = CloudBackupService(config: defaultCloudBackupConfig);
    try {
      return await service.downloadById(id);
    } finally {
      service.close();
    }
  }

  Future<void> _verify() {
    return _run(() async {
      final json = await _downloadLatest();
      if (json == null) {
        throw const CloudBackupException('No backup found on the server.');
      }
      final info = await inspectBackupOffThread(json);
      final current = ref.read(databaseProvider).schemaVersion;
      final newer = info.schemaVersion != null && info.schemaVersion! > current;
      _setStatus(
        newer
            ? 'Backup is readable but newer than this app: ${_describe(info)}. Update before restoring.'
            : 'Backup is readable: ${_describe(info)}.',
        error: newer,
      );
    });
  }

  Future<void> _upload() {
    return _run(() async {
      final database = ref.read(databaseProvider);
      final repository = ref.read(repositoryProvider);
      final json = await buildBackupJson(database);
      final service = CloudBackupService(config: defaultCloudBackupConfig);
      var photos = 0;
      String? photoError;
      try {
        await service.upload(json, schemaVersion: database.schemaVersion);
        try {
          final directory = await repository.progressPhotosDirectory;
          final rows = await database.select(database.progressPhotos).get();
          photos = await service.uploadPhotos(
            directory,
            rows.map((row) => row.fileName),
          );
        } catch (error) {
          photoError = '$error';
        }
      } finally {
        service.close();
      }
      final now = DateTime.now();
      await repository.setCloudBackupLastAt(now);
      await repository.setCloudBackupLastError(null);
      await _reloadSnapshots();
      if (!mounted) return;
      setState(() {
        _lastAt = now;
        _lastError = null;
      });
      Haptics.success();
      _setStatus(
        photoError == null
            ? 'Backup uploaded (${(json.length / 1024).round()} KB'
                  '${photos > 0 ? ', $photos photo${photos == 1 ? '' : 's'}' : ''}).'
            : 'Workout backup uploaded, but photos failed: $photoError',
        error: photoError != null,
      );
    });
  }

  Future<void> _restore({int? snapshotId}) {
    return _run(() async {
      final json = snapshotId == null
          ? await _downloadLatest()
          : await _downloadSnapshot(snapshotId);
      if (json == null) {
        throw const CloudBackupException('No backup found on the server.');
      }
      final info = await inspectBackupOffThread(json);
      final database = ref.read(databaseProvider);
      final older =
          info.schemaVersion != null &&
          info.schemaVersion! < database.schemaVersion;
      if (!mounted) return;
      final confirmed = await confirmAction(
        context,
        title: 'Restore from cloud?',
        message:
            '${_describe(info)}.\n\n'
            'Every routine, workout, exercise and setting on this phone is '
            'replaced by this snapshot.'
            '${older ? ' It was made by an older app version; missing fields use defaults.' : ''}'
            ' This cannot be undone unless you exported the current data '
            'first.',
        confirmLabel: 'Restore',
        destructive: true,
      );
      if (!confirmed || !mounted) return;
      await restoreBackupJson(database, json);
      var photos = 0;
      try {
        final service = CloudBackupService(config: defaultCloudBackupConfig);
        try {
          final directory = await ref
              .read(repositoryProvider)
              .progressPhotosDirectory;
          final rows = await database.select(database.progressPhotos).get();
          photos = await service.downloadPhotos(
            directory,
            rows.map((row) => row.fileName),
          );
        } finally {
          service.close();
        }
      } catch (_) {
        // Photos are best effort; the database restore already succeeded.
      }
      if (!mounted) return;
      ref.invalidate(settingsProvider);
      ref.read(workoutVersionProvider.notifier).bump();
      ref.read(routineVersionProvider.notifier).bump();
      ref.read(exerciseVersionProvider.notifier).bump();
      ref.read(equipmentVersionProvider.notifier).bump();
      ref.read(blockVersionProvider.notifier).bump();
      Haptics.success();
      _setStatus('Backup restored${photos > 0 ? ' ($photos photos)' : ''}.');
    });
  }

  Future<void> _deleteSnapshot(CloudSnapshot snapshot) async {
    final confirmed = await confirmAction(
      context,
      title: 'Delete this snapshot?',
      message:
          'The ${_snapshotDate(snapshot)} snapshot is removed from the server. '
          'Other snapshots and this phone are untouched.',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    await _run(() async {
      final service = CloudBackupService(config: defaultCloudBackupConfig);
      try {
        await service.deleteSnapshot(snapshot.id);
      } finally {
        service.close();
      }
      await _reloadSnapshots();
      _setStatus('Snapshot deleted.');
    });
  }

  String _snapshotDate(CloudSnapshot snapshot) {
    final at = snapshot.createdAt.toLocal();
    String two(int value) => value.toString().padLeft(2, '0');
    return '${at.day}/${at.month}/${at.year} ${two(at.hour)}:${two(at.minute)}';
  }

  Future<void> _setAutoHours(int hours) async {
    if (hours == _autoHours) return;
    Haptics.tap();
    setState(() => _autoHours = hours);
    await ref.read(repositoryProvider).setCloudBackupAutoHours(hours);
  }

  String get _lastLabel {
    final at = _lastAt;
    if (at == null) return 'Never backed up from this phone';
    final diff = DateTime.now().difference(at);
    if (diff.inMinutes < 1) return 'Last backup just now';
    if (diff.inHours < 1) return 'Last backup ${diff.inMinutes} min ago';
    if (diff.inDays < 1) return 'Last backup ${diff.inHours} h ago';
    return 'Last backup ${diff.inDays} d ago';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final tokens = theme.extension<OverloadTokens>();
    final host = Uri.parse(defaultCloudBackupConfig.url).host;
    Widget actionButton({
      required IconData icon,
      required String label,
      required VoidCallback? onPressed,
    }) {
      return ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44),
        child: OutlinedButton.icon(
          onPressed: onPressed,
          icon: Icon(icon, size: 16),
          label: Text(label),
        ),
      );
    }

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
                    PhosphorIconsRegular.tray,
                    size: 20,
                    color: scheme.primary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Cloud backup',
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(PhosphorIconsRegular.x),
                  ),
                ],
              ),
              Text(
                'Encrypted snapshots and photos on your Supabase project. '
                'The server, key and passphrase are built into this build - '
                'nothing to configure.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: tokens?.well ?? scheme.surfaceContainerLowest,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: scheme.outlineVariant),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      host,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: scheme.onSurface,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      _loading ? 'Checking…' : _lastLabel,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    if (_lastError != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        'Last automatic backup failed: $_lastError',
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: tokens?.warning ?? scheme.error,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'Automatic backup',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.8,
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  for (final option in const [
                    (0, 'Off'),
                    (24, 'Daily'),
                    (168, 'Weekly'),
                  ])
                    ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 44),
                      child: ChoiceChip(
                        label: Text(option.$2),
                        selected: _autoHours == option.$1,
                        onSelected: (_) => _setAutoHours(option.$1),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  actionButton(
                    icon: PhosphorIconsRegular.eye,
                    label: 'Verify latest',
                    onPressed: _busy ? null : _verify,
                  ),
                  actionButton(
                    icon: PhosphorIconsRegular.arrowDown,
                    label: 'Restore latest',
                    onPressed: _busy ? null : _restore,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              EngageButton(
                label: 'Back up now',
                icon: PhosphorIconsRegular.arrowUp,
                busy: _busy,
                onPressed: _busy ? null : _upload,
              ),
              if (_status != null) ...[
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: _statusError
                        ? scheme.errorContainer
                        : (tokens?.mintDim ?? scheme.secondaryContainer),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        _statusError
                            ? PhosphorIconsRegular.warningCircle
                            : PhosphorIconsRegular.checkCircle,
                        size: 16,
                        color: _statusError
                            ? scheme.onErrorContainer
                            : scheme.onSecondaryContainer,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _status!,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: _statusError
                                ? scheme.onErrorContainer
                                : scheme.onSecondaryContainer,
                            fontWeight: FontWeight.w600,
                            height: 1.35,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              if (_snapshots.isNotEmpty) ...[
                const SizedBox(height: 16),
                Text(
                  'Recent snapshots',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.8,
                  ),
                ),
                const SizedBox(height: 6),
                for (final snapshot in _snapshots)
                  _SnapshotRow(
                    date: _snapshotDate(snapshot),
                    detail:
                        'v${snapshot.schemaVersion} · '
                        '${(snapshot.payloadChars / 1024).toStringAsFixed(1)} KB',
                    busy: _busy,
                    onRestore: () => _restore(snapshotId: snapshot.id),
                    onDelete: () => _deleteSnapshot(snapshot),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// One row of the recent-snapshot list: date, size and per-row actions.
class _SnapshotRow extends StatelessWidget {
  const _SnapshotRow({
    required this.date,
    required this.detail,
    required this.busy,
    required this.onRestore,
    required this.onDelete,
  });

  final String date;
  final String detail;
  final bool busy;
  final VoidCallback onRestore;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final tokens = theme.extension<OverloadTokens>();
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
      decoration: BoxDecoration(
        color: tokens?.well ?? scheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  date,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: scheme.onSurface,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  detail,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Restore this snapshot',
            visualDensity: VisualDensity.compact,
            constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
            onPressed: busy ? null : onRestore,
            icon: const Icon(PhosphorIconsRegular.arrowCounterClockwise),
          ),
          IconButton(
            tooltip: 'Delete this snapshot',
            visualDensity: VisualDensity.compact,
            constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
            onPressed: busy ? null : onDelete,
            icon: const Icon(PhosphorIconsRegular.trash),
          ),
        ],
      ),
    );
  }
}
