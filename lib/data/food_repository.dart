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
}
