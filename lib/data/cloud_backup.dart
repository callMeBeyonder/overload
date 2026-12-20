import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:math';

import 'package:cryptography/cryptography.dart';
import 'package:http/http.dart' as http;

import 'cloud_defaults.dart';

/// The personal deployment defaults (see cloud_defaults.dart).
CloudBackupConfig get defaultCloudBackupConfig => const CloudBackupConfig(
  url: kCloudBackupUrl,
  anonKey: kCloudBackupAnonKey,
  passphrase: kCloudBackupPassphrase,
);

/// Connection and encryption settings for the personal Supabase backup.
///
/// There is deliberately no sign-in: the app is single-user. The passphrase
/// is the recovery secret - it is what lets a fresh install decrypt the
/// uploaded snapshot, so the user must remember it (or keep it in a password
/// manager). Only the ciphertext ever reaches the server.
class CloudBackupConfig {
  const CloudBackupConfig({
    required this.url,
    required this.anonKey,
    required this.passphrase,
  });

  final String url;
  final String anonKey;
  final String passphrase;

  bool get isComplete =>
      url.trim().isNotEmpty &&
      anonKey.trim().isNotEmpty &&
      passphrase.isNotEmpty;
}

class CloudBackupException implements Exception {
  const CloudBackupException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// What a downloaded snapshot contains, shown before restoring it.
class CloudBackupInfo {
  const CloudBackupInfo({
    required this.exportedAt,
    required this.schemaVersion,
    required this.sessions,
    required this.routines,
    required this.exercises,
    required this.setLogs,
    required this.payloadChars,
  });

  final DateTime? exportedAt;
  final int? schemaVersion;
  final int sessions;
  final int routines;
  final int exercises;
  final int setLogs;
  final int payloadChars;
}

/// One uploaded snapshot's metadata (the payload itself stays encrypted).
class CloudSnapshot {
  const CloudSnapshot({
    required this.id,
    required this.createdAt,
    required this.schemaVersion,
    required this.payloadChars,
  });

  final int id;
  final DateTime createdAt;
  final int schemaVersion;
  final int payloadChars;
}

/// Default PBKDF2 work factor. Tests lower it via the optional parameter.
const int kBackupKdfIterations = 60000;

const String _table = 'backups';
const String _photoBucket = 'overload-photos';

// ---------------------------------------------------------------------------
// Encryption envelope
// ---------------------------------------------------------------------------

/// Top-level isolate entries. Keeping the closures in tiny scopes guarantees
/// nothing unsendable (a database handle, an http client) rides along.
Future<String> _encryptOffThread(
  String passphrase,
  String plaintext,
  int iterations,
) => Isolate.run(() => _encryptEnvelope(passphrase, plaintext, iterations));

Future<String> _decryptOffThread(String passphrase, String envelope) =>
    Isolate.run(() => _decryptEnvelope(passphrase, envelope));

Future<CloudBackupInfo> _inspectOffThread(String json) =>
    Isolate.run(() => inspectBackup(json));

Future<String> _encryptEnvelope(
  String passphrase,
  String plaintext,
  int iterations,
) async {
  final random = Random.secure();
  final salt = List<int>.generate(16, (_) => random.nextInt(256));
  final key = await _deriveKey(passphrase, salt, iterations);
  // Training history is highly repetitive JSON; gzip shrinks a snapshot by
  // roughly 10x before it is encrypted.
  final compressed = gzip.encode(utf8.encode(plaintext));
  final box = await AesGcm.with256bits().encrypt(compressed, secretKey: key);
  return jsonEncode({
    'v': 2,
    'kdf': 'pbkdf2-sha256',
    'compression': 'gzip',
    'iterations': iterations,
    'salt': base64Encode(salt),
    'nonce': base64Encode(box.nonce),
    'cipher': base64Encode(box.cipherText),
    'mac': base64Encode(box.mac.bytes),
  });
}

Future<String> _decryptEnvelope(String passphrase, String envelope) async {
  final Object? decoded;
  try {
    decoded = jsonDecode(envelope);
  } on FormatException {
    throw const CloudBackupException('The cloud backup is not valid JSON.');
  }
  if (decoded is! Map<String, dynamic>) {
    throw const CloudBackupException('Unsupported cloud backup format.');
  }
  final map = decoded;
  final version = map['v'];
  if (version != 1 && version != 2) {
    throw const CloudBackupException('Unsupported cloud backup format.');
  }
  List<int> bytes(String key) => base64Decode(map[key] as String);
  final iterations = (map['iterations'] as num?)?.toInt();
  if (iterations == null || iterations <= 0) {
    throw const CloudBackupException('The cloud backup has no key settings.');
  }
  final key = await _deriveKey(passphrase, bytes('salt'), iterations);
  try {
    final clear = await AesGcm.with256bits().decrypt(
      SecretBox(bytes('cipher'), nonce: bytes('nonce'), mac: Mac(bytes('mac'))),
      secretKey: key,
    );
    // v1 envelopes stored raw UTF-8; v2 gzips first.
    final raw = map['compression'] == 'gzip' ? gzip.decode(clear) : clear;
    return utf8.decode(raw);
  } on SecretBoxAuthenticationError {
    throw const CloudBackupException('Wrong passphrase for this cloud backup.');
  }
}

Future<SecretKey> _deriveKey(
  String passphrase,
  List<int> salt,
  int iterations,
) {
  return Pbkdf2(
    macAlgorithm: Hmac.sha256(),
    iterations: iterations,
    bits: 256,
  ).deriveKeyFromPassword(password: passphrase, nonce: salt);
}

/// Encrypts a backup document with [passphrase] (gzip + PBKDF2 + AES-GCM) and
/// returns the JSON envelope that is safe to upload.
Future<String> encryptBackupPayload(
  String passphrase,
  String plaintext, {
  int iterations = kBackupKdfIterations,
}) {
  if (passphrase.isEmpty) {
    throw const CloudBackupException('Enter a backup passphrase first.');
  }
  return _encryptOffThread(passphrase, plaintext, iterations);
}

/// Decrypts an envelope produced by [encryptBackupPayload].
Future<String> decryptBackupPayload(String passphrase, String envelope) {
  if (passphrase.isEmpty) {
    throw const CloudBackupException('Enter your backup passphrase first.');
  }
  return _decryptOffThread(passphrase, envelope);
}

/// Reads a decrypted snapshot's metadata without touching local data.
CloudBackupInfo inspectBackup(String json) {
  final Object? decoded;
  try {
    decoded = jsonDecode(json);
  } on FormatException {
    throw const CloudBackupException('The backup is not valid JSON.');
  }
  if (decoded is! Map<String, dynamic> || decoded['app'] != 'overload') {
    throw const CloudBackupException(
      'This does not look like an Overload backup.',
    );
  }
  final tables = decoded['tables'];
  int count(String name) {
    if (tables is! Map) return 0;
    final rows = tables[name];
    return rows is List ? rows.length : 0;
  }

  return CloudBackupInfo(
    exportedAt: DateTime.tryParse(decoded['exportedAt'] as String? ?? ''),
    schemaVersion: (decoded['schemaVersion'] as num?)?.toInt(),
    sessions: count('workout_sessions'),
    routines: count('routines'),
    exercises: count('exercises'),
    setLogs: count('set_logs'),
    payloadChars: json.length,
  );
}

/// [inspectBackup] on a worker isolate (snapshots can be several MB).
Future<CloudBackupInfo> inspectBackupOffThread(String json) =>
    _inspectOffThread(json);

// ---------------------------------------------------------------------------
// Supabase REST client
// ---------------------------------------------------------------------------

/// Minimal Supabase REST client for the personal backup table and photo
/// bucket.
///
/// The table is `backups(payload text, schema_version int, created_at
/// timestamptz default now())`. Because the payload is encrypted client-side,
/// the row-level-security policies may stay permissive for the anon key; the
/// passphrase is the only thing that can read the data back.
class CloudBackupService {
  CloudBackupService({
    required this.config,
    http.Client? client,
    this.kdfIterations = kBackupKdfIterations,
  }) : _client = client ?? http.Client();

  final CloudBackupConfig config;
  final http.Client _client;

  /// PBKDF2 work factor for uploads; tests lower it.
  final int kdfIterations;

  static const Duration _timeout = Duration(seconds: 20);

  Map<String, String> get _headers => {
    'apikey': config.anonKey,
    'Authorization': 'Bearer ${config.anonKey}',
    'Content-Type': 'application/json',
  };

  String get _baseUrl => config.url.trim().replaceAll(RegExp(r'/+$'), '');

  Uri _endpoint([String query = '']) =>
      Uri.parse('$_baseUrl/rest/v1/$_table$query');

  Uri _photoEndpoint(String path) =>
      Uri.parse('$_baseUrl/storage/v1/object/$_photoBucket/$path');

  /// One attempt with a hard timeout and a readable failure.
  Future<http.Response> _send(Future<http.Response> Function() request) async {
    try {
      return await request().timeout(_timeout);
    } on TimeoutException {
      throw const CloudBackupException(
        'The backup server took too long to answer.',
      );
    } catch (error) {
      throw CloudBackupException('Could not reach the backup server: $error');
    }
  }

  /// Reads retry with a short backoff; writes do not (a retried upload could
  /// duplicate rows).
  Future<http.Response> _getWithRetry(Uri uri) async {
    Object? lastError;
    for (var attempt = 0; attempt < 3; attempt++) {
      try {
        return await _client.get(uri, headers: _headers).timeout(_timeout);
      } catch (error) {
        lastError = error;
        if (attempt < 2) {
          await Future<void>.delayed(
            Duration(milliseconds: 400 * (attempt + 1)),
          );
        }
      }
    }
    throw CloudBackupException('Could not reach the backup server: $lastError');
  }

  /// Encrypts [backupJson] and uploads it as the newest snapshot. Old rows
  /// (older than 30 days) are pruned best-effort so the table stays small.
  Future<void> upload(String backupJson, {required int schemaVersion}) async {
    if (!config.isComplete) {
      throw const CloudBackupException('Cloud backup is not configured yet.');
    }
    final envelope = await encryptBackupPayload(
      config.passphrase,
      backupJson,
      iterations: kdfIterations,
    );
    final response = await _send(
      () => _client.post(
        _endpoint(),
        headers: {..._headers, 'Prefer': 'return=minimal'},
        body: jsonEncode({
          'schema_version': schemaVersion,
          'payload': envelope,
        }),
      ),
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw CloudBackupException(
        'Upload failed (${response.statusCode}): ${response.body}',
      );
    }
    final cutoff = DateTime.now()
        .toUtc()
        .subtract(const Duration(days: 30))
        .toIso8601String();
    try {
      await _client
          .delete(
            _endpoint('?created_at=lt.$cutoff'),
            headers: {..._headers, 'Prefer': 'return=minimal'},
          )
          .timeout(_timeout);
    } catch (_) {
      // Pruning is optional; the upload already succeeded.
    }
  }

  /// Downloads and decrypts the newest snapshot, or null when none exists.
  Future<String?> downloadLatest() => _download(null);

  /// Metadata for the newest [limit] snapshots, newest first.
  Future<List<CloudSnapshot>> listSnapshots({int limit = 20}) async {
    if (!config.isComplete) {
      throw const CloudBackupException('Cloud backup is not configured yet.');
    }
    final response = await _getWithRetry(
      _endpoint(
        '?select=id,created_at,schema_version,payload&order=created_at.desc'
        '&limit=$limit',
      ),
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw CloudBackupException(
        'Could not list backups (${response.statusCode}): ${response.body}',
      );
    }
    final decoded = jsonDecode(response.body);
    if (decoded is! List) return const [];
    return [
      for (final row in decoded)
        if (row is Map)
          CloudSnapshot(
            id: (row['id'] as num?)?.toInt() ?? 0,
            createdAt:
                DateTime.tryParse(row['created_at'] as String? ?? '') ??
                DateTime.fromMillisecondsSinceEpoch(0),
            schemaVersion: (row['schema_version'] as num?)?.toInt() ?? 0,
            payloadChars: (row['payload'] as String?)?.length ?? 0,
          ),
    ];
  }

  /// Downloads and decrypts one specific snapshot.
  Future<String?> downloadById(int id) => _download('&id=eq.$id');

  Future<String?> _download(String? extraFilter) async {
    if (!config.isComplete) {
      throw const CloudBackupException('Cloud backup is not configured yet.');
    }
    final response = await _getWithRetry(
      _endpoint(
        '?select=payload&order=created_at.desc&limit=1'
        '${extraFilter ?? ''}',
      ),
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw CloudBackupException(
        'Download failed (${response.statusCode}): ${response.body}',
      );
    }
    final decoded = jsonDecode(response.body);
    if (decoded is! List || decoded.isEmpty) return null;
    final row = decoded.first;
    if (row is! Map || row['payload'] is! String) return null;
    return decryptBackupPayload(config.passphrase, row['payload'] as String);
  }

  /// Deletes one snapshot by id.
  Future<void> deleteSnapshot(int id) async {
    final response = await _send(
      () => _client.delete(
        _endpoint('?id=eq.$id'),
        headers: {..._headers, 'Prefer': 'return=minimal'},
      ),
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw CloudBackupException(
        'Delete failed (${response.statusCode}): ${response.body}',
      );
    }
  }

  /// Cheap reachability check used by the settings sheet.
  Future<void> ping() async {
    final response = await _getWithRetry(_endpoint('?select=id&limit=1'));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw CloudBackupException(
        'Server answered ${response.statusCode}: ${response.body}',
      );
    }
  }

  /// `true` when a photo object already exists in storage.
  Future<bool> _photoExists(String path) async {
    try {
      final response = await _client
          .head(_photoEndpoint(path), headers: _headers)
          .timeout(_timeout);
      return response.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  /// Encrypts and uploads the given photo files. Returns how many were sent;
  /// files already stored (or missing locally) are skipped.
  Future<int> uploadPhotos(Directory directory, Iterable<String> names) async {
    var uploaded = 0;
    for (final name in names) {
      final file = File('${directory.path}/$name');
      if (!await file.exists()) continue;
      final path = 'photos/$name';
      if (await _photoExists(path)) continue;
      final envelope = await encryptBackupPayload(
        config.passphrase,
        base64Encode(await file.readAsBytes()),
        iterations: kdfIterations,
      );
      final response = await _send(
        () => _client.put(
          _photoEndpoint(path),
          headers: {..._headers, 'x-upsert': 'false'},
          body: utf8.encode(envelope),
        ),
      );
      if (response.statusCode >= 200 && response.statusCode < 300) {
        uploaded++;
      }
    }
    return uploaded;
  }

  /// Downloads and decrypts photos that are missing locally. Returns how many
  /// were written.
  Future<int> downloadPhotos(
    Directory directory,
    Iterable<String> names,
  ) async {
    var restored = 0;
    for (final name in names) {
      final file = File('${directory.path}/$name');
      if (await file.exists()) continue;
      final response = await _send(
        () => _client.get(_photoEndpoint('photos/$name'), headers: _headers),
      );
      if (response.statusCode == 404) continue;
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw CloudBackupException(
          'Photo download failed (${response.statusCode}).',
        );
      }
      final clear = await decryptBackupPayload(
        config.passphrase,
        utf8.decode(response.bodyBytes),
      );
      await file.writeAsBytes(base64Decode(clear));
      restored++;
    }
    return restored;
  }

  void close() => _client.close();
}
