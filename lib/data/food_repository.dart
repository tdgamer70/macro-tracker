import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import '../models/food.dart';
import '../services/off_api.dart';
import '../services/usda_api.dart';
import 'app_database.dart';

/// Searches foods across USDA + Open Food Facts, caches results locally so
/// recents/re-logging work offline, and resolves barcodes.
class FoodRepository {
  FoodRepository({
    AppDatabase? db,
    UsdaApi? usda,
    OffApi? off,
  })  : _db = db ?? AppDatabase.instance,
        _usda = usda ?? UsdaApi(),
        _off = off ?? OffApi();

  final AppDatabase _db;
  final UsdaApi _usda;
  final OffApi _off;

  /// Combined search. Runs both providers in parallel; if one fails the other
  /// still returns. Results are de-duplicated loosely by name+brand.
  Future<List<Food>> search(String query) async {
    final results = await Future.wait([
      _usda.search(query).catchError((_) => <Food>[]),
      _off.search(query).catchError((_) => <Food>[]),
    ]);

    final merged = <Food>[];
    final seen = <String>{};
    for (final list in results) {
      for (final f in list) {
        final key = '${f.name.toLowerCase()}|${(f.brand ?? '').toLowerCase()}';
        if (seen.add(key)) merged.add(f);
      }
    }
    return merged;
  }

  Future<Food?> lookupBarcode(String barcode) => _off.lookupBarcode(barcode);

  /// Queue a report that the search couldn't find [query], so popular missing
  /// foods can be added to the shared database later (synced once cloud lands).
  Future<void> reportMissingFood(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return;
    final db = await _db.database;
    await db.insert('missing_foods', {
      'query': trimmed,
      'created_at': DateTime.now().millisecondsSinceEpoch,
    });
  }

  /// Foods logged/cached recently, for fast re-logging.
  Future<List<Food>> recents({int limit = 25}) async {
    final db = await _db.database;
    final rows = await db.query('foods',
        orderBy: 'last_used DESC', limit: limit);
    return rows.map(Food.fromDb).toList();
  }

  /// Insert or update a food in the local cache and return its row id.
  Future<int> cache(Food food) async {
    final db = await _db.database;
    return db.insert(
      'foods',
      food.toDb()..remove('id'),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  // ---- Favorites (one-tap frequent foods) ----

  /// Favorited foods, newest first. Stored as snapshots so they survive even
  /// if the cached food row is replaced.
  Future<List<Food>> favorites({int limit = 50}) async {
    final db = await _db.database;
    final rows = await db.query('favorites',
        orderBy: 'created_at DESC', limit: limit);
    return rows.map(Food.fromDb).toList();
  }

  Future<bool> isFavorite(Food food) async {
    final db = await _db.database;
    final rows = await db.query('favorites',
        where: 'source = ? AND source_id = ?',
        whereArgs: [food.source, food.sourceId],
        limit: 1);
    return rows.isNotEmpty;
  }

  Future<void> setFavorite(Food food, bool favorite) async {
    final db = await _db.database;
    if (favorite) {
      await db.insert(
        'favorites',
        {
          'source': food.source,
          'source_id': food.sourceId,
          'name': food.name,
          'brand': food.brand,
          'kcal': food.per100g.kcal,
          'protein': food.per100g.protein,
          'carbs': food.per100g.carbs,
          'fat': food.per100g.fat,
          'servings':
              jsonEncode(food.servings.map((e) => e.toMap()).toList()),
          'created_at': DateTime.now().millisecondsSinceEpoch,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    } else {
      await db.delete('favorites',
          where: 'source = ? AND source_id = ?',
          whereArgs: [food.source, food.sourceId]);
    }
  }
}
