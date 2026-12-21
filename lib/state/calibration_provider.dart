import 'package:flutter/foundation.dart';

import '../data/calibration_repository.dart';
import '../models/draft_item.dart';

/// Holds the current AI-calibration [factor] and records new observations when
/// the user confirms an AI draft. The factor is cached so the capture flow can
/// pre-scale a draft synchronously-ish without a DB round-trip each time.
class CalibrationProvider extends ChangeNotifier {
  CalibrationProvider(this._repo) {
    _load();
  }

  final CalibrationRepository _repo;

  double _factor = 1.0;
  int _count = 0;

  /// Multiplicative correction applied to raw AI estimates (1.0 = none yet).
  double get factor => _factor;
  int get sampleCount => _count;
  bool get isActive => _factor != 1.0;

  Future<void> _load() async {
    _factor = await _repo.factor();
    _count = await _repo.count();
    notifyListeners();
  }

  Future<void> refresh() => _load();

  /// Record the AI-vs-final gap for each confirmed AI item, then recompute.
  Future<void> recordConfirmed(Iterable<DraftItem> items) async {
    for (final i in items) {
      if (!i.fromAi) continue;
      await _repo.record(
        aiKcal: i.aiTotals.kcal,
        finalKcal: i.totals.kcal,
        aiGrams: i.aiGrams,
        finalGrams: i.grams,
      );
    }
    await _load();
  }
}
