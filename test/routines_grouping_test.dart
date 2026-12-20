import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:overload/core/theme.dart';
import 'package:overload/data/database.dart';
import 'package:overload/data/repository.dart';
import 'package:overload/state/providers.dart';
import 'package:overload/ui/routines_screen.dart';
import 'package:overload/ui/widgets/program_groups.dart';
import 'package:overload/core/phosphor_icons.dart';

void main() {
  test('groupRoutines splits personal routines from JN programs', () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final repo = GymRepository(db);
    await repo.initialize();

    final grouped = groupRoutines(await repo.getRoutines());
    expect(grouped.personal.map((r) => r.name), [
      'Full Body A',
      'Full Body B',
      'Full Body C',
      'Session P — Push',
      'Session Q — Pull, Delts & Arms',
    ]);
    expect(grouped.programs.map((p) => p.name), [
      'JN Fundamentals',
      'JN Essentials',
      'JN Upper/Lower',
      'JN Full Body 4x',
      'JN Min-Max',
      'FF Full Body',
      'FF Push/Pull/Legs',
    ]);
    expect(grouped.programs.map((p) => p.days.length), [3, 3, 6, 4, 5, 4, 6]);
    expect(grouped.programs.first.code, 'JN·F');
    expect(grouped.programs.last.code, 'FF·PPL');
    expect(grouped.programs.last.displayName, 'Push/Pull/Legs');
    expect(programDayLabel(grouped.programs[2].days.first), 'Lower 1');
  });

  testWidgets('programs collapse into rows and open a day detail', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    await GymRepository(db).initialize();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db)],
        child: MaterialApp(
          theme: AppTheme.light(),
          home: const RoutinesScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    // The segment gates the panels: programs only render once selected
    // (previously they were always stacked below the routines list).
    expect(
      find.widgetWithText(SegmentedButton<String>, 'Programs'),
      findsOneWidget,
    );
    await tester.tap(find.widgetWithText(SegmentedButton<String>, 'Programs'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Upper/Lower'));
    await tester.pumpAndSettle();
    expect(find.text('6 days/wk · Size & Strength'), findsOneWidget);

    // Open the program: days listed, first day expanded by default.
    await tester.tap(find.text('Upper/Lower'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Lower 1'), findsOneWidget);
    expect(find.text('Upper 1'), findsOneWidget);
    expect(find.text('Barbell Back Squat'), findsOneWidget); // Lower 1 expanded

    // Expand Upper 1: its exercises appear with sets x reps.
    await tester.tap(find.text('Upper 1'));
    await tester.pumpAndSettle();
    expect(find.text('Pause Dumbbell Incline Press'), findsOneWidget);
    expect(find.text('3 × 6–10'), findsOneWidget);
    expect(
      find.widgetWithIcon(TextButton, PhosphorIconsRegular.pencilSimple),
      findsOneWidget,
    );
  });
}
