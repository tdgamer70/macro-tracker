import 'goals.dart';

/// User settings for the adaptive target engine.
class AdaptiveSettings {
  final bool enabled;

  /// Desired weight change, kg per week. Negative = lose, 0 = maintain,
  /// positive = gain.
  final double goalRateKgPerWeek;

  /// Protein target, grams per kg of bodyweight.
  final double proteinPerKg;

  /// Fraction of calories from fat (0..1). Carbs take the remainder.
  final double fatPct;

  /// Starting expenditure estimate (kcal/day), used until there is enough
  /// logged data to estimate it from weight trend + intake.
  final double seedTdee;

  const AdaptiveSettings({
    required this.enabled,
    required this.goalRateKgPerWeek,
    required this.proteinPerKg,
    required this.fatPct,
    required this.seedTdee,
  });

  static const defaults = AdaptiveSettings(
    enabled: false,
    goalRateKgPerWeek: -0.5,
    proteinPerKg: 1.8,
    fatPct: 0.28,
    seedTdee: 2000,
  );

  AdaptiveSettings copyWith({
    bool? enabled,
    double? goalRateKgPerWeek,
    double? proteinPerKg,
    double? fatPct,
    double? seedTdee,
  }) =>
      AdaptiveSettings(
        enabled: enabled ?? this.enabled,
        goalRateKgPerWeek: goalRateKgPerWeek ?? this.goalRateKgPerWeek,
        proteinPerKg: proteinPerKg ?? this.proteinPerKg,
        fatPct: fatPct ?? this.fatPct,
        seedTdee: seedTdee ?? this.seedTdee,
      );

  Map<String, dynamic> toDb() => {
        'id': 1,
        'enabled': enabled ? 1 : 0,
        'goal_rate': goalRateKgPerWeek,
        'protein_per_kg': proteinPerKg,
        'fat_pct': fatPct,
        'seed_tdee': seedTdee,
      };

  factory AdaptiveSettings.fromDb(Map<String, dynamic> m) => AdaptiveSettings(
        enabled: (m['enabled'] as int) == 1,
        goalRateKgPerWeek: (m['goal_rate'] as num).toDouble(),
        proteinPerKg: (m['protein_per_kg'] as num).toDouble(),
        fatPct: (m['fat_pct'] as num).toDouble(),
        seedTdee: (m['seed_tdee'] as num).toDouble(),
      );
}

/// The outcome of one adaptive computation.
class AdaptiveResult {
  /// Estimated daily energy expenditure (kcal) that targets are built from.
  final double expenditure;

  /// True when there isn't enough data yet, so [expenditure] is the seed value.
  final bool isLearning;

  final int weightDays;
  final int intakeDays;
  final double? currentWeightKg;

  /// The calorie + macro targets derived from [expenditure] and the settings.
  final Goals targets;

  const AdaptiveResult({
    required this.expenditure,
    required this.isLearning,
    required this.weightDays,
    required this.intakeDays,
    required this.currentWeightKg,
    required this.targets,
  });
}
