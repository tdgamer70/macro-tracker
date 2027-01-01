import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/collections.dart';
import '../../models/diary.dart';
import '../../state/diary_provider.dart';
import '../../state/goals_provider.dart';
import '../../state/meal_provider.dart';
import '../../state/settings_provider.dart';
import '../../theme.dart';
import '../ai/ai_log.dart';
import '../search/food_search_screen.dart';
import '../profile/profile_bar.dart';
import '../widgets/macro_summary.dart';

class DiaryScreen extends StatelessWidget {
  const DiaryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final diary = context.watch<DiaryProvider>();
    final goals = context.watch<GoalsProvider>().goals;
    final mode = context.watch<SettingsProvider>().trackingMode;
    final gentle = mode.hideNumbers;

    return Scaffold(
      appBar: AppBar(
        leading: const AddProfileButton(),
        bottom: const ProfileTab(),
        titleSpacing: 0,
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              icon: const Icon(Icons.chevron_left),
              onPressed: () => diary.shiftDay(-1),
            ),
            Flexible(
              child: Text(diary.selectedDateLabel,
                  overflow: TextOverflow.ellipsis),
            ),
            IconButton(
              icon: const Icon(Icons.chevron_right),
              onPressed: diary.isToday ? null : () => diary.shiftDay(1),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'AI log (photo / describe)',
            icon: const Icon(Icons.auto_awesome),
            onPressed: () => startAiLog(context),
          ),
          PopupMenuButton<String>(
            onSelected: (v) async {
              if (v == 'relog') {
                final n = await diary.reLogPreviousDay();
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                        content: Text(n == 0
                            ? 'Nothing logged the day before'
                            : 'Copied $n item${n == 1 ? '' : 's'} from the day before')),
                  );
                }
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(
                  value: 'relog', child: Text('Re-log the day before')),
            ],
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
        children: [
          MacroSummaryCard(
              totals: diary.totals,
              goals: goals,
              mode: mode,
              isToday: diary.isToday),
          const SizedBox(height: 8),
          for (final meal in MealType.values)
            _MealSection(meal: meal, diary: diary, gentle: gentle),
        ],
      ),
    );
  }
}

class _MealSection extends StatelessWidget {
  const _MealSection({
    required this.meal,
    required this.diary,
    required this.gentle,
  });

  final MealType meal;
  final DiaryProvider diary;
  final bool gentle;

  Future<void> _saveAsMeal(BuildContext context, List<FoodEntry> entries) async {
    final name = await _promptName(context, '${meal.label} meal');
    if (name == null || name.trim().isEmpty) return;
    await context.read<MealProvider>().createFromEntries(name.trim(), entries);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Saved "$name" — add it from any meal')),
      );
    }
  }

  Future<void> _addSavedMeal(BuildContext context) async {
    final meals = context.read<MealProvider>().meals;
    if (meals.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text(
                'No saved meals yet. Log a meal, then "Save as a meal".')),
      );
      return;
    }
    final chosen = await showModalBottomSheet<SavedMeal>(
      context: context,
      builder: (_) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: Text('Saved meals',
                  style: TextStyle(fontWeight: FontWeight.w700)),
            ),
            for (final m in meals)
              ListTile(
                leading: const Icon(Icons.bookmark_border),
                title: Text(m.name),
                subtitle: Text(
                    '${m.items.length} item${m.items.length == 1 ? '' : 's'} · '
                    '${m.totals.kcal.round()} kcal'),
                onTap: () => Navigator.pop(context, m),
              ),
          ],
        ),
      ),
    );
    if (chosen != null && context.mounted) {
      await diary.addSavedMeal(chosen, meal);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Added "${chosen.name}" to ${meal.label}')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final entries = diary.entriesFor(meal);
    final kcal = entries.fold<double>(0, (s, e) => s + e.totals.kcal).round();

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 4, 4, 4),
            child: Row(
              children: [
                Text(meal.label,
                    style: theme.textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w700)),
                const Spacer(),
                if (!gentle)
                  Text('$kcal kcal',
                      style: theme.textTheme.bodyMedium
                          ?.copyWith(color: theme.colorScheme.outline)),
                if (entries.isNotEmpty)
                  IconButton(
                    tooltip: 'Save as a meal',
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.bookmark_add_outlined, size: 20),
                    onPressed: () => _saveAsMeal(context, entries),
                  ),
              ],
            ),
          ),
          Card(
            child: Column(
              children: [
                for (final e in entries)
                  Dismissible(
                    key: ValueKey(e.id),
                    direction: DismissDirection.endToStart,
                    background: Container(
                      color: AppColors.fat,
                      alignment: Alignment.centerRight,
                      padding: const EdgeInsets.only(right: 20),
                      child: const Icon(Icons.delete, color: Colors.white),
                    ),
                    onDismissed: (_) => diary.deleteEntry(e.id!),
                    child: ListTile(
                      dense: true,
                      title: Text(e.name,
                          maxLines: 1, overflow: TextOverflow.ellipsis),
                      subtitle: Text(
                          '${e.servingLabel ?? '${e.grams.round()} g'}'
                          '${e.brand != null ? ' · ${e.brand}' : ''}'),
                      trailing: gentle
                          ? null
                          : Text('${e.totals.kcal.round()} kcal'),
                    ),
                  ),
                ListTile(
                  dense: true,
                  leading: const Icon(Icons.add, color: AppColors.seed),
                  title: const Text('Add food',
                      style: TextStyle(color: AppColors.seed)),
                  onTap: () {
                    Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => FoodSearchScreen(meal: meal),
                    ));
                  },
                ),
                ListTile(
                  dense: true,
                  leading: const Icon(Icons.bookmark_border,
                      color: AppColors.seed),
                  title: const Text('Add a saved meal',
                      style: TextStyle(color: AppColors.seed)),
                  onTap: () => _addSavedMeal(context),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

Future<String?> _promptName(BuildContext context, String hint) {
  final controller = TextEditingController();
  return showDialog<String>(
    context: context,
    builder: (_) => AlertDialog(
      title: const Text('Save as a meal'),
      content: TextField(
        controller: controller,
        autofocus: true,
        textCapitalization: TextCapitalization.sentences,
        decoration: InputDecoration(labelText: 'Name', hintText: hint),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel')),
        FilledButton(
          onPressed: () => Navigator.pop(context, controller.text),
          child: const Text('Save'),
        ),
      ],
    ),
  );
}
