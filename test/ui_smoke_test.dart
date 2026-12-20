import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:overload/core/notification_service.dart';
import 'package:overload/core/theme.dart';
import 'package:overload/data/database.dart';
import 'package:overload/data/repository.dart';
import 'package:overload/state/providers.dart';
import 'package:overload/ui/home_shell.dart';
import 'package:overload/core/phosphor_icons.dart';

class _FakeNotificationService extends NotificationService {
  @override
  bool get isSupported => false;

  @override
  Future<bool> requestPermission() async => false;

  @override
  Future<void> scheduleRestDone({
    required Duration duration,
    required String exerciseName,
  }) async {}

  @override
  Future<void> cancelRestDone() async {}
}

Finder _navLabel(String label) {
  return find.descendant(
    of: find.byType(NavigationBar),
    matching: find.text(label),
  );
}

void main() {
  testWidgets('every main tab renders cleanly on a 375dp phone', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    await GymRepository(db).initialize();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          notificationServiceProvider.overrideWithValue(
            _FakeNotificationService(),
          ),
        ],
        child: MaterialApp(theme: AppTheme.light(), home: const HomeShell()),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text("Today's training"), findsOneWidget);
    expect(find.text('Last 7 days'), findsOneWidget);

    // The Settings destination used to be a "more" glyph. It should be a gear.
    expect(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.byIcon(PhosphorIconsRegular.gear),
      ),
      findsOneWidget,
    );

    await tester.tap(_navLabel('Routines'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    // Routine play controls must meet the 44dp touch minimum.
    final playControl = find.byTooltip('Start Full Body A');
    expect(playControl, findsOneWidget);
    final playSize = tester.getSize(playControl);
    expect(playSize.width, greaterThanOrEqualTo(44));
    expect(playSize.height, greaterThanOrEqualTo(44));

    for (final tab in ['Progress', 'Settings']) {
      await tester.tap(_navLabel(tab));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }

    // History lives behind the Progress tab's segment now.
    await tester.tap(_navLabel('Progress'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('History'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('main tabs survive 1.3x system text', (tester) async {
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    await GymRepository(db).initialize();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          notificationServiceProvider.overrideWithValue(
            _FakeNotificationService(),
          ),
        ],
        child: MaterialApp(theme: AppTheme.light(), home: const HomeShell()),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    for (final tab in ['Routines', 'Progress', 'Settings']) {
      await tester.tap(_navLabel(tab));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }

    // History lives behind the Progress tab's segment now.
    await tester.tap(_navLabel('Progress'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('History'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('main tabs survive 2.0x text on a 360dp phone', (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    await GymRepository(db).initialize();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          notificationServiceProvider.overrideWithValue(
            _FakeNotificationService(),
          ),
        ],
        child: MaterialApp(theme: AppTheme.light(), home: const HomeShell()),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    for (final tab in ['Routines', 'Progress', 'Settings', 'Today']) {
      await tester.tap(_navLabel(tab));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: tab);
    }
  });
}
