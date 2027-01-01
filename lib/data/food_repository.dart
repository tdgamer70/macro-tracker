import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import '../models/food.dart';
import '../services/food_ranker.dart';
import '../services/off_api.dart';
import '../services/usda_api.dart';
import 'app_database.dart';

/// Searches foods across USDA + Open Food Facts, caches results locally so
/// recents/re-logging work offline, and resolves barcodes.
class FoodRepository {
  FoodRepository({
    required AppDatabase db,
    UsdaApi? usda,
    OffApi? off,
  })  : _db = db,
        _usda = usda ?? UsdaApi(),
        _off = off ?? OffApi();

  final AppDatabase _db;
  final UsdaApi _usda;
  final OffApi _off;

  /// Recent searches, so going back over a word doesn't ask the free food
  /// databases again.
  final _searches = <String, List<FoodCandidate>>{};

  /// Search every source at once and rank the answers together, with foods this
  /// profile already uses first. One source failing is fine; throws only if all
  /// of them did.
  Future<List<Food>> search(String query) async {
    final wanted = canonicalQuery(query);
    final key = wanted.toLowerCase();
    final online = _searches[key] ?? await _searchOnline(wanted);
    return rankFoods(wanted, [...await _mine(wanted), ...online]);
  }

  Future<List<FoodCandidate>> _searchOnline(String query) async {
    final sources = [
      _usda.searchGeneric(query),
      _usda.searchBranded(query),
      _off.search(query),
    ];
    Object? error;
    var failed = 0;
    final answers = await Future.wait([
      for (final s in sources)
        s.catchError((Object e) {
          error = e;
          failed++;
          return <FoodCandidate>[];
        })
    ]);
    if (failed == sources.length) throw error!;
    final all = [for (final a in answers) ...a];
    if (failed == 0) {
      if (_searches.length >= 50) _searches.remove(_searches.keys.first);
      _searches[query.toLowerCase()] = all;
    }
    return all;
  }

  /// Foods this profile has logged or favorited that could match [query].
  Future<List<FoodCandidate>> _mine(String query) async {
    final foods = [...await favorites(limit: 200), ...await recents(limit: 300)];
    final seen = <String>{};
    return [
      for (final f in foods)
        if (seen.add('${f.source}|${f.sourceId}')) FoodCandidate(f, mine: true)
    ];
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
