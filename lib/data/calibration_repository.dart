import '../util/stats.dart';
import 'app_database.dart';

/// Stores and summarizes AI-estimate corrections. As the user confirms AI
/// drafts, we record how far the model's estimate was from what they actually
/// logged; [factor] turns those into a standing bias correction applied to
/// future drafts — a ground-truth calibration that bootstraps from the user's
/// own logs instead of a pre-collected weighed dataset.
class CalibrationRepository {
  CalibrationRepository({AppDatabase? db}) : _db = db ?? AppDatabase.instance;
  final AppDatabase _db;

  /// Minimum confirmed AI items before any correction is applied.
  static const minSamples = 6;

  /// Most recent observations to summarize over (keeps it current as habits
  /// and the model drift).
  static const window = 40;

  Future<void> record({
    required double aiKcal,
    required double finalKcal,
    required double aiGrams,
    required double finalGrams,
  }) async {
    if (aiKcal <= 0 || finalKcal <= 0) return; // ratio undefined / useless
    final db = await _db.database;
    await db.insert('ai_calibration', {
      'ai_kcal': aiKcal,
      'final_kcal': finalKcal,
      'ai_grams': aiGrams,
      'final_grams': finalGrams,
      'created_at': DateTime.now().millisecondsSinceEpoch,
    });
  }

  /// The standing multiplicative correction for AI portion/calorie estimates,
  /// or 1.0 until there's enough history. >1 means the user's AI estimates run
  /// low (scale future drafts up); <1 means they run high.
  Future<double> factor() async {
    final db = await _db.database;
    final rows = await db.query('ai_calibration',
        columns: ['ai_kcal', 'final_kcal'],
        orderBy: 'id DESC',
        limit: window);
    final ratios = [
      for (final r in rows)
        (r['final_kcal'] as num).toDouble() / (r['ai_kcal'] as num).toDouble(),
    ];
    return calibrationFactorFromRatios(ratios, minSamples: minSamples) ?? 1.0;
  }

  /// How many observations recorded so far (to message the user / gate UI).
  Future<int> count() async {
    final db = await _db.database;
    final rows =
        await db.rawQuery('SELECT COUNT(*) AS n FROM ai_calibration');
    return (rows.first['n'] as int?) ?? 0;
  }
}
