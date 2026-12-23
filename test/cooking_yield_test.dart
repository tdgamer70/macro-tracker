import 'package:flutter_test/flutter_test.dart';
import 'package:macro_tracker/util/cooking_yield.dart';

void main() {
  group('cookedYield', () {
    test('detects common meats (case-insensitive)', () {
      expect(cookedYield('Ground Beef 20% fat'), 0.75);
      expect(cookedYield('Chicken breast, boneless'), 0.70);
      expect(cookedYield('Streaky bacon'), 0.45);
      expect(cookedYield('Atlantic salmon fillet'), 0.80);
    });

    test('non-meat foods get no cooked option', () {
      expect(cookedYield('Banana'), isNull);
      expect(cookedYield('White rice'), isNull);
      expect(cookedYield('Greek yogurt'), isNull);
    });

    test('already-cooked data is left alone (plain grams apply)', () {
      expect(cookedYield('Grilled chicken'), isNull);
      expect(cookedYield('Beef, cooked'), isNull);
      expect(cookedYield('Rotisserie chicken'), isNull);
    });

    test('conversion densifies: 150 g cooked beef > 150 g raw basis', () {
      final y = cookedYield('ground beef')!; // 0.75
      final rawPerCookedGram = 1 / y; // what the "g (cooked)" unit stores
      final rawEquiv = 150 * rawPerCookedGram;
      expect(rawEquiv, closeTo(200, 0.01)); // 150 g cooked ≈ 200 g raw
      expect(rawEquiv, greaterThan(150)); // cooked is denser
    });
  });
}
