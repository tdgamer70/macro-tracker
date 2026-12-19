import '../models/adaptive.dart';
import '../models/goals.dart';
import '../models/weight_entry.dart';
import '../util/dates.dart';

/// The adaptive target engine — pure, deterministic statistics (no ML, no
/// network), so it can run on-device for free and be unit-tested.
///
/// Core idea (energy balance): over a trailing window, your expenditure equals
/// your average intake minus the energy your body stored or released, where
/// 1 kg of body-mass change ≈ 7,700 kcal. So:
///
///   expenditure ≈ mean(daily intake) − (weight-trend slope kg/day × 7700)
///
/// (losing weight ⇒ negative slope ⇒ expenditure is *higher* than intake).
/// Targets then shift expenditure by the desired rate of weight change.
class AdaptiveEngine {
  static const double kcalPerKg = 7700.0;
  static const int windowDays = 21;
  static const int minWeightPoints = 7;
  static const int minIntakeDays = 7;

  /// Least-squares slope (kg per day) of weight over time. Null if < 2 points
  /// or if all points fall on the same day (no time span).
  static double? weightSlopePerDay(List<WeightEntry> ascByDate) {
    if (ascByDate.length < 2) return null;
    final x0 = parseDayKey(ascByDate.first.date);
    final xs = <double>[];
    final ys = <double>[];
    for (final e in ascByDate) {
      xs.add(parseDayKey(e.date).difference(x0).inDays.toDouble());
      ys.add(e.kg);
    }
    final n = xs.length;
    final meanX = xs.reduce((a, b) => a + b) / n;
    final meanY = ys.reduce((a, b) => a + b) / n;
    double num = 0, den = 0;
    for (var i = 0; i < n; i++) {
      num += (xs[i] - meanX) * (ys[i] - meanY);
      den += (xs[i] - meanX) * (xs[i] - meanX);
    }
    if (den == 0) return null;
    return num / den;
  }

  /// Build calorie + macro targets from an [expenditure] estimate.
  static Goals computeTargets({
    required double expenditure,
    required AdaptiveSettings settings,
    double? currentWeightKg,
  }) {
    final dailyAdjust = settings.goalRateKgPerWeek / 7.0 * kcalPerKg;
    var target = expenditure + dailyAdjust;
    if (target < 1000) target = 1000; // sane floor

    final proteinG = currentWeightKg != null
        ? settings.proteinPerKg * currentWeightKg
        : (target * 0.30) / 4.0; // fallback if no weigh-in yet
    final fatG = (target * settings.fatPct) / 9.0;
    var carbsG = (target - proteinG * 4 - fatG * 9) / 4.0;
    if (carbsG < 0) carbsG = 0;

    return Goals(
      kcal: target.roundToDouble(),
      protein: proteinG,
      carbs: carbsG,
      fat: fatG,
    );
  }

  /// Run one computation from logged intake and weights.
  ///
  /// [intakeByDay] maps a yyyy-MM-dd day key to that day's total kcal.
  /// [weights] is any order. [asOf] defaults to now (injectable for tests).
  static AdaptiveResult compute({
    required Map<String, double> intakeByDay,
    required List<WeightEntry> weights,
    required AdaptiveSettings settings,
    DateTime? asOf,
  }) {
    final now = asOf ?? DateTime.now();
    final windowStart = DateTime(now.year, now.month, now.day)
        .subtract(const Duration(days: windowDays));

    bool inWindow(String dayKeyStr) =>
        !parseDayKey(dayKeyStr).isBefore(windowStart);

    final weightsInWindow = weights.where((w) => inWindow(w.date)).toList()
      ..sort((a, b) => a.date.compareTo(b.date));

    final intakeInWindow = <double>[];
    intakeByDay.forEach((day, kcal) {
      if (kcal > 0 && inWindow(day)) intakeInWindow.add(kcal);
    });

    final currentWeightKg = weights.isEmpty
        ? null
        : (weights.toList()..sort((a, b) => b.date.compareTo(a.date)))
            .first
            .kg;

    final slope = weightSlopePerDay(weightsInWindow);
    final meanIntake = intakeInWindow.isEmpty
        ? null
        : intakeInWindow.reduce((a, b) => a + b) / intakeInWindow.length;

    final enoughData = weightsInWindow.length >= minWeightPoints &&
        intakeInWindow.length >= minIntakeDays &&
        slope != null &&
        meanIntake != null;

    final expenditure =
        enoughData ? (meanIntake! - slope! * kcalPerKg) : settings.seedTdee;

    return AdaptiveResult(
      expenditure: expenditure,
      isLearning: !enoughData,
      weightDays: weightsInWindow.length,
      intakeDays: intakeInWindow.length,
      currentWeightKg: currentWeightKg,
      targets: computeTargets(
        expenditure: expenditure,
        settings: settings,
        currentWeightKg: currentWeightKg,
      ),
    );
  }
}
