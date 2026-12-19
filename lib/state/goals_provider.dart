import 'package:flutter/foundation.dart';

import '../data/adaptive_repository.dart';
import '../data/diary_repository.dart';
import '../data/goals_repository.dart';
import '../data/weight_repository.dart';
import '../models/adaptive.dart';
import '../models/goals.dart';
import '../services/adaptive_engine.dart';
import '../util/dates.dart';

/// Owns the active calorie/macro goals. In manual mode the user edits them
/// directly; in adaptive mode they are recomputed from weight trend + intake
/// and persisted so the rest of the app (diary summary) uses them.
class GoalsProvider extends ChangeNotifier {
  GoalsProvider(
    this._goalsRepo,
    this._adaptiveRepo,
    this._diaryRepo,
    this._weightRepo,
  ) {
    _init();
  }

  final GoalsRepository _goalsRepo;
  final AdaptiveRepository _adaptiveRepo;
  final DiaryRepository _diaryRepo;
  final WeightRepository _weightRepo;

  Goals _goals = Goals.defaults;
  AdaptiveSettings _adaptive = AdaptiveSettings.defaults;
  AdaptiveResult? _result;
  bool _busy = false;

  Goals get goals => _goals;
  AdaptiveSettings get adaptive => _adaptive;
  AdaptiveResult? get adaptiveResult => _result;
  bool get adaptiveEnabled => _adaptive.enabled;
  bool get busy => _busy;

  Future<void> _init() async {
    _goals = await _goalsRepo.load();
    _adaptive = await _adaptiveRepo.load();
    notifyListeners();
    if (_adaptive.enabled) await recompute();
  }

  /// Save user-edited goals (manual mode).
  Future<void> saveManual(Goals goals) async {
    _goals = goals;
    notifyListeners();
    await _goalsRepo.save(goals);
  }

  Future<void> setEnabled(bool enabled) async {
    var next = _adaptive.copyWith(enabled: enabled);
    // Seed the starting estimate from the current manual calorie goal the first
    // time adaptive is switched on, so there's a sensible value while learning.
    if (enabled && _adaptive.seedTdee == AdaptiveSettings.defaults.seedTdee) {
      next = next.copyWith(seedTdee: _goals.kcal);
    }
    _adaptive = next;
    await _adaptiveRepo.save(_adaptive);
    if (enabled) {
      await recompute();
    } else {
      _result = null;
      notifyListeners();
    }
  }

  Future<void> updateSettings(AdaptiveSettings settings) async {
    _adaptive = settings;
    await _adaptiveRepo.save(settings);
    if (_adaptive.enabled) {
      await recompute();
    } else {
      notifyListeners();
    }
  }

  /// Recompute targets from logged data and persist them.
  Future<void> recompute() async {
    if (!_adaptive.enabled) return;
    _busy = true;
    notifyListeners();

    final now = DateTime.now();
    final from =
        dayKey(now.subtract(const Duration(days: AdaptiveEngine.windowDays)));
    final to = dayKey(now);
    final intake = await _diaryRepo.dailyIntakeTotals(from: from, to: to);
    final weights = await _weightRepo.all();

    _result = AdaptiveEngine.compute(
      intakeByDay: intake,
      weights: weights,
      settings: _adaptive,
    );
    _goals = _result!.targets;
    await _goalsRepo.save(_goals);

    _busy = false;
    notifyListeners();
  }
}
