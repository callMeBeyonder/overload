import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:overload/data/database.dart';
import 'package:overload/data/repository.dart';
import 'package:overload/state/providers.dart';

void main() {
  test('concurrent settings mutations do not overwrite each other', () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final container = ProviderContainer(
      overrides: [databaseProvider.overrideWithValue(db)],
    );
    addTearDown(container.dispose);
    final sub = container.listen(settingsProvider, (_, _) {});
    addTearDown(sub.close);
    await container.read(settingsProvider.future);
    final controller = container.read(settingsProvider.notifier);

    await Future.wait([
      controller.setThemeMode(ThemeMode.light),
      controller.setNotificationsEnabled(false),
      controller.setDefaultRestSeconds(90),
    ]);

    final state = container.read(settingsProvider).value!;
    expect(state.themeMode, ThemeMode.light);
    expect(state.notificationsEnabled, isFalse);
    expect(state.defaultRestSeconds, 90);
    final repo = GymRepository(db);
    expect(await repo.getThemeMode(), 'light');
    expect(await repo.getNotificationsEnabled(), isFalse);
    expect(await repo.getDefaultRestSeconds(), 90);
  });
}
