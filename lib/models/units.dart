/// Weight is always stored internally in kilograms; this just controls how it is
/// entered and shown.
enum WeightUnit {
  kg,
  lb;

  static const double _lbPerKg = 2.2046226218;

  String get label => this == WeightUnit.kg ? 'kg' : 'lb';

  WeightUnit get other => this == WeightUnit.kg ? WeightUnit.lb : WeightUnit.kg;

  /// Convert a canonical kg value into this unit (for display/input).
  double fromKg(double kg) => this == WeightUnit.kg ? kg : kg * _lbPerKg;

  /// Convert a value in this unit back to canonical kg (for storage).
  double toKg(double value) => this == WeightUnit.kg ? value : value / _lbPerKg;

  /// Format a canonical kg value in this unit, e.g. "81.6 kg".
  String format(double kg, {int digits = 1}) =>
      '${fromKg(kg).toStringAsFixed(digits)} $label';

  /// Convert a "per kg of bodyweight" quantity (e.g. protein g/kg) into a
  /// "per this-unit of bodyweight" quantity. This is the inverse of [fromKg]:
  /// a per-kg figure gets *smaller* when expressed per lb.
  double perBodyweightFromKg(double perKg) =>
      this == WeightUnit.kg ? perKg : perKg / _lbPerKg;

  /// Convert a "per this-unit of bodyweight" quantity back to per kg.
  double perBodyweightToKg(double value) =>
      this == WeightUnit.kg ? value : value * _lbPerKg;

  static WeightUnit fromString(String? s) =>
      s == 'lb' ? WeightUnit.lb : WeightUnit.kg;
}
