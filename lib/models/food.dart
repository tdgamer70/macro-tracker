import 'dart:convert';

/// Macronutrients expressed per 100 g of a food.
class Nutrients {
  final double kcal;
  final double protein; // g
  final double carbs; // g
  final double fat; // g

  const Nutrients({
    required this.kcal,
    required this.protein,
    required this.carbs,
    required this.fat,
  });

  static const zero = Nutrients(kcal: 0, protein: 0, carbs: 0, fat: 0);

  /// Multiply every value by [f].
  Nutrients scale(double f) => Nutrients(
        kcal: kcal * f,
        protein: protein * f,
        carbs: carbs * f,
        fat: fat * f,
      );

  /// Scale these per-100g values to [grams] consumed.
  Nutrients scaledToGrams(double grams) => scale(grams / 100.0);

  Nutrients operator +(Nutrients o) => Nutrients(
        kcal: kcal + o.kcal,
        protein: protein + o.protein,
        carbs: carbs + o.carbs,
        fat: fat + o.fat,
      );
}

/// A way to measure a serving of a food, e.g. "1 serving (30 g)".
class ServingOption {
  final String label;
  final double grams;

  const ServingOption(this.label, this.grams);

  Map<String, dynamic> toMap() => {'label': label, 'grams': grams};

  factory ServingOption.fromMap(Map<String, dynamic> m) =>
      ServingOption(m['label'] as String, (m['grams'] as num).toDouble());

  static const gram = ServingOption('gram (g)', 1);
  static const hundredGram = ServingOption('100 g', 100);
}

/// A food item, either fetched from an API or cached locally.
class Food {
  final int? id; // local db id (null until cached)
  final String source; // 'usda' | 'off' | 'custom'
  final String sourceId; // fdcId or barcode
  final String name;
  final String? brand;
  final Nutrients per100g;
  final List<ServingOption> servings;

  Food({
    this.id,
    required this.source,
    required this.sourceId,
    required this.name,
    this.brand,
    required this.per100g,
    List<ServingOption>? servings,
  }) : servings = _withDefaults(servings);

  static List<ServingOption> _withDefaults(List<ServingOption>? s) {
    final list = <ServingOption>[ServingOption.hundredGram, ServingOption.gram];
    if (s != null) {
      for (final opt in s) {
        if (!list.any((e) => e.label == opt.label)) list.add(opt);
      }
    }
    return list;
  }

  String get subtitle {
    final b = (brand != null && brand!.trim().isNotEmpty) ? '$brand · ' : '';
    return '$b${per100g.kcal.round()} kcal / 100 g';
  }

  Map<String, dynamic> toDb() => {
        if (id != null) 'id': id,
        'source': source,
        'source_id': sourceId,
        'name': name,
        'brand': brand,
        'kcal': per100g.kcal,
        'protein': per100g.protein,
        'carbs': per100g.carbs,
        'fat': per100g.fat,
        'servings': jsonEncode(servings.map((e) => e.toMap()).toList()),
        'last_used': DateTime.now().millisecondsSinceEpoch,
      };

  factory Food.fromDb(Map<String, dynamic> m) {
    List<ServingOption> servings = const [];
    final raw = m['servings'] as String?;
    if (raw != null && raw.isNotEmpty) {
      final decoded = jsonDecode(raw) as List<dynamic>;
      servings = decoded
          .map((e) => ServingOption.fromMap(e as Map<String, dynamic>))
          .toList();
    }
    return Food(
      id: m['id'] as int?,
      source: m['source'] as String,
      sourceId: m['source_id'] as String,
      name: m['name'] as String,
      brand: m['brand'] as String?,
      per100g: Nutrients(
        kcal: (m['kcal'] as num).toDouble(),
        protein: (m['protein'] as num).toDouble(),
        carbs: (m['carbs'] as num).toDouble(),
        fat: (m['fat'] as num).toDouble(),
      ),
      servings: servings,
    );
  }
}
