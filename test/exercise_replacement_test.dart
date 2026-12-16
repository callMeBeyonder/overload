import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:overload/core/notification_service.dart';
import 'package:overload/core/theme.dart';
import 'package:overload/data/database.dart';
import 'package:overload/data/repository.dart';
import 'package:overload/domain/models.dart';
import 'package:overload/state/providers.dart';
import 'package:overload/ui/home_shell.dart';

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

Future<int> _exercise(
  AppDatabase db, {
  required String name,
  required EquipmentType equipment,
  required String muscleGroup,
  double? startingWeight,
  int repMin = 6,
  int repMax = 10,
}) async {
  return db
      .into(db.exercises)
      .insert(
        ExercisesCompanion.insert(
          name: name,
          equipment: equipment.name,
          muscleGroup: Value(muscleGroup),
          repMin: Value(repMin),
          repMax: Value(repMax),
          startingWeight: Value(startingWeight),
        ),
      );
}

Future<int> _routine(AppDatabase db, String name, List<int> exerciseIds) async {
  final routineId = await db
      .into(db.routines)
      .insert(RoutinesCompanion.insert(name: name));
  for (var i = 0; i < exerciseIds.length; i++) {
    final exercise = await (db.select(
      db.exercises,
    )..where((t) => t.id.equals(exerciseIds[i]))).getSingle();
    await db
        .into(db.routineExercises)
        .insert(
          RoutineExercisesCompanion.insert(
            routineId: routineId,
            exerciseId: exerciseIds[i],
            position: Value(i),
            sets: const Value(3),
            repMin: Value(exercise.repMin),
            repMax: Value(exercise.repMax),
            restSeconds: const Value(120),
          ),
        );
  }
  return routineId;
}

Future<void> _logPrescribedSession(GymRepository repo, int routineId) async {
  final sessionId = await repo.startWorkout(routineId);
  final detail = await repo.getSessionDetail(sessionId);
  for (final view in detail.exercises) {
    for (final set in view.sets) {
      await repo.updateSet(
        set.id,
        actualWeight: set.targetWeight,
        actualReps: set.targetReps,
        actualRir: set.targetRir,
        completed: true,
      );
    }
  }
  await repo.finishWorkout(sessionId);
}

void main() {
  late AppDatabase db;
  late GymRepository repo;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    repo = GymRepository(db);
  });

  tearDown(() async {
    await db.close();
  });

  test('smart suggestions rank same-muscle history first', () async {
    final squat = await _exercise(
      db,
      name: 'Barbell Back Squat',
      equipment: EquipmentType.barbell,
      muscleGroup: 'Quads',
      startingWeight: 40,
    );
    final legPress = await _exercise(
      db,
      name: 'Leg Press',
      equipment: EquipmentType.machine,
      muscleGroup: 'Quads',
      startingWeight: 80,
    );
    await _exercise(
      db,
      name: 'Barbell Bench Press',
      equipment: EquipmentType.barbell,
      muscleGroup: 'Chest',
      startingWeight: 40,
    );
    await _exercise(
      db,
      name: 'Leg Extension',
      equipment: EquipmentType.machine,
      muscleGroup: 'Quads',
    );
    await repo.ensureActiveBlock(now: DateTime.now());

    // Give Leg Press real history so it has a progression record.
    final historyRoutine = await _routine(db, 'Legs Day', [legPress]);
    await _logPrescribedSession(repo, historyRoutine);
    expect(await repo.getProgress(legPress), isNotNull);

    final suggestions = await repo.getReplacementSuggestions(
      squat,
      excludeExerciseIds: {squat},
    );

    expect(suggestions, isNotEmpty);
    expect(suggestions.first.exercise.id, legPress);
    expect(suggestions.first.reasons, contains('Same muscle'));
    expect(suggestions.first.reasons, contains('You have history'));
    expect(suggestions.first.reasons, contains('Your equipment'));
    // The picker's "next target" preview comes from the candidate's own
    // progression record (80 kg carried over, reps progressed).
    expect(suggestions.first.targetWeight, 80);
    expect(suggestions.first.targetReps, isNotNull);
    // The chest exercise must not outrank the same-muscle candidates.
    expect(suggestions.first.exercise.muscleGroup, 'Quads');
    expect(suggestions.map((s) => s.exercise.id), isNot(contains(squat)));
  });

  test('similar-load candidate outranks an oversized one', () async {
    final squat = await _exercise(
      db,
      name: 'Barbell Back Squat',
      equipment: EquipmentType.barbell,
      muscleGroup: 'Quads',
      startingWeight: 40,
    );
    // Same muscle and pattern, but no loadable starting point.
    await _exercise(
      db,
      name: 'Hack Squat',
      equipment: EquipmentType.machine,
      muscleGroup: 'Quads',
    );
    // Same muscle, isolation pattern — but its starting load produces
    // almost exactly the current exercise's estimated strength signal.
    final legExtension = await _exercise(
      db,
      name: 'Leg Extension',
      equipment: EquipmentType.machine,
      muscleGroup: 'Quads',
      startingWeight: 40,
    );
    await repo.ensureActiveBlock(now: DateTime.now());

    final suggestions = await repo.getReplacementSuggestions(
      squat,
      excludeExerciseIds: {squat},
    );

    expect(suggestions.first.exercise.id, legExtension);
    expect(suggestions.first.reasons, contains('Similar load'));
    expect(suggestions.first.targetWeight, 40);
    expect(suggestions.first.targetReps, 8);
  });

  test('replacement swaps targets to the substitute prescription', () async {
    final squat = await _exercise(
      db,
      name: 'Barbell Back Squat',
      equipment: EquipmentType.barbell,
      muscleGroup: 'Quads',
      startingWeight: 40,
    );
    final legPress = await _exercise(
      db,
      name: 'Leg Press',
      equipment: EquipmentType.machine,
      muscleGroup: 'Quads',
      startingWeight: 80,
    );
    final routineId = await _routine(db, 'Main Day', [squat]);
    await repo.ensureActiveBlock(now: DateTime.now());

    final sessionId = await repo.startWorkout(routineId);
    var detail = await repo.getSessionDetail(sessionId);
    final sessionExerciseId = detail.exercises.single.sessionExercise.id;
    expect(detail.exercises.single.exercise.name, 'Barbell Back Squat');

    await repo.replaceSessionExercise(sessionExerciseId, legPress);

    detail = await repo.getSessionDetail(sessionId);
    final replaced = detail.exercises.single;
    expect(replaced.exercise.name, 'Leg Press');
    expect(replaced.sets, hasLength(3));
    expect(replaced.sets.every((set) => set.targetWeight == 80), isTrue);
    expect(replaced.sets.every((set) => !set.completed), isTrue);
  });

  test('replacement is refused once sets are logged', () async {
    final squat = await _exercise(
      db,
      name: 'Barbell Back Squat',
      equipment: EquipmentType.barbell,
      muscleGroup: 'Quads',
      startingWeight: 40,
    );
    final legPress = await _exercise(
      db,
      name: 'Leg Press',
      equipment: EquipmentType.machine,
      muscleGroup: 'Quads',
      startingWeight: 80,
    );
    final routineId = await _routine(db, 'Main Day', [squat]);
    await repo.ensureActiveBlock(now: DateTime.now());

    final sessionId = await repo.startWorkout(routineId);
    final detail = await repo.getSessionDetail(sessionId);
    final view = detail.exercises.single;
    final firstSet = view.sets.first;
    await repo.updateSet(
      firstSet.id,
      actualWeight: firstSet.targetWeight,
      actualReps: firstSet.targetReps,
      actualRir: firstSet.targetRir,
      completed: true,
    );

    await expectLater(
      repo.replaceSessionExercise(view.sessionExercise.id, legPress),
      throwsA(isA<StateError>()),
    );
  });

  testWidgets('smart replacement picker opens from the workout menu', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final seededDb = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(seededDb.close);
    await GymRepository(seededDb).initialize();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(seededDb),
          notificationServiceProvider.overrideWithValue(
            _FakeNotificationService(),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: child!,
          ),
          home: const HomeShell(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Start workout'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Workout options'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Replace exercise'));
    await tester.pumpAndSettle();

    expect(find.text('Suggested'), findsOneWidget);
    expect(find.text('Recommended'), findsOneWidget);
    expect(find.text('Search exercises'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
