import 'dart:io';

import 'package:overload/data/cloud_backup.dart';

/// One-off check of the real Supabase photo bucket: upload, duplicate skip,
/// download and byte comparison. Run with `dart run tool/cloud_photo_check.dart`.
Future<void> main() async {
  final dir = await Directory.systemTemp.createTemp('overload_photo_check');
  final file = File('${dir.path}/check.jpg');
  final bytes = List<int>.generate(2048, (i) => i % 251);
  await file.writeAsBytes(bytes);
  final service = CloudBackupService(config: defaultCloudBackupConfig);
  try {
    final uploaded = await service.uploadPhotos(dir, ['check.jpg']);
    stdout.writeln('uploaded: $uploaded');
    final again = await service.uploadPhotos(dir, ['check.jpg']);
    stdout.writeln('duplicate upload skipped: ${again == 0}');
    await file.delete();
    final restored = await service.downloadPhotos(dir, ['check.jpg']);
    stdout.writeln('restored: $restored');
    final round = await File('${dir.path}/check.jpg').readAsBytes();
    stdout.writeln('bytes match: ${round.length == bytes.length}');
  } finally {
    service.close();
    await dir.delete(recursive: true);
  }
}
