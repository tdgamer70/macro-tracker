import 'package:flutter/material.dart';

import '../../models/food.dart';
import '../../models/goals.dart';
import '../../theme.dart';

/// A day's calories + macros against goals. Reused on the diary header.
class MacroSummaryCard extends StatelessWidget {
  const MacroSummaryCard({
    super.key,
    required this.totals,
    required this.goals,
  });

  final Nutrients totals;
  final Goals goals;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final consumed = totals.kcal.round();
    final goal = goals.kcal.round();
    final remaining = goal - consumed;
    final progress = goal <= 0 ? 0.0 : (consumed / goal).clamp(0.0, 1.0);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text('$consumed',
                    style: theme.textTheme.headlineMedium
                        ?.copyWith(fontWeight: FontWeight.w700)),
                Padding(
                  padding: const EdgeInsets.only(bottom: 4, left: 4),
                  child: Text('/ $goal kcal',
                      style: theme.textTheme.titleMedium
                          ?.copyWith(color: theme.colorScheme.outline)),
                ),
                const Spacer(),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      remaining >= 0 ? '$remaining' : '${-remaining}',
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: remaining >= 0
                            ? AppColors.seed
                            : AppColors.fat,
                      ),
                    ),
                    Text(remaining >= 0 ? 'remaining' : 'over',
                        style: theme.textTheme.bodySmall
                            ?.copyWith(color: theme.colorScheme.outline)),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 8,
                backgroundColor: theme.colorScheme.surfaceContainerHighest,
                color: remaining >= 0 ? AppColors.seed : AppColors.fat,
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                _MacroBar(
                    label: 'Protein',
                    color: AppColors.protein,
                    value: totals.protein,
                    goal: goals.protein),
                const SizedBox(width: 12),
                _MacroBar(
                    label: 'Carbs',
                    color: AppColors.carbs,
                    value: totals.carbs,
                    goal: goals.carbs),
                const SizedBox(width: 12),
                _MacroBar(
                    label: 'Fat',
                    color: AppColors.fat,
                    value: totals.fat,
                    goal: goals.fat),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _MacroBar extends StatelessWidget {
  const _MacroBar({
    required this.label,
    required this.color,
    required this.value,
    required this.goal,
  });

  final String label;
  final Color color;
  final double value;
  final double goal;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final progress = goal <= 0 ? 0.0 : (value / goal).clamp(0.0, 1.0);
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: theme.textTheme.bodySmall
                  ?.copyWith(color: theme.colorScheme.outline)),
          const SizedBox(height: 4),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 6,
              backgroundColor: color.withOpacity(0.18),
              color: color,
            ),
          ),
          const SizedBox(height: 4),
          Text('${value.round()} / ${goal.round()} g',
              style: theme.textTheme.bodySmall
                  ?.copyWith(fontWeight: FontWeight.w600),
              maxLines: 1,
              overflow: TextOverflow.ellipsis),
        ],
      ),
    );
  }
}
