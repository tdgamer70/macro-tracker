import 'package:sqflite/sqflite.dart';

import '../models/adaptive.dart';
import 'app_database.dart';

class AdaptiveRepository {
  AdaptiveRepository({AppDatabase? db}) : _db = db ?? AppDatabase.instance;
  final AppDatabase _db;

  Future<AdaptiveSettings> load() async {
    final db = await _db.database;
    final rows = await db.query('adaptive', where: 'id = ?', whereArgs: [1]);
    if (rows.isEmpty) return AdaptiveSettings.defaults;
    return AdaptiveSettings.fromDb(rows.first);
  }

  Future<void> save(AdaptiveSettings settings) async {
    final db = await _db.database;
    await db.insert('adaptive', settings.toDb(),
        conflictAlgorithm: ConflictAlgorithm.replace);
  }
}
