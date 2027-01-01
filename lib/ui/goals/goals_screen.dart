import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/adaptive.dart';
import '../../models/goals.dart';
import '../../models/tracking_mode.dart';
import '../../models/units.dart';
import '../../state/goals_provider.dart';
import '../../state/settings_provider.dart';
import '../../theme.dart';
import '../profile/profile_bar.dart';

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

  // Adaptive-mode local state (held in the user's display unit)
  double _goalRate = -0.5; // weight change per week, display unit
  double _proteinPer = 1.8; // protein g per unit of bodyweight, display unit
  final _seed = TextEditingController();
  bool _adaptiveTouched = false;
  WeightUnit? _lastUnit;

  // Presets per unit. Rate = weight change / week; protein = g / unit bodyweight.
  static const _rateKg = <double>[-0.75, -0.5, -0.25, 0, 0.25, 0.5];
  static const _rateLb = <double>[-2.0, -1.5, -1.0, -0.5, 0, 0.5, 1.0];
  static const _proteinKg = <double>[1.4, 1.6, 1.8, 2.0, 2.2];
  static const _proteinLb = <double>[0.6, 0.7, 0.8, 0.9, 1.0];

  List<double> _rateOptions(WeightUnit u) =>
      u == WeightUnit.kg ? _rateKg : _rateLb;
  List<double> _proteinOptions(WeightUnit u) =>
      u == WeightUnit.kg ? _proteinKg : _proteinLb;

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

  void _syncAdaptive(AdaptiveSettings a, WeightUnit unit) {
    if (_adaptiveTouched) return;
    _goalRate =
        _nearest(unit.fromKg(a.goalRateKgPerWeek), _rateOptions(unit));
    _proteinPer = _nearest(
        unit.perBodyweightFromKg(a.proteinPerKg), _proteinOptions(unit));
    final s = a.seedTdee.round().toString();
    if (_seed.text != s) _seed.text = s;
  }

  static double _nearest(double v, List<double> options) {
    var best = options.first;
    var bestDist = (v - best).abs();
    for (final o in options) {
      final d = (v - o).abs();
      if (d < bestDist) {
        bestDist = d;
        best = o;
      }
    }
    return best;
  }

  double _num(TextEditingController c) => double.tryParse(c.text.trim()) ?? 0;

  /// Trim trailing zeros: 0.50 -> "0.5", 1.00 -> "1", 0.75 -> "0.75".
  static String _n(double v) =>
      v.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '');

  String _rateLabel(double r, WeightUnit unit) {
    if (r == 0) return 'Maintain weight';
    final verb = r < 0 ? 'Lose' : 'Gain';
    return '$verb ${_n(r.abs())} ${unit.label} / week';
  }

  @override
  Widget build(BuildContext context) {
    final gp = context.watch<GoalsProvider>();
    final settings = context.watch<SettingsProvider>();
    final unit = settings.weightUnit;

    // Re-express adaptive inputs when the unit changes (toggled on Weight tab).
    if (_lastUnit != unit) {
      _lastUnit = unit;
      _adaptiveTouched = false;
    }
    if (!_adaptiveTouched) _syncAdaptive(gp.adaptive, unit);
    if (!gp.adaptiveEnabled && !_manualTouched) _syncManual(gp.goals);

    return Scaffold(
      appBar: AppBar(
        leading: const AddProfileButton(),
        bottom: const ProfileTab(),
        title: const Text('Goals'),
      ),
      // Tapping empty space or dragging the list dismisses the number keyboard,
      // so the bottom nav bar is never left covered.
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => FocusScope.of(context).unfocus(),
        child: ListView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          children: [
            _modeCard(settings),
            const SizedBox(height: 12),
            Card(
              child: SwitchListTile(
                value: gp.adaptiveEnabled,
                onChanged: (v) {
                  FocusScope.of(context).unfocus();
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
            if (gp.adaptiveEnabled)
              ..._adaptive(gp, unit)
            else
              ..._manual(gp),
          ],
        ),
      ),
    );
  }

  // ---- Display mode (Phase 4) ----
  Widget _modeCard(SettingsProvider settings) {
    final theme = Theme.of(context);
    final mode = settings.trackingMode;
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Display mode',
                style: theme.textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700)),
            DropdownButton<TrackingMode>(
              value: mode,
              isExpanded: true,
              underline: const SizedBox.shrink(),
              onChanged: (m) =>
                  context.read<SettingsProvider>().setTrackingMode(m ?? mode),
              items: [
                for (final m in TrackingMode.values)
                  DropdownMenuItem(value: m, child: Text(m.label)),
              ],
            ),
            Text(mode.description,
                style: theme.textTheme.bodySmall
                    ?.copyWith(color: theme.colorScheme.outline)),
          ],
        ),
      ),
    );
  }

  // ---- Adaptive mode ----
  List<Widget> _adaptive(GoalsProvider gp, WeightUnit unit) {
    final theme = Theme.of(context);
    final result = gp.adaptiveResult;
    final learning = result?.isLearning ?? true;

    return [
      DropdownButtonFormField<double>(
        value: _goalRate,
        decoration: const InputDecoration(labelText: 'Goal'),
        items: [
          for (final r in _rateOptions(unit))
            DropdownMenuItem(value: r, child: Text(_rateLabel(r, unit))),
        ],
        onChanged: (v) => setState(() {
          _adaptiveTouched = true;
          _goalRate = v ?? _goalRate;
        }),
      ),
      const SizedBox(height: 12),
      DropdownButtonFormField<double>(
        value: _proteinPer,
        decoration: const InputDecoration(labelText: 'Protein target'),
        items: [
          for (final p in _proteinOptions(unit))
            DropdownMenuItem(
                value: p, child: Text('${_n(p)} g / ${unit.label} bodyweight')),
        ],
        onChanged: (v) => setState(() {
          _adaptiveTouched = true;
          _proteinPer = v ?? _proteinPer;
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
                FocusScope.of(context).unfocus();
                gp.updateSettings(gp.adaptive.copyWith(
                  goalRateKgPerWeek: unit.toKg(_goalRate),
                  proteinPerKg: unit.perBodyweightToKg(_proteinPer),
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
          FocusScope.of(context).unfocus();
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
      const SizedBox(height: 8),
      Text('Tip: tap anywhere or swipe down to close the keyboard.',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodySmall
              ?.copyWith(color: theme.colorScheme.outline)),
    ];
  }

  Widget _field(
      TextEditingController c, String label, String suffix, Color color) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: TextField(
        controller: c,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        textInputAction: TextInputAction.done,
        onSubmitted: (_) => FocusScope.of(context).unfocus(),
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
