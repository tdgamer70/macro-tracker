import 'package:shared_preferences/shared_preferences.dart';

import '../models/profile.dart';
import '../models/tracking_mode.dart';
import '../models/units.dart';
import 'safe_notifier.dart';

/// Preferences that aren't domain data: the weight unit and the diary's
/// tracking mode, kept per profile, and the paid tier, shared by the phone.
class SettingsProvider extends SafeNotifier {
  SettingsProvider({required int profileId}) : _profileId = profileId {
    _load();
  }

  static const _weightUnitKey = 'weight_unit';
  static const _trackingModeKey = 'tracking_mode';
  static const _premiumKey = 'premium_unlocked';

  final int _profileId;

  /// The first profile keeps the keys the app used before profiles existed.
  String _own(String key) =>
      _profileId == Profile.firstId ? key : 'p${_profileId}_$key';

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
    final unit = WeightUnit.fromString(
        // A new profile starts with the unit this phone already uses.
        prefs.getString(_own(_weightUnitKey)) ??
            prefs.getString(_weightUnitKey));
    final mode = TrackingMode.fromName(prefs.getString(_own(_trackingModeKey)));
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
    await prefs.setString(_own(_weightUnitKey), unit.label);
  }

  Future<void> setTrackingMode(TrackingMode mode) async {
    if (mode == _trackingMode) return;
    _trackingMode = mode;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_own(_trackingModeKey), mode.name);
  }
}
