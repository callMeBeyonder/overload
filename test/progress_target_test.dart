import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:overload/core/theme.dart';
import 'package:overload/data/database.dart';
import 'package:overload/data/repository.dart';
import 'package:overload/domain/training_block.dart';
import 'package:overload/state/providers.dart';
import 'package:overload/ui/progress_screen.dart';

void main() {
  testWidgets('Progress shows the effective planned-deload prescription', (
    tester,
  ) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final repo = GymRepository(db);
    final exerciseId = await db
        .into(db.exercises)
        .insert(
          ExercisesCompanion.insert(
            name: 'Test Bench Press',
            equipment: 'barbell',
            repMin: const Value(6),
            repMax: const Value(10),
            startingWeight: const Value(30),
          ),
        );
    await db
        .into(db.exerciseProgressRows)
        .insert(
          ExerciseProgressRowsCompanion.insert(
            exerciseId: Value(exerciseId),
            nextWeight: const Value(30),
            nextRepsJson: const Value('[10,10,10]'),
            nextRirJson: const Value('[2,2,2]'),
            updatedAt: DateTime.now(),
          ),
        );
    final exercise = (await repo.getExercise(exerciseId))!;
    const block = BlockContext(
      blockId: 1,
      week: 6,
      lengthWeeks: 6,
      deloadWeek: 6,
      targetRir: 4,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          trackedExercisesProvider.overrideWith((ref) async => [exercise]),
          activeBlockProvider.overrideWith((ref) async => block),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          home: ProgressScreen(initialExerciseId: exerciseId),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Planned deload this week'), findsOneWidget);
    // Uniform per-set targets now collapse into one summary row instead
    // of repeating "6 reps" once per set.
    expect(find.textContaining('6 reps @ 4 RIR'), findsOneWidget);
    expect(find.text('10 reps'), findsNothing);
  });
}
