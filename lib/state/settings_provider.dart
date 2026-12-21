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
  static const _premiumKey = 'premium_unlocked';

  WeightUnit _weightUnit = WeightUnit.kg;
  WeightUnit get weightUnit => _weightUnit;

  TrackingMode _trackingMode = TrackingMode.standard;
  TrackingMode get trackingMode => _trackingMode;

  /// Paid-tier entitlement (AI logging, and later cloud sync). Stubbed as a
  /// local flag until real in-app purchase is wired.
  bool _premiumUnlocked = false;
  bool get premiumUnlocked => _premiumUnlocked;

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final unit = WeightUnit.fromString(prefs.getString(_weightUnitKey));
    final mode = TrackingMode.fromName(prefs.getString(_trackingModeKey));
    final premium = prefs.getBool(_premiumKey) ?? false;
    if (unit != _weightUnit ||
        mode != _trackingMode ||
        premium != _premiumUnlocked) {
      _weightUnit = unit;
      _trackingMode = mode;
      _premiumUnlocked = premium;
      notifyListeners();
    }
  }

  Future<void> setPremiumUnlocked(bool value) async {
    if (value == _premiumUnlocked) return;
    _premiumUnlocked = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_premiumKey, value);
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
