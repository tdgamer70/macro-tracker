import '../data/diary_repository.dart';
import '../models/collections.dart';
import '../models/diary.dart';
import '../models/food.dart';
import '../util/dates.dart';
import 'safe_notifier.dart';

/// Holds the diary for the currently selected day.
class DiaryProvider extends SafeNotifier {
  /// Opens on [day], or today if it's null.
  DiaryProvider(this._repo, {String? day}) {
    _selectedDate = day ?? dayKey(DateTime.now());
    load();
  }

  final DiaryRepository _repo;

  late String _selectedDate;
  List<FoodEntry> _entries = [];
  bool _loading = false;

  String get selectedDate => _selectedDate;
  String get selectedDateLabel => prettyDay(_selectedDate);
  bool get loading => _loading;
  List<FoodEntry> get entries => List.unmodifiable(_entries);
  bool get isToday => _selectedDate == dayKey(DateTime.now());

  List<FoodEntry> entriesFor(MealType meal) =>
      _entries.where((e) => e.meal == meal).toList();

  Nutrients get totals =>
      _entries.fold(Nutrients.zero, (sum, e) => sum + e.totals);

  Future<void> load() async {
    _loading = true;
    notifyListeners();
    _entries = await _repo.entriesForDate(_selectedDate);
    _loading = false;
    notifyListeners();
  }

  Future<void> selectDate(String date) async {
    _selectedDate = date;
    await load();
  }

  Future<void> shiftDay(int days) async {
    final next = parseDayKey(_selectedDate).add(Duration(days: days));
    await selectDate(dayKey(next));
  }

  Future<void> addEntry(FoodEntry entry) async {
    await _repo.add(entry);
    await load();
  }

  /// Log several entries at once (e.g. a confirmed AI draft).
  Future<void> addEntries(List<FoodEntry> entries) async {
    await _repo.addAll(entries);
    await load();
  }

  /// The user's typical portion (grams) of a food, from their own history.
  Future<double?> typicalGrams({int? foodId, required String name}) =>
      _repo.typicalGrams(foodId: foodId, name: name);

  Future<void> deleteEntry(int id) async {
    await _repo.delete(id);
    await load();
  }

  /// Log every item of a saved meal into [mealType] on the selected day.
  Future<void> addSavedMeal(SavedMeal meal, MealType mealType) async {
    final entries = [
      for (final i in meal.items)
        FoodEntry(
          date: _selectedDate,
          meal: mealType,
          name: i.name,
          brand: i.brand,
          grams: i.grams,
          per100g: i.per100g,
        ),
    ];
    await _repo.addAll(entries);
    await load();
  }

  /// One-tap re-log: copy yesterday's entries onto the selected day.
  Future<int> reLogPreviousDay() async {
    final prev =
        dayKey(parseDayKey(_selectedDate).subtract(const Duration(days: 1)));
    final source = await _repo.entriesForDate(prev);
    await _repo.copyDay(from: prev, to: _selectedDate);
    await load();
    return source.length;
  }
}
