/// Daily macro & calorie targets. In Phase 2 these become adaptive; for now
/// they are user-set. Stored as a single row (id = 1).
class Goals {
  final double kcal;
  final double protein; // g
  final double carbs; // g
  final double fat; // g

  const Goals({
    required this.kcal,
    required this.protein,
    required this.carbs,
    required this.fat,
  });

  static const defaults =
      Goals(kcal: 2000, protein: 150, carbs: 200, fat: 67);

  /// Calories implied by the macro split (4/4/9). Handy for sanity-checking.
  double get kcalFromMacros => protein * 4 + carbs * 4 + fat * 9;

  Goals copyWith({double? kcal, double? protein, double? carbs, double? fat}) =>
      Goals(
        kcal: kcal ?? this.kcal,
        protein: protein ?? this.protein,
        carbs: carbs ?? this.carbs,
        fat: fat ?? this.fat,
      );

  Map<String, dynamic> toDb() => {
        'id': 1,
        'kcal': kcal,
        'protein': protein,
        'carbs': carbs,
        'fat': fat,
      };

  factory Goals.fromDb(Map<String, dynamic> m) => Goals(
        kcal: (m['kcal'] as num).toDouble(),
        protein: (m['protein'] as num).toDouble(),
        carbs: (m['carbs'] as num).toDouble(),
        fat: (m['fat'] as num).toDouble(),
      );
}
