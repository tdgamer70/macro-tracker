import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/tracking_mode.dart';
import '../models/units.dart';

/// App-wide preferences that aren't domain data: the weight unit and the
/// diary's tracking mode (Phase 4).
class SettingsProvider extends ChangeNotifier {
  SettingsProvider() {
    _load();
  }

  static const _weightUnitKey = 'weight_unit';
  static const _trackingModeKey = 'tracking_mode';

  WeightUnit _weightUnit = WeightUnit.kg;
  WeightUnit get weightUnit => _weightUnit;

  TrackingMode _trackingMode = TrackingMode.standard;
  TrackingMode get trackingMode => _trackingMode;

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final unit = WeightUnit.fromString(prefs.getString(_weightUnitKey));
    final mode = TrackingMode.fromName(prefs.getString(_trackingModeKey));
    if (unit != _weightUnit || mode != _trackingMode) {
      _weightUnit = unit;
      _trackingMode = mode;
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

  Future<void> setTrackingMode(TrackingMode mode) async {
    if (mode == _trackingMode) return;
    _trackingMode = mode;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_trackingModeKey, mode.name);
  }
}
