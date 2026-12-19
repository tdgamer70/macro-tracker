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

  static WeightUnit fromString(String? s) =>
      s == 'lb' ? WeightUnit.lb : WeightUnit.kg;
}
