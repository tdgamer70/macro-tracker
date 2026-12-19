import 'package:sqflite/sqflite.dart';

import '../models/collections.dart';
import '../models/food.dart';
import 'app_database.dart';

/// Recipes: ingredients + a yield in servings. Saving one also writes a reusable
/// custom [Food] (keyed `recipe:<id>`) so it shows up in search/recents and logs
/// one serving like any other food.
class RecipeRepository {
  RecipeRepository({AppDatabase? db}) : _db = db ?? AppDatabase.instance;
  final AppDatabase _db;

  Future<List<Recipe>> all() async {
    final db = await _db.database;
    final rows = await db.query('recipes', orderBy: 'created_at DESC');
    final itemRows = await db.query('recipe_items', orderBy: 'id ASC');

    final itemsByRecipe = <int, List<Ingredient>>{};
    for (final r in itemRows) {
      final rid = r['recipe_id'] as int;
      (itemsByRecipe[rid] ??= []).add(Ingredient.fromDb(r));
    }

    return rows
        .map((row) =>
            Recipe.fromDb(row, itemsByRecipe[row['id'] as int] ?? const []))
        .toList();
  }

  /// Persist the recipe (insert or update) and mirror it into the foods cache
  /// as a custom food. Returns the created/updated custom [Food] row id.
  Future<int> save(Recipe recipe) async {
    final db = await _db.database;
    return db.transaction((txn) async {
      int recipeId;
      if (recipe.id != null) {
        recipeId = recipe.id!;
        await txn.update('recipes', recipe.toRow(),
            where: 'id = ?', whereArgs: [recipeId]);
        await txn.delete('recipe_items',
            where: 'recipe_id = ?', whereArgs: [recipeId]);
      } else {
        recipeId = await txn.insert('recipes', recipe.toRow()..remove('id'));
      }
      for (final i in recipe.items) {
        await txn
            .insert('recipe_items', {'recipe_id': recipeId, ...i.toColumns()});
      }

      // Mirror into the foods cache as a reusable custom food.
      final food = recipe.toCustomFood(recipeId: recipeId);
      return txn.insert('foods', food.toDb()..remove('id'),
          conflictAlgorithm: ConflictAlgorithm.replace);
    });
  }

  Future<void> delete(int id) async {
    final db = await _db.database;
    await db.transaction((txn) async {
      await txn.delete('recipes', where: 'id = ?', whereArgs: [id]);
      await txn.delete('foods',
          where: 'source = ? AND source_id = ?',
          whereArgs: ['custom', 'recipe:$id']);
    });
  }
}
