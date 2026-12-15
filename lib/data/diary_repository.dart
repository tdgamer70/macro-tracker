import '../models/diary.dart';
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
