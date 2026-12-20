import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:overload/data/database.dart';
import 'package:overload/data/repository.dart';
import 'package:overload/domain/models.dart';
import 'package:overload/state/providers.dart';
import 'package:overload/ui/exercise_editor_screen.dart';

void main() {
  testWidgets('changing equipment clears the carried starting weight', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final repo = GymRepository(db);
    final id = await db
        .into(db.exercises)
        .insert(
          ExercisesCompanion.insert(
            name: 'Barbell Row',
            equipment: 'barbell',
            repMin: const Value(8),
            repMax: const Value(12),
            startingWeight: const Value(30.0),
          ),
        );
    final exercise = (await repo.getExercise(id))!;

    await tester.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db)],
        child: MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: child!,
          ),
          home: ExerciseEditorScreen(exercise: exercise),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('30'), findsOneWidget);

    await tester.tap(find.byType(DropdownButtonFormField<EquipmentType>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dumbbell').last);
    await tester.pumpAndSettle();

    // A barbell plate total must never seed a per-hand dumbbell load.
    expect(find.text('30'), findsNothing);
    expect(
      find.textContaining('Leave blank to enter it during your first workout'),
      findsOneWidget,
    );
  });

  testWidgets('dumbbell starting weight below the lightest pair is rejected', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db)],
        child: MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: child!,
          ),
          home: const ExerciseEditorScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final nameField = find.byWidgetPredicate(
      (widget) =>
          widget is TextField &&
          widget.decoration?.labelText == 'Exercise name',
    );
    await tester.enterText(nameField, 'Test Curl');
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownButtonFormField<EquipmentType>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dumbbell').last);
    await tester.pumpAndSettle();

    final weightField = find.byWidgetPredicate(
      (widget) =>
          widget is TextField &&
          widget.decoration?.labelText == 'Per hand (kg)',
    );
    await tester.enterText(weightField, '1');
    await tester.pump();
    await tester.tap(find.text('Create exercise'));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView), const Offset(0, -800));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Enter at least your lightest pair'),
      findsOneWidget,
    );
  });
}
