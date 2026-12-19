import 'food.dart';

enum MealType {
  breakfast('Breakfast'),
  lunch('Lunch'),
  dinner('Dinner'),
  snack('Snacks');

  final String label;
  const MealType(this.label);
}

/// A single logged food for a given day + meal. Nutrients are snapshotted
/// (stored per 100 g) so later edits to the food database never rewrite history.
class FoodEntry {
  final int? id;
  final String date; // yyyy-MM-dd (local day)
  final MealType meal;
  final String name;
  final String? brand;
  final double grams;
  final Nutrients per100g;
  final int? foodId;

  /// How the portion is shown in the diary, e.g. "1 serving" for a manual
  /// entry. When null the row falls back to "<grams> g".
  final String? servingLabel;

  FoodEntry({
    this.id,
    required this.date,
    required this.meal,
    required this.name,
    this.brand,
    required this.grams,
    required this.per100g,
    this.foodId,
    this.servingLabel,
  });

  /// Actual nutrients for the amount eaten.
  Nutrients get totals => per100g.scaledToGrams(grams);

  FoodEntry copyWith({int? id, MealType? meal, double? grams, String? date}) =>
      FoodEntry(
        id: id ?? this.id,
        date: date ?? this.date,
        meal: meal ?? this.meal,
        name: name,
        brand: brand,
        grams: grams ?? this.grams,
        per100g: per100g,
        foodId: foodId,
        servingLabel: servingLabel,
      );

  Map<String, dynamic> toDb() => {
        if (id != null) 'id': id,
        'date': date,
        'meal': meal.index,
        'name': name,
        'brand': brand,
        'grams': grams,
        'kcal': per100g.kcal,
        'protein': per100g.protein,
        'carbs': per100g.carbs,
        'fat': per100g.fat,
        'food_id': foodId,
        'created_at': DateTime.now().millisecondsSinceEpoch,
        'serving_label': servingLabel,
      };

  factory FoodEntry.fromDb(Map<String, dynamic> m) => FoodEntry(
        id: m['id'] as int?,
        date: m['date'] as String,
        meal: MealType.values[m['meal'] as int],
        name: m['name'] as String,
        brand: m['brand'] as String?,
        grams: (m['grams'] as num).toDouble(),
        per100g: Nutrients(
          kcal: (m['kcal'] as num).toDouble(),
          protein: (m['protein'] as num).toDouble(),
          carbs: (m['carbs'] as num).toDouble(),
          fat: (m['fat'] as num).toDouble(),
        ),
        foodId: m['food_id'] as int?,
        servingLabel: m['serving_label'] as String?,
      );

  /// Build an entry from a picked [food], a [serving] choice and a [quantity].
  factory FoodEntry.fromFood({
    required Food food,
    required String date,
    required MealType meal,
    required ServingOption serving,
    required double quantity,
  }) =>
      FoodEntry(
        date: date,
        meal: meal,
        name: food.name,
        brand: food.brand,
        grams: serving.grams * quantity,
        per100g: food.per100g,
        foodId: food.id,
      );
}
