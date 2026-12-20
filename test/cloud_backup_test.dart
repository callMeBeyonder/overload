import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:overload/data/cloud_backup.dart';

const _config = CloudBackupConfig(
  url: 'https://example.supabase.co/',
  anonKey: 'anon',
  passphrase: 'secret passphrase',
);

void main() {
  test('encrypt/decrypt round trip compresses the payload', () async {
    const payload = '{"app":"overload","tables":{"exercises":[]}}';
    final envelope = await encryptBackupPayload(
      'correct horse battery staple',
      payload,
      iterations: 500,
    );
    final decoded = jsonDecode(envelope) as Map<String, dynamic>;
    expect(decoded['v'], 2);
    expect(decoded['compression'], 'gzip');
    expect(envelope, isNot(contains('exercises')));
    final clear = await decryptBackupPayload(
      'correct horse battery staple',
      envelope,
    );
    expect(clear, payload);
  });

  test('wrong passphrase fails cleanly', () async {
    final envelope = await encryptBackupPayload(
      'right passphrase',
      'data',
      iterations: 500,
    );
    await expectLater(
      decryptBackupPayload('wrong passphrase', envelope),
      throwsA(isA<CloudBackupException>()),
    );
  });

  test('inspectBackup reports snapshot metadata', () {
    final info = inspectBackup(
      jsonEncode({
        'app': 'overload',
        'schemaVersion': 14,
        'exportedAt': '2026-12-20T09:38:41.000Z',
        'tables': {
          'workout_sessions': [1, 2, 3],
          'routines': [1],
          'exercises': [1, 2],
          'set_logs': [1, 2, 3, 4],
        },
      }),
    );
    expect(info.schemaVersion, 14);
    expect(info.sessions, 3);
    expect(info.routines, 1);
    expect(info.exercises, 2);
    expect(info.setLogs, 4);
  });

  test('upload and download through the REST client', () async {
    String? stored;
    final client = MockClient((request) async {
      expect(request.headers['apikey'], 'anon');
      if (request.method == 'POST') {
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        expect(body['schema_version'], 14);
        stored = body['payload'] as String;
        return http.Response('', 201);
      }
      if (request.method == 'DELETE') return http.Response('', 204);
      if (request.method == 'GET') {
        return http.Response(
          jsonEncode([
            {'payload': stored},
          ]),
          200,
        );
      }
      return http.Response('not found', 404);
    });
    final service = CloudBackupService(
      config: _config,
      client: client,
      kdfIterations: 300,
    );
    await service.upload('{"hello":"world"}', schemaVersion: 14);
    final restored = await service.downloadLatest();
    expect(restored, '{"hello":"world"}');
    service.close();
  });

  test('photos upload once and download back', () async {
    final dir = await Directory.systemTemp.createTemp('overload_photos');
    addTearDown(() => dir.delete(recursive: true));
    await File('${dir.path}/photo1.jpg').writeAsBytes([1, 2, 3, 4, 5]);
    final stored = <String, String>{};
    final client = MockClient((request) async {
      final path = request.url.path;
      if (request.method == 'HEAD') {
        return http.Response('', stored.containsKey(path) ? 200 : 404);
      }
      if (request.method == 'PUT') {
        stored[path] = request.body;
        return http.Response('', 200);
      }
      if (request.method == 'GET') {
        final value = stored[path];
        return value == null
            ? http.Response('', 404)
            : http.Response(value, 200);
      }
      return http.Response('', 404);
    });
    final service = CloudBackupService(
      config: _config,
      client: client,
      kdfIterations: 300,
    );
    expect(await service.uploadPhotos(dir, ['photo1.jpg', 'missing.jpg']), 1);
    // Already stored: a second run is a no-op.
    expect(await service.uploadPhotos(dir, ['photo1.jpg']), 0);
    await File('${dir.path}/photo1.jpg').delete();
    expect(await service.downloadPhotos(dir, ['photo1.jpg']), 1);
    expect(await File('${dir.path}/photo1.jpg').readAsBytes(), [1, 2, 3, 4, 5]);
    service.close();
  });
}
