import 'package:flutter_test/flutter_test.dart';
import 'package:macro_tracker/models/units.dart';

void main() {
  group('WeightUnit', () {
    test('kg is identity', () {
      expect(WeightUnit.kg.fromKg(80), 80);
      expect(WeightUnit.kg.toKg(80), 80);
      expect(WeightUnit.kg.perBodyweightFromKg(1.8), 1.8);
      expect(WeightUnit.kg.perBodyweightToKg(1.8), 1.8);
    });

    test('kg <-> lb round-trips', () {
      final lb = WeightUnit.lb.fromKg(80);
      expect(lb, closeTo(176.37, 0.01));
      expect(WeightUnit.lb.toKg(lb), closeTo(80, 1e-9));
    });

    test('per-bodyweight inverts (g/kg -> g/lb is smaller)', () {
      final perLb = WeightUnit.lb.perBodyweightFromKg(1.8);
      expect(perLb, closeTo(0.816, 0.001));
      expect(WeightUnit.lb.perBodyweightToKg(perLb), closeTo(1.8, 1e-9));
    });

    test('format and parse', () {
      expect(WeightUnit.kg.format(81.64), '81.6 kg');
      expect(WeightUnit.fromString('lb'), WeightUnit.lb);
      expect(WeightUnit.fromString(null), WeightUnit.kg);
    });
  });
}
