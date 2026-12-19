import 'package:flutter_test/flutter_test.dart';
import 'package:macro_tracker/models/adaptive.dart';
import 'package:macro_tracker/models/weight_entry.dart';
import 'package:macro_tracker/services/adaptive_engine.dart';
import 'package:macro_tracker/util/dates.dart';

void main() {
  final asOf = DateTime(2026, 12, 15);
  String dayAgo(int d) => dayKey(asOf.subtract(Duration(days: d)));

  group('weightSlopePerDay', () {
    test('flat weights -> slope 0', () {
      final pts = [
        for (var d = 10; d >= 0; d--) WeightEntry(date: dayAgo(d), kg: 80.0),
      ];
      expect(AdaptiveEngine.weightSlopePerDay(pts), 0.0);
    });

    test('losing ~0.5 kg/week -> ~ -0.0714 kg/day', () {
      // date (asOf - d): kg = 79 + d/14  => older = heavier => losing.
      final pts = [
        for (var d = 14; d >= 0; d--)
          WeightEntry(date: dayAgo(d), kg: 79.0 + d / 14.0),
      ];
      final slope = AdaptiveEngine.weightSlopePerDay(pts)!;
      expect(slope, closeTo(-1.0 / 14.0, 1e-9));
    });

    test('single point -> null', () {
      expect(
        AdaptiveEngine.weightSlopePerDay([WeightEntry(date: dayAgo(0), kg: 80)]),
        isNull,
      );
    });
  });

  group('compute (energy balance)', () {
    test('flat weight, 2000 kcal/day -> expenditure 2000', () {
      final weights = [
        for (var d = 13; d >= 0; d--) WeightEntry(date: dayAgo(d), kg: 80.0),
      ];
      final intake = {for (var d = 13; d >= 0; d--) dayAgo(d): 2000.0};
      final r = AdaptiveEngine.compute(
        intakeByDay: intake,
        weights: weights,
        settings: AdaptiveSettings.defaults.copyWith(goalRateKgPerWeek: 0),
        asOf: asOf,
      );
      expect(r.isLearning, isFalse);
      expect(r.expenditure, closeTo(2000, 1e-6));
      expect(r.targets.kcal, closeTo(2000, 1)); // maintain
      expect(r.currentWeightKg, 80.0);
    });

    test('losing 0.5 kg/wk on 2000 kcal -> expenditure ~2550', () {
      final weights = [
        for (var d = 14; d >= 0; d--)
          WeightEntry(date: dayAgo(d), kg: 79.0 + d / 14.0),
      ];
      final intake = {for (var d = 14; d >= 0; d--) dayAgo(d): 2000.0};
      final r = AdaptiveEngine.compute(
        intakeByDay: intake,
        weights: weights,
        settings:
            AdaptiveSettings.defaults.copyWith(goalRateKgPerWeek: -0.5),
        asOf: asOf,
      );
      expect(r.expenditure, closeTo(2550, 5));
      // target = expenditure + (-0.5/7*7700) = 2550 - 550 = 2000
      expect(r.targets.kcal, closeTo(2000, 6));
    });

    test('not enough data -> isLearning, uses seed', () {
      final weights = [
        WeightEntry(date: dayAgo(2), kg: 80),
        WeightEntry(date: dayAgo(1), kg: 80),
      ];
      final intake = {dayAgo(1): 1800.0};
      final r = AdaptiveEngine.compute(
        intakeByDay: intake,
        weights: weights,
        settings: AdaptiveSettings.defaults.copyWith(seedTdee: 2200),
        asOf: asOf,
      );
      expect(r.isLearning, isTrue);
      expect(r.expenditure, 2200);
    });
  });

  group('computeTargets macros', () {
    test('protein by bodyweight, fat %, carbs remainder', () {
      final g = AdaptiveEngine.computeTargets(
        expenditure: 2500,
        settings: AdaptiveSettings.defaults
            .copyWith(goalRateKgPerWeek: 0, proteinPerKg: 2.0, fatPct: 0.25),
        currentWeightKg: 80,
      );
      expect(g.kcal, 2500);
      expect(g.protein, closeTo(160, 1e-6)); // 2.0 * 80
      expect(g.fat, closeTo(2500 * 0.25 / 9, 1e-6)); // ~69.4
      expect(g.carbs, closeTo((2500 - 160 * 4 - (2500 * 0.25)) / 4, 1e-6));
    });
  });
}
