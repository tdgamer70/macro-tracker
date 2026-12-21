import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/diary.dart';
import '../../models/draft_item.dart';
import '../../models/food.dart';
import '../../state/calibration_provider.dart';
import '../../state/diary_provider.dart';
import '../../theme.dart';

/// Review & correct an AI draft before it's logged. This is where accuracy is
/// won: portions are editable, they're pre-adjusted to the user's usual amounts
/// (history anchoring), and the biggest hidden variable — cooking fat — is one
/// tap away. Nothing is logged until the user confirms.
class AiReviewScreen extends StatefulWidget {
  const AiReviewScreen({
    super.key,
    required this.items,
    required this.meal,
    required this.sourceLabel,
    this.calibrationFactor = 1.0,
  });

  final List<DraftItem> items;
  final MealType meal;
  final String sourceLabel;

  /// The learned bias correction already applied to these portions (1.0 = none).
  final double calibrationFactor;

  @override
  State<AiReviewScreen> createState() => _AiReviewScreenState();
}

class _AiReviewScreenState extends State<AiReviewScreen> {
  late final List<DraftItem> _items = [...widget.items];
  late MealType _meal = widget.meal;
  bool _saving = false;
  bool _addedFat = false;
  DraftItem? _fatItem;
  int _anchoredCount = 0;

  @override
  void initState() {
    super.initState();
    _applyAnchoring();
  }

  /// Replace the AI's portion guess with the user's own typical amount when we
  /// have history for that food — the single cheapest accuracy win.
  Future<void> _applyAnchoring() async {
    final diary = context.read<DiaryProvider>();
    var changed = 0;
    for (final item in _items) {
      final typical = await diary.typicalGrams(name: item.name);
      if (typical != null && typical > 0 && (typical - item.grams).abs() > 1) {
        item.grams = typical;
        changed++;
      }
    }
    if (mounted && changed > 0) setState(() => _anchoredCount = changed);
  }

  Nutrients get _total =>
      _items.fold(Nutrients.zero, (sum, i) => sum + i.totals);

  void _toggleFat(bool v) {
    setState(() {
      _addedFat = v;
      if (v) {
        _fatItem = DraftItem(
          name: 'Cooking oil/butter',
          grams: 14, // ~1 tbsp
          per100g: const Nutrients(kcal: 884, protein: 0, carbs: 0, fat: 100),
          confidence: 1,
          fromAi: false, // user-added — must not feed the calibration loop
        );
        _items.add(_fatItem!);
      } else if (_fatItem != null) {
        _items.remove(_fatItem);
        _fatItem = null;
      }
    });
  }

  Future<void> _save() async {
    if (_items.isEmpty || _saving) return;
    setState(() => _saving = true);
    final diary = context.read<DiaryProvider>();
    final calibration = context.read<CalibrationProvider>();
    final entries = [
      for (final i in _items) i.toEntry(date: diary.selectedDate, meal: _meal),
    ];
    await diary.addEntries(entries);
    // Teach the calibrator: the AI's raw estimate vs. what was actually logged.
    await calibration.recordConfirmed(_items);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
          content: Text(
              'Logged ${entries.length} item${entries.length == 1 ? '' : 's'} to ${_meal.label}')),
    );
    Navigator.of(context).popUntil((r) => r.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final total = _total;
    final cal = widget.calibrationFactor;
    final calPct = ((cal - 1) * 100).round();

    return Scaffold(
      appBar: AppBar(title: Text('Review ${widget.sourceLabel}')),
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => FocusScope.of(context).unfocus(),
        child: ListView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
          children: [
            Text('Check the portions, then log. Nothing is saved until you tap Add.',
                style: theme.textTheme.bodySmall
                    ?.copyWith(color: theme.colorScheme.outline)),
            if (_anchoredCount > 0) ...[
              const SizedBox(height: 8),
              Row(children: [
                const Icon(Icons.history, size: 14, color: AppColors.seed),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                      'Adjusted $_anchoredCount portion${_anchoredCount == 1 ? '' : 's'} to your usual amount.',
                      style: theme.textTheme.bodySmall
                          ?.copyWith(color: AppColors.seed)),
                ),
              ]),
            ],
            if (cal != 1.0 && calPct != 0) ...[
              const SizedBox(height: 8),
              Row(children: [
                const Icon(Icons.tune, size: 14, color: AppColors.seed),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                      'Pre-adjusted portions ${calPct >= 0 ? '+' : ''}$calPct% to match your past corrections.',
                      style: theme.textTheme.bodySmall
                          ?.copyWith(color: AppColors.seed)),
                ),
              ]),
            ],
            const SizedBox(height: 8),
            if (_items.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: Text('Nothing to log — all items removed.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: theme.colorScheme.outline)),
              ),
            for (final item in _items)
              _DraftRow(
                key: ObjectKey(item),
                item: item,
                onChanged: () => setState(() {}),
                onRemove: () => setState(() {
                  _items.remove(item);
                  if (identical(item, _fatItem)) {
                    _fatItem = null;
                    _addedFat = false;
                  }
                }),
              ),
            const Divider(height: 24),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _addedFat,
              activeColor: AppColors.seed,
              onChanged: _toggleFat,
              title: const Text('Cooked with oil or butter?'),
              subtitle: const Text(
                  'Adds ~1 tbsp — the calories cameras miss most often'),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<MealType>(
              value: _meal,
              decoration: const InputDecoration(labelText: 'Meal'),
              items: [
                for (final m in MealType.values)
                  DropdownMenuItem(value: m, child: Text(m.label)),
              ],
              onChanged: (m) => setState(() => _meal = m ?? _meal),
            ),
            const SizedBox(height: 16),
            Card(
              color: AppColors.seed.withOpacity(0.08),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Total', style: theme.textTheme.bodyMedium),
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
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _items.isEmpty || _saving ? null : _save,
              icon: _saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.check),
              label: Text('Add ${_items.length} to diary'),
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

class _DraftRow extends StatefulWidget {
  const _DraftRow({
    super.key,
    required this.item,
    required this.onChanged,
    required this.onRemove,
  });

  final DraftItem item;
  final VoidCallback onChanged;
  final VoidCallback onRemove;

  @override
  State<_DraftRow> createState() => _DraftRowState();
}

class _DraftRowState extends State<_DraftRow> {
  late final TextEditingController _grams =
      TextEditingController(text: widget.item.grams.round().toString());

  @override
  void didUpdateWidget(covariant _DraftRow old) {
    super.didUpdateWidget(old);
    // Reflect anchoring/other external changes without clobbering live typing.
    final asText = widget.item.grams.round().toString();
    if (_grams.text != asText && !_grams.selection.isValid) {
      _grams.text = asText;
    }
  }

  @override
  void dispose() {
    _grams.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final item = widget.item;
    final t = item.totals;
    final lowConfidence = item.confidence < 0.5;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(item.name,
                          maxLines: 1, overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w600)),
                    ),
                    if (lowConfidence) ...[
                      const SizedBox(width: 4),
                      Icon(Icons.help_outline,
                          size: 14, color: theme.colorScheme.outline),
                    ],
                  ],
                ),
                Text(
                    '${t.kcal.round()} kcal · '
                    'P ${t.protein.round()} C ${t.carbs.round()} F ${t.fat.round()}',
                    style: theme.textTheme.bodySmall
                        ?.copyWith(color: theme.colorScheme.outline)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 72,
            child: TextField(
              controller: _grams,
              textAlign: TextAlign.end,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(
                  suffixText: 'g', isDense: true),
              onChanged: (v) {
                item.grams = double.tryParse(v.trim()) ?? item.grams;
                widget.onChanged();
              },
            ),
          ),
          IconButton(
            tooltip: 'Remove',
            icon: const Icon(Icons.close, size: 20),
            onPressed: widget.onRemove,
          ),
        ],
      ),
    );
  }
}
