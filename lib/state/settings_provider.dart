import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/units.dart';

/// App-wide preferences that aren't domain data. Currently just the weight unit.
class SettingsProvider extends ChangeNotifier {
  SettingsProvider() {
    _load();
  }

  static const _weightUnitKey = 'weight_unit';

  WeightUnit _weightUnit = WeightUnit.kg;
  WeightUnit get weightUnit => _weightUnit;

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final stored = WeightUnit.fromString(prefs.getString(_weightUnitKey));
    if (stored != _weightUnit) {
      _weightUnit = stored;
      notifyListeners();
    }
  }

  Future<void> setWeightUnit(WeightUnit unit) async {
    if (unit == _weightUnit) return;
    _weightUnit = unit;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_weightUnitKey, unit.label);
  }
}
