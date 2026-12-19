import 'package:flutter/material.dart';

import '../../models/food.dart';
import '../../models/goals.dart';
import '../../models/tracking_mode.dart';
import '../../theme.dart';

/// A day's calories + macros against goals, rendered per [TrackingMode]:
/// - standard: calories headline + remaining/over.
/// - protein / glp1: protein is the headline; GLP-1 adds a gentle eat-enough nudge.
/// - gentle: numbers hidden, no over-budget framing — just soft progress.
class MacroSummaryCard extends StatelessWidget {
  const MacroSummaryCard({
    super.key,
    required this.totals,
    required this.goals,
    this.mode = TrackingMode.standard,
    this.isToday = true,
  });

  final Nutrients totals;
  final Goals goals;
  final TrackingMode mode;
  final bool isToday;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final gentle = mode.hideNumbers;
    final consumed = totals.kcal.round();
    final goal = goals.kcal.round();
    final remaining = goal - consumed;
    final over = remaining < 0;
    final progress = goal <= 0 ? 0.0 : (consumed / goal).clamp(0.0, 1.0);
    // Never show "over" red framing in gentle mode.
    final barColor = (!gentle && over) ? AppColors.fat : AppColors.seed;

    final showNudge = mode.encourageIntake &&
        isToday &&
        goal > 0 &&
        consumed < goal * 0.6;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _header(theme, gentle, over, remaining, consumed, goal),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 8,
                backgroundColor: theme.colorScheme.surfaceContainerHighest,
                color: barColor,
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                _MacroBar(
                    label: 'Protein',
                    color: AppColors.protein,
                    value: totals.protein,
                    goal: goals.protein,
                    showNumbers: !gentle,
                    emphasized: mode.emphasizeProtein),
                const SizedBox(width: 12),
                _MacroBar(
                    label: 'Carbs',
                    color: AppColors.carbs,
                    value: totals.carbs,
                    goal: goals.carbs,
                    showNumbers: !gentle),
                const SizedBox(width: 12),
                _MacroBar(
                    label: 'Fat',
                    color: AppColors.fat,
                    value: totals.fat,
                    goal: goals.fat,
                    showNumbers: !gentle),
              ],
            ),
            if (showNudge) ...[
              const SizedBox(height: 14),
              _Nudge(
                text: 'You\'re well under your target so far — a protein-rich '
                    'snack can help you meet your needs today.',
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _header(ThemeData theme, bool gentle, bool over, int remaining,
      int consumed, int goal) {
    if (gentle) {
      return Text("Today's intake",
          style:
              theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700));
    }
    if (mode.emphasizeProtein) {
      final p = totals.protein.round();
      final pGoal = goals.protein.round();
      return Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text('$p',
              style: theme.textTheme.headlineMedium
                  ?.copyWith(fontWeight: FontWeight.w700)),
          Padding(
            padding: const EdgeInsets.only(bottom: 4, left: 4),
            child: Text('/ $pGoal g protein',
                style: theme.textTheme.titleMedium
                    ?.copyWith(color: theme.colorScheme.outline)),
          ),
          const Spacer(),
          Text('$consumed / $goal kcal',
              style: theme.textTheme.bodyMedium
                  ?.copyWith(color: theme.colorScheme.outline)),
        ],
      );
    }
    // standard
    return Row(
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
            Text(over ? '${-remaining}' : '$remaining',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: over ? AppColors.fat : AppColors.seed,
                )),
            Text(over ? 'over' : 'remaining',
                style: theme.textTheme.bodySmall
                    ?.copyWith(color: theme.colorScheme.outline)),
          ],
        ),
      ],
    );
  }
}

class _Nudge extends StatelessWidget {
  const _Nudge({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.protein.withOpacity(0.10),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          const Icon(Icons.favorite_border,
              size: 18, color: AppColors.protein),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: theme.textTheme.bodySmall)),
        ],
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
    this.showNumbers = true,
    this.emphasized = false,
  });

  final String label;
  final Color color;
  final double value;
  final double goal;
  final bool showNumbers;
  final bool emphasized;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final progress = goal <= 0 ? 0.0 : (value / goal).clamp(0.0, 1.0);
    final met = goal > 0 && value >= goal;
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(label,
                  style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.outline,
                      fontWeight:
                          emphasized ? FontWeight.w700 : FontWeight.normal)),
              if (met) ...[
                const SizedBox(width: 3),
                Icon(Icons.check_circle, size: 12, color: color),
              ],
            ],
          ),
          const SizedBox(height: 4),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: emphasized ? 9 : 6,
              backgroundColor: color.withOpacity(0.18),
              color: color,
            ),
          ),
          const SizedBox(height: 4),
          if (showNumbers)
            Text('${value.round()} / ${goal.round()} g',
                style: theme.textTheme.bodySmall
                    ?.copyWith(fontWeight: FontWeight.w600),
                maxLines: 1,
                overflow: TextOverflow.ellipsis)
          else
            Text(met ? 'on track' : '—',
                style: theme.textTheme.bodySmall
                    ?.copyWith(color: theme.colorScheme.outline)),
        ],
      ),
    );
  }
}
