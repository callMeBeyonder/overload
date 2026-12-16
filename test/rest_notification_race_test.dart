import 'dart:async';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:overload/core/notification_service.dart';
import 'package:overload/data/database.dart';
import 'package:overload/data/repository.dart';
import 'package:overload/state/providers.dart';
import 'package:overload/ui/active_workout_screen.dart';

class _DelayedPermissionNotifications extends NotificationService {
  final permission = Completer<bool>();
  final scheduled = <Duration>[];

  @override
  bool get isSupported => false;

  @override
  Future<bool> requestPermission() => permission.future;

  @override
  Future<void> scheduleRestDone({
    required Duration duration,
    required String exerciseName,
  }) async {
    scheduled.add(duration);
  }

  @override
  Future<void> cancelRestDone() async {}
}

void main() {
  testWidgets('skipping rest invalidates a pending notification schedule', (
    tester,
  ) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final repo = GymRepository(db);
    final exerciseId = await db
        .into(db.exercises)
        .insert(
          ExercisesCompanion.insert(
            name: 'Test Romanian Deadlift',
            equipment: 'barbell',
            repMin: const Value(6),
            repMax: const Value(10),
            restSeconds: const Value(60),
            startingWeight: const Value(40),
          ),
        );
    final routineId = await db
        .into(db.routines)
        .insert(RoutinesCompanion.insert(name: 'Test'));
    await db
        .into(db.routineExercises)
        .insert(
          RoutineExercisesCompanion.insert(
            routineId: routineId,
            exerciseId: exerciseId,
            sets: const Value(3),
            repMin: const Value(6),
            repMax: const Value(10),
            restSeconds: const Value(60),
          ),
        );
    await repo.ensureActiveBlock(now: DateTime.now());
    final sessionId = await repo.startWorkout(routineId);
    final notifications = _DelayedPermissionNotifications();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          notificationServiceProvider.overrideWithValue(notifications),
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

    await tester.tap(find.textContaining('Log set'));
    await tester.pump();
    await tester.tap(find.text('Start set 2 now'));
    await tester.pump();
    notifications.permission.complete(true);
    await tester.pumpAndSettle();

    expect(notifications.scheduled, isEmpty);
  });

  testWidgets('peeking during rest keeps the countdown visible in the dock', (
    tester,
  ) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final repo = GymRepository(db);
    final exerciseId = await db
        .into(db.exercises)
        .insert(
          ExercisesCompanion.insert(
            name: 'Test Romanian Deadlift',
            equipment: 'barbell',
            repMin: const Value(6),
            repMax: const Value(10),
            restSeconds: const Value(60),
            startingWeight: const Value(40),
          ),
        );
    final routineId = await db
        .into(db.routines)
        .insert(RoutinesCompanion.insert(name: 'Test'));
    await db
        .into(db.routineExercises)
        .insert(
          RoutineExercisesCompanion.insert(
            routineId: routineId,
            exerciseId: exerciseId,
            sets: const Value(3),
            repMin: const Value(6),
            repMax: const Value(10),
            restSeconds: const Value(60),
          ),
        );
    await repo.ensureActiveBlock(now: DateTime.now());
    final sessionId = await repo.startWorkout(routineId);
    final notifications = _DelayedPermissionNotifications();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          notificationServiceProvider.overrideWithValue(notifications),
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

    // Log set 1: the rest view takes over with its own dock button.
    await tester.tap(find.textContaining('Log set'));
    await tester.pump();
    expect(find.text('Start set 2 now'), findsOneWidget);

    // The chevron peeks at the logging screen without ending the rest:
    // the dock chip keeps the countdown visible.
    await tester.tap(find.byTooltip('Preview next set'));
    await tester.pump();
    expect(find.textContaining('REST '), findsOneWidget);
    expect(find.text('Start set 2 now'), findsNothing);
    expect(find.textContaining('Log set'), findsOneWidget);

    // Skipping from the chip ends the rest in place (no advance: set 2 is
    // already on screen) and the chip disappears.
    await tester.tap(find.text('Skip'));
    await tester.pump();
    expect(find.textContaining('REST '), findsNothing);
    expect(find.textContaining('Log set'), findsOneWidget);
  });
}
