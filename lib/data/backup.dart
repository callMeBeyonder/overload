import 'dart:convert';
import 'dart:isolate';

import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart' show kIsWeb;

import 'database.dart';

/// Top-level isolate entries: keeping the closures in tiny scopes ensures the
/// database connection (unsendable) is never captured into the message.
String _encodeBackupPayload(Map<String, Object?> payload) =>
    const JsonEncoder.withIndent('  ').convert(payload);

Object? _decodeBackupPayload(String source) => jsonDecode(source);

Future<String> _encodeOffThread(Map<String, Object?> payload) =>
    Isolate.run(() => _encodeBackupPayload(payload));

Future<Object?> _decodeOffThread(String source) =>
    Isolate.run(() => _decodeBackupPayload(source));

/// Thrown when pasted text is not a recognizable Overload backup.
class BackupFormatException implements Exception {
  const BackupFormatException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Builds a portable JSON snapshot of every table in the local database.
/// The app is local-first, so this is the user's complete training history,
/// routines, settings and equipment in one plain-text document.
Future<String> buildBackupJson(AppDatabase db) async {
  final tables = <String, List<Map<String, dynamic>>>{};
  for (final table in db.allTables) {
    final name = table.actualTableName;
    final rows = await db.customSelect('SELECT * FROM "$name"').get();
    tables[name] = [
      for (final row in rows) Map<String, dynamic>.from(row.data),
    ];
  }
  final payload = {
    'app': 'overload',
    'schemaVersion': db.schemaVersion,
    'exportedAt': DateTime.now().toUtc().toIso8601String(),
    'tables': tables,
  };
  // Pretty-printing several MB of JSON would block the UI isolate; encode it
  // on a worker isolate (the payload is plain JSON-compatible values).
  if (kIsWeb) return _encodeBackupPayload(payload);
  return _encodeOffThread(payload);
}

/// Replaces every table with the contents of a backup document.
///
/// The whole restore runs in one transaction, so an invalid document leaves
/// the existing data untouched. Columns the current schema does not know
/// (a backup from a newer build) are skipped instead of failing the import.
/// Returns the number of restored rows.
Future<int> restoreBackupJson(AppDatabase db, String source) async {
  final Object? decoded;
  try {
    // Decoding multi-MB JSON blocks the frame; parse it off the UI isolate.
    decoded = kIsWeb
        ? _decodeBackupPayload(source)
        : await _decodeOffThread(source);
  } on FormatException {
    throw const BackupFormatException('The text is not valid JSON.');
  }
  if (decoded is! Map<String, dynamic> || decoded['app'] != 'overload') {
    throw const BackupFormatException(
      'This does not look like an Overload backup.',
    );
  }
  final tables = decoded['tables'];
  if (tables is! Map<String, dynamic>) {
    throw const BackupFormatException('The backup contains no table data.');
  }
  final version = (decoded['schemaVersion'] as num?)?.toInt();
  if (version != null && version > db.schemaVersion) {
    throw BackupFormatException(
      'This backup was made by a newer Overload (schema v$version). '
      'Update the app before restoring it.',
    );
  }

  var restored = 0;
  await db.transaction(() async {
    // Children first, so foreign keys never dangle mid-restore.
    for (final table in db.allTables.toList().reversed) {
      await db.customStatement('DELETE FROM "${table.actualTableName}"');
    }
    // Parents first on the way back in.
    for (final table in db.allTables) {
      final rows = tables[table.actualTableName];
      if (rows is! List) continue;
      final columns = <String>{
        for (final column
            in await db
                .customSelect('PRAGMA table_info("${table.actualTableName}")')
                .get())
          column.data['name'] as String,
      };
      for (final row in rows) {
        if (row is! Map) continue;
        final values = <String, dynamic>{
          for (final entry in row.entries)
            if (columns.contains(entry.key)) entry.key as String: entry.value,
        };
        if (values.isEmpty) continue;
        final entries = values.entries.toList();
        final names = entries.map((entry) => '"${entry.key}"').join(', ');
        // SQLite has no bindable NULL here: inline it and only bind values.
        final slots = entries
            .map((entry) => entry.value == null ? 'NULL' : '?')
            .join(', ');
        await db.customInsert(
          'INSERT INTO "${table.actualTableName}" ($names) VALUES ($slots)',
          variables: [
            for (final entry in entries)
              if (entry.value != null) Variable<Object>(entry.value!),
          ],
        );
        restored++;
      }
    }
  });
  return restored;
}
