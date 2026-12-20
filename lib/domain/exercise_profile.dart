import 'models.dart';

enum MovementPattern {
  squat,
  hinge,
  horizontalPush,
  verticalPush,
  horizontalPull,
  verticalPull,
  isolation,
  core,
  unknown,
}

/// Persistable exercise classifications that override name inference.
///
/// Stored on the exercise (`profileKind`) so renaming an exercise cannot
/// silently change its progression parameters mid-block. `null` (auto) keeps
/// the legacy name-based inference for exercises created before this field
/// existed; the editor lets the lifter pin any other kind explicitly.
abstract final class ExerciseProfileKind {
  static const auto = 'auto';
  static const compound = 'compound';
  static const isolation = 'isolation';
  static const machine = 'machine';
  static const unilateral = 'unilateral';
  static const standard = 'standard';

  static const values = [
    auto,
    compound,
    isolation,
    machine,
    unilateral,
    standard,
  ];

  static String label(String? kind) => switch (kind) {
    compound => 'Compound',
    isolation => 'Isolation',
    machine => 'Machine',
    unilateral => 'Unilateral',
    standard => 'Standard',
    _ => 'Auto-detect from name',
  };
}

/// Exercise-specific behaviour for autoprogression.
///
/// MacroFactor's model is proprietary, so these are explicit, tunable profiles
/// rather than an imitation of hidden weights. They keep compounds aggressive
/// enough, isolations conservative, and mixed-load sessions honest.
class ExerciseProfile {
  const ExerciseProfile({
    required this.pattern,
    required this.compound,
    required this.unilateral,
    required this.machine,
    required this.jumpTolerance,
    required this.repBuffer,
    required this.coarseJumpRepExtension,
    required this.maxRepExtension,
    required this.deloadFactor,
    required this.fatiguePerSet,
  });

  final MovementPattern pattern;
  final bool compound;
  final bool unilateral;
  final bool machine;

  /// Fallback acceptable load jump when no e1RM can be calculated.
  final double jumpTolerance;

  /// Extra predicted reps required before a load jump. Isolations need more.
  final int repBuffer;

  /// Extra reps allowed before a coarse jump.
  final int coarseJumpRepExtension;

  /// Rep extension ceiling at the equipment maximum.
  final int maxRepExtension;

  /// Load multiplier used for reactive deloads.
  final double deloadFactor;

  /// Expected reps lost per subsequent set at the same load and RIR.
  final double fatiguePerSet;

  static const generic = ExerciseProfile(
    pattern: MovementPattern.unknown,
    compound: false,
    unilateral: false,
    machine: false,
    jumpTolerance: 0.09,
    repBuffer: 0,
    coarseJumpRepExtension: 2,
    maxRepExtension: 5,
    deloadFactor: 0.9,
    fatiguePerSet: 0.5,
  );

  factory ExerciseProfile.forExercise(Exercise exercise) {
    return ExerciseProfile.fromName(
      name: exercise.name,
      equipment: exercise.equipment,
      muscleGroup: exercise.muscleGroup,
      profileKind: exercise.profileKind,
    );
  }

  factory ExerciseProfile.fromName({
    required String name,
    EquipmentType equipment = EquipmentType.barbell,
    String? muscleGroup,
    String? profileKind,
  }) {
    final lower = name.toLowerCase();
    final muscle = (muscleGroup ?? '').toLowerCase();

    final inferredIsolation = _containsAny(lower, const [
      'curl',
      'extension',
      'raise',
      'fly',
      'pushdown',
      'calf',
      'shrug',
      'crunch',
      'knee raise',
      'plank',
      'pullover',
      'adduction',
      'abduction',
      'pec deck',
      'reverse fly',
    ]);
    final inferredCompound =
        !inferredIsolation &&
        _containsAny(lower, const [
          'squat',
          'deadlift',
          'bench',
          'press',
          'row',
          'pull-up',
          'chin-up',
          'dip',
          'lunge',
          'split squat',
          'thrust',
          'good morning',
        ]);
    final inferredUnilateral = _containsAny(lower, const [
      'single',
      'one-arm',
      'one arm',
      'bulgarian',
      'split squat',
      'lunge',
      'lean-away',
      'step-up',
      'pistol',
      'meadows row',
    ]);
    final inferredMachine =
        equipment == EquipmentType.machine ||
        equipment == EquipmentType.cable ||
        _containsAny(lower, const [
          'machine',
          'cable',
          'pin-loaded',
          'smith',
          'hack squat',
          'leg press',
          'pec deck',
        ]);

    // An explicit persisted kind wins over name inference so a rename cannot
    // change progression behaviour. Auto (or any unrecognized value) falls
    // back to inference from the current name.
    final isolation = switch (profileKind) {
      ExerciseProfileKind.isolation => true,
      ExerciseProfileKind.compound ||
      ExerciseProfileKind.machine ||
      ExerciseProfileKind.unilateral ||
      ExerciseProfileKind.standard => false,
      _ => inferredIsolation,
    };
    final compound = switch (profileKind) {
      ExerciseProfileKind.compound => true,
      ExerciseProfileKind.isolation ||
      ExerciseProfileKind.unilateral ||
      ExerciseProfileKind.standard => false,
      // A pinned machine may still be a compound movement (e.g. leg press);
      // keep the name-based compound flag for its label, while the machine
      // parameter branch below governs the numbers.
      _ => inferredCompound,
    };
    final unilateral = switch (profileKind) {
      ExerciseProfileKind.unilateral => true,
      ExerciseProfileKind.compound ||
      ExerciseProfileKind.isolation ||
      ExerciseProfileKind.machine ||
      ExerciseProfileKind.standard => false,
      _ => inferredUnilateral,
    };
    final machine = switch (profileKind) {
      ExerciseProfileKind.machine => true,
      ExerciseProfileKind.compound ||
      ExerciseProfileKind.isolation ||
      ExerciseProfileKind.unilateral ||
      ExerciseProfileKind.standard => false,
      _ => inferredMachine,
    };

    final pattern = profileKind == ExerciseProfileKind.isolation
        ? MovementPattern.isolation
        : _patternFor(lower, isolation: isolation, muscle: muscle);
    final isBodyweight = equipment == EquipmentType.bodyweight;

    var jumpTolerance = 0.10;
    var repBuffer = 0;
    var coarseReps = 2;
    var maxReps = 5;
    var deloadFactor = 0.9;
    var fatiguePerSet = equipment == EquipmentType.barbell ? 0.7 : 0.6;

    if (isBodyweight) {
      jumpTolerance = 0.09;
      repBuffer = 0;
      coarseReps = 2;
      maxReps = 5;
      deloadFactor = 0.9;
      fatiguePerSet = 0.5;
    } else if (machine) {
      jumpTolerance = 0.05;
      repBuffer = 1;
      coarseReps = 1;
      maxReps = 4;
      deloadFactor = 0.92;
      fatiguePerSet = 0.25;
    } else if (isolation) {
      jumpTolerance = equipment == EquipmentType.barbell ? 0.06 : 0.07;
      repBuffer = 1;
      coarseReps = 1;
      maxReps = 4;
      deloadFactor = 0.92;
      fatiguePerSet = equipment == EquipmentType.barbell ? 0.25 : 0.3;
    } else if (unilateral) {
      jumpTolerance = 0.08;
      repBuffer = 1;
      coarseReps = 1;
      maxReps = 4;
      deloadFactor = 0.9;
      fatiguePerSet = 0.4;
    } else if (!compound) {
      jumpTolerance = 0.09;
      repBuffer = 0;
      coarseReps = 2;
      maxReps = 5;
      deloadFactor = 0.9;
      fatiguePerSet = 0.5;
    }

    return ExerciseProfile(
      pattern: pattern,
      compound: compound,
      unilateral: unilateral,
      machine: machine,
      jumpTolerance: jumpTolerance,
      repBuffer: repBuffer,
      coarseJumpRepExtension: coarseReps,
      maxRepExtension: maxReps,
      deloadFactor: deloadFactor,
      fatiguePerSet: fatiguePerSet,
    );
  }

  String get label {
    final tags = <String>[];
    if (machine) tags.add('machine');
    if (unilateral) tags.add('unilateral');
    if (compound) {
      tags.add('compound');
    } else if (pattern == MovementPattern.isolation) {
      tags.add('isolation');
    } else if (pattern == MovementPattern.core) {
      tags.add('core');
    }
    switch (pattern) {
      case MovementPattern.squat:
        tags.add('squat');
      case MovementPattern.hinge:
        tags.add('hinge');
      case MovementPattern.horizontalPush:
        tags.add('horizontal push');
      case MovementPattern.verticalPush:
        tags.add('vertical push');
      case MovementPattern.horizontalPull:
        tags.add('horizontal pull');
      case MovementPattern.verticalPull:
        tags.add('vertical pull');
      case MovementPattern.isolation:
      case MovementPattern.core:
      case MovementPattern.unknown:
        break;
    }
    if (tags.isEmpty) tags.add('standard');
    return tags.join(' · ');
  }

  String get fatigueNote {
    final rounded = (fatiguePerSet * 10).round() / 10;
    return 'Expected fatigue: about $rounded reps per additional set at the '
        'same load and RIR.';
  }

  static MovementPattern _patternFor(
    String name, {
    required bool isolation,
    required String muscle,
  }) {
    if (_containsAny(name, const ['squat', 'lunge', 'step-up', 'leg press'])) {
      return MovementPattern.squat;
    }
    if (_containsAny(name, const [
      'deadlift',
      'romanian',
      'rdl',
      'hip thrust',
      'good morning',
    ])) {
      return MovementPattern.hinge;
    }
    if (_containsAny(name, const [
      'pull-up',
      'chin-up',
      'pulldown',
      'pull down',
    ])) {
      return MovementPattern.verticalPull;
    }
    if (_containsAny(name, const [
      'overhead press',
      'shoulder press',
      'military',
    ])) {
      return MovementPattern.verticalPush;
    }
    if (_containsAny(name, const ['row', 'reverse fly', 'face pull'])) {
      return MovementPattern.horizontalPull;
    }
    if (_containsAny(name, const [
      'bench',
      'push-up',
      'pushup',
      'dip',
      'fly',
    ])) {
      return MovementPattern.horizontalPush;
    }
    if (_containsAny(muscle, const ['core', 'abs'])) {
      return MovementPattern.core;
    }
    if (isolation) return MovementPattern.isolation;
    return MovementPattern.unknown;
  }

  static bool _containsAny(String value, List<String> needles) {
    for (final needle in needles) {
      if (value.contains(needle)) return true;
    }
    return false;
  }
}
