import 'package:flutter_test/flutter_test.dart';
import 'package:macro_tracker/models/diary.dart';
import 'package:macro_tracker/models/food.dart';

void main() {
  group('FoodEntry serving_label', () {
    test('round-trips through the db map', () {
      final e = FoodEntry(
        date: '2026-12-19',
        meal: MealType.lunch,
        name: 'Double cheeseburger',
        grams: 200, // 2 servings × 100
        per100g: const Nutrients(kcal: 500, protein: 25, carbs: 40, fat: 28),
        servingLabel: '2 servings',
      );
      final back = FoodEntry.fromDb(e.toDb());
      expect(back.servingLabel, '2 servings');
      expect(back.name, 'Double cheeseburger');
    });

    test('null serving_label stays null (normal entry)', () {
      final e = FoodEntry(
        date: '2026-12-19',
        meal: MealType.breakfast,
        name: 'Oats',
        grams: 80,
        per100g: const Nutrients(kcal: 389, protein: 17, carbs: 66, fat: 7),
      );
      expect(FoodEntry.fromDb(e.toDb()).servingLabel, isNull);
    });
  });

  group('manual entry math', () {
    test('per-serving macros × quantity via grams = 100×qty', () {
      const perServing = Nutrients(kcal: 500, protein: 25, carbs: 40, fat: 28);
      final e = FoodEntry(
        date: '2026-12-19',
        meal: MealType.dinner,
        name: 'Burger',
        grams: 100 * 2, // quantity 2
        per100g: perServing,
        servingLabel: '2 servings',
      );
      expect(e.totals.kcal, 1000);
      expect(e.totals.protein, 50);
    });

    test('copyWith preserves serving_label (used by re-log)', () {
      final e = FoodEntry(
        date: '2026-12-18',
        meal: MealType.snack,
        name: 'X',
        grams: 100,
        per100g: Nutrients.zero,
        servingLabel: '1 serving',
      );
      expect(e.copyWith(date: '2026-12-19').servingLabel, '1 serving');
    });
  });
}
