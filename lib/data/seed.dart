import 'package:drift/drift.dart';

import '../domain/models.dart';
import 'database.dart';

class _SeedExercise {
  const _SeedExercise({
    required this.name,
    required this.equipment,
    required this.muscleGroup,
    required this.repMin,
    required this.repMax,
    required this.restSeconds,
    this.startingWeight,
    this.notes,
  });

  final String name;
  final EquipmentType equipment;
  final String muscleGroup;
  final int repMin;
  final int repMax;
  final int restSeconds;
  final double? startingWeight;
  final String? notes;
}

class _SeedRoutineItem {
  const _SeedRoutineItem(
    this.exercise, {
    this.sets,
    this.repMin,
    this.repMax,
    this.restSeconds,
  });

  final String exercise;
  final int? sets;
  final int? repMin;
  final int? repMax;
  final int? restSeconds;
}

class _SeedRoutine {
  const _SeedRoutine({
    required this.name,
    required this.items,
    this.inRotation = false,
  });

  final String name;
  final List<_SeedRoutineItem> items;
  final bool inRotation;
}

const List<_SeedExercise> _seedExercises = [
  _SeedExercise(
    name: 'Barbell Back Squat',
    equipment: EquipmentType.barbell,
    muscleGroup: 'Quads',
    repMin: 6,
    repMax: 10,
    restSeconds: 150,
  ),
  _SeedExercise(
    name: 'Barbell Front Squat',
    equipment: EquipmentType.barbell,
    muscleGroup: 'Quads',
    repMin: 6,
    repMax: 10,
    restSeconds: 150,
  ),
  _SeedExercise(
    name: 'Barbell Bench Press',
    equipment: EquipmentType.barbell,
    muscleGroup: 'Chest',
    repMin: 6,
    repMax: 10,
    restSeconds: 150,
  ),
  _SeedExercise(
    name: 'Barbell Overhead Press',
    equipment: EquipmentType.barbell,
    muscleGroup: 'Shoulders',
    repMin: 6,
    repMax: 10,
    restSeconds: 150,
  ),
  _SeedExercise(
    name: 'Barbell Row',
    equipment: EquipmentType.barbell,
    muscleGroup: 'Back',
    repMin: 8,
    repMax: 12,
    restSeconds: 120,
  ),
  _SeedExercise(
    name: 'Barbell Romanian Deadlift',
    equipment: EquipmentType.barbell,
    muscleGroup: 'Hamstrings',
    repMin: 6,
    repMax: 10,
    restSeconds: 150,
  ),
  _SeedExercise(
    name: 'Barbell Deadlift',
    equipment: EquipmentType.barbell,
    muscleGroup: 'Back',
    repMin: 5,
    repMax: 8,
    restSeconds: 180,
  ),
  _SeedExercise(
    name: 'Dumbbell Bench Press',
    equipment: EquipmentType.dumbbell,
    muscleGroup: 'Chest',
    repMin: 8,
    repMax: 15,
    restSeconds: 120,
  ),
  _SeedExercise(
    name: 'Dumbbell Fly',
    equipment: EquipmentType.dumbbell,
    muscleGroup: 'Chest',
    repMin: 10,
    repMax: 15,
    restSeconds: 90,
  ),
  _SeedExercise(
    name: 'Dumbbell Overhead Press',
    equipment: EquipmentType.dumbbell,
    muscleGroup: 'Shoulders',
    repMin: 8,
    repMax: 15,
    restSeconds: 120,
  ),
  _SeedExercise(
    name: 'Dumbbell Lateral Raise',
    equipment: EquipmentType.dumbbell,
    muscleGroup: 'Shoulders',
    repMin: 12,
    repMax: 20,
    restSeconds: 75,
  ),
  _SeedExercise(
    name: 'Dumbbell Row',
    equipment: EquipmentType.dumbbell,
    muscleGroup: 'Back',
    repMin: 8,
    repMax: 12,
    restSeconds: 120,
  ),
  _SeedExercise(
    name: 'Dumbbell Romanian Deadlift',
    equipment: EquipmentType.dumbbell,
    muscleGroup: 'Hamstrings',
    repMin: 8,
    repMax: 15,
    restSeconds: 120,
  ),
  _SeedExercise(
    name: 'Dumbbell Bulgarian Split Squat',
    equipment: EquipmentType.dumbbell,
    muscleGroup: 'Quads',
    repMin: 8,
    repMax: 12,
    restSeconds: 120,
  ),
  _SeedExercise(
    name: 'Dumbbell Walking Lunge',
    equipment: EquipmentType.dumbbell,
    muscleGroup: 'Quads',
    repMin: 10,
    repMax: 12,
    restSeconds: 120,
  ),
  _SeedExercise(
    name: 'Goblet Squat',
    equipment: EquipmentType.dumbbell,
    muscleGroup: 'Quads',
    repMin: 8,
    repMax: 15,
    restSeconds: 120,
  ),
  _SeedExercise(
    name: 'Dumbbell Curl',
    equipment: EquipmentType.dumbbell,
    muscleGroup: 'Biceps',
    repMin: 10,
    repMax: 15,
    restSeconds: 75,
  ),
  _SeedExercise(
    name: 'Hammer Curl',
    equipment: EquipmentType.dumbbell,
    muscleGroup: 'Biceps',
    repMin: 10,
    repMax: 15,
    restSeconds: 75,
  ),
  _SeedExercise(
    name: 'Dumbbell Triceps Extension',
    equipment: EquipmentType.dumbbell,
    muscleGroup: 'Triceps',
    repMin: 10,
    repMax: 15,
    restSeconds: 75,
  ),
  _SeedExercise(
    name: 'Dumbbell Calf Raise',
    equipment: EquipmentType.dumbbell,
    muscleGroup: 'Calves',
    repMin: 12,
    repMax: 20,
    restSeconds: 60,
  ),
  _SeedExercise(
    name: 'Dumbbell Shrug',
    equipment: EquipmentType.dumbbell,
    muscleGroup: 'Traps',
    repMin: 12,
    repMax: 20,
    restSeconds: 75,
  ),
  _SeedExercise(
    name: 'Pull-Up',
    equipment: EquipmentType.bodyweight,
    muscleGroup: 'Back',
    repMin: 6,
    repMax: 12,
    restSeconds: 120,
    startingWeight: 0,
    notes: 'Add weight once you hit 3 × 12 cleanly.',
  ),
  _SeedExercise(
    name: 'Chin-Up',
    equipment: EquipmentType.bodyweight,
    muscleGroup: 'Biceps',
    repMin: 6,
    repMax: 12,
    restSeconds: 120,
    startingWeight: 0,
  ),
  _SeedExercise(
    name: 'Dip',
    equipment: EquipmentType.bodyweight,
    muscleGroup: 'Triceps',
    repMin: 8,
    repMax: 15,
    restSeconds: 90,
    startingWeight: 0,
  ),
  _SeedExercise(
    name: 'Push-Up',
    equipment: EquipmentType.bodyweight,
    muscleGroup: 'Chest',
    repMin: 10,
    repMax: 20,
    restSeconds: 90,
    startingWeight: 0,
  ),
  _SeedExercise(
    name: 'Hanging Knee Raise',
    equipment: EquipmentType.bodyweight,
    muscleGroup: 'Core',
    repMin: 10,
    repMax: 15,
    restSeconds: 60,
    startingWeight: 0,
  ),
  _SeedExercise(
    name: 'Barbell Bench Press (1s Pause)',
    equipment: EquipmentType.barbell,
    muscleGroup: 'Chest',
    repMin: 6,
    repMax: 8,
    restSeconds: 150,
    notes: 'Flat bench. Pause for one second on the chest before pressing.',
  ),
  _SeedExercise(
    name: 'Incline Dumbbell Press (30°)',
    equipment: EquipmentType.dumbbell,
    muscleGroup: 'Chest',
    repMin: 8,
    repMax: 10,
    restSeconds: 150,
    notes: 'Set the bench to roughly 30 degrees.',
  ),
  _SeedExercise(
    name: 'Lean-Away Dumbbell Lateral Raise',
    equipment: EquipmentType.dumbbell,
    muscleGroup: 'Shoulders',
    repMin: 12,
    repMax: 20,
    restSeconds: 60,
    notes: 'Lean away from the rack and keep the arm path long.',
  ),
  _SeedExercise(
    name: 'Overhead Dumbbell Triceps Extension',
    equipment: EquipmentType.dumbbell,
    muscleGroup: 'Triceps',
    repMin: 10,
    repMax: 12,
    restSeconds: 90,
    notes: 'Two arms overhead. Keep the elbows close and the ribs down.',
  ),
  _SeedExercise(
    name: 'Incline Dumbbell Preacher Curl',
    equipment: EquipmentType.dumbbell,
    muscleGroup: 'Biceps',
    repMin: 8,
    repMax: 10,
    restSeconds: 90,
    notes: 'Incline pad, upper arm supported. Lower under control.',
  ),
  _SeedExercise(
    name: 'Chest-Supported Reverse Fly',
    equipment: EquipmentType.dumbbell,
    muscleGroup: 'Rear Delts',
    repMin: 12,
    repMax: 20,
    restSeconds: 60,
    notes: 'Incline bench, face down. Keep the chest supported.',
  ),
  _SeedExercise(
    name: 'Hammer Curl (2–3s Lowering)',
    equipment: EquipmentType.dumbbell,
    muscleGroup: 'Biceps',
    repMin: 10,
    repMax: 12,
    restSeconds: 90,
    notes: 'Lower for two to three seconds on every rep.',
  ),
  _SeedExercise(
    name: 'Chest-Supported Dumbbell Row (45° Elbow Flare)',
    equipment: EquipmentType.dumbbell,
    muscleGroup: 'Back',
    repMin: 8,
    repMax: 12,
    restSeconds: 120,
    notes:
        'Chest on a 45° incline pad. Let the elbows flare about 45° and '
        'row to the lower ribs.',
  ),
  _SeedExercise(
    name: 'Meadows Row',
    equipment: EquipmentType.barbell,
    muscleGroup: 'Back',
    repMin: 8,
    repMax: 12,
    restSeconds: 60,
    notes:
        'Each arm — barbell in a landmine or wedged in a corner. '
        'Rest 1:00–1:30 before switching arms (or ~45s switch + 2:00 after '
        'finishing both arms).',
  ),
];

const List<_SeedRoutine> _seedRoutines = [
  _SeedRoutine(
    name: 'Full Body A',
    items: [
      _SeedRoutineItem('Barbell Back Squat'),
      _SeedRoutineItem('Barbell Bench Press'),
      _SeedRoutineItem('Barbell Row'),
      _SeedRoutineItem('Dumbbell Romanian Deadlift'),
      _SeedRoutineItem('Dumbbell Lateral Raise'),
      _SeedRoutineItem('Dumbbell Curl'),
    ],
  ),
  _SeedRoutine(
    name: 'Full Body B',
    items: [
      _SeedRoutineItem('Barbell Romanian Deadlift'),
      _SeedRoutineItem('Dumbbell Bench Press'),
      _SeedRoutineItem('Pull-Up'),
      _SeedRoutineItem('Dumbbell Bulgarian Split Squat'),
      _SeedRoutineItem('Dumbbell Overhead Press'),
      _SeedRoutineItem('Dip'),
    ],
  ),
  _SeedRoutine(
    name: 'Full Body C',
    items: [
      _SeedRoutineItem('Barbell Deadlift'),
      _SeedRoutineItem('Barbell Overhead Press'),
      _SeedRoutineItem('Chin-Up'),
      _SeedRoutineItem('Dumbbell Walking Lunge'),
      _SeedRoutineItem('Dumbbell Fly'),
      _SeedRoutineItem('Dumbbell Calf Raise'),
    ],
  ),
  _SeedRoutine(
    name: 'Session P — Push',
    inRotation: true,
    items: [
      _SeedRoutineItem(
        'Barbell Bench Press (1s Pause)',
        sets: 3,
        repMin: 6,
        repMax: 8,
        restSeconds: 150,
      ),
      _SeedRoutineItem(
        'Incline Dumbbell Press (30°)',
        sets: 3,
        repMin: 8,
        repMax: 10,
        restSeconds: 120,
      ),
      _SeedRoutineItem(
        'Lean-Away Dumbbell Lateral Raise',
        sets: 3,
        repMin: 12,
        repMax: 20,
        restSeconds: 90,
      ),
      _SeedRoutineItem(
        'Overhead Dumbbell Triceps Extension',
        sets: 4,
        repMin: 10,
        repMax: 12,
        restSeconds: 90,
      ),
    ],
  ),
  _SeedRoutine(
    name: 'Session Q — Pull, Delts & Arms',
    inRotation: true,
    items: [
      _SeedRoutineItem(
        'Pull-Up',
        sets: 3,
        repMin: 6,
        repMax: 12,
        restSeconds: 150,
      ),
      _SeedRoutineItem(
        'Meadows Row',
        sets: 3,
        repMin: 8,
        repMax: 12,
        restSeconds: 60,
      ),
      _SeedRoutineItem(
        'Lean-Away Dumbbell Lateral Raise',
        sets: 3,
        repMin: 12,
        repMax: 20,
        restSeconds: 90,
      ),
      _SeedRoutineItem(
        'Incline Dumbbell Preacher Curl',
        sets: 3,
        repMin: 8,
        repMax: 10,
        restSeconds: 90,
      ),
      _SeedRoutineItem(
        'Hammer Curl (2–3s Lowering)',
        sets: 2,
        repMin: 10,
        repMax: 12,
        restSeconds: 90,
      ),
    ],
  ),
];

/// Exercises introduced by the Jeff Nippard beginner programs below.
///
/// Names that already exist in [_seedExercises] are reused as-is so the
/// lifter keeps their progression history; everything here is new. Machine
/// and cable movements use the fixed-step stack ladder.
const List<_SeedExercise> _nippardExercises = [
  // JN Fundamentals — Full Body
  _SeedExercise(
    name: 'Lat Pulldown',
    equipment: EquipmentType.cable,
    muscleGroup: 'Back',
    repMin: 8,
    repMax: 12,
    restSeconds: 150,
  ),
  _SeedExercise(
    name: 'Assisted Dip',
    equipment: EquipmentType.bodyweight,
    muscleGroup: 'Triceps',
    repMin: 6,
    repMax: 10,
    restSeconds: 90,
    startingWeight: 0,
    notes: 'Machine-assisted or band-supported dip; regular dips also work.',
  ),
  _SeedExercise(
    name: 'Standing Calf Raise',
    equipment: EquipmentType.machine,
    muscleGroup: 'Calves',
    repMin: 8,
    repMax: 12,
    restSeconds: 90,
  ),
  _SeedExercise(
    name: 'Dumbbell Supinated Curl',
    equipment: EquipmentType.dumbbell,
    muscleGroup: 'Biceps',
    repMin: 8,
    repMax: 12,
    restSeconds: 90,
  ),
  _SeedExercise(
    name: 'Chest-Supported T-Bar Row',
    equipment: EquipmentType.barbell,
    muscleGroup: 'Back',
    repMin: 10,
    repMax: 14,
    restSeconds: 150,
  ),
  _SeedExercise(
    name: 'Leg Extension',
    equipment: EquipmentType.machine,
    muscleGroup: 'Quads',
    repMin: 10,
    repMax: 14,
    restSeconds: 90,
  ),
  _SeedExercise(
    name: 'Cable Flye',
    equipment: EquipmentType.cable,
    muscleGroup: 'Chest',
    repMin: 10,
    repMax: 14,
    restSeconds: 90,
  ),
  _SeedExercise(
    name: 'Crunch',
    equipment: EquipmentType.bodyweight,
    muscleGroup: 'Core',
    repMin: 10,
    repMax: 14,
    restSeconds: 90,
    startingWeight: 0,
  ),
  _SeedExercise(
    name: 'Dumbbell Skull Crusher',
    equipment: EquipmentType.dumbbell,
    muscleGroup: 'Triceps',
    repMin: 10,
    repMax: 14,
    restSeconds: 90,
  ),
  _SeedExercise(
    name: 'Reverse-Grip Lat Pulldown',
    equipment: EquipmentType.cable,
    muscleGroup: 'Back',
    repMin: 8,
    repMax: 12,
    restSeconds: 150,
  ),
  _SeedExercise(
    name: 'Barbell Hip Thrust',
    equipment: EquipmentType.barbell,
    muscleGroup: 'Glutes',
    repMin: 10,
    repMax: 14,
    restSeconds: 150,
  ),
  _SeedExercise(
    name: 'Seated Face Pull',
    equipment: EquipmentType.cable,
    muscleGroup: 'Rear Delts',
    repMin: 10,
    repMax: 14,
    restSeconds: 90,
  ),
  _SeedExercise(
    name: 'Lying Leg Curl',
    equipment: EquipmentType.machine,
    muscleGroup: 'Hamstrings',
    repMin: 8,
    repMax: 12,
    restSeconds: 90,
    notes:
        'Machine lying leg curl; a dumbbell held between the feet works too.',
  ),
  // JN Essentials 3x
  _SeedExercise(
    name: 'Leg Press',
    equipment: EquipmentType.machine,
    muscleGroup: 'Quads',
    repMin: 8,
    repMax: 10,
    restSeconds: 180,
  ),
  _SeedExercise(
    name: 'Incline Smith Machine Press',
    equipment: EquipmentType.machine,
    muscleGroup: 'Chest',
    repMin: 7,
    repMax: 10,
    restSeconds: 150,
  ),
  _SeedExercise(
    name: 'Chest-Supported Machine Row',
    equipment: EquipmentType.machine,
    muscleGroup: 'Back',
    repMin: 8,
    repMax: 11,
    restSeconds: 90,
  ),
  _SeedExercise(
    name: 'Cable EZ-Bar Curl',
    equipment: EquipmentType.cable,
    muscleGroup: 'Biceps',
    repMin: 8,
    repMax: 12,
    restSeconds: 90,
  ),
  _SeedExercise(
    name: 'Machine Lateral Raise',
    equipment: EquipmentType.machine,
    muscleGroup: 'Shoulders',
    repMin: 8,
    repMax: 12,
    restSeconds: 90,
  ),
  _SeedExercise(
    name: 'Plate-Weighted Crunch',
    equipment: EquipmentType.bodyweight,
    muscleGroup: 'Core',
    repMin: 8,
    repMax: 12,
    restSeconds: 90,
    startingWeight: 0,
  ),
  _SeedExercise(
    name: 'Weighted Dip',
    equipment: EquipmentType.bodyweight,
    muscleGroup: 'Triceps',
    repMin: 8,
    repMax: 10,
    restSeconds: 180,
    startingWeight: 0,
    notes: 'Bodyweight dip; add load with a belt as you progress.',
  ),
  _SeedExercise(
    name: 'Machine Pulldown',
    equipment: EquipmentType.machine,
    muscleGroup: 'Back',
    repMin: 8,
    repMax: 11,
    restSeconds: 150,
  ),
  _SeedExercise(
    name: 'Dumbbell Arnold Press',
    equipment: EquipmentType.dumbbell,
    muscleGroup: 'Shoulders',
    repMin: 8,
    repMax: 11,
    restSeconds: 150,
  ),
  _SeedExercise(
    name: 'Dumbbell French Press',
    equipment: EquipmentType.dumbbell,
    muscleGroup: 'Triceps',
    repMin: 8,
    repMax: 12,
    restSeconds: 90,
  ),
  _SeedExercise(
    name: 'Machine Chest Press',
    equipment: EquipmentType.machine,
    muscleGroup: 'Chest',
    repMin: 8,
    repMax: 12,
    restSeconds: 90,
  ),
  _SeedExercise(
    name: 'Seated Calf Raise',
    equipment: EquipmentType.machine,
    muscleGroup: 'Calves',
    repMin: 8,
    repMax: 12,
    restSeconds: 60,
  ),
  _SeedExercise(
    name: 'Cable Crunch',
    equipment: EquipmentType.cable,
    muscleGroup: 'Core',
    repMin: 8,
    repMax: 12,
    restSeconds: 60,
  ),
  // JN Upper/Lower — Size & Strength
  _SeedExercise(
    name: 'Romanian Deadlift (4s Lowering)',
    equipment: EquipmentType.barbell,
    muscleGroup: 'Hamstrings',
    repMin: 8,
    repMax: 12,
    restSeconds: 150,
    notes: 'Lower for 4 seconds each rep.',
  ),
  _SeedExercise(
    name: 'Barbell Good Morning',
    equipment: EquipmentType.barbell,
    muscleGroup: 'Hamstrings',
    repMin: 6,
    repMax: 10,
    restSeconds: 90,
  ),
  _SeedExercise(
    name: 'Pause Dumbbell Incline Press',
    equipment: EquipmentType.dumbbell,
    muscleGroup: 'Chest',
    repMin: 6,
    repMax: 10,
    restSeconds: 150,
    notes: 'Pause 3 seconds at the bottom.',
  ),
  _SeedExercise(
    name: 'Barbell Bent Over Row',
    equipment: EquipmentType.barbell,
    muscleGroup: 'Back',
    repMin: 16,
    repMax: 24,
    restSeconds: 150,
    notes: 'Original: 10 Pendlay reps + 10 bent-over reps per set.',
  ),
  _SeedExercise(
    name: 'Machine Shoulder Press',
    equipment: EquipmentType.machine,
    muscleGroup: 'Shoulders',
    repMin: 10,
    repMax: 14,
    restSeconds: 90,
  ),
  _SeedExercise(
    name: 'Barbell Close-Grip Bench Press',
    equipment: EquipmentType.barbell,
    muscleGroup: 'Triceps',
    repMin: 8,
    repMax: 12,
    restSeconds: 150,
  ),
  _SeedExercise(
    name: 'Cable Close-Grip Row',
    equipment: EquipmentType.cable,
    muscleGroup: 'Back',
    repMin: 12,
    repMax: 18,
    restSeconds: 150,
  ),
  _SeedExercise(
    name: 'Wide-Grip Pull-Up',
    equipment: EquipmentType.bodyweight,
    muscleGroup: 'Back',
    repMin: 4,
    repMax: 8,
    restSeconds: 150,
    startingWeight: 0,
  ),
  _SeedExercise(
    name: 'Barbell Incline Press',
    equipment: EquipmentType.barbell,
    muscleGroup: 'Chest',
    repMin: 6,
    repMax: 10,
    restSeconds: 150,
  ),
  _SeedExercise(
    name: 'Neutral-Grip Pull-Up',
    equipment: EquipmentType.bodyweight,
    muscleGroup: 'Back',
    repMin: 4,
    repMax: 8,
    restSeconds: 150,
    startingWeight: 0,
  ),
  _SeedExercise(
    name: 'Seated T-Bar Row',
    equipment: EquipmentType.barbell,
    muscleGroup: 'Back',
    repMin: 10,
    repMax: 14,
    restSeconds: 150,
  ),
  _SeedExercise(
    name: 'Seated Leg Curl',
    equipment: EquipmentType.machine,
    muscleGroup: 'Hamstrings',
    repMin: 12,
    repMax: 18,
    restSeconds: 60,
  ),
  _SeedExercise(
    name: 'Cable Pull-Through',
    equipment: EquipmentType.cable,
    muscleGroup: 'Glutes',
    repMin: 12,
    repMax: 18,
    restSeconds: 90,
  ),
  _SeedExercise(
    name: 'Machine Hip Abduction',
    equipment: EquipmentType.machine,
    muscleGroup: 'Glutes',
    repMin: 12,
    repMax: 18,
    restSeconds: 90,
  ),
  // JN High Frequency Full Body 4x
  _SeedExercise(
    name: 'Pronated Lat Pulldown',
    equipment: EquipmentType.cable,
    muscleGroup: 'Back',
    repMin: 8,
    repMax: 12,
    restSeconds: 150,
  ),
  _SeedExercise(
    name: 'Seated Hip Abduction',
    equipment: EquipmentType.machine,
    muscleGroup: 'Glutes',
    repMin: 18,
    repMax: 22,
    restSeconds: 90,
  ),
  _SeedExercise(
    name: 'EZ-Bar Curl',
    equipment: EquipmentType.barbell,
    muscleGroup: 'Biceps',
    repMin: 20,
    repMax: 30,
    restSeconds: 90,
    notes: 'Dropset: second half at about 50% load.',
  ),
  _SeedExercise(
    name: 'Low-to-High Cable Flye',
    equipment: EquipmentType.cable,
    muscleGroup: 'Chest',
    repMin: 12,
    repMax: 18,
    restSeconds: 90,
  ),
  _SeedExercise(
    name: 'Cable Triceps Pressdown',
    equipment: EquipmentType.cable,
    muscleGroup: 'Triceps',
    repMin: 12,
    repMax: 18,
    restSeconds: 90,
  ),
  _SeedExercise(
    name: 'Barbell Shrug',
    equipment: EquipmentType.barbell,
    muscleGroup: 'Traps',
    repMin: 10,
    repMax: 14,
    restSeconds: 90,
  ),
  _SeedExercise(
    name: 'Weighted Pull-Up',
    equipment: EquipmentType.bodyweight,
    muscleGroup: 'Back',
    repMin: 4,
    repMax: 8,
    restSeconds: 150,
    startingWeight: 0,
  ),
  _SeedExercise(
    name: 'Humble Row',
    equipment: EquipmentType.dumbbell,
    muscleGroup: 'Back',
    repMin: 8,
    repMax: 12,
    restSeconds: 150,
    notes: 'Chest-supported dumbbell row against an incline bench pad.',
  ),
  _SeedExercise(
    name: 'Cable Rope Upright Row',
    equipment: EquipmentType.cable,
    muscleGroup: 'Shoulders',
    repMin: 8,
    repMax: 12,
    restSeconds: 90,
  ),
  _SeedExercise(
    name: 'EZ-Bar Skull Crusher',
    equipment: EquipmentType.barbell,
    muscleGroup: 'Triceps',
    repMin: 12,
    repMax: 18,
    restSeconds: 90,
  ),
  _SeedExercise(
    name: 'Bicycle Crunch',
    equipment: EquipmentType.bodyweight,
    muscleGroup: 'Core',
    repMin: 12,
    repMax: 18,
    restSeconds: 90,
    startingWeight: 0,
  ),
  _SeedExercise(
    name: 'Hanging Leg Raise',
    equipment: EquipmentType.bodyweight,
    muscleGroup: 'Core',
    repMin: 10,
    repMax: 14,
    restSeconds: 90,
    startingWeight: 0,
  ),
  // JN Min-Max 5x
  _SeedExercise(
    name: 'One-Arm Cable Pulldown',
    equipment: EquipmentType.cable,
    muscleGroup: 'Back',
    repMin: 6,
    repMax: 10,
    restSeconds: 150,
  ),
  _SeedExercise(
    name: 'Incline Dumbbell Kelso Shrug',
    equipment: EquipmentType.dumbbell,
    muscleGroup: 'Traps',
    repMin: 6,
    repMax: 10,
    restSeconds: 150,
  ),
  _SeedExercise(
    name: 'Smith Machine JM Press',
    equipment: EquipmentType.machine,
    muscleGroup: 'Triceps',
    repMin: 6,
    repMax: 10,
    restSeconds: 90,
  ),
  _SeedExercise(
    name: 'Lying Leg Raise',
    equipment: EquipmentType.bodyweight,
    muscleGroup: 'Core',
    repMin: 6,
    repMax: 10,
    restSeconds: 90,
    startingWeight: 0,
  ),
  _SeedExercise(
    name: 'Nordic Ham Curl',
    equipment: EquipmentType.bodyweight,
    muscleGroup: 'Hamstrings',
    repMin: 6,
    repMax: 10,
    restSeconds: 90,
    startingWeight: 0,
    notes: 'Partner- or band-assisted if needed.',
  ),
  _SeedExercise(
    name: 'Barbell Lunge',
    equipment: EquipmentType.barbell,
    muscleGroup: 'Quads',
    repMin: 6,
    repMax: 10,
    restSeconds: 240,
  ),
  _SeedExercise(
    name: 'Sissy Squat',
    equipment: EquipmentType.bodyweight,
    muscleGroup: 'Quads',
    repMin: 6,
    repMax: 10,
    restSeconds: 150,
    startingWeight: 0,
  ),
  _SeedExercise(
    name: 'Donkey Calf Raise',
    equipment: EquipmentType.machine,
    muscleGroup: 'Calves',
    repMin: 6,
    repMax: 10,
    restSeconds: 90,
  ),
  _SeedExercise(
    name: 'Standing Plate Abduction',
    equipment: EquipmentType.bodyweight,
    muscleGroup: 'Glutes',
    repMin: 6,
    repMax: 10,
    restSeconds: 90,
    startingWeight: 0,
  ),
  _SeedExercise(
    name: 'Chest-Supported Dumbbell Row',
    equipment: EquipmentType.dumbbell,
    muscleGroup: 'Back',
    repMin: 8,
    repMax: 12,
    restSeconds: 150,
  ),
  _SeedExercise(
    name: 'Cable Shrug',
    equipment: EquipmentType.cable,
    muscleGroup: 'Traps',
    repMin: 6,
    repMax: 8,
    restSeconds: 90,
  ),
  _SeedExercise(
    name: 'Machine Crunch',
    equipment: EquipmentType.machine,
    muscleGroup: 'Core',
    repMin: 6,
    repMax: 10,
    restSeconds: 90,
  ),
  _SeedExercise(
    name: 'Reverse Cable Crossover',
    equipment: EquipmentType.cable,
    muscleGroup: 'Rear Delts',
    repMin: 8,
    repMax: 12,
    restSeconds: 90,
  ),
  _SeedExercise(
    name: 'Seated Cable Deadlift',
    equipment: EquipmentType.cable,
    muscleGroup: 'Back',
    repMin: 6,
    repMax: 10,
    restSeconds: 150,
  ),
  _SeedExercise(
    name: '45° Hyperextension',
    equipment: EquipmentType.bodyweight,
    muscleGroup: 'Glutes',
    repMin: 6,
    repMax: 10,
    restSeconds: 150,
    startingWeight: 0,
  ),
  _SeedExercise(
    name: 'Preacher Hammer Curl',
    equipment: EquipmentType.dumbbell,
    muscleGroup: 'Biceps',
    repMin: 8,
    repMax: 12,
    restSeconds: 90,
  ),
  _SeedExercise(
    name: 'Incline Dumbbell Curl',
    equipment: EquipmentType.dumbbell,
    muscleGroup: 'Biceps',
    repMin: 6,
    repMax: 10,
    restSeconds: 90,
  ),
  _SeedExercise(
    name: 'High Cable Lateral Raise',
    equipment: EquipmentType.cable,
    muscleGroup: 'Shoulders',
    repMin: 8,
    repMax: 12,
    restSeconds: 90,
  ),
];

/// Week 1 workouts from five beginner-friendly Jeff Nippard programs.
///
/// Transcribed from the program PDFs in the project Fitness folder: each
/// routine is one training day from Week 1 (Phase 1), with the printed
/// sets, rep targets, and rest periods (range midpoints). Fixed-rep
/// prescriptions become ±2 rep ranges so autoprogression has room to work.
/// Later weeks/phases are intentionally not included — autoprogression
/// drives progression from these starting points.
const List<_SeedRoutine> _nippardRoutines = [
  // JN Fundamentals Hypertrophy — Full Body split, Week 1 (3 days/week)
  _SeedRoutine(
    name: 'JN Fundamentals — Full Body 1',
    items: [
      _SeedRoutineItem(
        'Barbell Back Squat',
        sets: 3,
        repMin: 4,
        repMax: 8,
        restSeconds: 180,
      ),
      _SeedRoutineItem(
        'Barbell Bench Press',
        sets: 3,
        repMin: 6,
        repMax: 10,
        restSeconds: 180,
      ),
      _SeedRoutineItem(
        'Lat Pulldown',
        sets: 3,
        repMin: 8,
        repMax: 12,
        restSeconds: 150,
      ),
      _SeedRoutineItem(
        'Barbell Romanian Deadlift',
        sets: 3,
        repMin: 8,
        repMax: 12,
        restSeconds: 150,
      ),
      _SeedRoutineItem(
        'Assisted Dip',
        sets: 3,
        repMin: 6,
        repMax: 10,
        restSeconds: 90,
      ),
      _SeedRoutineItem(
        'Standing Calf Raise',
        sets: 3,
        repMin: 8,
        repMax: 12,
        restSeconds: 90,
      ),
      _SeedRoutineItem(
        'Dumbbell Supinated Curl',
        sets: 3,
        repMin: 8,
        repMax: 12,
        restSeconds: 90,
      ),
    ],
  ),
  _SeedRoutine(
    name: 'JN Fundamentals — Full Body 2',
    items: [
      _SeedRoutineItem(
        'Barbell Deadlift',
        sets: 3,
        repMin: 3,
        repMax: 7,
        restSeconds: 180,
      ),
      _SeedRoutineItem(
        'Barbell Overhead Press',
        sets: 3,
        repMin: 6,
        repMax: 10,
        restSeconds: 180,
      ),
      _SeedRoutineItem(
        'Chest-Supported T-Bar Row',
        sets: 3,
        repMin: 10,
        repMax: 14,
        restSeconds: 150,
      ),
      _SeedRoutineItem(
        'Leg Extension',
        sets: 3,
        repMin: 10,
        repMax: 14,
        restSeconds: 90,
      ),
      _SeedRoutineItem(
        'Cable Flye',
        sets: 3,
        repMin: 10,
        repMax: 14,
        restSeconds: 90,
      ),
      _SeedRoutineItem(
        'Crunch',
        sets: 3,
        repMin: 10,
        repMax: 14,
        restSeconds: 90,
      ),
      _SeedRoutineItem(
        'Dumbbell Skull Crusher',
        sets: 3,
        repMin: 10,
        repMax: 14,
        restSeconds: 90,
      ),
    ],
  ),
  _SeedRoutine(
    name: 'JN Fundamentals — Full Body 3',
    items: [
      _SeedRoutineItem(
        'Dumbbell Walking Lunge',
        sets: 3,
        repMin: 8,
        repMax: 12,
        restSeconds: 150,
      ),
      _SeedRoutineItem(
        'Incline Dumbbell Press (30°)',
        sets: 3,
        repMin: 6,
        repMax: 10,
        restSeconds: 150,
      ),
      _SeedRoutineItem(
        'Reverse-Grip Lat Pulldown',
        sets: 3,
        repMin: 8,
        repMax: 12,
        restSeconds: 150,
      ),
      _SeedRoutineItem(
        'Barbell Hip Thrust',
        sets: 3,
        repMin: 10,
        repMax: 14,
        restSeconds: 150,
      ),
      _SeedRoutineItem(
        'Seated Face Pull',
        sets: 3,
        repMin: 10,
        repMax: 14,
        restSeconds: 90,
      ),
      _SeedRoutineItem(
        'Dumbbell Lateral Raise',
        sets: 3,
        repMin: 8,
        repMax: 12,
        restSeconds: 90,
      ),
      _SeedRoutineItem(
        'Lying Leg Curl',
        sets: 3,
        repMin: 8,
        repMax: 12,
        restSeconds: 90,
      ),
    ],
  ),
  // JN Essentials 3x, Week 1 (Full Body / Upper / Lower)
  _SeedRoutine(
    name: 'JN Essentials — Full Body',
    items: [
      _SeedRoutineItem(
        'Leg Press',
        sets: 3,
        repMin: 8,
        repMax: 10,
        restSeconds: 180,
      ),
      _SeedRoutineItem(
        'Incline Smith Machine Press',
        sets: 3,
        repMin: 7,
        repMax: 10,
        restSeconds: 150,
      ),
      _SeedRoutineItem(
        'Lying Leg Curl',
        sets: 2,
        repMin: 8,
        repMax: 12,
        restSeconds: 90,
      ),
      _SeedRoutineItem(
        'Chest-Supported Machine Row',
        sets: 2,
        repMin: 8,
        repMax: 11,
        restSeconds: 90,
      ),
      _SeedRoutineItem(
        'Cable EZ-Bar Curl',
        sets: 2,
        repMin: 8,
        repMax: 12,
        restSeconds: 90,
      ),
      _SeedRoutineItem(
        'Machine Lateral Raise',
        sets: 2,
        repMin: 8,
        repMax: 12,
        restSeconds: 90,
      ),
      _SeedRoutineItem(
        'Plate-Weighted Crunch',
        sets: 2,
        repMin: 8,
        repMax: 12,
        restSeconds: 90,
      ),
    ],
  ),
  _SeedRoutine(
    name: 'JN Essentials — Upper',
    items: [
      _SeedRoutineItem(
        'Weighted Dip',
        sets: 3,
        repMin: 8,
        repMax: 10,
        restSeconds: 180,
      ),
      _SeedRoutineItem(
        'Machine Pulldown',
        sets: 3,
        repMin: 8,
        repMax: 11,
        restSeconds: 150,
      ),
      _SeedRoutineItem(
        'Dumbbell Arnold Press',
        sets: 2,
        repMin: 8,
        repMax: 11,
        restSeconds: 150,
      ),
      _SeedRoutineItem(
        'Chest-Supported T-Bar Row',
        sets: 2,
        repMin: 8,
        repMax: 11,
        restSeconds: 150,
      ),
      _SeedRoutineItem(
        'Dumbbell French Press',
        sets: 2,
        repMin: 8,
        repMax: 12,
        restSeconds: 60,
      ),
      _SeedRoutineItem(
        'Cable EZ-Bar Curl',
        sets: 2,
        repMin: 8,
        repMax: 12,
        restSeconds: 60,
      ),
      _SeedRoutineItem(
        'Machine Chest Press',
        sets: 2,
        repMin: 8,
        repMax: 12,
        restSeconds: 90,
      ),
    ],
  ),
  _SeedRoutine(
    name: 'JN Essentials — Lower',
    items: [
      _SeedRoutineItem(
        'Dumbbell Romanian Deadlift',
        sets: 3,
        repMin: 7,
        repMax: 10,
        restSeconds: 120,
      ),
      _SeedRoutineItem(
        'Leg Press',
        sets: 3,
        repMin: 7,
        repMax: 10,
        restSeconds: 120,
      ),
      _SeedRoutineItem(
        'Leg Extension',
        sets: 2,
        repMin: 8,
        repMax: 11,
        restSeconds: 90,
      ),
      _SeedRoutineItem(
        'Seated Calf Raise',
        sets: 2,
        repMin: 8,
        repMax: 12,
        restSeconds: 60,
      ),
      _SeedRoutineItem(
        'Cable Crunch',
        sets: 2,
        repMin: 8,
        repMax: 12,
        restSeconds: 60,
      ),
    ],
  ),
  // JN Upper/Lower Size & Strength, Wave 1 Week 1 (6 days)
  _SeedRoutine(
    name: 'JN Upper/Lower — Lower 1',
    items: [
      _SeedRoutineItem(
        'Barbell Back Squat',
        sets: 3,
        repMin: 3,
        repMax: 5,
        restSeconds: 180,
      ),
      _SeedRoutineItem(
        'Romanian Deadlift (4s Lowering)',
        sets: 3,
        repMin: 8,
        repMax: 12,
        restSeconds: 150,
      ),
      _SeedRoutineItem(
        'Leg Press',
        sets: 2,
        repMin: 18,
        repMax: 22,
        restSeconds: 150,
      ),
      _SeedRoutineItem(
        'Barbell Good Morning',
        sets: 3,
        repMin: 6,
        repMax: 10,
        restSeconds: 90,
      ),
      _SeedRoutineItem(
        'Standing Calf Raise',
        sets: 4,
        repMin: 10,
        repMax: 14,
        restSeconds: 90,
      ),
      _SeedRoutineItem(
        'Cable Crunch',
        sets: 3,
        repMin: 25,
        repMax: 35,
        restSeconds: 90,
      ),
    ],
  ),
  _SeedRoutine(
    name: 'JN Upper/Lower — Upper 1',
    items: [
      _SeedRoutineItem(
        'Barbell Bench Press',
        sets: 3,
        repMin: 4,
        repMax: 8,
        restSeconds: 150,
      ),
      _SeedRoutineItem(
        'Lat Pulldown',
        sets: 3,
        repMin: 8,
        repMax: 12,
        restSeconds: 150,
      ),
      _SeedRoutineItem(
        'Pause Dumbbell Incline Press',
        sets: 3,
        repMin: 6,
        repMax: 10,
        restSeconds: 150,
      ),
      _SeedRoutineItem(
        'Barbell Bent Over Row',
        sets: 3,
        repMin: 16,
        repMax: 24,
        restSeconds: 150,
      ),
      _SeedRoutineItem(
        'Machine Shoulder Press',
        sets: 2,
        repMin: 10,
        repMax: 14,
        restSeconds: 90,
      ),
      _SeedRoutineItem(
        'Machine Lateral Raise',
        sets: 3,
        repMin: 12,
        repMax: 20,
        restSeconds: 90,
      ),
    ],
  ),
  _SeedRoutine(
    name: 'JN Upper/Lower — Lower 2',
    items: [
      _SeedRoutineItem(
        'Barbell Deadlift',
        sets: 2,
        repMin: 4,
        repMax: 6,
        restSeconds: 240,
      ),
      _SeedRoutineItem(
        'Barbell Front Squat',
        sets: 3,
        repMin: 6,
        repMax: 10,
        restSeconds: 180,
      ),
      _SeedRoutineItem(
        'Barbell Hip Thrust',
        sets: 3,
        repMin: 10,
        repMax: 14,
        restSeconds: 150,
      ),
      _SeedRoutineItem(
        'Lying Leg Curl',
        sets: 3,
        repMin: 18,
        repMax: 22,
        restSeconds: 90,
      ),
      _SeedRoutineItem(
        'Leg Extension',
        sets: 3,
        repMin: 10,
        repMax: 14,
        restSeconds: 90,
      ),
    ],
  ),
  _SeedRoutine(
    name: 'JN Upper/Lower — Upper 2',
    items: [
      _SeedRoutineItem(
        'Barbell Overhead Press',
        sets: 2,
        repMin: 3,
        repMax: 5,
        restSeconds: 150,
      ),
      _SeedRoutineItem(
        'Wide-Grip Pull-Up',
        sets: 3,
        repMin: 4,
        repMax: 8,
        restSeconds: 150,
      ),
      _SeedRoutineItem(
        'Barbell Close-Grip Bench Press',
        sets: 3,
        repMin: 8,
        repMax: 12,
        restSeconds: 150,
      ),
      _SeedRoutineItem(
        'Cable Close-Grip Row',
        sets: 3,
        repMin: 12,
        repMax: 18,
        restSeconds: 150,
      ),
      _SeedRoutineItem(
        'Cable Flye',
        sets: 3,
        repMin: 18,
        repMax: 24,
        restSeconds: 90,
      ),
      _SeedRoutineItem(
        'Chest-Supported Machine Row',
        sets: 2,
        repMin: 18,
        repMax: 22,
        restSeconds: 90,
      ),
      _SeedRoutineItem(
        'Dumbbell Supinated Curl',
        sets: 3,
        repMin: 12,
        repMax: 18,
        restSeconds: 90,
      ),
    ],
  ),
  _SeedRoutine(
    name: 'JN Upper/Lower — Lower 3',
    items: [
      _SeedRoutineItem(
        'Barbell Back Squat',
        sets: 3,
        repMin: 6,
        repMax: 10,
        restSeconds: 180,
      ),
      _SeedRoutineItem(
        'Dumbbell Walking Lunge',
        sets: 3,
        repMin: 12,
        repMax: 18,
        restSeconds: 150,
      ),
      _SeedRoutineItem(
        'Seated Leg Curl',
        sets: 3,
        repMin: 12,
        repMax: 18,
        restSeconds: 60,
      ),
      _SeedRoutineItem(
        'Cable Pull-Through',
        sets: 3,
        repMin: 12,
        repMax: 18,
        restSeconds: 90,
      ),
      _SeedRoutineItem(
        'Machine Hip Abduction',
        sets: 3,
        repMin: 12,
        repMax: 18,
        restSeconds: 90,
      ),
      _SeedRoutineItem(
        'Plate-Weighted Crunch',
        sets: 3,
        repMin: 8,
        repMax: 12,
        restSeconds: 90,
      ),
    ],
  ),
  _SeedRoutine(
    name: 'JN Upper/Lower — Upper 3',
    items: [
      _SeedRoutineItem(
        'Barbell Incline Press',
        sets: 3,
        repMin: 6,
        repMax: 10,
        restSeconds: 150,
      ),
      _SeedRoutineItem(
        'Neutral-Grip Pull-Up',
        sets: 3,
        repMin: 4,
        repMax: 8,
        restSeconds: 150,
      ),
      _SeedRoutineItem('Dip', sets: 3, repMin: 8, repMax: 12, restSeconds: 150),
      _SeedRoutineItem(
        'Seated T-Bar Row',
        sets: 3,
        repMin: 10,
        repMax: 14,
        restSeconds: 150,
      ),
      _SeedRoutineItem(
        'Barbell Overhead Press',
        sets: 3,
        repMin: 10,
        repMax: 14,
        restSeconds: 90,
      ),
      _SeedRoutineItem(
        'Dumbbell Skull Crusher',
        sets: 3,
        repMin: 10,
        repMax: 14,
        restSeconds: 90,
      ),
    ],
  ),
  // JN High Frequency Full Body 4x, Week 1 (Block 1)
  _SeedRoutine(
    name: 'JN Full Body 4x — Day 1: Lower Focus',
    items: [
      _SeedRoutineItem(
        'Barbell Back Squat',
        sets: 4,
        repMin: 3,
        repMax: 5,
        restSeconds: 180,
      ),
      _SeedRoutineItem(
        'Incline Dumbbell Press (30°)',
        sets: 3,
        repMin: 6,
        repMax: 10,
        restSeconds: 150,
      ),
      _SeedRoutineItem(
        'Lying Leg Curl',
        sets: 3,
        repMin: 8,
        repMax: 12,
        restSeconds: 90,
      ),
      _SeedRoutineItem(
        'Pronated Lat Pulldown',
        sets: 3,
        repMin: 8,
        repMax: 12,
        restSeconds: 150,
      ),
      _SeedRoutineItem(
        'Seated Hip Abduction',
        sets: 3,
        repMin: 18,
        repMax: 22,
        restSeconds: 90,
      ),
      _SeedRoutineItem(
        'EZ-Bar Curl',
        sets: 3,
        repMin: 20,
        repMax: 30,
        restSeconds: 90,
      ),
      _SeedRoutineItem(
        'Standing Calf Raise',
        sets: 3,
        repMin: 6,
        repMax: 10,
        restSeconds: 90,
      ),
    ],
  ),
  _SeedRoutine(
    name: 'JN Full Body 4x — Day 2: Chest Focus',
    items: [
      _SeedRoutineItem(
        'Barbell Bench Press',
        sets: 3,
        repMin: 2,
        repMax: 4,
        restSeconds: 180,
      ),
      _SeedRoutineItem(
        'Low-to-High Cable Flye',
        sets: 3,
        repMin: 12,
        repMax: 18,
        restSeconds: 90,
      ),
      _SeedRoutineItem(
        'Barbell Hip Thrust',
        sets: 4,
        repMin: 10,
        repMax: 14,
        restSeconds: 150,
      ),
      _SeedRoutineItem(
        'Chest-Supported T-Bar Row',
        sets: 3,
        repMin: 12,
        repMax: 18,
        restSeconds: 120,
      ),
      _SeedRoutineItem(
        'Dumbbell Arnold Press',
        sets: 3,
        repMin: 8,
        repMax: 12,
        restSeconds: 90,
      ),
      _SeedRoutineItem(
        'Cable Triceps Pressdown',
        sets: 3,
        repMin: 12,
        repMax: 18,
        restSeconds: 90,
      ),
      _SeedRoutineItem(
        'Barbell Shrug',
        sets: 3,
        repMin: 10,
        repMax: 14,
        restSeconds: 90,
      ),
    ],
  ),
  _SeedRoutine(
    name: 'JN Full Body 4x — Day 3: Back Focus',
    items: [
      _SeedRoutineItem(
        'Weighted Pull-Up',
        sets: 3,
        repMin: 4,
        repMax: 8,
        restSeconds: 150,
      ),
      _SeedRoutineItem(
        'Humble Row',
        sets: 3,
        repMin: 8,
        repMax: 12,
        restSeconds: 150,
      ),
      _SeedRoutineItem(
        'Leg Press',
        sets: 3,
        repMin: 12,
        repMax: 18,
        restSeconds: 150,
      ),
      _SeedRoutineItem(
        'Cable Rope Upright Row',
        sets: 3,
        repMin: 8,
        repMax: 12,
        restSeconds: 90,
      ),
      _SeedRoutineItem(
        'EZ-Bar Skull Crusher',
        sets: 3,
        repMin: 12,
        repMax: 18,
        restSeconds: 90,
      ),
      _SeedRoutineItem(
        'Hammer Curl',
        sets: 3,
        repMin: 6,
        repMax: 10,
        restSeconds: 90,
      ),
      _SeedRoutineItem(
        'Bicycle Crunch',
        sets: 3,
        repMin: 12,
        repMax: 18,
        restSeconds: 90,
      ),
    ],
  ),
  _SeedRoutine(
    name: 'JN Full Body 4x — Day 4: Lower Focus 2',
    items: [
      _SeedRoutineItem(
        'Barbell Deadlift',
        sets: 4,
        repMin: 1,
        repMax: 4,
        restSeconds: 240,
      ),
      _SeedRoutineItem(
        'Barbell Overhead Press',
        sets: 4,
        repMin: 4,
        repMax: 8,
        restSeconds: 150,
      ),
      _SeedRoutineItem(
        'Leg Extension',
        sets: 3,
        repMin: 12,
        repMax: 18,
        restSeconds: 90,
      ),
      _SeedRoutineItem(
        'Dumbbell Lateral Raise',
        sets: 3,
        repMin: 18,
        repMax: 22,
        restSeconds: 90,
      ),
      _SeedRoutineItem(
        'Seated Face Pull',
        sets: 3,
        repMin: 18,
        repMax: 22,
        restSeconds: 90,
      ),
      _SeedRoutineItem(
        'Standing Calf Raise',
        sets: 3,
        repMin: 10,
        repMax: 14,
        restSeconds: 90,
      ),
      _SeedRoutineItem(
        'Hanging Leg Raise',
        sets: 3,
        repMin: 10,
        repMax: 14,
        restSeconds: 90,
      ),
      _SeedRoutineItem(
        'Push-Up',
        sets: 2,
        repMin: 6,
        repMax: 12,
        restSeconds: 90,
      ),
    ],
  ),
  // JN Min-Max 5x, Week 1 (Block 1 intro week; 2 working sets per exercise)
  _SeedRoutine(
    name: 'JN Min-Max — Upper 1',
    items: [
      _SeedRoutineItem(
        'Incline Dumbbell Press (30°)',
        sets: 2,
        repMin: 6,
        repMax: 8,
        restSeconds: 240,
      ),
      _SeedRoutineItem(
        'Cable Flye',
        sets: 2,
        repMin: 6,
        repMax: 8,
        restSeconds: 90,
      ),
      _SeedRoutineItem(
        'Machine Lateral Raise',
        sets: 2,
        repMin: 8,
        repMax: 10,
        restSeconds: 90,
      ),
      _SeedRoutineItem(
        'One-Arm Cable Pulldown',
        sets: 2,
        repMin: 6,
        repMax: 8,
        restSeconds: 150,
      ),
      _SeedRoutineItem(
        'Incline Dumbbell Kelso Shrug',
        sets: 2,
        repMin: 6,
        repMax: 8,
        restSeconds: 150,
      ),
      _SeedRoutineItem(
        'Smith Machine JM Press',
        sets: 2,
        repMin: 6,
        repMax: 8,
        restSeconds: 90,
      ),
      _SeedRoutineItem(
        'Incline Dumbbell Preacher Curl',
        sets: 2,
        repMin: 6,
        repMax: 8,
        restSeconds: 90,
      ),
      _SeedRoutineItem(
        'Lying Leg Raise',
        sets: 2,
        repMin: 6,
        repMax: 8,
        restSeconds: 90,
      ),
    ],
  ),
  _SeedRoutine(
    name: 'JN Min-Max — Lower 1',
    items: [
      _SeedRoutineItem(
        'Nordic Ham Curl',
        sets: 2,
        repMin: 6,
        repMax: 8,
        restSeconds: 90,
      ),
      _SeedRoutineItem(
        'Barbell Lunge',
        sets: 2,
        repMin: 6,
        repMax: 8,
        restSeconds: 240,
      ),
      _SeedRoutineItem(
        'Sissy Squat',
        sets: 1,
        repMin: 6,
        repMax: 8,
        restSeconds: 150,
      ),
      _SeedRoutineItem(
        'Donkey Calf Raise',
        sets: 2,
        repMin: 6,
        repMax: 8,
        restSeconds: 90,
      ),
      _SeedRoutineItem(
        'Standing Plate Abduction',
        sets: 2,
        repMin: 6,
        repMax: 8,
        restSeconds: 90,
      ),
      _SeedRoutineItem(
        'Seated Leg Curl',
        sets: 1,
        repMin: 6,
        repMax: 8,
        restSeconds: 90,
      ),
    ],
  ),
  _SeedRoutine(
    name: 'JN Min-Max — Upper 2',
    items: [
      _SeedRoutineItem(
        'One-Arm Cable Pulldown',
        sets: 2,
        repMin: 8,
        repMax: 10,
        restSeconds: 150,
      ),
      _SeedRoutineItem(
        'Chest-Supported Dumbbell Row',
        sets: 2,
        repMin: 8,
        repMax: 10,
        restSeconds: 150,
      ),
      _SeedRoutineItem(
        'Cable Shrug',
        sets: 1,
        repMin: 6,
        repMax: 8,
        restSeconds: 90,
      ),
      _SeedRoutineItem(
        'Dumbbell Bench Press',
        sets: 2,
        repMin: 8,
        repMax: 10,
        restSeconds: 240,
      ),
      _SeedRoutineItem(
        'Machine Lateral Raise',
        sets: 2,
        repMin: 8,
        repMax: 10,
        restSeconds: 90,
      ),
      _SeedRoutineItem(
        'Machine Crunch',
        sets: 2,
        repMin: 6,
        repMax: 8,
        restSeconds: 90,
      ),
      _SeedRoutineItem(
        'Reverse Cable Crossover',
        sets: 1,
        repMin: 8,
        repMax: 10,
        restSeconds: 90,
      ),
    ],
  ),
  _SeedRoutine(
    name: 'JN Min-Max — Lower 2',
    items: [
      _SeedRoutineItem(
        'Sissy Squat',
        sets: 2,
        repMin: 8,
        repMax: 10,
        restSeconds: 90,
      ),
      _SeedRoutineItem(
        'Seated Cable Deadlift',
        sets: 2,
        repMin: 6,
        repMax: 8,
        restSeconds: 150,
      ),
      _SeedRoutineItem(
        '45° Hyperextension',
        sets: 2,
        repMin: 6,
        repMax: 8,
        restSeconds: 150,
      ),
      _SeedRoutineItem(
        'Barbell Back Squat',
        sets: 1,
        repMin: 6,
        repMax: 8,
        restSeconds: 150,
      ),
      _SeedRoutineItem(
        'Donkey Calf Raise',
        sets: 2,
        repMin: 8,
        repMax: 10,
        restSeconds: 90,
      ),
    ],
  ),
  _SeedRoutine(
    name: 'JN Min-Max — Arms & Delts',
    items: [
      _SeedRoutineItem(
        'Dumbbell Curl',
        sets: 2,
        repMin: 6,
        repMax: 8,
        restSeconds: 90,
      ),
      _SeedRoutineItem(
        'Dumbbell Skull Crusher',
        sets: 2,
        repMin: 8,
        repMax: 10,
        restSeconds: 90,
      ),
      _SeedRoutineItem(
        'Preacher Hammer Curl',
        sets: 1,
        repMin: 8,
        repMax: 10,
        restSeconds: 90,
      ),
      _SeedRoutineItem('Dip', sets: 2, repMin: 8, repMax: 10, restSeconds: 90),
      _SeedRoutineItem(
        'Dumbbell Lateral Raise',
        sets: 2,
        repMin: 8,
        repMax: 10,
        restSeconds: 90,
      ),
      _SeedRoutineItem(
        'Incline Dumbbell Curl',
        sets: 1,
        repMin: 6,
        repMax: 8,
        restSeconds: 90,
      ),
      _SeedRoutineItem(
        'Overhead Dumbbell Triceps Extension',
        sets: 2,
        repMin: 8,
        repMax: 10,
        restSeconds: 90,
      ),
      _SeedRoutineItem(
        'Hammer Curl',
        sets: 2,
        repMin: 8,
        repMax: 10,
        restSeconds: 90,
      ),
      _SeedRoutineItem(
        'High Cable Lateral Raise',
        sets: 2,
        repMin: 8,
        repMax: 10,
        restSeconds: 90,
      ),
    ],
  ),
];

/// Adds the five Jeff Nippard beginner programs to an existing install
/// exactly once.
///
/// A settings marker prevents the programs from being re-created if the
/// lifter later deletes their routines. Fresh installs get them through
/// this same path (see `GymRepository.initialize`).
Future<void> ensureNippardProgramsIfNeeded(AppDatabase db) async {
  const markerKey = 'plan_nippard_beginner_v1';
  final marker = await (db.select(
    db.appSettings,
  )..where((table) => table.key.equals(markerKey))).getSingleOrNull();
  if (marker != null) return;

  final existingRoutines = await db.select(db.routines).get();
  final existingNames = {for (final routine in existingRoutines) routine.name};
  final missingRoutines = _nippardRoutines
      .where((routine) => !existingNames.contains(routine.name))
      .toList();

  await db.transaction(() async {
    if (missingRoutines.isNotEmpty) {
      final exerciseIds = await _ensureExercises(db, [
        ..._seedExercises,
        ..._nippardExercises,
      ]);
      var position = 0;
      for (final routine in existingRoutines) {
        if (routine.position >= position) {
          position = routine.position + 1;
        }
      }
      final fallbackPool = [..._seedExercises, ..._nippardExercises];
      for (final routine in missingRoutines) {
        await _insertRoutine(
          db,
          routine,
          exerciseIds,
          position++,
          fallbackPool: fallbackPool,
        );
      }
    }
    await db
        .into(db.appSettings)
        .insertOnConflictUpdate(
          AppSettingsCompanion.insert(key: markerKey, value: '1'),
        );
  });
}

/// Exercises introduced by the Fitness FAQ Hybrid programs below.
const List<_SeedExercise> _fitnessFaqExercises = [
  _SeedExercise(
    name: 'Vertical Push-Up',
    equipment: EquipmentType.bodyweight,
    muscleGroup: 'Chest',
    repMin: 6,
    repMax: 12,
    restSeconds: 180,
    startingWeight: 0,
    notes: 'Feet-elevated / pike-style push-up variation.',
  ),
  _SeedExercise(
    name: 'Dumbbell Pullover',
    equipment: EquipmentType.dumbbell,
    muscleGroup: 'Back',
    repMin: 8,
    repMax: 12,
    restSeconds: 150,
  ),
  _SeedExercise(
    name: 'Lunge',
    equipment: EquipmentType.bodyweight,
    muscleGroup: 'Quads',
    repMin: 10,
    repMax: 15,
    restSeconds: 120,
    startingWeight: 0,
    notes: 'Bodyweight lunge; hold dumbbells as you progress.',
  ),
  _SeedExercise(
    name: 'Larsen Bench Press',
    equipment: EquipmentType.barbell,
    muscleGroup: 'Chest',
    repMin: 8,
    repMax: 12,
    restSeconds: 180,
    notes: 'Feet up on a bench, legs straight out.',
  ),
  _SeedExercise(
    name: 'Band Rear Delt Fly',
    equipment: EquipmentType.cable,
    muscleGroup: 'Rear Delts',
    repMin: 15,
    repMax: 20,
    restSeconds: 120,
    notes: 'Resistance-band rear-delt flye.',
  ),
  _SeedExercise(
    name: 'Bodyweight Row',
    equipment: EquipmentType.bodyweight,
    muscleGroup: 'Back',
    repMin: 8,
    repMax: 15,
    restSeconds: 150,
    startingWeight: 0,
    notes: 'Inverted row under a bar or on rings.',
  ),
  _SeedExercise(
    name: 'Ring Bicep Curl',
    equipment: EquipmentType.bodyweight,
    muscleGroup: 'Biceps',
    repMin: 12,
    repMax: 15,
    restSeconds: 120,
    startingWeight: 0,
  ),
  _SeedExercise(
    name: 'Pendlay Row',
    equipment: EquipmentType.barbell,
    muscleGroup: 'Back',
    repMin: 6,
    repMax: 12,
    restSeconds: 180,
  ),
  _SeedExercise(
    name: 'Back Extension',
    equipment: EquipmentType.bodyweight,
    muscleGroup: 'Back',
    repMin: 10,
    repMax: 20,
    restSeconds: 150,
    startingWeight: 0,
  ),
  _SeedExercise(
    name: 'Lu Lateral Raise',
    equipment: EquipmentType.dumbbell,
    muscleGroup: 'Shoulders',
    repMin: 12,
    repMax: 15,
    restSeconds: 120,
    notes: 'Meadows Lu raise: chest-supported incline lateral raise.',
  ),
  _SeedExercise(
    name: 'Ring Pelican Curl',
    equipment: EquipmentType.bodyweight,
    muscleGroup: 'Biceps',
    repMin: 8,
    repMax: 10,
    restSeconds: 120,
    startingWeight: 0,
  ),
  _SeedExercise(
    name: 'Spider Curl',
    equipment: EquipmentType.dumbbell,
    muscleGroup: 'Biceps',
    repMin: 10,
    repMax: 15,
    restSeconds: 120,
    notes: 'Chest-supported spider curl on an incline bench.',
  ),
  _SeedExercise(
    name: 'Dumbbell Rear Delt Fly',
    equipment: EquipmentType.dumbbell,
    muscleGroup: 'Rear Delts',
    repMin: 15,
    repMax: 20,
    restSeconds: 120,
  ),
  _SeedExercise(
    name: 'Bodyweight Tricep Extension',
    equipment: EquipmentType.bodyweight,
    muscleGroup: 'Triceps',
    repMin: 10,
    repMax: 15,
    restSeconds: 120,
    startingWeight: 0,
  ),
  _SeedExercise(
    name: 'Band Leg Extension',
    equipment: EquipmentType.cable,
    muscleGroup: 'Quads',
    repMin: 12,
    repMax: 15,
    restSeconds: 120,
    notes: 'Resistance-band leg extension.',
  ),
  _SeedExercise(
    name: 'Band Pullover',
    equipment: EquipmentType.cable,
    muscleGroup: 'Back',
    repMin: 12,
    repMax: 20,
    restSeconds: 120,
    notes: 'Resistance-band pullover.',
  ),
  _SeedExercise(
    name: 'Ring Rear Delt Fly',
    equipment: EquipmentType.bodyweight,
    muscleGroup: 'Rear Delts',
    repMin: 12,
    repMax: 15,
    restSeconds: 120,
    startingWeight: 0,
  ),
  _SeedExercise(
    name: 'BB Braced Curl',
    equipment: EquipmentType.barbell,
    muscleGroup: 'Biceps',
    repMin: 8,
    repMax: 12,
    restSeconds: 120,
    notes: 'Barbell curl braced against a rack post.',
  ),
  _SeedExercise(
    name: 'Ring Chest Fly',
    equipment: EquipmentType.bodyweight,
    muscleGroup: 'Chest',
    repMin: 12,
    repMax: 15,
    restSeconds: 120,
    startingWeight: 0,
  ),
  _SeedExercise(
    name: 'Band Lateral Raise',
    equipment: EquipmentType.cable,
    muscleGroup: 'Shoulders',
    repMin: 12,
    repMax: 15,
    restSeconds: 120,
    notes: 'Resistance-band lateral raise.',
  ),
  _SeedExercise(
    name: 'Dumbbell Tricep Kickback',
    equipment: EquipmentType.dumbbell,
    muscleGroup: 'Triceps',
    repMin: 10,
    repMax: 12,
    restSeconds: 120,
  ),
  _SeedExercise(
    name: 'Single-Leg Squat',
    equipment: EquipmentType.bodyweight,
    muscleGroup: 'Quads',
    repMin: 6,
    repMax: 12,
    restSeconds: 150,
    startingWeight: 0,
  ),
  _SeedExercise(
    name: 'Band Hamstring Curl',
    equipment: EquipmentType.cable,
    muscleGroup: 'Hamstrings',
    repMin: 12,
    repMax: 15,
    restSeconds: 120,
    notes: 'Resistance-band hamstring curl.',
  ),
];

/// Week 1 workouts from the Fitness FAQ Hybrid programs
/// (`Fitness/Fitness FAQ/FULL BODY.pdf`, `PUSH_PULL_LEGS.pdf`).
const List<_SeedRoutine> _fitnessFaqRoutines = [
  // FF Hybrid Full Body — Week 1 (4 days)
  _SeedRoutine(
    name: 'FF Full Body — Day 1',
    items: [
      _SeedRoutineItem(
        'Barbell Romanian Deadlift',
        sets: 3,
        repMin: 6,
        repMax: 8,
        restSeconds: 180,
      ),
      _SeedRoutineItem(
        'Barbell Overhead Press',
        sets: 3,
        repMin: 8,
        repMax: 10,
        restSeconds: 180,
      ),
      _SeedRoutineItem(
        'Pull-Up',
        sets: 3,
        repMin: 8,
        repMax: 10,
        restSeconds: 180,
      ),
      _SeedRoutineItem(
        'Push-Up',
        sets: 3,
        repMin: 8,
        repMax: 12,
        restSeconds: 150,
      ),
      _SeedRoutineItem(
        'Sissy Squat',
        sets: 3,
        repMin: 8,
        repMax: 15,
        restSeconds: 120,
      ),
      _SeedRoutineItem(
        'Band Rear Delt Fly',
        sets: 3,
        repMin: 15,
        repMax: 20,
        restSeconds: 120,
      ),
      _SeedRoutineItem(
        'Incline Dumbbell Curl',
        sets: 3,
        repMin: 8,
        repMax: 12,
        restSeconds: 120,
      ),
    ],
  ),
  _SeedRoutine(
    name: 'FF Full Body — Day 2',
    items: [
      _SeedRoutineItem(
        'Vertical Push-Up',
        sets: 3,
        repMin: 6,
        repMax: 8,
        restSeconds: 180,
      ),
      _SeedRoutineItem(
        'Dumbbell Pullover',
        sets: 3,
        repMin: 8,
        repMax: 12,
        restSeconds: 150,
      ),
      _SeedRoutineItem(
        'Lunge',
        sets: 3,
        repMin: 12,
        repMax: 15,
        restSeconds: 120,
      ),
      _SeedRoutineItem(
        'Larsen Bench Press',
        sets: 3,
        repMin: 8,
        repMax: 12,
        restSeconds: 180,
      ),
      _SeedRoutineItem(
        'Dumbbell Row',
        sets: 3,
        repMin: 10,
        repMax: 12,
        restSeconds: 180,
      ),
      _SeedRoutineItem(
        'Dumbbell Fly',
        sets: 3,
        repMin: 12,
        repMax: 15,
        restSeconds: 120,
      ),
      _SeedRoutineItem(
        'Standing Calf Raise',
        sets: 3,
        repMin: 10,
        repMax: 12,
        restSeconds: 120,
      ),
      _SeedRoutineItem(
        'Bodyweight Tricep Extension',
        sets: 3,
        repMin: 10,
        repMax: 15,
        restSeconds: 120,
      ),
    ],
  ),
  _SeedRoutine(
    name: 'FF Full Body — Day 3',
    items: [
      _SeedRoutineItem(
        'Barbell Back Squat',
        sets: 3,
        repMin: 6,
        repMax: 8,
        restSeconds: 180,
      ),
      _SeedRoutineItem('Dip', sets: 3, repMin: 8, repMax: 10, restSeconds: 180),
      _SeedRoutineItem(
        'Chin-Up',
        sets: 3,
        repMin: 8,
        repMax: 10,
        restSeconds: 180,
      ),
      _SeedRoutineItem(
        'Nordic Ham Curl',
        sets: 3,
        repMin: 8,
        repMax: 12,
        restSeconds: 150,
      ),
      _SeedRoutineItem(
        'Bodyweight Row',
        sets: 3,
        repMin: 8,
        repMax: 15,
        restSeconds: 150,
      ),
      _SeedRoutineItem(
        'Dumbbell Lateral Raise',
        sets: 3,
        repMin: 12,
        repMax: 15,
        restSeconds: 120,
      ),
      _SeedRoutineItem(
        'Standing Calf Raise',
        sets: 3,
        repMin: 10,
        repMax: 12,
        restSeconds: 120,
      ),
      _SeedRoutineItem(
        'Ring Bicep Curl',
        sets: 3,
        repMin: 12,
        repMax: 15,
        restSeconds: 120,
      ),
    ],
  ),
  _SeedRoutine(
    name: 'FF Full Body — Day 4',
    items: [
      _SeedRoutineItem(
        'Pendlay Row',
        sets: 3,
        repMin: 6,
        repMax: 8,
        restSeconds: 180,
      ),
      _SeedRoutineItem(
        'Barbell Incline Press',
        sets: 3,
        repMin: 8,
        repMax: 12,
        restSeconds: 180,
      ),
      _SeedRoutineItem(
        'Neutral-Grip Pull-Up',
        sets: 3,
        repMin: 8,
        repMax: 10,
        restSeconds: 180,
      ),
      _SeedRoutineItem(
        'Push-Up',
        sets: 3,
        repMin: 8,
        repMax: 12,
        restSeconds: 150,
      ),
      _SeedRoutineItem(
        'Back Extension',
        sets: 3,
        repMin: 10,
        repMax: 20,
        restSeconds: 150,
      ),
      _SeedRoutineItem(
        'Lu Lateral Raise',
        sets: 3,
        repMin: 12,
        repMax: 15,
        restSeconds: 120,
      ),
      _SeedRoutineItem(
        'Dumbbell Skull Crusher',
        sets: 3,
        repMin: 12,
        repMax: 15,
        restSeconds: 120,
      ),
      _SeedRoutineItem(
        'Dumbbell Rear Delt Fly',
        sets: 3,
        repMin: 15,
        repMax: 20,
        restSeconds: 120,
      ),
      _SeedRoutineItem(
        'Standing Calf Raise',
        sets: 3,
        repMin: 10,
        repMax: 12,
        restSeconds: 120,
      ),
    ],
  ),
  // FF Hybrid Push/Pull/Legs — Week 1 (6 days)
  _SeedRoutine(
    name: 'FF Push/Pull/Legs — Pull 1',
    items: [
      _SeedRoutineItem(
        'Pull-Up',
        sets: 3,
        repMin: 6,
        repMax: 8,
        restSeconds: 180,
      ),
      _SeedRoutineItem(
        'Pendlay Row',
        sets: 3,
        repMin: 8,
        repMax: 10,
        restSeconds: 180,
      ),
      _SeedRoutineItem(
        'Dumbbell Pullover',
        sets: 3,
        repMin: 8,
        repMax: 12,
        restSeconds: 120,
      ),
      _SeedRoutineItem(
        'Dumbbell Rear Delt Fly',
        sets: 3,
        repMin: 15,
        repMax: 20,
        restSeconds: 120,
      ),
      _SeedRoutineItem(
        'Ring Pelican Curl',
        sets: 3,
        repMin: 8,
        repMax: 10,
        restSeconds: 120,
      ),
      _SeedRoutineItem(
        'Spider Curl',
        sets: 3,
        repMin: 10,
        repMax: 15,
        restSeconds: 120,
      ),
    ],
  ),
  _SeedRoutine(
    name: 'FF Push/Pull/Legs — Push 1',
    items: [
      _SeedRoutineItem(
        'Barbell Overhead Press',
        sets: 3,
        repMin: 6,
        repMax: 8,
        restSeconds: 180,
      ),
      _SeedRoutineItem('Dip', sets: 3, repMin: 8, repMax: 10, restSeconds: 180),
      _SeedRoutineItem(
        'Larsen Bench Press',
        sets: 3,
        repMin: 8,
        repMax: 12,
        restSeconds: 180,
      ),
      _SeedRoutineItem(
        'Dumbbell Fly',
        sets: 3,
        repMin: 12,
        repMax: 15,
        restSeconds: 120,
      ),
      _SeedRoutineItem(
        'Bodyweight Tricep Extension',
        sets: 3,
        repMin: 10,
        repMax: 15,
        restSeconds: 120,
      ),
      _SeedRoutineItem(
        'Dumbbell Lateral Raise',
        sets: 3,
        repMin: 12,
        repMax: 15,
        restSeconds: 120,
      ),
    ],
  ),
  _SeedRoutine(
    name: 'FF Push/Pull/Legs — Legs 1',
    items: [
      _SeedRoutineItem(
        'Barbell Back Squat',
        sets: 3,
        repMin: 6,
        repMax: 8,
        restSeconds: 180,
      ),
      _SeedRoutineItem(
        'Barbell Romanian Deadlift',
        sets: 3,
        repMin: 8,
        repMax: 10,
        restSeconds: 180,
      ),
      _SeedRoutineItem(
        'Barbell Hip Thrust',
        sets: 3,
        repMin: 10,
        repMax: 15,
        restSeconds: 150,
      ),
      _SeedRoutineItem(
        'Lunge',
        sets: 2,
        repMin: 10,
        repMax: 15,
        restSeconds: 150,
      ),
      _SeedRoutineItem(
        'Nordic Ham Curl',
        sets: 3,
        repMin: 8,
        repMax: 12,
        restSeconds: 120,
      ),
      _SeedRoutineItem(
        'Band Leg Extension',
        sets: 3,
        repMin: 12,
        repMax: 15,
        restSeconds: 120,
      ),
      _SeedRoutineItem(
        'Standing Calf Raise',
        sets: 3,
        repMin: 10,
        repMax: 12,
        restSeconds: 120,
      ),
    ],
  ),
  _SeedRoutine(
    name: 'FF Push/Pull/Legs — Pull 2',
    items: [
      _SeedRoutineItem(
        'Chin-Up',
        sets: 3,
        repMin: 6,
        repMax: 8,
        restSeconds: 180,
      ),
      _SeedRoutineItem(
        'Bodyweight Row',
        sets: 3,
        repMin: 8,
        repMax: 15,
        restSeconds: 150,
      ),
      _SeedRoutineItem(
        'Dumbbell Row',
        sets: 3,
        repMin: 12,
        repMax: 15,
        restSeconds: 150,
      ),
      _SeedRoutineItem(
        'Band Pullover',
        sets: 3,
        repMin: 12,
        repMax: 15,
        restSeconds: 120,
      ),
      _SeedRoutineItem(
        'Ring Rear Delt Fly',
        sets: 3,
        repMin: 12,
        repMax: 15,
        restSeconds: 120,
      ),
      _SeedRoutineItem(
        'BB Braced Curl',
        sets: 3,
        repMin: 8,
        repMax: 12,
        restSeconds: 120,
      ),
      _SeedRoutineItem(
        'Hammer Curl',
        sets: 3,
        repMin: 10,
        repMax: 15,
        restSeconds: 120,
      ),
    ],
  ),
  _SeedRoutine(
    name: 'FF Push/Pull/Legs — Push 2',
    items: [
      _SeedRoutineItem(
        'Vertical Push-Up',
        sets: 3,
        repMin: 6,
        repMax: 8,
        restSeconds: 180,
      ),
      _SeedRoutineItem(
        'Push-Up',
        sets: 3,
        repMin: 8,
        repMax: 12,
        restSeconds: 180,
      ),
      _SeedRoutineItem(
        'Barbell Incline Press',
        sets: 3,
        repMin: 8,
        repMax: 12,
        restSeconds: 180,
      ),
      _SeedRoutineItem(
        'Ring Chest Fly',
        sets: 3,
        repMin: 12,
        repMax: 15,
        restSeconds: 120,
      ),
      _SeedRoutineItem(
        'Band Lateral Raise',
        sets: 3,
        repMin: 12,
        repMax: 15,
        restSeconds: 120,
      ),
      _SeedRoutineItem(
        'Dumbbell Tricep Kickback',
        sets: 3,
        repMin: 10,
        repMax: 12,
        restSeconds: 120,
      ),
    ],
  ),
  _SeedRoutine(
    name: 'FF Push/Pull/Legs — Legs 2',
    items: [
      _SeedRoutineItem(
        'Single-Leg Squat',
        sets: 3,
        repMin: 6,
        repMax: 8,
        restSeconds: 150,
      ),
      _SeedRoutineItem(
        'Barbell Back Squat',
        sets: 2,
        repMin: 12,
        repMax: 15,
        restSeconds: 180,
      ),
      _SeedRoutineItem(
        'Back Extension',
        sets: 3,
        repMin: 10,
        repMax: 20,
        restSeconds: 150,
      ),
      _SeedRoutineItem(
        'Band Hamstring Curl',
        sets: 3,
        repMin: 12,
        repMax: 15,
        restSeconds: 120,
      ),
      _SeedRoutineItem(
        'Sissy Squat',
        sets: 3,
        repMin: 8,
        repMax: 12,
        restSeconds: 120,
      ),
      _SeedRoutineItem(
        'Standing Calf Raise',
        sets: 3,
        repMin: 10,
        repMax: 12,
        restSeconds: 120,
      ),
    ],
  ),
];

/// Adds the Fitness FAQ Hybrid programs to an existing install exactly once.
Future<void> ensureFitnessFaqProgramsIfNeeded(AppDatabase db) async {
  const markerKey = 'plan_fitness_faq_v1';
  final marker = await (db.select(
    db.appSettings,
  )..where((table) => table.key.equals(markerKey))).getSingleOrNull();
  if (marker != null) return;

  final existingRoutines = await db.select(db.routines).get();
  final existingNames = {for (final routine in existingRoutines) routine.name};
  final missingRoutines = _fitnessFaqRoutines
      .where((routine) => !existingNames.contains(routine.name))
      .toList();

  await db.transaction(() async {
    if (missingRoutines.isNotEmpty) {
      final exerciseIds = await _ensureExercises(db, [
        ..._seedExercises,
        ..._nippardExercises,
        ..._fitnessFaqExercises,
      ]);
      var position = 0;
      for (final routine in existingRoutines) {
        if (routine.position >= position) {
          position = routine.position + 1;
        }
      }
      final fallbackPool = [
        ..._seedExercises,
        ..._nippardExercises,
        ..._fitnessFaqExercises,
      ];
      for (final routine in missingRoutines) {
        await _insertRoutine(
          db,
          routine,
          exerciseIds,
          position++,
          fallbackPool: fallbackPool,
        );
      }
    }
    await db
        .into(db.appSettings)
        .insertOnConflictUpdate(
          AppSettingsCompanion.insert(key: markerKey, value: '1'),
        );
  });
}

/// Stamps shipped routines with their template key once on upgraded installs.
///
/// Only unambiguous names are stamped; a user-created routine whose name
/// collides with a template stays keyless and is left alone by
/// [restoreDefaultRoutines].
Future<void> ensureRoutineTemplateKeysIfNeeded(AppDatabase db) async {
  const markerKey = 'routine_template_keys_v1';
  final marker = await (db.select(
    db.appSettings,
  )..where((table) => table.key.equals(markerKey))).getSingleOrNull();
  if (marker != null) return;

  await db.transaction(() async {
    final routines = await db.select(db.routines).get();
    final counts = <String, int>{};
    for (final routine in routines) {
      counts[routine.name] = (counts[routine.name] ?? 0) + 1;
    }
    final knownNames = <String>{
      for (final routine in _seedRoutines) routine.name,
      for (final routine in _nippardRoutines) routine.name,
      for (final routine in _fitnessFaqRoutines) routine.name,
      _legacySessionQName,
    };
    for (final routine in routines) {
      if (routine.templateKey != null) continue;
      if (!knownNames.contains(routine.name)) continue;
      if ((counts[routine.name] ?? 0) != 1) continue;
      await (db.update(db.routines)
            ..where((table) => table.id.equals(routine.id)))
          .write(RoutinesCompanion(templateKey: Value(routine.name)));
    }
    await db
        .into(db.appSettings)
        .insertOnConflictUpdate(
          AppSettingsCompanion.insert(key: markerKey, value: '1'),
        );
  });
}

Future<void> seedIfNeeded(AppDatabase db) async {
  // Only emptiness matters here: fetching the whole exercise table on every
  // launch was pure startup cost.
  final existingExercise = await (db.select(
    db.exercises,
  )..limit(1)).getSingleOrNull();
  // Once any exercise exists this is not a fresh install. Never re-create the
  // seed routines: a lifter who deleted them should not see them resurrected
  // on the next launch.
  if (existingExercise != null) return;

  await db.transaction(() async {
    final exerciseIds = await _ensureExercises(db, _seedExercises);
    final existingRoutines = await db.select(db.routines).get();
    if (existingRoutines.isEmpty) {
      for (
        var routineIndex = 0;
        routineIndex < _seedRoutines.length;
        routineIndex++
      ) {
        await _insertRoutine(
          db,
          _seedRoutines[routineIndex],
          exerciseIds,
          routineIndex,
        );
      }
    }
  });
}

const _sessionPName = 'Session P — Push';
const _sessionQName = 'Session Q — Pull, Delts & Arms';
const _legacySessionQName = 'Session Q — Delts & Arms';

/// Exercises the Session P / Session Q plan needs in the library.
const Set<String> _planExerciseNames = {
  'Barbell Bench Press (1s Pause)',
  'Incline Dumbbell Press (30°)',
  'Lean-Away Dumbbell Lateral Raise',
  'Overhead Dumbbell Triceps Extension',
  'Pull-Up',
  'Meadows Row',
  'Incline Dumbbell Preacher Curl',
  'Hammer Curl (2–3s Lowering)',
};

/// The Session Q template as it shipped before the Pull, Delts & Arms
/// revision. Only used to recognize a routine the lifter never edited.
const List<_SeedRoutineItem> _legacySessionQItems = [
  _SeedRoutineItem(
    'Lean-Away Dumbbell Lateral Raise',
    sets: 4,
    repMin: 12,
    repMax: 20,
    restSeconds: 60,
  ),
  _SeedRoutineItem(
    'Incline Dumbbell Preacher Curl',
    sets: 3,
    repMin: 8,
    repMax: 10,
    restSeconds: 90,
  ),
  _SeedRoutineItem(
    'Chest-Supported Reverse Fly',
    sets: 3,
    repMin: 12,
    repMax: 20,
    restSeconds: 60,
  ),
  _SeedRoutineItem(
    'Hammer Curl (2–3s Lowering)',
    sets: 3,
    repMin: 10,
    repMax: 12,
    restSeconds: 90,
  ),
];

/// Adds the Session P / Session Q plan to an existing install exactly once.
///
/// A settings marker prevents the plan from being re-created if the lifter
/// later deletes one of its routines.
Future<void> ensurePlanIfNeeded(AppDatabase db) async {
  const markerKey = 'plan_pq_v1';
  final marker = await (db.select(
    db.appSettings,
  )..where((table) => table.key.equals(markerKey))).getSingleOrNull();
  if (marker != null) return;

  const planRoutineNames = {_sessionPName, _sessionQName};

  final existingRoutines = await db.select(db.routines).get();
  final existingNames = {for (final routine in existingRoutines) routine.name};
  final missingRoutines = _seedRoutines
      .where(
        (routine) =>
            planRoutineNames.contains(routine.name) &&
            !existingNames.contains(routine.name),
      )
      .toList();

  await db.transaction(() async {
    if (missingRoutines.isNotEmpty) {
      final planExercises = _seedExercises
          .where((exercise) => _planExerciseNames.contains(exercise.name))
          .toList();
      final exerciseIds = await _ensureExercises(db, planExercises);
      var position = 0;
      for (final routine in existingRoutines) {
        if (routine.position >= position) {
          position = routine.position + 1;
        }
      }
      for (final routine in missingRoutines) {
        await _insertRoutine(db, routine, exerciseIds, position++);
      }
    }
    await db
        .into(db.appSettings)
        .insertOnConflictUpdate(
          AppSettingsCompanion.insert(key: markerKey, value: '1'),
        );
  });
}

/// Upgrades the Session P / Session Q plan to the current templates once.
///
/// The routines are edited in place, so their ids survive and workout
/// history, rotation order and exercise progression stay untouched. A
/// routine the lifter customized no longer matches the previous template and
/// is left alone; “Reset default routines” in Settings restores it on demand.
Future<void> ensurePlanV2IfNeeded(AppDatabase db) async {
  const markerKey = 'plan_pq_v2';
  final marker = await (db.select(
    db.appSettings,
  )..where((table) => table.key.equals(markerKey))).getSingleOrNull();
  if (marker != null) return;

  await db.transaction(() async {
    final routines = await db.select(db.routines).get();
    RoutineRow? find(String name) {
      for (final routine in routines) {
        if (routine.name == name) return routine;
      }
      return null;
    }

    final sessionQ = find(_legacySessionQName) ?? find(_sessionQName);
    if (sessionQ != null &&
        await _routineMatches(db, sessionQ.id, _legacySessionQItems)) {
      final exerciseIds = await _ensureExercises(
        db,
        _seedExercises
            .where((exercise) => _planExerciseNames.contains(exercise.name))
            .toList(),
      );
      await _syncRoutineToTemplate(
        db,
        sessionQ.id,
        _seedRoutineNamed(_sessionQName),
        exerciseIds,
      );
      await (db.update(
        db.routines,
      )..where((table) => table.id.equals(sessionQ.id))).write(
        RoutinesCompanion(
          name: Value(_sessionQName),
          templateKey: Value(_sessionQName),
        ),
      );
    }

    await db
        .into(db.appSettings)
        .insertOnConflictUpdate(
          AppSettingsCompanion.insert(key: markerKey, value: '1'),
        );
  });
}

/// The Session P / Session Q templates as they shipped in plan v2, used to
/// recognize an untouched routine before the latest revision.
const List<_SeedRoutineItem> _v2SessionPItems = [
  _SeedRoutineItem(
    'Barbell Bench Press (1s Pause)',
    sets: 3,
    repMin: 6,
    repMax: 8,
    restSeconds: 150,
  ),
  _SeedRoutineItem(
    'Incline Dumbbell Press (30°)',
    sets: 3,
    repMin: 8,
    repMax: 10,
    restSeconds: 150,
  ),
  _SeedRoutineItem(
    'Lean-Away Dumbbell Lateral Raise',
    sets: 3,
    repMin: 12,
    repMax: 20,
    restSeconds: 60,
  ),
  _SeedRoutineItem(
    'Overhead Dumbbell Triceps Extension',
    sets: 4,
    repMin: 10,
    repMax: 12,
    restSeconds: 90,
  ),
];

const List<_SeedRoutineItem> _v2SessionQItems = [
  _SeedRoutineItem('Pull-Up', sets: 3, repMin: 6, repMax: 12, restSeconds: 120),
  _SeedRoutineItem(
    'Chest-Supported Dumbbell Row (45° Elbow Flare)',
    sets: 3,
    repMin: 8,
    repMax: 12,
    restSeconds: 120,
  ),
  _SeedRoutineItem(
    'Lean-Away Dumbbell Lateral Raise',
    sets: 3,
    repMin: 12,
    repMax: 20,
    restSeconds: 60,
  ),
  _SeedRoutineItem(
    'Incline Dumbbell Preacher Curl',
    sets: 3,
    repMin: 8,
    repMax: 10,
    restSeconds: 90,
  ),
  _SeedRoutineItem(
    'Hammer Curl (2–3s Lowering)',
    sets: 2,
    repMin: 10,
    repMax: 12,
    restSeconds: 90,
  ),
];

/// Upgrades the Session P / Session Q plan to the current templates once and
/// makes Session P/Q the only shipped routines in Today's rotation.
Future<void> ensurePlanV3IfNeeded(AppDatabase db) async {
  const markerKey = 'plan_pq_v3';
  final marker = await (db.select(
    db.appSettings,
  )..where((table) => table.key.equals(markerKey))).getSingleOrNull();
  if (marker != null) return;

  await db.transaction(() async {
    final routines = await db.select(db.routines).get();
    RoutineRow? find(String name) {
      for (final routine in routines) {
        if (routine.name == name) return routine;
      }
      return null;
    }

    final exerciseIds = await _ensureExercises(
      db,
      _seedExercises
          .where((exercise) => _planExerciseNames.contains(exercise.name))
          .toList(),
    );
    // Keep existing installs' Pull-Up note in sync with the shipped cue.
    await (db.update(db.exercises)..where(
          (table) =>
              table.name.equals('Pull-Up') &
              (table.notes.isNull() | table.notes.trim().equals('')),
        ))
        .write(
          const ExercisesCompanion(
            notes: Value('Add weight once you hit 3 × 12 cleanly.'),
          ),
        );

    final sessionP = find(_sessionPName);
    if (sessionP != null &&
        await _routineMatches(db, sessionP.id, _v2SessionPItems)) {
      await _syncRoutineToTemplate(
        db,
        sessionP.id,
        _seedRoutineNamed(_sessionPName),
        exerciseIds,
      );
      await (db.update(
        db.routines,
      )..where((table) => table.id.equals(sessionP.id))).write(
        const RoutinesCompanion(
          name: Value(_sessionPName),
          templateKey: Value(_sessionPName),
          inRotation: Value(true),
        ),
      );
    }

    final sessionQ = find(_legacySessionQName) ?? find(_sessionQName);
    if (sessionQ != null &&
        await _routineMatches(db, sessionQ.id, _v2SessionQItems)) {
      await _syncRoutineToTemplate(
        db,
        sessionQ.id,
        _seedRoutineNamed(_sessionQName),
        exerciseIds,
      );
      await (db.update(
        db.routines,
      )..where((table) => table.id.equals(sessionQ.id))).write(
        const RoutinesCompanion(
          name: Value(_sessionQName),
          templateKey: Value(_sessionQName),
          inRotation: Value(true),
        ),
      );
    }

    // Rotation: only the shipped Push/Pull plan rotates by default. User-made
    // routines keep whatever rotation choice the lifter made for them.
    final allRoutines = await db.select(db.routines).get();
    for (final routine in allRoutines) {
      final isPlan =
          routine.templateKey == _sessionPName ||
          routine.templateKey == _sessionQName ||
          routine.name == _sessionPName ||
          routine.name == _sessionQName ||
          routine.name == _legacySessionQName;
      if (isPlan) {
        if (!routine.inRotation) {
          await (db.update(db.routines)
                ..where((table) => table.id.equals(routine.id)))
              .write(const RoutinesCompanion(inRotation: Value(true)));
        }
        continue;
      }
      if (routine.templateKey == null) continue;
      if (routine.inRotation) {
        await (db.update(db.routines)
              ..where((table) => table.id.equals(routine.id)))
            .write(const RoutinesCompanion(inRotation: Value(false)));
      }
    }

    await db
        .into(db.appSettings)
        .insertOnConflictUpdate(
          AppSettingsCompanion.insert(key: markerKey, value: '1'),
        );
  });
}

/// Restores the built-in starter routines to their shipped templates,
/// re-creating any that were deleted.
///
/// Workout history, logged sets and exercise progression are untouched:
/// routines are rewritten in place (or added), never deleted. Routines the
/// lifter created are left alone. The Session P/Q plan is put back into
/// rotation, matching how it ships.
Future<void> restoreDefaultRoutines(AppDatabase db) async {
  await db.transaction(() async {
    final exerciseIds = await _ensureExercises(db, _seedExercises);
    final routines = await db.select(db.routines).get();
    var position = 0;
    for (final routine in routines) {
      if (routine.position >= position) {
        position = routine.position + 1;
      }
    }
    for (final template in _seedRoutines) {
      RoutineRow? existing;
      for (final routine in routines) {
        final isTemplateKey =
            routine.templateKey == template.name ||
            (template.name == _sessionQName &&
                routine.templateKey == _legacySessionQName);
        if (isTemplateKey) {
          existing = routine;
          break;
        }
      }
      if (existing == null) {
        await _insertRoutine(db, template, exerciseIds, position++);
        continue;
      }
      final target = existing;
      await _syncRoutineToTemplate(db, target.id, template, exerciseIds);
      final isPlanRoutine =
          template.name == _sessionPName || template.name == _sessionQName;
      await (db.update(
        db.routines,
      )..where((table) => table.id.equals(target.id))).write(
        RoutinesCompanion(
          name: Value(template.name),
          templateKey: Value(template.name),
          inRotation: isPlanRoutine ? const Value(true) : const Value.absent(),
        ),
      );
    }
  });
}

_SeedRoutine _seedRoutineNamed(String name) =>
    _seedRoutines.firstWhere((routine) => routine.name == name);

/// Whether [routineId] still holds exactly [items] in order (name, sets,
/// reps and rest) — i.e. the lifter never edited this template.
Future<bool> _routineMatches(
  AppDatabase db,
  int routineId,
  List<_SeedRoutineItem> items,
) async {
  final rows =
      await (db.select(db.routineExercises).join([
              innerJoin(
                db.exercises,
                db.exercises.id.equalsExp(db.routineExercises.exerciseId),
              ),
            ])
            ..where(db.routineExercises.routineId.equals(routineId))
            ..orderBy([OrderingTerm.asc(db.routineExercises.position)]))
          .get();
  if (rows.length != items.length) return false;
  for (var index = 0; index < items.length; index++) {
    final row = rows[index].readTable(db.routineExercises);
    final exercise = rows[index].readTable(db.exercises);
    final item = items[index];
    if (row.supersetGroup != null || row.autoWarmups) return false;
    if (exercise.name != item.exercise ||
        (item.sets != null && row.sets != item.sets) ||
        (item.repMin != null && row.repMin != item.repMin) ||
        (item.repMax != null && row.repMax != item.repMax) ||
        (item.restSeconds != null && row.restSeconds != item.restSeconds)) {
      return false;
    }
  }
  return true;
}

/// Rewrites [routineId] to exactly match [template].
///
/// Rows for exercises that stay are updated in place, so their ids (and with
/// them learned rest suggestions and session back-references) survive. Rows
/// that leave have their session back-reference cleared first, then are
/// deleted; past sessions keep their own snapshot either way.
Future<void> _syncRoutineToTemplate(
  AppDatabase db,
  int routineId,
  _SeedRoutine template,
  Map<String, int> exerciseIds,
) async {
  final existing =
      await (db.select(db.routineExercises)
            ..where((table) => table.routineId.equals(routineId))
            ..orderBy([(table) => OrderingTerm.asc(table.position)]))
          .get();
  final byExercise = <int, RoutineExerciseRow>{};
  for (final row in existing) {
    byExercise.putIfAbsent(row.exerciseId, () => row);
  }
  final kept = <int>{};
  for (var index = 0; index < template.items.length; index++) {
    final item = template.items[index];
    final exerciseId = exerciseIds[item.exercise];
    if (exerciseId == null) continue;
    final fallback = _seedExercises.firstWhere(
      (exercise) => exercise.name == item.exercise,
    );
    final sets = item.sets ?? 3;
    final repMin = item.repMin ?? fallback.repMin;
    final repMax = item.repMax ?? fallback.repMax;
    final restSeconds = item.restSeconds ?? fallback.restSeconds;
    final row = byExercise[exerciseId];
    if (row == null) {
      await db
          .into(db.routineExercises)
          .insert(
            RoutineExercisesCompanion.insert(
              routineId: routineId,
              exerciseId: exerciseId,
              position: Value(index),
              sets: Value(sets),
              repMin: Value(repMin),
              repMax: Value(repMax),
              restSeconds: Value(restSeconds),
            ),
          );
      continue;
    }
    kept.add(row.id);
    await (db.update(
      db.routineExercises,
    )..where((table) => table.id.equals(row.id))).write(
      RoutineExercisesCompanion(
        position: Value(index),
        sets: Value(sets),
        repMin: Value(repMin),
        repMax: Value(repMax),
        restSeconds: Value(restSeconds),
        supersetGroup: const Value(null),
        autoWarmups: const Value(false),
        suggestedRestSeconds: row.restSeconds == restSeconds
            ? const Value.absent()
            : const Value(null),
      ),
    );
  }
  for (final row in existing) {
    if (kept.contains(row.id)) continue;
    await (db.update(db.sessionExercises)
          ..where((table) => table.routineExerciseId.equals(row.id)))
        .write(const SessionExercisesCompanion(routineExerciseId: Value(null)));
    await (db.delete(
      db.routineExercises,
    )..where((table) => table.id.equals(row.id))).go();
  }
}

Future<Map<String, int>> _ensureExercises(
  AppDatabase db,
  List<_SeedExercise> seeds,
) async {
  final existing = await (db.select(
    db.exercises,
  )..orderBy([(table) => OrderingTerm.asc(table.id)])).get();
  final ids = <String, int>{};
  for (final exercise in existing) {
    // Deterministic first-row-wins resolution when legacy data contains
    // duplicate display names.
    ids.putIfAbsent(exercise.name, () => exercise.id);
  }
  for (final seed in seeds) {
    if (ids.containsKey(seed.name)) continue;
    final id = await db
        .into(db.exercises)
        .insert(
          ExercisesCompanion.insert(
            name: seed.name,
            equipment: seed.equipment.name,
            muscleGroup: Value(seed.muscleGroup),
            defaultSets: const Value(3),
            repMin: Value(seed.repMin),
            repMax: Value(seed.repMax),
            restSeconds: Value(seed.restSeconds),
            startingWeight: Value(seed.startingWeight),
            notes: Value(seed.notes),
          ),
        );
    ids[seed.name] = id;
  }
  return ids;
}

Future<void> _insertRoutine(
  AppDatabase db,
  _SeedRoutine routine,
  Map<String, int> exerciseIds,
  int position, {
  List<_SeedExercise> fallbackPool = _seedExercises,
}) async {
  final routineId = await db
      .into(db.routines)
      .insert(
        RoutinesCompanion.insert(
          name: routine.name,
          templateKey: Value(routine.name),
          position: Value(position),
          inRotation: Value(routine.inRotation),
        ),
      );

  for (var itemIndex = 0; itemIndex < routine.items.length; itemIndex++) {
    final item = routine.items[itemIndex];
    final exerciseId = exerciseIds[item.exercise];
    if (exerciseId == null) continue;
    final fallback = fallbackPool.firstWhere(
      (exercise) => exercise.name == item.exercise,
    );
    await db
        .into(db.routineExercises)
        .insert(
          RoutineExercisesCompanion.insert(
            routineId: routineId,
            exerciseId: exerciseId,
            position: Value(itemIndex),
            sets: Value(item.sets ?? 3),
            repMin: Value(item.repMin ?? fallback.repMin),
            repMax: Value(item.repMax ?? fallback.repMax),
            restSeconds: Value(item.restSeconds ?? fallback.restSeconds),
          ),
        );
  }
}
