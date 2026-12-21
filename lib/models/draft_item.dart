import 'diary.dart';
import 'food.dart';

/// One line in an AI-produced draft before the user confirms it. Macros are a
/// per-100g density so editing [grams] in the review screen rescales them.
class DraftItem {
  String name;
  double grams; // editable estimate
  final Nutrients per100g;

  /// 0–1 model confidence; lower surfaces items the user should double-check.
  final double confidence;

  DraftItem({
    required this.name,
    required this.grams,
    required this.per100g,
    this.confidence = 0.5,
  });

  Nutrients get totals => per100g.scaledToGrams(grams);

  FoodEntry toEntry({required String date, required MealType meal}) =>
      FoodEntry(
        date: date,
        meal: meal,
        name: name,
        grams: grams,
        per100g: per100g,
        servingLabel: '${grams.round()} g',
      );

  factory DraftItem.fromJson(Map<String, dynamic> m) {
    double d(String k) => (m[k] as num?)?.toDouble() ?? 0;
    // Accept either a per-100g block or absolute totals + grams.
    final double grams = d('grams') > 0 ? d('grams') : 100.0;
    final hasPer100 = m.containsKey('kcal_100g') || m.containsKey('per100g');
    final Nutrients per100g;
    if (hasPer100) {
      final p = (m['per100g'] as Map<String, dynamic>?) ?? m;
      per100g = Nutrients(
        kcal: (p['kcal_100g'] ?? p['kcal'] as num?)?.toDouble() ?? 0,
        protein: (p['protein_100g'] ?? p['protein'] as num?)?.toDouble() ?? 0,
        carbs: (p['carbs_100g'] ?? p['carbs'] as num?)?.toDouble() ?? 0,
        fat: (p['fat_100g'] ?? p['fat'] as num?)?.toDouble() ?? 0,
      );
    } else {
      // totals for `grams` -> derive per 100 g
      final f = grams <= 0 ? 0.0 : 100.0 / grams;
      per100g = Nutrients(
        kcal: d('kcal') * f,
        protein: d('protein') * f,
        carbs: d('carbs') * f,
        fat: d('fat') * f,
      );
    }
    return DraftItem(
      name: (m['name'] as String?)?.trim().isNotEmpty == true
          ? (m['name'] as String).trim()
          : 'Item',
      grams: grams,
      per100g: per100g,
      confidence: (m['confidence'] as num?)?.toDouble() ?? 0.5,
    );
  }
}
