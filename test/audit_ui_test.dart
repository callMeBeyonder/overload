import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:overload/core/notification_service.dart';
import 'package:overload/data/database.dart';
import 'package:overload/data/repository.dart';
import 'package:overload/state/providers.dart';
import 'package:overload/ui/active_workout_screen.dart';

class _FakeNotifications extends NotificationService {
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

void main() {
  testWidgets(
    'warm-up ramp sets are viewable and working numbering is 1-based',
    (tester) async {
      tester.view.physicalSize = const Size(800, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final repo = GymRepository(db);
      final exerciseId = await db
          .into(db.exercises)
          .insert(
            ExercisesCompanion.insert(
              name: 'Barbell Back Squat',
              equipment: 'barbell',
              repMin: const Value(6),
              repMax: const Value(10),
              startingWeight: const Value(40.0),
            ),
          );
      final routineId = await db
          .into(db.routines)
          .insert(RoutinesCompanion.insert(name: 'Legs'));
      await db
          .into(db.routineExercises)
          .insert(
            RoutineExercisesCompanion.insert(
              routineId: routineId,
              exerciseId: exerciseId,
              sets: const Value(3),
              repMin: const Value(6),
              repMax: const Value(10),
              restSeconds: const Value(120),
              autoWarmups: const Value(true),
            ),
          );
      await repo.ensureActiveBlock(now: DateTime.now());
      final sessionId = await repo.startWorkout(routineId);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            databaseProvider.overrideWithValue(db),
            notificationServiceProvider.overrideWithValue(_FakeNotifications()),
          ],
          child: MaterialApp(
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(disableAnimations: true),
              child: child!,
            ),
            home: ActiveWorkoutScreen(sessionId: sessionId),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Set 1 of 3'), findsOneWidget);
      expect(find.textContaining('Set 4 of 3'), findsNothing);

      await tester.tap(find.byTooltip('Workout options'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Workout overview'));
      await tester.pumpAndSettle();
      expect(find.text('W'), findsWidgets);
      await tester.tap(find.text('W').first);
      await tester.pumpAndSettle();
      expect(find.textContaining('Warm-up'), findsWidgets);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    },
  );

  testWidgets('close button leaves cleanly when session failed to load', (
    tester,
  ) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          notificationServiceProvider.overrideWithValue(_FakeNotifications()),
        ],
        child: MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: child!,
          ),
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: TextButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) =>
                          const ActiveWorkoutScreen(sessionId: 9999),
                    ),
                  ),
                  child: const Text('Open missing'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open missing'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Leave workout'));
    await tester.pumpAndSettle();
    expect(find.text('Open missing'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
}
