// REFERENCE ONLY — this legacy double-progression engine is not part of the
// app. It is kept for historical comparison and must never be wired into the
// repository or UI: unlike `AutoProgressionEngine` it adds load as soon as
// every set reaches the top of the range, without predicted-rep safety gates,
// mixed-load checks, RIR validation, or equipment-aware holds.
import 'dart:math' as math;

import 'package:overload/domain/equipment.dart';
import 'package:overload/domain/models.dart';

enum ProgressionOutcomeType {
  initial,
  repeatIncomplete,
  repeatMixedWeights,
  repeatFailure,
  addReps,
  addLoad,
  deload,
  maxLoadReps,
  maxLoadHeld,
}

class SetTarget {
  const SetTarget({this.weight, required this.reps});

  final double? weight;
  final int reps;
}

class ProgressionOutcome {
  const ProgressionOutcome({
    required this.type,
    required this.nextWeight,
    required this.nextReps,
    required this.failureCount,
    required this.atMaxLoad,
    this.loadIncreased = false,
    this.deloaded = false,
    this.note,
  });

  final ProgressionOutcomeType type;
  final double? nextWeight;
  final List<int> nextReps;
  final int failureCount;
  final bool atMaxLoad;
  final bool loadIncreased;
  final bool deloaded;
  final String? note;

  List<SetTarget> get sets => [
    for (final reps in nextReps) SetTarget(weight: nextWeight, reps: reps),
  ];
}

class ProgressionEngine {
  const ProgressionEngine(this.inventory);

  final EquipmentInventory inventory;

  static const int maxRepExtension = 5;
  static const double _epsilon = 0.0001;

  List<int> _fitReps(List<int> reps, int count, int repMin) {
    if (reps.isEmpty) return List<int>.filled(count, repMin);
    final result = <int>[];
    for (var i = 0; i < count; i++) {
      final value = i < reps.length ? reps[i] : reps.last;
      result.add(math.max(1, value));
    }
    return result;
  }

  List<SetTarget> initialTargets({
    required int sets,
    required int repMin,
    double? startingWeight,
  }) {
    return List<SetTarget>.generate(
      sets,
      (_) => SetTarget(weight: startingWeight, reps: repMin),
    );
  }

  ProgressionOutcome nextPrescription({
    required EquipmentType equipment,
    required int plannedSets,
    required int repMin,
    required int repMax,
    required double? previousWeight,
    required List<int> previousTargetReps,
    required List<SetLog> lastSets,
    required int failureCount,
  }) {
    final ladder = inventory.ladderFor(equipment);
    final targetReps = _fitReps(previousTargetReps, plannedSets, repMin);
    final completed =
        lastSets.where((set) => set.completed && !set.isWarmup).toList()
          ..sort((a, b) => a.setNumber.compareTo(b.setNumber));

    double? firstCompletedWeight() {
      for (final set in completed) {
        final weight = set.actualWeight ?? set.targetWeight ?? previousWeight;
        if (weight != null) return weight;
      }
      return previousWeight;
    }

    // The badge always reflects the load that will be prescribed next, so a
    // manual drop below the equipment maximum clears it immediately.
    bool isAtEquipmentMax(double? weight) =>
        weight != null && ladder.nextLoad(weight) == null;

    if (completed.length < plannedSets) {
      final fallback = previousWeight ?? firstCompletedWeight();
      return ProgressionOutcome(
        type: ProgressionOutcomeType.repeatIncomplete,
        nextWeight: fallback,
        nextReps: targetReps,
        failureCount: failureCount,
        atMaxLoad: isAtEquipmentMax(fallback),
        note: 'Workout incomplete — repeating this target.',
      );
    }

    final working = completed.take(plannedSets).toList();
    final weights = working
        .map((set) => set.actualWeight ?? set.targetWeight ?? previousWeight)
        .toList();
    final reps = working
        .map((set) => set.actualReps ?? set.targetReps)
        .toList();

    final firstWeight = weights.first;
    final uniformWeight =
        firstWeight != null &&
            weights.every(
              (weight) =>
                  weight != null && (weight - firstWeight).abs() < _epsilon,
            )
        ? firstWeight
        : null;

    if (uniformWeight == null) {
      final fallback = previousWeight ?? firstCompletedWeight();
      return ProgressionOutcome(
        type: ProgressionOutcomeType.repeatMixedWeights,
        nextWeight: fallback,
        nextReps: targetReps,
        failureCount: failureCount,
        atMaxLoad: isAtEquipmentMax(fallback),
        note: 'Different weights were used — repeating the target.',
      );
    }

    final weight = uniformWeight;
    final atEquipmentMax = ladder.nextLoad(weight) == null;

    if (reps.any((value) => value < repMin)) {
      final failures = failureCount + 1;
      if (failures >= 2) {
        final deloaded = ladder.deloadLoad(weight);
        return ProgressionOutcome(
          type: ProgressionOutcomeType.deload,
          nextWeight: deloaded ?? weight,
          nextReps: List<int>.filled(plannedSets, repMin),
          failureCount: 0,
          atMaxLoad: deloaded == null ? atEquipmentMax : false,
          deloaded: deloaded != null && deloaded < weight,
          note: deloaded == null
              ? 'Failed twice, but there is no lighter load available.'
              : 'Failed twice — deloading to ${_formatWeight(deloaded)} kg.',
        );
      }
      return ProgressionOutcome(
        type: ProgressionOutcomeType.repeatFailure,
        nextWeight: weight,
        nextReps: targetReps,
        failureCount: failures,
        atMaxLoad: atEquipmentMax,
        note: 'Below the rep minimum — repeat this weight.',
      );
    }

    if (reps.every((value) => value >= repMax)) {
      final nextLoad = ladder.nextLoad(weight);
      if (nextLoad != null) {
        return ProgressionOutcome(
          type: ProgressionOutcomeType.addLoad,
          nextWeight: nextLoad,
          nextReps: List<int>.filled(plannedSets, repMin),
          failureCount: 0,
          atMaxLoad: false,
          loadIncreased: true,
          note: 'Top of range hit — next load ${_formatWeight(nextLoad)} kg.',
        );
      }

      final ceiling = repMax + maxRepExtension;
      final extended = List<int>.generate(
        plannedSets,
        (index) => math.min(
          ceiling,
          math.max(targetReps[index], math.max(repMin, reps[index] + 1)),
        ),
      );
      final atCeiling = extended.every((value) => value >= ceiling);
      return ProgressionOutcome(
        type: atCeiling
            ? ProgressionOutcomeType.maxLoadHeld
            : ProgressionOutcomeType.maxLoadReps,
        nextWeight: weight,
        nextReps: extended,
        failureCount: 0,
        atMaxLoad: true,
        note: atCeiling
            ? 'Equipment max reached at $ceiling reps — add load or a harder variation.'
            : 'Equipment max — progressing reps instead of load.',
      );
    }

    final repCap = atEquipmentMax ? repMax + maxRepExtension : repMax;
    final nextReps = List<int>.generate(
      plannedSets,
      (index) => math.min(
        repCap,
        math.max(targetReps[index], math.max(repMin, reps[index] + 1)),
      ),
    );
    return ProgressionOutcome(
      type: ProgressionOutcomeType.addReps,
      nextWeight: weight,
      nextReps: nextReps,
      failureCount: 0,
      atMaxLoad: atEquipmentMax,
    );
  }

  static String _formatWeight(double value) {
    if ((value - value.roundToDouble()).abs() < _epsilon) {
      return value.round().toString();
    }
    return value.toStringAsFixed(1);
  }
}
