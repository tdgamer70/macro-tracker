import '../models/collections.dart';
import 'app_database.dart';

/// Saved meals: named bundles of foods you can log into any meal slot at once.
class MealRepository {
  MealRepository({AppDatabase? db}) : _db = db ?? AppDatabase.instance;
  final AppDatabase _db;

  Future<List<SavedMeal>> all() async {
    final db = await _db.database;
    final mealRows = await db.query('meals', orderBy: 'created_at DESC');
    final itemRows = await db.query('meal_items', orderBy: 'id ASC');

    final itemsByMeal = <int, List<Ingredient>>{};
    for (final r in itemRows) {
      final mealId = r['meal_id'] as int;
      (itemsByMeal[mealId] ??= []).add(Ingredient.fromDb(r));
    }

    return mealRows
        .map((m) => SavedMeal(
              id: m['id'] as int,
              name: m['name'] as String,
              items: itemsByMeal[m['id'] as int] ?? const [],
            ))
        .toList();
  }

  Future<int> create(String name, List<Ingredient> items) async {
    final db = await _db.database;
    return db.transaction((txn) async {
      final mealId = await txn.insert('meals', {
        'name': name,
        'created_at': DateTime.now().millisecondsSinceEpoch,
      });
      for (final i in items) {
        await txn.insert('meal_items', {'meal_id': mealId, ...i.toColumns()});
      }
      return mealId;
    });
  }

  Future<void> delete(int id) async {
    final db = await _db.database;
    await db.delete('meals', where: 'id = ?', whereArgs: [id]);
  }
}
