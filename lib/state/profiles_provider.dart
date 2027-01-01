import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/profile.dart';

/// The people tracking on this phone, and which of them is active.
class ProfilesProvider extends ChangeNotifier {
  ProfilesProvider._(this._prefs, this._profiles, this._activeId);

  static const _profilesKey = 'profiles';
  static const _activeKey = 'active_profile';

  final SharedPreferences _prefs;
  List<Profile> _profiles;
  int _activeId;

  /// Carried across a switch, so the next person lands on the same screen and
  /// day: null means today.
  int tab = 0;
  String? day;

  List<Profile> get profiles => List.unmodifiable(_profiles);
  Profile get active => _profiles.firstWhere((p) => p.id == _activeId);

  static Future<ProfilesProvider> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_profilesKey);
    final profiles = raw == null
        ? [const Profile(id: Profile.firstId, name: 'Me')]
        : [
            for (final m in jsonDecode(raw) as List<dynamic>)
              Profile.fromJson(m as Map<String, dynamic>)
          ];
    final saved = prefs.getInt(_activeKey);
    final activeId = profiles.any((p) => p.id == saved)
        ? saved!
        : profiles.first.id;
    return ProfilesProvider._(prefs, profiles, activeId);
  }

  /// Why [name] can't be used, or null if it can. [renaming] is the profile
  /// being renamed, which may keep its own name.
  String? nameProblem(String name, {Profile? renaming}) {
    final wanted = name.trim().toLowerCase();
    if (wanted.isEmpty) return 'Enter a name';
    final taken = _profiles
        .any((p) => p.id != renaming?.id && p.name.toLowerCase() == wanted);
    return taken ? 'That name is already used' : null;
  }

  /// Create a profile and make it the active one.
  Future<void> add(String name) async {
    final id =
        _profiles.map((p) => p.id).reduce((a, b) => a > b ? a : b) + 1;
    _profiles = [..._profiles, Profile(id: id, name: name.trim())];
    await _saveProfiles();
    await switchTo(id);
  }

  Future<void> rename(Profile profile, String name) async {
    _profiles = [
      for (final p in _profiles)
        p.id == profile.id ? Profile(id: p.id, name: name.trim()) : p
    ];
    notifyListeners();
    await _saveProfiles();
  }

  Future<void> switchTo(int id) async {
    if (id == _activeId) return;
    _activeId = id;
    notifyListeners();
    await _prefs.setInt(_activeKey, id);
  }

  Future<void> _saveProfiles() => _prefs.setString(
      _profilesKey, jsonEncode([for (final p in _profiles) p.toJson()]));
}
