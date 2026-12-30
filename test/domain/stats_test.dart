import 'package:ethernia/domain/models/stats.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Stats', () {
    test('stores decimal internal values and rounds for display', () {
      const stats = Stats(
        strength: 10.4,
        vitality: 9.6,
        dexterity: 10.1,
        intelligence: 10.0,
        wisdom: 9.9,
      );

      expect(stats.getValue(StatType.strength), closeTo(10.4, 1e-9));
      expect(stats.getDisplayValue(StatType.strength), 10);
      expect(stats.getValue(StatType.vitality), closeTo(9.6, 1e-9));
      expect(stats.getDisplayValue(StatType.vitality), 10);
      expect(stats.total, closeTo(50.0, 1e-9));
    });

    test('accumulates small aging decrements without losing precision', () {
      var stats = const Stats(
        strength: 10,
        vitality: 10,
        dexterity: 10,
        intelligence: 10,
        wisdom: 10,
      );

      for (var i = 0; i < 6; i++) {
        stats = stats.addDelta(StatType.strength, -0.1);
      }

      expect(stats.getValue(StatType.strength), closeTo(9.4, 1e-9));
      expect(stats.getDisplayValue(StatType.strength), 9);
    });

    test('serializes and deserializes cleanly', () {
      const original = Stats(
        strength: 12.25,
        vitality: 8.5,
        dexterity: 10.0,
        intelligence: 13.75,
        wisdom: 6.0,
      );

      final restored = Stats.fromJson(original.toJson());
      expect(restored, equals(original));
    });
  });
}
