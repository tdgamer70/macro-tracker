import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/adaptive.dart';
import '../../models/goals.dart';
import '../../state/goals_provider.dart';
import '../../theme.dart';

class GoalsScreen extends StatefulWidget {
  const GoalsScreen({super.key});

  @override
  State<GoalsScreen> createState() => _GoalsScreenState();
}

class _GoalsScreenState extends State<GoalsScreen> {
  // Manual-mode controllers
  final _kcal = TextEditingController();
  final _protein = TextEditingController();
  final _carbs = TextEditingController();
  final _fat = TextEditingController();
  bool _manualTouched = false;

  // Adaptive-mode local state
  double _goalRate = AdaptiveSettings.defaults.goalRateKgPerWeek;
  double _proteinPerKg = AdaptiveSettings.defaults.proteinPerKg;
  final _seed = TextEditingController();
  bool _adaptiveTouched = false;

  static const _rateOptions = <double>[-0.75, -0.5, -0.25, 0, 0.25, 0.5];
  static const _proteinOptions = <double>[1.4, 1.6, 1.8, 2.0, 2.2];

  @override
  void dispose() {
    _kcal.dispose();
    _protein.dispose();
    _carbs.dispose();
    _fat.dispose();
    _seed.dispose();
    super.dispose();
  }

  void _syncManual(Goals g) {
    void set(TextEditingController c, double v) {
      final s = v.round().toString();
      if (c.text != s) c.text = s;
    }

    set(_kcal, g.kcal);
    set(_protein, g.protein);
    set(_carbs, g.carbs);
    set(_fat, g.fat);
  }

  void _syncAdaptive(AdaptiveSettings a) {
    if (_adaptiveTouched) return;
    _goalRate = _rateOptions.contains(a.goalRateKgPerWeek)
        ? a.goalRateKgPerWeek
        : -0.5;
    _proteinPerKg =
        _proteinOptions.contains(a.proteinPerKg) ? a.proteinPerKg : 1.8;
    final s = a.seedTdee.round().toString();
    if (_seed.text != s) _seed.text = s;
  }

  double _num(TextEditingController c) => double.tryParse(c.text.trim()) ?? 0;

  String _rateLabel(double r) {
    if (r == 0) return 'Maintain weight';
    final verb = r < 0 ? 'Lose' : 'Gain';
    return '$verb ${r.abs()} kg / week';
  }

  @override
  Widget build(BuildContext context) {
    final gp = context.watch<GoalsProvider>();
    if (!_adaptiveTouched) _syncAdaptive(gp.adaptive);
    if (!gp.adaptiveEnabled && !_manualTouched) _syncManual(gp.goals);

    return Scaffold(
      appBar: AppBar(title: const Text('Goals')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: SwitchListTile(
              value: gp.adaptiveEnabled,
              onChanged: (v) {
                _manualTouched = false;
                gp.setEnabled(v);
              },
              activeColor: AppColors.seed,
              title: const Text('Adaptive targets'),
              subtitle: const Text(
                'Auto-adjust calories & macros from your weight trend + intake',
              ),
            ),
          ),
          const SizedBox(height: 12),
          if (gp.adaptiveEnabled) ..._adaptive(gp) else ..._manual(gp),
        ],
      ),
    );
  }

  // ---- Adaptive mode ----
  List<Widget> _adaptive(GoalsProvider gp) {
    final theme = Theme.of(context);
    final result = gp.adaptiveResult;
    final learning = result?.isLearning ?? true;

    return [
      DropdownButtonFormField<double>(
        value: _goalRate,
        decoration: const InputDecoration(labelText: 'Goal'),
        items: [
          for (final r in _rateOptions)
            DropdownMenuItem(value: r, child: Text(_rateLabel(r))),
        ],
        onChanged: (v) => setState(() {
          _adaptiveTouched = true;
          _goalRate = v ?? _goalRate;
        }),
      ),
      const SizedBox(height: 12),
      DropdownButtonFormField<double>(
        value: _proteinPerKg,
        decoration: const InputDecoration(labelText: 'Protein target'),
        items: [
          for (final p in _proteinOptions)
            DropdownMenuItem(value: p, child: Text('$p g / kg bodyweight')),
        ],
        onChanged: (v) => setState(() {
          _adaptiveTouched = true;
          _proteinPerKg = v ?? _proteinPerKg;
        }),
      ),
      const SizedBox(height: 12),
      TextField(
        controller: _seed,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        onChanged: (_) => _adaptiveTouched = true,
        decoration: const InputDecoration(
          labelText: 'Starting calorie estimate',
          suffixText: 'kcal',
          helperText: 'Used until there are ~2–3 weeks of data',
        ),
      ),
      const SizedBox(height: 16),
      FilledButton.icon(
        onPressed: gp.busy
            ? null
            : () {
                final seed = double.tryParse(_seed.text.trim()) ??
                    gp.adaptive.seedTdee;
                _adaptiveTouched = false;
                gp.updateSettings(gp.adaptive.copyWith(
                  goalRateKgPerWeek: _goalRate,
                  proteinPerKg: _proteinPerKg,
                  seedTdee: seed,
                ));
              },
        icon: gp.busy
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2))
            : const Icon(Icons.refresh),
        label: const Text('Apply & recalculate'),
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(48),
          backgroundColor: AppColors.seed,
        ),
      ),
      const SizedBox(height: 20),
      Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Estimated expenditure',
                      style: theme.textTheme.bodyMedium
                          ?.copyWith(color: theme.colorScheme.outline)),
                  Text(
                    result == null
                        ? '—'
                        : '${result.expenditure.round()} kcal/day',
                    style: theme.textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHighest
                      .withOpacity(0.5),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    Icon(learning ? Icons.schedule : Icons.check_circle,
                        size: 18,
                        color: learning
                            ? theme.colorScheme.outline
                            : AppColors.seed),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        learning
                            ? 'Still learning — using your starting estimate. '
                                'Keep logging weight + food for ~2–3 weeks.'
                            : 'Based on ${result!.weightDays} weigh-ins and '
                                '${result.intakeDays} days of food (last 21 days).',
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(height: 24),
              Text('Your targets',
                  style: theme.textTheme.bodySmall
                      ?.copyWith(color: theme.colorScheme.outline)),
              const SizedBox(height: 6),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('${gp.goals.kcal.round()} kcal',
                      style: theme.textTheme.titleLarge
                          ?.copyWith(fontWeight: FontWeight.w700)),
                  Row(children: [
                    _macro('P', gp.goals.protein, AppColors.protein),
                    const SizedBox(width: 12),
                    _macro('C', gp.goals.carbs, AppColors.carbs),
                    const SizedBox(width: 12),
                    _macro('F', gp.goals.fat, AppColors.fat),
                  ]),
                ],
              ),
            ],
          ),
        ),
      ),
    ];
  }

  Widget _macro(String label, double grams, Color color) {
    return Row(
      children: [
        Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        const SizedBox(width: 4),
        Text('${grams.round()}$label',
            style: const TextStyle(fontWeight: FontWeight.w600)),
      ],
    );
  }

  // ---- Manual mode ----
  List<Widget> _manual(GoalsProvider gp) {
    final theme = Theme.of(context);
    final macroKcal =
        _num(_protein) * 4 + _num(_carbs) * 4 + _num(_fat) * 9;

    return [
      Text('Daily targets',
          style: theme.textTheme.titleMedium
              ?.copyWith(fontWeight: FontWeight.w700)),
      const SizedBox(height: 12),
      _field(_kcal, 'Calories', 'kcal', AppColors.seed),
      _field(_protein, 'Protein', 'g', AppColors.protein),
      _field(_carbs, 'Carbs', 'g', AppColors.carbs),
      _field(_fat, 'Fat', 'g', AppColors.fat),
      const SizedBox(height: 8),
      Text('Macros add up to ${macroKcal.round()} kcal',
          style: theme.textTheme.bodySmall
              ?.copyWith(color: theme.colorScheme.outline)),
      const SizedBox(height: 24),
      FilledButton(
        onPressed: () async {
          await gp.saveManual(Goals(
            kcal: _num(_kcal),
            protein: _num(_protein),
            carbs: _num(_carbs),
            fat: _num(_fat),
          ));
          if (!mounted) return;
          setState(() => _manualTouched = false);
          ScaffoldMessenger.of(context)
              .showSnackBar(const SnackBar(content: Text('Goals saved')));
        },
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(48),
          backgroundColor: AppColors.seed,
        ),
        child: const Text('Save goals'),
      ),
    ];
  }

  Widget _field(
      TextEditingController c, String label, String suffix, Color color) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: TextField(
        controller: c,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        onChanged: (_) {
          if (!_manualTouched) setState(() => _manualTouched = true);
        },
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
