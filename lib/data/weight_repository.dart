import 'package:sqflite/sqflite.dart';

import '../models/weight_entry.dart';
import 'app_database.dart';

class WeightRepository {
  WeightRepository({AppDatabase? db}) : _db = db ?? AppDatabase.instance;
  final AppDatabase _db;

  Future<List<WeightEntry>> all() async {
    final db = await _db.database;
    final rows = await db.query('weights', orderBy: 'date DESC');
    return rows.map(WeightEntry.fromDb).toList();
  }

  /// One measurement per day: upsert on the date key.
  Future<void> upsert(WeightEntry entry) async {
    final db = await _db.database;
    await db.insert('weights', entry.toDb(),
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> delete(int id) async {
    final db = await _db.database;
    await db.delete('weights', where: 'id = ?', whereArgs: [id]);
  }
}
