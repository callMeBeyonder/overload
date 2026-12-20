import 'package:flutter/foundation.dart';

import 'backup.dart';
import 'cloud_backup.dart';
import 'database.dart';
import 'repository.dart';

/// Uploads an encrypted snapshot when the automatic interval has elapsed.
///
/// Called on app start and after finishing a workout. Never throws: an
/// automatic backup must not disturb the app, but a failure is remembered so
/// Settings can show it (and the next launch retries, since the last-success
/// timestamp is only written on success).
Future<bool> runAutoCloudBackup(
  AppDatabase db,
  GymRepository repository,
) async {
  try {
    final hours = await repository.getCloudBackupAutoHours();
    if (hours <= 0) return false;
    final last = await repository.getCloudBackupLastAt();
    if (last != null &&
        DateTime.now().difference(last) < Duration(hours: hours)) {
      return false;
    }
    final json = await buildBackupJson(db);
    final service = CloudBackupService(config: defaultCloudBackupConfig);
    try {
      await service.upload(json, schemaVersion: db.schemaVersion);
      // Photos are best effort: the database snapshot is the critical part.
      try {
        final directory = await repository.progressPhotosDirectory;
        final photos = await db.select(db.progressPhotos).get();
        if (photos.isNotEmpty) {
          await service.uploadPhotos(
            directory,
            photos.map((photo) => photo.fileName),
          );
        }
      } catch (_) {
        // Ignored: the snapshot itself already succeeded.
      }
    } finally {
      service.close();
    }
    await repository.setCloudBackupLastAt(DateTime.now());
    await repository.setCloudBackupLastError(null);
    return true;
  } catch (error) {
    await repository.setCloudBackupLastError('$error');
    if (kDebugMode) debugPrint('Auto cloud backup skipped: $error');
    return false;
  }
}
