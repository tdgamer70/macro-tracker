import 'package:sqflite/sqflite.dart';

import '../models/goals.dart';
import 'app_database.dart';

class GoalsRepository {
  GoalsRepository({AppDatabase? db}) : _db = db ?? AppDatabase.instance;
  final AppDatabase _db;

  Future<Goals> load() async {
    final db = await _db.database;
    final rows = await db.query('goals', where: 'id = ?', whereArgs: [1]);
    if (rows.isEmpty) return Goals.defaults;
    return Goals.fromDb(rows.first);
  }

  Future<void> save(Goals goals) async {
    final db = await _db.database;
    await db.insert('goals', goals.toDb(),
        conflictAlgorithm: ConflictAlgorithm.replace);
  }
}
