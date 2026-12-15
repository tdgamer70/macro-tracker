import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/goals.dart';
import '../../state/goals_provider.dart';
import '../../theme.dart';

class GoalsScreen extends StatefulWidget {
  const GoalsScreen({super.key});

  @override
  State<GoalsScreen> createState() => _GoalsScreenState();
}

class _GoalsScreenState extends State<GoalsScreen> {
  final _kcal = TextEditingController();
  final _protein = TextEditingController();
  final _carbs = TextEditingController();
  final _fat = TextEditingController();
  bool _touched = false;

  @override
  void dispose() {
    _kcal.dispose();
    _protein.dispose();
    _carbs.dispose();
    _fat.dispose();
    super.dispose();
  }

  void _syncFrom(Goals g) {
    void set(TextEditingController c, double v) {
      final s = v.round().toString();
      if (c.text != s) c.text = s;
    }

    set(_kcal, g.kcal);
    set(_protein, g.protein);
    set(_carbs, g.carbs);
    set(_fat, g.fat);
  }

  double _num(TextEditingController c) => double.tryParse(c.text.trim()) ?? 0;

  Future<void> _save() async {
    final goals = Goals(
      kcal: _num(_kcal),
      protein: _num(_protein),
      carbs: _num(_carbs),
      fat: _num(_fat),
    );
    await context.read<GoalsProvider>().save(goals);
    if (!mounted) return;
    setState(() => _touched = false);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Goals saved')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final goals = context.watch<GoalsProvider>().goals;
    // Keep fields in step with stored goals until the user starts editing.
    if (!_touched) _syncFrom(goals);

    final macroKcal = _num(_protein) * 4 + _num(_carbs) * 4 + _num(_fat) * 9;
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Goals')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Daily targets',
              style: theme.textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text(
            'Set these yourself for now. In a later version the app can adapt '
            'them automatically from your weight trend and intake.',
            style: theme.textTheme.bodySmall
                ?.copyWith(color: theme.colorScheme.outline),
          ),
          const SizedBox(height: 20),
          _Field(
              controller: _kcal,
              label: 'Calories',
              suffix: 'kcal',
              color: AppColors.seed,
              onChanged: _onChanged),
          _Field(
              controller: _protein,
              label: 'Protein',
              suffix: 'g',
              color: AppColors.protein,
              onChanged: _onChanged),
          _Field(
              controller: _carbs,
              label: 'Carbs',
              suffix: 'g',
              color: AppColors.carbs,
              onChanged: _onChanged),
          _Field(
              controller: _fat,
              label: 'Fat',
              suffix: 'g',
              color: AppColors.fat,
              onChanged: _onChanged),
          const SizedBox(height: 8),
          Text(
            'Macros add up to ${macroKcal.round()} kcal'
            '${(macroKcal - _num(_kcal)).abs() > 50 ? "  (differs from your calorie target)" : ""}',
            style: theme.textTheme.bodySmall
                ?.copyWith(color: theme.colorScheme.outline),
          ),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: _save,
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
              backgroundColor: AppColors.seed,
            ),
            child: const Text('Save goals'),
          ),
        ],
      ),
    );
  }

  void _onChanged() {
    if (!_touched) setState(() => _touched = true);
  }
}

class _Field extends StatelessWidget {
  const _Field({
    required this.controller,
    required this.label,
    required this.suffix,
    required this.color,
    required this.onChanged,
  });

  final TextEditingController controller;
  final String label;
  final String suffix;
  final Color color;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: TextField(
        controller: controller,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        onChanged: (_) => onChanged(),
        decoration: InputDecoration(
          labelText: label,
          suffixText: suffix,
          prefixIcon: Icon(Icons.circle, color: color, size: 14),
          prefixIconConstraints:
              const BoxConstraints(minWidth: 36, minHeight: 0),
        ),
      ),
    );
  }
}
