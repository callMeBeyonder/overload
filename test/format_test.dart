import 'package:flutter_test/flutter_test.dart';
import 'package:overload/core/format.dart';
import 'package:overload/domain/equipment.dart';

void main() {
  group('formatWeight', () {
    test('drops trailing zeros', () {
      expect(formatWeight(40), '40');
      expect(formatWeight(42.50), '42.5');
      expect(formatWeight(null), '—');
    });
  });

  group('set and rest labels', () {
    test('fixed reps use a single number', () {
      expect(setsRepsLabel(3, 8, 8), '3 × 8');
    });

    test('rep ranges include both ends', () {
      expect(setsRepsLabel(3, 8, 12), '3 × 8-12');
    });

    test('rest formats minutes and seconds', () {
      expect(restLabel(45), '45 s');
      expect(restLabel(120), '2 min');
      expect(restLabel(90), '1:30');
    });
  });

  group('plate summary', () {
    test('describes one side of the default bar', () {
      final ladder = EquipmentInventory.defaultInventory.barbellLadder;
      expect(platesPerSideSummary(ladder, 40), '10 + 5 + 5 per side');
      expect(platesPerSideSummary(ladder, 0), isNull);
    });

    test('default inventory maxes out at 49 kg of plates', () {
      final ladder = EquipmentInventory.defaultInventory.barbellLadder;
      expect(ladder.maxLoad, 49);
    });
  });

  group('volume formatting', () {
    test('rounds to whole kilograms', () {
      expect(formatVolume(1234.4), '1,234 kg');
    });
  });
}
