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

void main() {
  testWidgets('logging a stronger set shows the live adjustment banner', (
    tester,
  ) async {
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
            name: 'Barbell Romanian Deadlift',
            equipment: 'barbell',
            repMin: const Value(6),
            repMax: const Value(10),
            startingWeight: const Value(40.0),
          ),
        );
    final routineId = await db
        .into(db.routines)
        .insert(RoutinesCompanion.insert(name: 'Full Body B'));
    await db
        .into(db.routineExercises)
        .insert(
          RoutineExercisesCompanion.insert(
            routineId: routineId,
            exerciseId: exerciseId,
            sets: const Value(3),
            repMin: const Value(6),
            repMax: const Value(10),
            restSeconds: const Value(150),
          ),
        );
    await repo.ensureActiveBlock(now: DateTime.now());
    final sessionId = await repo.startWorkout(routineId);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          notificationServiceProvider.overrideWithValue(
            _FakeNotificationService(),
          ),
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
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('Barbell Romanian Deadlift'), findsWidgets);
    expect(find.textContaining('40 × 8'), findsWidgets);

    final increaseReps = find.byTooltip('Increase Reps');
    expect(increaseReps, findsOneWidget);
    await tester.ensureVisible(increaseReps);
    await tester.tap(increaseReps);
    await tester.pump();
    await tester.tap(increaseReps);
    await tester.pump();

    await tester.tap(find.textContaining('Log set'));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      if (find.text('Set 2 raised to 9 reps').evaluate().isNotEmpty) break;
    }

    expect(find.text('Set 2 raised to 9 reps'), findsOneWidget);
    expect(find.textContaining('W1/6'), findsOneWidget);
    expect(
      find.textContaining(
        'One rep was added to set 2 without changing the load.',
      ),
      findsOneWidget,
    );

    var detail = await repo.getSessionDetail(sessionId);
    expect(detail.exercises.single.sets[0].actualReps, 10);
    expect(detail.exercises.single.sets[1].targetReps, 8);
    expect(detail.exercises.single.sets[1].originalTargetReps, 8);

    await tester.tap(find.text('Set 2 raised to 9 reps'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Use 40 × 9 for set 2'));
    await tester.pumpAndSettle();

    detail = await repo.getSessionDetail(sessionId);
    expect(detail.exercises.single.sets[1].targetReps, 9);
    expect(detail.exercises.single.sets[1].originalTargetReps, 8);
    // Accepting a suggestion must not fabricate performance for a set that
    // has not been logged yet.
    expect(detail.exercises.single.sets[1].actualReps, isNull);
    expect(detail.exercises.single.sets[1].actualRir, isNull);
    expect(detail.exercises.single.sets[1].actualWeight, isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('keeping the original adjustment fabricates no actuals', (
    tester,
  ) async {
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
            name: 'Barbell Romanian Deadlift',
            equipment: 'barbell',
            repMin: const Value(6),
            repMax: const Value(10),
            startingWeight: const Value(40.0),
          ),
        );
    final routineId = await db
        .into(db.routines)
        .insert(RoutinesCompanion.insert(name: 'Full Body B'));
    await db
        .into(db.routineExercises)
        .insert(
          RoutineExercisesCompanion.insert(
            routineId: routineId,
            exerciseId: exerciseId,
            sets: const Value(3),
            repMin: const Value(6),
            repMax: const Value(10),
            restSeconds: const Value(150),
          ),
        );
    await repo.ensureActiveBlock(now: DateTime.now());
    final sessionId = await repo.startWorkout(routineId);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          notificationServiceProvider.overrideWithValue(
            _FakeNotificationService(),
          ),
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
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    final increaseReps = find.byTooltip('Increase Reps');
    await tester.ensureVisible(increaseReps);
    await tester.tap(increaseReps);
    await tester.pump();
    await tester.tap(increaseReps);
    await tester.pump();
    await tester.tap(find.textContaining('Log set'));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      if (find.text('Set 2 raised to 9 reps').evaluate().isNotEmpty) break;
    }
    await tester.tap(find.text('Set 2 raised to 9 reps'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Keep the original'));
    await tester.pumpAndSettle();

    final detail = await repo.getSessionDetail(sessionId);
    expect(detail.exercises.single.sets[1].targetReps, 8);
    expect(detail.exercises.single.sets[1].actualReps, isNull);
    expect(detail.exercises.single.sets[1].actualRir, isNull);
    expect(detail.exercises.single.sets[1].actualWeight, isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('leaving a workout does not persist target values as actuals', (
    tester,
  ) async {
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
            name: 'Barbell Romanian Deadlift',
            equipment: 'barbell',
            repMin: const Value(6),
            repMax: const Value(10),
            startingWeight: const Value(40.0),
          ),
        );
    final routineId = await db
        .into(db.routines)
        .insert(RoutinesCompanion.insert(name: 'Full Body B'));
    await db
        .into(db.routineExercises)
        .insert(
          RoutineExercisesCompanion.insert(
            routineId: routineId,
            exerciseId: exerciseId,
            sets: const Value(3),
            repMin: const Value(6),
            repMax: const Value(10),
            restSeconds: const Value(150),
          ),
        );
    await repo.ensureActiveBlock(now: DateTime.now());
    final sessionId = await repo.startWorkout(routineId);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          notificationServiceProvider.overrideWithValue(
            _FakeNotificationService(),
          ),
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
                      builder: (_) => ActiveWorkoutScreen(sessionId: sessionId),
                    ),
                  ),
                  child: const Text('Open workout'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open workout'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Log set'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Start set 2 now'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Leave workout'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Leave'));
    await tester.pumpAndSettle();

    final detail = await repo.getSessionDetail(sessionId);
    expect(detail.exercises.single.sets[0].completed, isTrue);
    for (final set in detail.exercises.single.sets.skip(1)) {
      expect(set.completed, isFalse);
      expect(set.actualReps, isNull);
      expect(set.actualRir, isNull);
      expect(set.actualWeight, isNull);
    }
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
}
