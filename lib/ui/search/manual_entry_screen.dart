import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/food_repository.dart';
import '../../models/diary.dart';
import '../../models/food.dart';
import '../../state/diary_provider.dart';
import '../../theme.dart';

/// Manually log macros for a food that isn't in the database (a restaurant
/// meal, home cooking, a fast-food item you looked up). A deliberate fallback —
/// reachable but not the primary path.
class ManualEntryScreen extends StatefulWidget {
  const ManualEntryScreen({super.key, required this.meal, this.prefillName});

  final MealType meal;
  final String? prefillName;

  @override
  State<ManualEntryScreen> createState() => _ManualEntryScreenState();
}

class _ManualEntryScreenState extends State<ManualEntryScreen> {
  late final _name = TextEditingController(text: widget.prefillName ?? '');
  final _kcal = TextEditingController();
  final _protein = TextEditingController();
  final _carbs = TextEditingController();
  final _fat = TextEditingController();
  final _qty = TextEditingController(text: '1');
  late MealType _meal = widget.meal;
  bool _saving = false;
  bool _reuse = false;

  @override
  void dispose() {
    _name.dispose();
    _kcal.dispose();
    _protein.dispose();
    _carbs.dispose();
    _fat.dispose();
    _qty.dispose();
    super.dispose();
  }

  double _n(TextEditingController c) => double.tryParse(c.text.trim()) ?? 0;

  double get _quantity {
    final q = _n(_qty);
    return q > 0 ? q : 1;
  }

  /// Calories for one serving — typed, or estimated from macros if left blank.
  double get _servingKcal {
    final typed = _n(_kcal);
    if (typed > 0) return typed;
    return _n(_protein) * 4 + _n(_carbs) * 4 + _n(_fat) * 9;
  }

  Nutrients get _perServing => Nutrients(
        kcal: _servingKcal,
        protein: _n(_protein),
        carbs: _n(_carbs),
        fat: _n(_fat),
      );

  bool get _valid =>
      _name.text.trim().isNotEmpty &&
      (_servingKcal > 0 ||
          _n(_protein) > 0 ||
          _n(_carbs) > 0 ||
          _n(_fat) > 0);

  String get _servingLabel {
    final q = _quantity;
    final qStr = q % 1 == 0 ? q.round().toString() : q.toString();
    return q == 1 ? '1 serving' : '$qStr servings';
  }

  Future<void> _add() async {
    if (!_valid || _saving) return;
    setState(() => _saving = true);
    final diary = context.read<DiaryProvider>();
    final name = _name.text.trim();

    // Optionally save as a reusable custom food (its "1 serving" == these
    // macros), so it shows up in search/recents next time.
    int? foodId;
    if (_reuse) {
      final food = Food(
        source: 'custom',
        sourceId: 'manual:${DateTime.now().millisecondsSinceEpoch}',
        name: name,
        per100g: _perServing,
        servings: const [ServingOption('1 serving', 100)],
      );
      try {
        foodId = await context.read<FoodRepository>().cache(food);
      } catch (_) {
        foodId = null; // caching is best-effort; logging still works
      }
    }

    // per100g holds one serving's macros; grams = 100 × quantity makes
    // totals = perServing × quantity.
    final entry = FoodEntry(
      date: diary.selectedDate,
      meal: _meal,
      name: name,
      grams: 100 * _quantity,
      per100g: _perServing,
      servingLabel: _servingLabel,
      foodId: foodId,
    );
    await diary.addEntry(entry);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Added ${_name.text.trim()} to ${_meal.label}')),
    );
    Navigator.of(context).popUntil((r) => r.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final total = _perServing.scale(_quantity);

    return Scaffold(
      appBar: AppBar(title: const Text('Add macros manually')),
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => FocusScope.of(context).unfocus(),
        child: ListView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          children: [
            Text(
              'For food that isn\'t in the database — enter the macros for one '
              'serving (look them up on the menu or packaging).',
              style: theme.textTheme.bodySmall
                  ?.copyWith(color: theme.colorScheme.outline),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _name,
              textCapitalization: TextCapitalization.sentences,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                  labelText: 'Name', hintText: 'e.g. Double cheeseburger'),
            ),
            const SizedBox(height: 16),
            _macroField(_kcal, 'Calories', 'kcal', AppColors.seed,
                helper: 'Leave blank to estimate from macros'),
            Row(
              children: [
                Expanded(
                    child: _macroField(
                        _protein, 'Protein', 'g', AppColors.protein)),
                const SizedBox(width: 10),
                Expanded(
                    child:
                        _macroField(_carbs, 'Carbs', 'g', AppColors.carbs)),
                const SizedBox(width: 10),
                Expanded(
                    child: _macroField(_fat, 'Fat', 'g', AppColors.fat)),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _qty,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => FocusScope.of(context).unfocus(),
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(
                        labelText: 'Servings', suffixText: '×'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: DropdownButtonFormField<MealType>(
                    value: _meal,
                    decoration: const InputDecoration(labelText: 'Meal'),
                    items: [
                      for (final m in MealType.values)
                        DropdownMenuItem(value: m, child: Text(m.label)),
                    ],
                    onChanged: (m) => setState(() => _meal = m ?? _meal),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            Card(
              color: AppColors.seed.withOpacity(0.08),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Logs', style: theme.textTheme.bodyMedium),
                    Text(
                        '${total.kcal.round()} kcal · '
                        'P ${total.protein.round()}  '
                        'C ${total.carbs.round()}  '
                        'F ${total.fat.round()}',
                        style: theme.textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w700)),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 4),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _reuse,
              activeColor: AppColors.seed,
              onChanged: (v) => setState(() => _reuse = v),
              title: const Text('Save to my foods for reuse'),
              subtitle:
                  const Text('Shows up in search & recents next time'),
            ),
            const SizedBox(height: 12),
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

  Widget _macroField(
      TextEditingController c, String label, String suffix, Color color,
      {String? helper}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: TextField(
        controller: c,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        onChanged: (_) => setState(() {}),
        decoration: InputDecoration(
          labelText: label,
          suffixText: suffix,
          helperText: helper,
          prefixIcon: Icon(Icons.circle, color: color, size: 12),
          prefixIconConstraints:
              const BoxConstraints(minWidth: 30, minHeight: 0),
        ),
      ),
    );
  }
}
