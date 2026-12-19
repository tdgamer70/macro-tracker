import 'package:flutter/foundation.dart';

import '../data/meal_repository.dart';
import '../models/collections.dart';
import '../models/diary.dart';

/// Saved meals the user can create from a logged meal and re-log in one tap.
class MealProvider extends ChangeNotifier {
  MealProvider(this._repo) {
    load();
  }
  final MealRepository _repo;

  List<SavedMeal> _meals = [];
  List<SavedMeal> get meals => List.unmodifiable(_meals);

  Future<void> load() async {
    _meals = await _repo.all();
    notifyListeners();
  }

  Future<void> createFromEntries(String name, List<FoodEntry> entries) async {
    await _repo.create(
        name, entries.map(Ingredient.fromEntry).toList());
    await load();
  }

  Future<void> delete(int id) async {
    await _repo.delete(id);
    await load();
  }
}
