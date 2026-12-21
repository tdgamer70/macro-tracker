import '../models/diary.dart';
import '../util/stats.dart';
import 'app_database.dart';

class DiaryRepository {
  DiaryRepository({AppDatabase? db}) : _db = db ?? AppDatabase.instance;
  final AppDatabase _db;

  Future<List<FoodEntry>> entriesForDate(String date) async {
    final db = await _db.database;
    final rows = await db.query('diary_entries',
        where: 'date = ?', whereArgs: [date], orderBy: 'meal ASC, id ASC');
    return rows.map(FoodEntry.fromDb).toList();
  }

  Future<int> add(FoodEntry entry) async {
    final db = await _db.database;
    return db.insert('diary_entries', entry.toDb()..remove('id'));
  }

  /// Insert several entries at once (logging a saved meal).
  Future<void> addAll(List<FoodEntry> entries) async {
    if (entries.isEmpty) return;
    final db = await _db.database;
    final batch = db.batch();
    for (final e in entries) {
      batch.insert('diary_entries', e.toDb()..remove('id'));
    }
    await batch.commit(noResult: true);
  }

  Future<void> update(FoodEntry entry) async {
    if (entry.id == null) return;
    final db = await _db.database;
    await db.update('diary_entries', entry.toDb(),
        where: 'id = ?', whereArgs: [entry.id]);
  }

  Future<void> delete(int id) async {
    final db = await _db.database;
    await db.delete('diary_entries', where: 'id = ?', whereArgs: [id]);
  }

  /// The user's typical portion (grams) of a food, learned from their own
  /// history — the median of recent real log amounts for it. Manual entries
  /// (which have a serving_label and a synthetic grams value) are excluded so
  /// they can't skew the estimate. Returns null if there's no history yet.
  Future<double?> typicalGrams({int? foodId, required String name}) async {
    final db = await _db.database;
    final rows = foodId != null
        ? await db.query('diary_entries',
            columns: ['grams'],
            where: 'food_id = ? AND serving_label IS NULL',
            whereArgs: [foodId],
            orderBy: 'id DESC',
            limit: 15)
        : await db.query('diary_entries',
            columns: ['grams'],
            where: 'name = ? AND serving_label IS NULL',
            whereArgs: [name],
            orderBy: 'id DESC',
            limit: 15);
    final grams = [for (final r in rows) (r['grams'] as num).toDouble()];
    return median(grams);
  }

  /// Total kcal consumed per day over an inclusive date range (yyyy-MM-dd).
  /// Feeds the adaptive engine. kcal column is per-100g, grams is the amount.
  Future<Map<String, double>> dailyIntakeTotals({
    required String from,
    required String to,
  }) async {
    final db = await _db.database;
    final rows = await db.rawQuery(
      'SELECT date, SUM(kcal * grams / 100.0) AS total '
      'FROM diary_entries WHERE date >= ? AND date <= ? GROUP BY date',
      [from, to],
    );
    final map = <String, double>{};
    for (final r in rows) {
      map[r['date'] as String] = (r['total'] as num?)?.toDouble() ?? 0;
    }
    return map;
  }

  /// Phase-3 friction killer groundwork: copy every entry from one day to
  /// another (one-tap "re-log yesterday").
  Future<void> copyDay({required String from, required String to}) async {
    final entries = await entriesForDate(from);
    final db = await _db.database;
    final batch = db.batch();
    for (final e in entries) {
      batch.insert('diary_entries', e.copyWith(date: to).toDb()..remove('id'));
    }
    await batch.commit(noResult: true);
  }
}
