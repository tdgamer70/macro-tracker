import 'package:flutter_test/flutter_test.dart';
import 'package:macro_tracker/models/collections.dart';
import 'package:macro_tracker/models/food.dart';

void main() {
  Ingredient ing(double per100kcal, double grams) => Ingredient(
        name: 'x',
        grams: grams,
        per100g: Nutrients(
            kcal: per100kcal, protein: 10, carbs: 20, fat: 5),
      );

  group('Nutrients.scale', () {
    test('multiplies all fields', () {
      final n = const Nutrients(kcal: 100, protein: 10, carbs: 20, fat: 5)
          .scale(0.5);
      expect(n.kcal, 50);
      expect(n.protein, 5);
      expect(n.carbs, 10);
      expect(n.fat, 2.5);
    });
  });

  group('Ingredient', () {
    test('totals scale per100g by grams', () {
      expect(ing(200, 50).totals.kcal, 100);
    });
  });

  group('SavedMeal', () {
    test('totals sum items', () {
      final meal = SavedMeal(name: 'm', items: [ing(100, 100), ing(100, 50)]);
      expect(meal.totals.kcal, 150);
      expect(meal.totalGrams, 150);
    });
  });

  group('Recipe', () {
    final recipe = Recipe(
      name: 'Oats',
      servings: 2,
      items: [ing(100, 100), ing(100, 100)], // 200 kcal total, 200 g
    );

    test('perServing divides by servings', () {
      expect(recipe.total.kcal, 200);
      expect(recipe.perServing.kcal, 100);
      expect(recipe.totalGrams, 200);
      expect(recipe.servingGrams, 100);
    });

    test('toCustomFood: per-100g + one serving option', () {
      final food = recipe.toCustomFood(recipeId: 7);
      expect(food.source, 'custom');
      expect(food.sourceId, 'recipe:7');
      expect(food.name, 'Oats');
      expect(food.per100g.kcal, 100); // 200 kcal / 200 g * 100
      // default servings (100g, 1g) + the recipe serving
      final serving =
          food.servings.firstWhere((s) => s.label.contains('serving'));
      expect(serving.grams, 100);
    });

    test('zero servings falls back to total (no divide-by-zero)', () {
      final r = Recipe(name: 'r', servings: 0, items: [ing(100, 100)]);
      expect(r.perServing.kcal, 100);
      expect(r.servingGrams, 100);
    });
  });
}
