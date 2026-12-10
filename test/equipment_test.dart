import 'package:flutter_test/flutter_test.dart';
import 'package:overload/domain/equipment.dart';
import 'package:overload/domain/models.dart';

void main() {
  final inventory = EquipmentInventory.defaultInventory;
  final barbell = inventory.barbellLadder;
  final dumbbells = inventory.dumbbellLadder;

  group('barbell load ladder', () {
    test('matches the plates in the home gym', () {
      expect(barbell.loads, [
        0,
        4,
        5,
        9,
        10,
        14,
        15,
        19,
        20,
        24,
        25,
        29,
        30,
        34,
        35,
        39,
        40,
        44,
        45,
        49,
      ]);
      expect(barbell.maxLoad, 49);
    });

    test('finds the next achievable load', () {
      expect(barbell.nextLoad(0), 4);
      expect(barbell.nextLoad(40), 44);
      expect(barbell.nextLoad(44), 45);
      expect(barbell.nextLoad(45), 49);
      expect(barbell.nextLoad(49), isNull);
    });

    test('deload snaps down to a real load', () {
      expect(barbell.deloadLoad(45), 40);
      expect(barbell.deloadLoad(49), 44);
      expect(barbell.deloadLoad(24), 20);
      // No percentage cap: the next lighter achievable load is used even
      // when the ladder gap makes the cut larger than the 10% target
      // (20 -> 15 kg is a 25% cut; 4 kg plates deload to the empty bar, 0).
      expect(barbell.deloadLoad(20), 15);
      expect(barbell.deloadLoad(4), 0);
    });

    test('describes plates per side', () {
      expect(barbell.platesFor(40), [10, 5, 5]);
      expect(barbell.platesFor(44), [10, 5, 5, 2]);
      expect(barbell.platesFor(45), [10, 5, 5, 2.5]);
      expect(barbell.platesFor(49), [10, 5, 5, 2.5, 2]);
      expect(barbell.platesFor(42), isNull);
    });

    test('finds nearest achievable loads', () {
      final nearest = barbell.nearestLoads(42);
      expect(nearest.lower, 40);
      expect(nearest.upper, 44);
    });

    test('normalizes off-inventory loads', () {
      expect(barbell.normalizeLoad(42), 40);
      expect(barbell.normalizeLoad(50), 49);
      expect(barbell.normalizeLoad(1), 0);
      // Dumbbells round down too: never prescribe more than the lifter asked.
      expect(dumbbells.normalizeLoad(8), 6);
      expect(dumbbells.normalizeLoad(4), 2.5);
      // Below the lightest owned pair there is no honest snap: null (the
      // caller prompts for a loadable weight) rather than prescribing the
      // lightest pair unasked.
      expect(dumbbells.normalizeLoad(1), isNull);
      expect(dumbbells.normalizeLoad(25), 20);
      expect(dumbbells.normalizeLoad(double.nan), isNull);
    });

    test('ignores unpaired plates', () {
      final odd = BarbellLoadLadder({10: 3, 5: 2, 2.5: 1, 2: 1});
      // Three 10s only allow one per side; the unpaired small plates are ignored.
      expect(odd.maxLoad, 30);
    });
  });

  group('dumbbell load ladder', () {
    test('next and previous pairs', () {
      expect(dumbbells.nextLoad(2), 2.5);
      expect(dumbbells.nextLoad(6), 10);
      expect(dumbbells.nextLoad(15), 20);
      expect(dumbbells.nextLoad(20), isNull);
      expect(dumbbells.previousLoad(20), 15);
      expect(dumbbells.previousLoad(2), isNull);
    });

    test('deloads down the pair ladder', () {
      // No percentage cap: coarse ladder gaps simply mean a larger cut
      // (20 -> 15 kg per hand is a 25% cut, still a valid deload step).
      expect(dumbbells.deloadLoad(20), 15);
      expect(dumbbells.deloadLoad(15), 10);
      expect(dumbbells.deloadLoad(10), 6);
      expect(dumbbells.deloadLoad(6), 2.5);
      expect(dumbbells.deloadLoad(2.5), 2);
      // The lightest pair has nowhere lighter to go.
      expect(dumbbells.deloadLoad(2), isNull);
    });
  });

  group('bodyweight added load', () {
    const added = BodyweightLoadLadder();

    test('rounds added weight down to owned 2.5 kg steps', () {
      expect(added.normalizeLoad(0), 0);
      expect(added.normalizeLoad(2.4), 0);
      expect(added.normalizeLoad(9), 7.5);
      expect(added.normalizeLoad(11), 10);
      expect(added.normalizeLoad(double.nan), isNull);
    });

    test('progresses and deloads in 2.5 kg steps', () {
      expect(added.nextLoad(10), 12.5);
      // Pure bodyweight can take its first 2.5 kg added-load step.
      expect(added.nextLoad(0), 2.5);
      expect(added.previousLoad(10), 7.5);
      expect(added.previousLoad(0), isNull);
      expect(added.deloadLoad(12.5), 10);
      // A 25% cut at light added loads is still a valid deload step.
      expect(added.deloadLoad(10), 7.5);
      expect(added.deloadLoad(2.5), 0);
    });
  });

  group('machine and cable ladders', () {
    test('fixed-step ladders snap, step, and deload in 2.5 kg steps', () {
      for (final type in [EquipmentType.machine, EquipmentType.cable]) {
        final ladder = inventory.ladderFor(type);
        expect(ladder.normalizeLoad(0), 0);
        expect(ladder.normalizeLoad(9), 7.5);
        expect(ladder.normalizeLoad(11), 10);
        expect(ladder.nextLoad(0), 2.5);
        expect(ladder.nextLoad(10), 12.5);
        expect(ladder.previousLoad(10), 7.5);
        expect(ladder.previousLoad(0), isNull);
        expect(ladder.deloadLoad(12.5), 10);
        expect(ladder.deloadLoad(10), 7.5);
        expect(inventory.maxLoadFor(type), 200);
      }
    });

    test('machine and cable parse from stored names', () {
      expect(EquipmentType.fromName('machine'), EquipmentType.machine);
      expect(EquipmentType.fromName('cable'), EquipmentType.cable);
    });
  });

  group('inventory caching', () {
    test('reuses ladders and memoizes the plate search', () {
      final custom = EquipmentInventory(
        plates: {10: 4, 5: 2},
        dumbbells: [5, 10],
      );

      expect(identical(custom.barbellLadder, custom.barbellLadder), isTrue);
      expect(identical(custom.dumbbellLadder, custom.dumbbellLadder), isTrue);

      final first = custom.barbellLadder.platesFor(30);
      expect(first, isNotNull);
      expect(identical(first, custom.barbellLadder.platesFor(30)), isTrue);
    });
  });

  group('inventory serialization', () {
    test('round trips', () {
      final encoded = inventory.encode();
      final decoded = EquipmentInventory.decode(encoded);
      expect(decoded.plates, inventory.plates);
      expect(decoded.dumbbells, inventory.dumbbells);
    });
    test('preserves explicitly empty equipment lists', () {
      final decoded = EquipmentInventory.decode('{"plates":[],"dumbbells":[]}');
      expect(decoded.plates, isEmpty);
      expect(decoded.dumbbells, isEmpty);
    });

    test('falls back to defaults on bad data', () {
      final decoded = EquipmentInventory.decode('not json');
      expect(decoded.plates, EquipmentInventory.defaultInventory.plates);
      expect(decoded.dumbbells, EquipmentInventory.defaultInventory.dumbbells);
    });
  });

  test('equipment type parses safely', () {
    expect(EquipmentType.fromName('barbell'), EquipmentType.barbell);
    expect(EquipmentType.fromName('dumbbell'), EquipmentType.dumbbell);
    expect(EquipmentType.fromName('wat'), EquipmentType.bodyweight);
  });
}
