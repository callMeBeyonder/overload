import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:overload/data/backup.dart';
import 'package:overload/data/database.dart';
import 'package:overload/data/repository.dart';

void main() {
  test('backup round-trips every table', () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    await GymRepository(db).initialize();

    final before = <String, int>{};
    for (final table in db.allTables) {
      final rows = await db
          .customSelect('SELECT COUNT(*) AS n FROM "${table.actualTableName}"')
          .getSingle();
      before[table.actualTableName] = rows.data['n'] as int;
    }
    expect(before['exercises'], greaterThan(0));
    expect(before['routines'], greaterThan(0));
    expect(before['routine_exercises'], greaterThan(0));

    final json = await buildBackupJson(db);
    final restored = await restoreBackupJson(db, json);
    expect(restored, before.values.fold<int>(0, (sum, n) => sum + n));

    for (final table in db.allTables) {
      final rows = await db
          .customSelect('SELECT COUNT(*) AS n FROM "${table.actualTableName}"')
          .getSingle();
      expect(
        rows.data['n'],
        before[table.actualTableName],
        reason: table.actualTableName,
      );
    }
  });

  test('invalid backup leaves existing data untouched', () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    await GymRepository(db).initialize();
    final countBefore = (await db.select(db.exercises).get()).length;

    await expectLater(
      restoreBackupJson(db, '{"app":"something-else"}'),
      throwsA(isA<BackupFormatException>()),
    );
    await expectLater(
      restoreBackupJson(db, 'not json at all'),
      throwsA(isA<BackupFormatException>()),
    );

    expect((await db.select(db.exercises).get()).length, countBefore);
  });

  test('refuses a backup from a newer schema', () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    await GymRepository(db).initialize();

    final json = await buildBackupJson(db);
    final decoded = jsonDecode(json) as Map<String, dynamic>;
    decoded['schemaVersion'] = db.schemaVersion + 1;

    await expectLater(
      restoreBackupJson(db, jsonEncode(decoded)),
      throwsA(isA<BackupFormatException>()),
    );
    // Existing data is untouched.
    expect((await db.select(db.exercises).get()), isNotEmpty);
  });
}
