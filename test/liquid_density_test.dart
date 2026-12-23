import 'package:flutter_test/flutter_test.dart';
import 'package:macro_tracker/util/liquid_density.dart';

void main() {
  group('liquidDensity', () {
    test('detects common liquids (case-insensitive)', () {
      expect(liquidDensity('Whole Milk'), 1.03);
      expect(liquidDensity('Orange juice'), 1.04);
      expect(liquidDensity('Extra virgin olive oil'), 0.92);
      expect(liquidDensity('Water'), 1.00);
      expect(liquidDensity('Chicken broth'), 1.00);
    });

    test('solids get no volume units', () {
      expect(liquidDensity('Banana'), isNull);
      expect(liquidDensity('Chicken breast'), isNull);
    });

    test('solids that contain a liquid word are excluded', () {
      expect(liquidDensity('Milk chocolate bar'), isNull);
      expect(liquidDensity('Milk powder'), isNull);
      expect(liquidDensity('Cheddar cheese'), isNull);
      expect(liquidDensity('Greek yogurt'), isNull);
    });

    test('mL → grams uses density (250 mL milk ≈ 257.5 g)', () {
      final d = liquidDensity('milk')!; // 1.03 g/mL, the "mL" unit's grams
      expect(250 * d, closeTo(257.5, 0.01));
    });
  });
}
