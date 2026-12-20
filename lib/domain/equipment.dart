import 'dart:convert';
import 'dart:math' as math;

import 'models.dart';

/// Reactive deloads target the profile's deload factor (typically a 8-10%
/// reduction) but always step to the next lighter achievable load when one
/// exists, even if the equipment ladder is coarse and the actual cut is
/// larger. A bigger cut is not unsafe; it is simply a bigger reset, and the
/// why sheet shows the load actually prescribed. Only when no lighter load
/// exists at all does a deload become a rep and effort reset at the same load.

abstract class LoadLadder {
  double? nextLoad(double current);

  double? previousLoad(double current);

  double? normalizeLoad(double current);

  double? deloadLoad(double current, {double factor = 0.9});
}

/// Fixed 2.5 kg step ladder shared by bodyweight added load, machines, and
/// cable stacks: loads snap down to a multiple of 2.5 kg in [0, 200].
class FixedStepLoadLadder implements LoadLadder {
  const FixedStepLoadLadder();

  static const double increment = 2.5;
  static const double maximumAddedLoad = 200;

  @override
  double? deloadLoad(double current, {double factor = 0.9}) {
    if (!current.isFinite || current <= 0) return null;
    if (!factor.isFinite || factor <= 0) return null;
    final steps = ((current * factor) / increment + 0.000001).floor();
    final candidate = (steps * increment)
        .clamp(0.0, maximumAddedLoad)
        .toDouble();
    if (candidate >= current - 0.0001) return null;
    return candidate;
  }

  @override
  double? nextLoad(double current) {
    if (!current.isFinite || current < 0) return null;
    final next = current + increment;
    return next <= maximumAddedLoad ? next : null;
  }

  @override
  double? previousLoad(double current) {
    if (!current.isFinite || current <= 0) return null;
    if (current > increment + 0.0001) return current - increment;
    return 0;
  }

  /// Snaps added weight down to an owned 2.5 kg step (or zero), matching the
  /// barbell and dumbbell ladders and never prescribing more than entered.
  @override
  double? normalizeLoad(double current) {
    if (!current.isFinite || current < 0) return null;
    final steps = (current / increment).floor();
    return (steps * increment).clamp(0.0, maximumAddedLoad).toDouble();
  }
}

/// Backwards-compatible name for the fixed-step ladder in its original
/// bodyweight-added-load role.
typedef BodyweightLoadLadder = FixedStepLoadLadder;

/// Computes the weights that can actually be loaded on a barbell.
///
/// The bar itself is deliberately ignored (weight 0). All values are the
/// total weight of the plates on both sides.
class BarbellLoadLadder implements LoadLadder {
  BarbellLoadLadder(Map<double, int> totalPlateCounts)
    : _perSideCounts = _toPerSideCounts(totalPlateCounts),
      _plateSizes = _toPerSideCounts(totalPlateCounts).keys.toList()
        ..sort((a, b) => b.compareTo(a));

  final Map<double, int> _perSideCounts;
  final List<double> _plateSizes;
  late final List<double> loads = _computeLoads();

  static const double _epsilon = 0.0001;

  static Map<double, int> _toPerSideCounts(Map<double, int> totalCounts) {
    final result = <double, int>{};
    for (final entry in totalCounts.entries) {
      // Barbell loads are symmetric: only complete per-side pairs can be
      // loaded. An unpaired plate (e.g. a single 10 kg plate) cannot be used
      // on its own and is deliberately excluded rather than approximated.
      if (!entry.key.isFinite || entry.key <= 0 || entry.value < 2) continue;
      final pairs = entry.value ~/ 2;
      if (pairs > 0) {
        final key = _round(entry.key);
        result[key] = (result[key] ?? 0) + pairs;
      }
    }
    return result;
  }

  static double _round(double value) => (value * 100).roundToDouble() / 100;

  List<double> _computeLoads() {
    var perSideSums = <double>{0};
    for (final entry in _perSideCounts.entries) {
      final next = <double>{};
      for (final sum in perSideSums) {
        for (var count = 0; count <= entry.value; count++) {
          next.add(_round(sum + (entry.key * count)));
        }
      }
      perSideSums = next;
    }
    final totals =
        perSideSums.map((value) => _round(value * 2)).toSet().toList()..sort();
    return totals;
  }

  double get maxLoad => loads.isEmpty ? 0 : loads.last;

  @override
  double? nextLoad(double current) {
    for (final load in loads) {
      if (load > current + _epsilon) return load;
    }
    return null;
  }

  @override
  double? deloadLoad(double current, {double factor = 0.9}) {
    if (!current.isFinite || current <= 0) return null;
    final target = current * factor;
    double? candidate;
    for (final load in loads) {
      if (load <= target + _epsilon) {
        candidate = load;
      } else {
        break;
      }
    }
    if (candidate == null) return null;
    if (candidate >= current - _epsilon) return null;
    return candidate;
  }

  @override
  double? normalizeLoad(double current) {
    if (!current.isFinite || current < 0) return null;
    final nearest = nearestLoads(current);
    return nearest.lower ?? loads.first;
  }

  @override
  double? previousLoad(double current) {
    double? candidate;
    for (final load in loads) {
      if (load < current - _epsilon) {
        candidate = load;
      } else {
        break;
      }
    }
    return candidate;
  }

  final Map<double, List<double>?> _platesCache = {};

  /// Returns the per-side plate list for an exact load, or null.
  ///
  /// The search is memoized: the same load is requested on every widget
  /// rebuild, and the backtracking search is the expensive part of the
  /// ladder.
  List<double>? platesFor(double totalWeight) {
    if (!totalWeight.isFinite || totalWeight < 0 || totalWeight > maxLoad) {
      return null;
    }
    return _platesCache.putIfAbsent(
      totalWeight,
      () => _searchPlates(totalWeight),
    );
  }

  List<double>? _searchPlates(double totalWeight) {
    final targetPerSide = _round(totalWeight / 2);
    List<double>? best;

    void search(int index, double remaining, List<double> used) {
      if (remaining.abs() < _epsilon) {
        if (best == null ||
            used.length < best!.length ||
            (used.length == best!.length &&
                _lexicographicallyLarger(used, best!))) {
          best = List<double>.from(used);
        }
        return;
      }
      if (index >= _plateSizes.length || remaining < -_epsilon) return;
      if (best != null && used.length >= best!.length) return;

      final size = _plateSizes[index];
      final maxCount = _perSideCounts[size] ?? 0;
      final maxUsable = math.min(maxCount, (remaining / size).floor());
      for (var count = maxUsable; count >= 0; count--) {
        if (count > 0) {
          used.addAll(List<double>.filled(count, size));
        }
        search(index + 1, _round(remaining - size * count), used);
        if (count > 0) {
          used.removeRange(used.length - count, used.length);
        }
      }
    }

    search(0, targetPerSide, <double>[]);
    return best;
  }

  bool _lexicographicallyLarger(List<double> a, List<double> b) {
    final sortedA = List<double>.from(a)..sort((x, y) => y.compareTo(x));
    final sortedB = List<double>.from(b)..sort((x, y) => y.compareTo(x));
    for (var i = 0; i < math.min(sortedA.length, sortedB.length); i++) {
      if (sortedA[i] > sortedB[i]) return true;
      if (sortedA[i] < sortedB[i]) return false;
    }
    return false;
  }

  ({double? lower, double? upper}) nearestLoads(double target) {
    double? lower;
    double? upper;
    for (final load in loads) {
      if (load <= target + _epsilon) {
        lower = load;
      } else {
        upper = load;
        break;
      }
    }
    return (lower: lower, upper: upper);
  }
}

class DumbbellLoadLadder implements LoadLadder {
  DumbbellLoadLadder(Iterable<double> perHandSizes)
    : sizes =
          perHandSizes
              .map((value) => (value * 100).roundToDouble() / 100)
              .where((value) => value.isFinite && value > 0)
              .toSet()
              .toList()
            ..sort();

  final List<double> sizes;

  static const double _epsilon = 0.0001;

  double get maxLoad => sizes.isEmpty ? 0 : sizes.last;

  @override
  double? nextLoad(double current) {
    for (final size in sizes) {
      if (size > current + _epsilon) return size;
    }
    return null;
  }

  @override
  double? deloadLoad(double current, {double factor = 0.9}) {
    if (!current.isFinite || current <= 0) return null;
    final target = current * factor;
    double? candidate;
    for (final size in sizes) {
      if (size <= target + _epsilon) {
        candidate = size;
      } else {
        break;
      }
    }
    if (candidate == null) return null;
    if (candidate >= current - _epsilon) return null;
    return candidate;
  }

  /// Snaps to the closest owned pair at or below [current].
  ///
  /// Rounding down matches the barbell ladder and never prescribes a heavier
  /// load than the lifter entered. When the request is lighter than the
  /// lightest owned pair there is no honest snap, so this returns null and
  /// the caller prompts for a loadable starting weight instead of silently
  /// prescribing the lightest pair.
  @override
  double? normalizeLoad(double current) {
    if (!current.isFinite || current < 0 || sizes.isEmpty) return null;
    double? candidate;
    for (final size in sizes) {
      if (size <= current + _epsilon) {
        candidate = size;
      } else {
        break;
      }
    }
    return candidate;
  }

  @override
  double? previousLoad(double current) {
    double? candidate;
    for (final size in sizes) {
      if (size < current - _epsilon) {
        candidate = size;
      } else {
        break;
      }
    }
    return candidate;
  }
}

class EquipmentInventory {
  EquipmentInventory({required this.plates, required this.dumbbells});

  /// Total number of plates owned, keyed by plate weight in kg.
  final Map<double, int> plates;

  /// Dumbbell sizes in kg per hand.
  final List<double> dumbbells;

  static final EquipmentInventory defaultInventory = EquipmentInventory(
    plates: {10: 2, 5: 4, 2.5: 2, 2: 2},
    dumbbells: [2, 2.5, 6, 10, 15, 20],
  );

  /// Ladders are cached per inventory instance: building a barbell ladder
  /// enumerates every plate combination, and it is requested many times per
  /// build and per progression decision.
  late final BarbellLoadLadder barbellLadder = BarbellLoadLadder(plates);

  late final DumbbellLoadLadder dumbbellLadder = DumbbellLoadLadder(dumbbells);

  LoadLadder ladderFor(EquipmentType equipment) {
    switch (equipment) {
      case EquipmentType.barbell:
        return barbellLadder;
      case EquipmentType.dumbbell:
        return dumbbellLadder;
      case EquipmentType.machine:
      case EquipmentType.cable:
      case EquipmentType.bodyweight:
        return const FixedStepLoadLadder();
    }
  }

  double maxLoadFor(EquipmentType equipment) {
    switch (equipment) {
      case EquipmentType.barbell:
        return barbellLadder.maxLoad;
      case EquipmentType.dumbbell:
        return dumbbellLadder.maxLoad;
      case EquipmentType.machine:
      case EquipmentType.cable:
        return FixedStepLoadLadder.maximumAddedLoad;
      case EquipmentType.bodyweight:
        return FixedStepLoadLadder.maximumAddedLoad;
    }
  }

  EquipmentInventory copyWith({
    Map<double, int>? plates,
    List<double>? dumbbells,
  }) {
    return EquipmentInventory(
      plates: plates ?? this.plates,
      dumbbells: dumbbells ?? this.dumbbells,
    );
  }

  Map<String, dynamic> toJson() {
    final plateList =
        plates.entries
            .map((entry) => {'weight': entry.key, 'count': entry.value})
            .toList()
          ..sort(
            (a, b) => (b['weight'] as double).compareTo(a['weight'] as double),
          );
    return {
      'plates': plateList,
      'dumbbells': List<double>.from(dumbbells)..sort(),
    };
  }

  String encode() => jsonEncode(toJson());

  static EquipmentInventory fromJson(Map<String, dynamic> json) {
    final plates = <double, int>{};
    final plateList = json['plates'];
    if (plateList is List) {
      for (final item in plateList) {
        if (item is Map) {
          final weight = (item['weight'] as num?)?.toDouble();
          final count = (item['count'] as num?)?.toInt();
          if (weight != null &&
              weight.isFinite &&
              weight > 0 &&
              count != null &&
              count > 0) {
            plates[weight] = (plates[weight] ?? 0) + count;
          }
        }
      }
    }
    final dumbbells = <double>[];
    final dumbbellList = json['dumbbells'];
    if (dumbbellList is List) {
      for (final item in dumbbellList) {
        if (item is num && item.isFinite && item > 0) {
          dumbbells.add(item.toDouble());
        }
      }
    }
    return EquipmentInventory(
      plates: plateList is List
          ? plates
          : Map<double, int>.from(defaultInventory.plates),
      dumbbells: dumbbellList is List
          ? (dumbbells..sort())
          : List<double>.from(defaultInventory.dumbbells),
    );
  }

  static EquipmentInventory decode(String? raw) {
    if (raw == null || raw.trim().isEmpty) return defaultInventory;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return fromJson(decoded);
      }
      if (decoded is Map) {
        return fromJson(Map<String, dynamic>.from(decoded));
      }
    } catch (_) {
      // Fall through to defaults.
    }
    return defaultInventory;
  }
}
