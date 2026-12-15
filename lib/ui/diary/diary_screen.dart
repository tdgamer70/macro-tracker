import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/diary.dart';
import '../../state/diary_provider.dart';
import '../../state/goals_provider.dart';
import '../../theme.dart';
import '../search/food_search_screen.dart';
import '../widgets/macro_summary.dart';

class DiaryScreen extends StatelessWidget {
  const DiaryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final diary = context.watch<DiaryProvider>();
    final goals = context.watch<GoalsProvider>().goals;

    return Scaffold(
      appBar: AppBar(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              icon: const Icon(Icons.chevron_left),
              onPressed: () => diary.shiftDay(-1),
            ),
            Text(diary.selectedDateLabel),
            IconButton(
              icon: const Icon(Icons.chevron_right),
              onPressed: diary.isToday ? null : () => diary.shiftDay(1),
            ),
          ],
        ),
        actions: [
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
          MacroSummaryCard(totals: diary.totals, goals: goals),
          const SizedBox(height: 8),
          for (final meal in MealType.values)
            _MealSection(meal: meal, diary: diary),
        ],
      ),
    );
  }
}

class _MealSection extends StatelessWidget {
  const _MealSection({required this.meal, required this.diary});

  final MealType meal;
  final DiaryProvider diary;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final entries = diary.entriesFor(meal);
    final kcal =
        entries.fold<double>(0, (s, e) => s + e.totals.kcal).round();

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
                Text('$kcal kcal',
                    style: theme.textTheme.bodyMedium
                        ?.copyWith(color: theme.colorScheme.outline)),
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
                      title: Text(e.name, maxLines: 1,
                          overflow: TextOverflow.ellipsis),
                      subtitle: Text(
                          '${e.grams.round()} g'
                          '${e.brand != null ? ' · ${e.brand}' : ''}'),
                      trailing: Text('${e.totals.kcal.round()} kcal'),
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
              ],
            ),
          ),
        ],
      ),
    );
  }
}
