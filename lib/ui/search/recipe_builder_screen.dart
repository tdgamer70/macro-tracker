import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/food_repository.dart';
import '../../data/recipe_repository.dart';
import '../../models/collections.dart';
import '../../models/diary.dart';
import '../../models/food.dart';
import '../../theme.dart';

/// Build a recipe from ingredients + a serving yield. Saving it creates a
/// reusable custom food (one "serving" option) you can then log like any food.
class RecipeBuilderScreen extends StatefulWidget {
  const RecipeBuilderScreen({super.key, required this.meal});

  final MealType meal;

  @override
  State<RecipeBuilderScreen> createState() => _RecipeBuilderScreenState();
}

class _RecipeBuilderScreenState extends State<RecipeBuilderScreen> {
  final _name = TextEditingController();
  final _servings = TextEditingController(text: '1');
  final List<Ingredient> _items = [];
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _servings.dispose();
    super.dispose();
  }

  double get _servingsValue {
    final v = double.tryParse(_servings.text.trim()) ?? 0;
    return v > 0 ? v : 1;
  }

  Recipe get _recipe => Recipe(
        name: _name.text.trim(),
        servings: _servingsValue,
        items: _items,
      );

  bool get _valid => _name.text.trim().isNotEmpty && _items.isNotEmpty;

  Future<void> _addIngredient() async {
    final food = await Navigator.of(context).push<Food>(MaterialPageRoute(
      builder: (_) => const _IngredientPickerScreen(),
    ));
    if (food == null || !mounted) return;
    final grams = await _askGrams(food);
    if (grams == null || grams <= 0) return;
    setState(() => _items.add(Ingredient.fromFood(food, grams)));
  }

  Future<double?> _askGrams(Food food) {
    final controller = TextEditingController(text: '100');
    return showDialog<double>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(food.name, maxLines: 2, overflow: TextOverflow.ellipsis),
        content: TextField(
          controller: controller,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(
              labelText: 'Amount in recipe', suffixText: 'g'),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel')),
          FilledButton(
            onPressed: () =>
                Navigator.pop(context, double.tryParse(controller.text.trim())),
            child: const Text('Add'),
          ),
        ],
      ),
    );
  }

  Future<void> _save() async {
    if (!_valid || _saving) return;
    setState(() => _saving = true);
    await context.read<RecipeRepository>().save(_recipe);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
          content: Text('Saved "${_recipe.name}" — find it in search & recents')),
    );
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final perServing = _recipe.perServing;

    return Scaffold(
      appBar: AppBar(title: const Text('New recipe')),
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => FocusScope.of(context).unfocus(),
        child: ListView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          children: [
            TextField(
              controller: _name,
              textCapitalization: TextCapitalization.sentences,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                  labelText: 'Recipe name', hintText: 'e.g. Protein oats'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _servings,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => FocusScope.of(context).unfocus(),
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                  labelText: 'Servings it makes', suffixText: 'servings'),
            ),
            const SizedBox(height: 20),
            Card(
              color: AppColors.seed.withOpacity(0.08),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Per serving',
                        style: theme.textTheme.bodySmall
                            ?.copyWith(color: theme.colorScheme.outline)),
                    const SizedBox(height: 4),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('${perServing.kcal.round()} kcal',
                            style: theme.textTheme.titleLarge
                                ?.copyWith(fontWeight: FontWeight.w700)),
                        Text(
                            'P ${perServing.protein.round()}  '
                            'C ${perServing.carbs.round()}  '
                            'F ${perServing.fat.round()}',
                            style: theme.textTheme.bodyMedium),
                      ],
                    ),
                    Text(
                        '${_recipe.totalGrams.round()} g total · '
                        '${_servingsValue % 1 == 0 ? _servingsValue.round() : _servingsValue} serving(s)',
                        style: theme.textTheme.bodySmall
                            ?.copyWith(color: theme.colorScheme.outline)),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text('Ingredients',
                style: theme.textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            if (_items.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Text('No ingredients yet.',
                    style: TextStyle(color: theme.colorScheme.outline)),
              ),
            for (var i = 0; i < _items.length; i++)
              ListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                title: Text(_items[i].name,
                    maxLines: 1, overflow: TextOverflow.ellipsis),
                subtitle: Text('${_items[i].grams.round()} g · '
                    '${_items[i].totals.kcal.round()} kcal'),
                trailing: IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => setState(() => _items.removeAt(i)),
                ),
              ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _addIngredient,
              icon: const Icon(Icons.add),
              label: const Text('Add ingredient'),
              style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(44)),
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: _valid && !_saving ? _save : null,
              icon: _saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.save),
              label: const Text('Save recipe'),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
                backgroundColor: AppColors.seed,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A minimal food search that pops with the chosen [Food] (for picking recipe
/// ingredients), reusing favorites/recents when the query is empty.
class _IngredientPickerScreen extends StatefulWidget {
  const _IngredientPickerScreen();

  @override
  State<_IngredientPickerScreen> createState() =>
      _IngredientPickerScreenState();
}

class _IngredientPickerScreenState extends State<_IngredientPickerScreen> {
  final _controller = TextEditingController();
  Timer? _debounce;
  bool _loading = false;
  List<Food> _results = [];
  List<Food> _library = [];

  FoodRepository get _repo => context.read<FoodRepository>();

  @override
  void initState() {
    super.initState();
    _loadLibrary();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  Future<void> _loadLibrary() async {
    final favorites = await _repo.favorites();
    final recents = await _repo.recents();
    final seen = <String>{};
    final merged = <Food>[];
    for (final f in [...favorites, ...recents]) {
      if (seen.add('${f.source}|${f.sourceId}')) merged.add(f);
    }
    if (mounted) setState(() => _library = merged);
  }

  void _onChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400),
        () => _runSearch(value.trim()));
  }

  Future<void> _runSearch(String query) async {
    if (query.isEmpty) {
      setState(() {
        _results = [];
        _loading = false;
      });
      return;
    }
    // A slow answer to an earlier search must not replace a newer one.
    bool current() => mounted && _controller.text.trim() == query;
    setState(() => _loading = true);
    try {
      final results = await _repo.search(query);
      if (current()) setState(() => _results = results);
    } catch (_) {
      // ignore; keep showing whatever we have
    } finally {
      if (current()) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final showLibrary = _controller.text.trim().isEmpty;
    final list = showLibrary ? _library : _results;

    return Scaffold(
      appBar: AppBar(title: const Text('Pick ingredient')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
              controller: _controller,
              autofocus: true,
              onChanged: _onChanged,
              decoration: const InputDecoration(
                hintText: 'Search foods',
                prefixIcon: Icon(Icons.search),
              ),
            ),
          ),
          if (_loading) const LinearProgressIndicator(),
          Expanded(
            child: ListView.separated(
              itemCount: list.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (_, i) => ListTile(
                title: Text(list[i].name,
                    maxLines: 1, overflow: TextOverflow.ellipsis),
                subtitle: Text(list[i].subtitle,
                    maxLines: 1, overflow: TextOverflow.ellipsis),
                onTap: () => Navigator.of(context).pop(list[i]),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
