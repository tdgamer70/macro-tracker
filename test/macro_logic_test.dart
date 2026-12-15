import 'package:flutter_test/flutter_test.dart';
import 'package:macro_tracker/models/diary.dart';
import 'package:macro_tracker/models/food.dart';
import 'package:macro_tracker/models/goals.dart';

void main() {
  group('Nutrients', () {
    const base =
        Nutrients(kcal: 200, protein: 10, carbs: 20, fat: 8); // per 100 g

    test('scaledToGrams scales linearly', () {
      final half = base.scaledToGrams(50);
      expect(half.kcal, 100);
      expect(half.protein, 5);
      expect(half.carbs, 10);
      expect(half.fat, 4);
    });

    test('scaledToGrams(0) is zero', () {
      final none = base.scaledToGrams(0);
      expect(none.kcal, 0);
    });

    test('addition sums each macro', () {
      final sum = base.scaledToGrams(100) + base.scaledToGrams(100);
      expect(sum.kcal, 400);
      expect(sum.protein, 20);
    });
  });

  test('Goals.kcalFromMacros uses 4/4/9', () {
    const g = Goals(kcal: 2000, protein: 150, carbs: 200, fat: 60);
    // 150*4 + 200*4 + 60*9 = 600 + 800 + 540 = 1940
    expect(g.kcalFromMacros, 1940);
  });

  test('FoodEntry.totals reflects grams eaten', () {
    final food = Food(
      source: 'usda',
      sourceId: '1',
      name: 'Chicken breast',
      per100g: const Nutrients(kcal: 165, protein: 31, carbs: 0, fat: 3.6),
    );
    final entry = FoodEntry.fromFood(
      food: food,
      date: '2026-12-15',
      meal: MealType.lunch,
      serving: ServingOption.gram,
      quantity: 200, // 200 g
    );
    expect(entry.grams, 200);
    expect(entry.totals.kcal, closeTo(330, 0.001));
    expect(entry.totals.protein, closeTo(62, 0.001));
  });
}
