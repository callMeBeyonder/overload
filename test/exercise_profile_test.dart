import 'package:flutter_test/flutter_test.dart';
import 'package:overload/domain/exercise_profile.dart';
import 'package:overload/domain/models.dart';

Exercise _exercise(
  String name,
  EquipmentType equipment, {
  String muscleGroup = 'Full body',
  String? profileKind,
}) {
  return Exercise(
    id: 1,
    name: name,
    equipment: equipment,
    muscleGroup: muscleGroup,
    profileKind: profileKind,
  );
}

void main() {
  test('barbell bench is a compound horizontal push', () {
    final profile = ExerciseProfile.forExercise(
      _exercise(
        'Barbell Bench Press (1s Pause)',
        EquipmentType.barbell,
        muscleGroup: 'Chest',
      ),
    );
    expect(profile.compound, isTrue);
    expect(profile.pattern, MovementPattern.horizontalPush);
    expect(profile.jumpTolerance, 0.10);
    expect(profile.repBuffer, 0);
    expect(profile.fatiguePerSet, 0.7);
    expect(profile.label, contains('compound'));
  });

  test('a dumbbell lateral raise is a conservative isolation', () {
    final profile = ExerciseProfile.forExercise(
      _exercise(
        'Lean-Away Dumbbell Lateral Raise',
        EquipmentType.dumbbell,
        muscleGroup: 'Shoulders',
      ),
    );
    expect(profile.compound, isFalse);
    expect(profile.pattern, MovementPattern.isolation);
    expect(profile.jumpTolerance, 0.07);
    expect(profile.repBuffer, 1);
    expect(profile.fatiguePerSet, 0.3);
    expect(profile.label, contains('isolation'));
  });

  test('a pull-up uses the bodyweight profile', () {
    final profile = ExerciseProfile.forExercise(
      _exercise('Pull-Up', EquipmentType.bodyweight, muscleGroup: 'Back'),
    );
    expect(profile.compound, isTrue);
    expect(profile.pattern, MovementPattern.verticalPull);
    expect(profile.jumpTolerance, 0.09);
    expect(profile.repBuffer, 0);
    expect(profile.maxRepExtension, 5);
    expect(profile.fatiguePerSet, 0.5);
  });

  test('a Bulgarian split squat is unilateral', () {
    final profile = ExerciseProfile.forExercise(
      _exercise(
        'Dumbbell Bulgarian Split Squat',
        EquipmentType.dumbbell,
        muscleGroup: 'Quads',
      ),
    );
    expect(profile.unilateral, isTrue);
    expect(profile.repBuffer, 1);
    expect(profile.jumpTolerance, 0.08);
    expect(profile.fatiguePerSet, 0.4);
  });

  test('a machine press uses the smallest jump tolerance', () {
    final profile = ExerciseProfile.forExercise(
      _exercise(
        'Machine Chest Press',
        EquipmentType.dumbbell,
        muscleGroup: 'Chest',
      ),
    );
    expect(profile.machine, isTrue);
    expect(profile.jumpTolerance, 0.05);
    expect(profile.repBuffer, 1);
    expect(profile.maxRepExtension, 4);
    expect(profile.fatiguePerSet, 0.25);
  });

  test('a pinned profile kind overrides name inference', () {
    // Renaming/reclassifying by name keywords must not change behaviour
    // once the lifter (or a past decision) pins the kind explicitly.
    final pinnedIsolation = ExerciseProfile.forExercise(
      _exercise(
        'Barbell Bench Press',
        EquipmentType.barbell,
        muscleGroup: 'Chest',
        profileKind: ExerciseProfileKind.isolation,
      ),
    );
    expect(pinnedIsolation.compound, isFalse);
    expect(pinnedIsolation.jumpTolerance, 0.06); // barbell isolation branch
    expect(pinnedIsolation.repBuffer, 1);
    expect(pinnedIsolation.label, contains('isolation'));

    final pinnedCompound = ExerciseProfile.forExercise(
      _exercise(
        'Mystery Movement',
        EquipmentType.barbell,
        profileKind: ExerciseProfileKind.compound,
      ),
    );
    expect(pinnedCompound.compound, isTrue);
    expect(pinnedCompound.jumpTolerance, 0.10);
    expect(pinnedCompound.fatiguePerSet, 0.7);

    // Auto (null) keeps inferring from the name.
    final auto = ExerciseProfile.forExercise(
      _exercise('Mystery Movement', EquipmentType.barbell),
    );
    expect(auto.compound, isFalse);
    expect(auto.jumpTolerance, ExerciseProfile.generic.jumpTolerance);
  });

  test('an unknown exercise falls back to the generic profile', () {
    final profile = ExerciseProfile.forExercise(
      _exercise('Zercher Carry', EquipmentType.barbell),
    );
    expect(profile.jumpTolerance, ExerciseProfile.generic.jumpTolerance);
    expect(
      profile.coarseJumpRepExtension,
      ExerciseProfile.generic.coarseJumpRepExtension,
    );
    expect(profile.maxRepExtension, ExerciseProfile.generic.maxRepExtension);
    expect(profile.fatiguePerSet, ExerciseProfile.generic.fatiguePerSet);
  });
}
