import 'diary.dart';
import 'food.dart';

/// One component of a saved meal or recipe: a food snapshot + an amount in grams.
/// Nutrients are snapshotted (per 100 g) so later DB edits never rewrite it.
class Ingredient {
  final int? id;
  final String name;
  final String? brand;
  final double grams;
  final Nutrients per100g;

  const Ingredient({
    this.id,
    required this.name,
    this.brand,
    required this.grams,
    required this.per100g,
  });

  Nutrients get totals => per100g.scaledToGrams(grams);

  Ingredient copyWith({double? grams}) => Ingredient(
        id: id,
        name: name,
        brand: brand,
        grams: grams ?? this.grams,
        per100g: per100g,
      );

  /// The snapshot columns shared by meal_items and recipe_items.
  Map<String, dynamic> toColumns() => {
        'name': name,
        'brand': brand,
        'grams': grams,
        'kcal': per100g.kcal,
        'protein': per100g.protein,
        'carbs': per100g.carbs,
        'fat': per100g.fat,
      };

  factory Ingredient.fromDb(Map<String, dynamic> m) => Ingredient(
        id: m['id'] as int?,
        name: m['name'] as String,
        brand: m['brand'] as String?,
        grams: (m['grams'] as num).toDouble(),
        per100g: Nutrients(
          kcal: (m['kcal'] as num).toDouble(),
          protein: (m['protein'] as num).toDouble(),
          carbs: (m['carbs'] as num).toDouble(),
          fat: (m['fat'] as num).toDouble(),
        ),
      );

  factory Ingredient.fromFood(Food food, double grams) => Ingredient(
        name: food.name,
        brand: food.brand,
        grams: grams,
        per100g: food.per100g,
      );

  factory Ingredient.fromEntry(FoodEntry e) => Ingredient(
        name: e.name,
        brand: e.brand,
        grams: e.grams,
        per100g: e.per100g,
      );
}

/// A named bundle of foods you can log into any meal slot in one tap.
class SavedMeal {
  final int? id;
  final String name;
  final List<Ingredient> items;

  const SavedMeal({this.id, required this.name, required this.items});

  Nutrients get totals =>
      items.fold(Nutrients.zero, (sum, i) => sum + i.totals);

  double get totalGrams => items.fold(0.0, (s, i) => s + i.grams);
}

/// A recipe: ingredients + a yield in servings. Saving it produces a reusable
/// custom [Food] whose "1 serving" option logs one portion.
class Recipe {
  final int? id;
  final String name;
  final double servings;
  final List<Ingredient> items;

  const Recipe({
    this.id,
    required this.name,
    required this.servings,
    required this.items,
  });

  Nutrients get total => items.fold(Nutrients.zero, (sum, i) => sum + i.totals);
  double get totalGrams => items.fold(0.0, (s, i) => s + i.grams);
  double get servingGrams =>
      servings <= 0 ? totalGrams : totalGrams / servings;
  Nutrients get perServing =>
      servings <= 0 ? total : total.scale(1 / servings);

  /// Turn this recipe into a reusable custom food. [recipeId] keys the food so
  /// re-saving the recipe updates the same food instead of duplicating it.
  Food toCustomFood({required int recipeId}) {
    final per100 =
        totalGrams <= 0 ? Nutrients.zero : total.scale(100 / totalGrams);
    final sg = servingGrams;
    return Food(
      source: 'custom',
      sourceId: 'recipe:$recipeId',
      name: name,
      per100g: per100,
      servings: [
        if (sg > 0) ServingOption('1 serving (${sg.round()} g)', sg),
      ],
    );
  }

  Map<String, dynamic> toRow() => {
        if (id != null) 'id': id,
        'name': name,
        'servings': servings,
        'created_at': DateTime.now().millisecondsSinceEpoch,
      };

  factory Recipe.fromDb(Map<String, dynamic> row, List<Ingredient> items) =>
      Recipe(
        id: row['id'] as int?,
        name: row['name'] as String,
        servings: (row['servings'] as num).toDouble(),
        items: items,
      );
}
