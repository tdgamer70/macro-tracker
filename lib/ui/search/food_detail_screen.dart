import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/food_repository.dart';
import '../../models/diary.dart';
import '../../models/food.dart';
import '../../state/diary_provider.dart';
import '../../theme.dart';
import '../../util/cooking_yield.dart';
import '../../util/liquid_density.dart';

class FoodDetailScreen extends StatefulWidget {
  const FoodDetailScreen({super.key, required this.food, required this.meal});

  final Food food;
  final MealType meal;

  @override
  State<FoodDetailScreen> createState() => _FoodDetailScreenState();
}

class _FoodDetailScreenState extends State<FoodDetailScreen> {
  static const _cookedLabel = 'g (cooked)';

  // Volume units offered for liquids, in millilitres each.
  static const _liquidUnits = <String, double>{
    'mL': 1,
    '100 mL': 100,
    'cup (240 mL)': 240,
    'tbsp (15 mL)': 15,
  };

  late ServingOption _serving;
  late MealType _meal;
  final _qtyController = TextEditingController(text: '1');
  bool _saving = false;
  bool _favorite = false;
  double? _usualGrams;

  // For meats whose data is raw-basis, offer a "g (cooked)" unit that converts
  // the cooked weight the user measures back to raw-equivalent grams. For
  // liquids, offer mL-based units converted to grams via density.
  late final double? _cookedYield;
  late final double? _liquidDensity; // g/mL, null if not a liquid
  late final List<ServingOption> _servings;

  @override
  void initState() {
    super.initState();
    _liquidDensity = liquidDensity(widget.food.name);
    // A liquid (e.g. broth) isn't a "cooked weight" case, so don't offer both.
    _cookedYield = _liquidDensity != null ? null : cookedYield(widget.food.name);
    _servings = [
      ...widget.food.servings,
      if (_cookedYield != null)
        ServingOption(_cookedLabel, 1 / _cookedYield), // raw g per cooked g
      if (_liquidDensity != null)
        for (final e in _liquidUnits.entries)
          ServingOption(e.key, e.value * _liquidDensity), // grams per unit
    ];
    _serving = _servings.first;
    _meal = widget.meal;
    _loadFavorite();
    _loadTypicalPortion();
  }

  bool get _isCooked => _serving.label == _cookedLabel;
  bool get _isLiquidUnit => _liquidUnits.containsKey(_serving.label);

  Future<void> _loadFavorite() async {
    final fav = await context.read<FoodRepository>().isFavorite(widget.food);
    if (mounted) setState(() => _favorite = fav);
  }

  /// Anchor to history: pre-fill the amount the user usually logs for this food.
  Future<void> _loadTypicalPortion() async {
    final g = await context
        .read<DiaryProvider>()
        .typicalGrams(foodId: widget.food.id, name: widget.food.name);
    if (!mounted || g == null || g <= 0) return;
    final gramServing = widget.food.servings
        .firstWhere((s) => s.grams == 1, orElse: () => _serving);
    setState(() {
      _serving = gramServing;
      _qtyController.text =
          g % 1 == 0 ? g.round().toString() : g.toStringAsFixed(1);
      _usualGrams = g;
    });
  }

  Future<void> _toggleFavorite() async {
    final next = !_favorite;
    setState(() => _favorite = next);
    await context.read<FoodRepository>().setFavorite(widget.food, next);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(next
            ? 'Added ${widget.food.name} to favorites'
            : 'Removed from favorites'),
        duration: const Duration(seconds: 1),
      ),
    );
  }

  @override
  void dispose() {
    _qtyController.dispose();
    super.dispose();
  }

  double get _quantity => double.tryParse(_qtyController.text.trim()) ?? 0;
  double get _grams => _serving.grams * _quantity; // grams the macros scale from
  Nutrients get _preview => widget.food.per100g.scaledToGrams(_grams);
  bool get _valid => _quantity > 0;

  String get _gramsLabel {
    if (_isCooked) {
      return '${_quantity.round()} g cooked  ≈  ${_grams.round()} g raw';
    }
    if (_isLiquidUnit) {
      return '${(_grams / _liquidDensity!).round()} mL  ≈  ${_grams.round()} g';
    }
    return '${_grams.round()} g';
  }

  Future<void> _add() async {
    if (!_valid || _saving) return;
    setState(() => _saving = true);

    final diary = context.read<DiaryProvider>();
    final foodRepo = context.read<FoodRepository>();

    int? foodId;
    try {
      foodId = await foodRepo.cache(widget.food);
    } catch (_) {
      foodId = null; // caching is best-effort; logging still works
    }

    final entry = FoodEntry(
      date: diary.selectedDate,
      meal: _meal,
      name: widget.food.name,
      brand: widget.food.brand,
      grams: _grams,
      per100g: widget.food.per100g,
      servingLabel: _isCooked
          ? '${_quantity.round()} g cooked'
          : (_isLiquidUnit
              ? '${(_grams / _liquidDensity!).round()} mL'
              : null),
      foodId: foodId,
    );
    await diary.addEntry(entry);

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Added ${widget.food.name} to ${_meal.label}')),
    );
    Navigator.of(context).popUntil((r) => r.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final food = widget.food;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Add food'),
        actions: [
          IconButton(
            tooltip: _favorite ? 'Unfavorite' : 'Favorite',
            icon: Icon(_favorite ? Icons.star : Icons.star_border,
                color: _favorite ? Colors.amber : null),
            onPressed: _toggleFavorite,
          ),
        ],
      ),
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => FocusScope.of(context).unfocus(),
        child: ListView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.all(16),
        children: [
          Text(food.name,
              style: theme.textTheme.titleLarge
                  ?.copyWith(fontWeight: FontWeight.w700)),
          if (food.brand != null)
            Text(food.brand!,
                style: theme.textTheme.bodyMedium
                    ?.copyWith(color: theme.colorScheme.outline)),
          const SizedBox(height: 20),

          Row(
            children: [
              Expanded(
                flex: 2,
                child: TextField(
                  controller: _qtyController,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => FocusScope.of(context).unfocus(),
                  decoration: const InputDecoration(labelText: 'Quantity'),
                  onChanged: (_) => setState(() {}),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 3,
                child: DropdownButtonFormField<ServingOption>(
                  value: _serving,
                  decoration: const InputDecoration(labelText: 'Serving'),
                  isExpanded: true,
                  items: [
                    for (final s in _servings)
                      DropdownMenuItem(value: s, child: Text(s.label)),
                  ],
                  onChanged: (s) =>
                      setState(() => _serving = s ?? _serving),
                ),
              ),
            ],
          ),
          if (_usualGrams != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Row(
                children: [
                  Icon(Icons.history,
                      size: 14, color: theme.colorScheme.outline),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                        'Pre-filled your usual ~${_usualGrams!.round()} g',
                        style: theme.textTheme.bodySmall
                            ?.copyWith(color: theme.colorScheme.outline)),
                  ),
                ],
              ),
            ),
          if (_cookedYield != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Row(
                children: [
                  Icon(Icons.local_fire_department_outlined,
                      size: 14, color: theme.colorScheme.outline),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      _isCooked
                          ? 'Converting cooked → raw (~${(_cookedYield * 100).round()}% yield) so macros match the label.'
                          : 'Weighing it cooked? Pick “g (cooked)”. Label values are raw-basis; we convert for you.',
                      style: theme.textTheme.bodySmall
                          ?.copyWith(color: theme.colorScheme.outline),
                    ),
                  ),
                ],
              ),
            ),
          if (_liquidDensity != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Row(
                children: [
                  Icon(Icons.water_drop_outlined,
                      size: 14, color: theme.colorScheme.outline),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Measuring by volume? Pick mL — converted to grams at ~${_liquidDensity.toStringAsFixed(2)} g/mL.',
                      style: theme.textTheme.bodySmall
                          ?.copyWith(color: theme.colorScheme.outline),
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 16),

          DropdownButtonFormField<MealType>(
            value: _meal,
            decoration: const InputDecoration(labelText: 'Meal'),
            items: [
              for (final m in MealType.values)
                DropdownMenuItem(value: m, child: Text(m.label)),
            ],
            onChanged: (m) => setState(() => _meal = m ?? _meal),
          ),
          const SizedBox(height: 24),

          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(_gramsLabel,
                          style: theme.textTheme.bodyMedium
                              ?.copyWith(color: theme.colorScheme.outline)),
                      Text('${_preview.kcal.round()} kcal',
                          style: theme.textTheme.titleLarge
                              ?.copyWith(fontWeight: FontWeight.w700)),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      _MacroStat('Protein', _preview.protein,
                          AppColors.protein),
                      _MacroStat('Carbs', _preview.carbs, AppColors.carbs),
                      _MacroStat('Fat', _preview.fat, AppColors.fat),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),

          FilledButton.icon(
            onPressed: _valid && !_saving ? _add : null,
            icon: _saving
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.add),
            label: const Text('Add to diary'),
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

class _MacroStat extends StatelessWidget {
  const _MacroStat(this.label, this.grams, this.color);
  final String label;
  final double grams;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: [
        Text('${grams.round()} g',
            style: theme.textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w700, color: color)),
        Text(label,
            style: theme.textTheme.bodySmall
                ?.copyWith(color: theme.colorScheme.outline)),
      ],
    );
  }
}
