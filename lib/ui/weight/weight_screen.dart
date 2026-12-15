import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/weight_entry.dart';
import '../../services/health_service.dart';
import '../../state/weight_provider.dart';
import '../../theme.dart';
import '../../util/dates.dart';

class WeightScreen extends StatelessWidget {
  const WeightScreen({super.key});

  Future<void> _addWeight(BuildContext context) async {
    final provider = context.read<WeightProvider>();
    final kg = await showDialog<double>(
      context: context,
      builder: (_) => _WeightDialog(initial: provider.latest?.kg),
    );
    if (kg != null && kg > 0) {
      await provider.upsert(
        WeightEntry(date: dayKey(DateTime.now()), kg: kg),
      );
    }
  }

  Future<void> _syncHealth(BuildContext context) async {
    final health = context.read<HealthService>();
    final messenger = ScaffoldMessenger.of(context);
    final available = await health.isAvailable();
    if (!available) {
      messenger.showSnackBar(const SnackBar(
        content: Text(
            'Health sync isn\'t enabled in this build yet (see PLATFORM_SETUP.md)'),
      ));
      return;
    }
    final kg = await health.latestWeightKg();
    if (kg != null && context.mounted) {
      await context.read<WeightProvider>().upsert(
            WeightEntry(date: dayKey(DateTime.now()), kg: kg),
          );
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<WeightProvider>();
    final theme = Theme.of(context);
    final entries = provider.entries;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Weight'),
        actions: [
          IconButton(
            tooltip: 'Sync from Health',
            icon: const Icon(Icons.sync),
            onPressed: () => _syncHealth(context),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _addWeight(context),
        backgroundColor: AppColors.seed,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('Log weight'),
      ),
      body: entries.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Text(
                  'No weigh-ins yet.\nTap "Log weight" to add your first.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: theme.colorScheme.outline),
                ),
              ),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
              children: [
                if (provider.latest != null)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Latest',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                      color: theme.colorScheme.outline)),
                              Text(
                                '${provider.latest!.kg.toStringAsFixed(1)} kg',
                                style: theme.textTheme.headlineSmall
                                    ?.copyWith(fontWeight: FontWeight.w700),
                              ),
                            ],
                          ),
                          const Spacer(),
                          Text(
                            '${provider.latest!.lb.toStringAsFixed(1)} lb',
                            style: theme.textTheme.titleMedium?.copyWith(
                                color: theme.colorScheme.outline),
                          ),
                        ],
                      ),
                    ),
                  ),
                const SizedBox(height: 8),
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
                    onDismissed: (_) => provider.delete(e.id!),
                    child: ListTile(
                      title: Text('${e.kg.toStringAsFixed(1)} kg'),
                      subtitle: Text(prettyDay(e.date)),
                      trailing: Text('${e.lb.toStringAsFixed(1)} lb',
                          style: TextStyle(color: theme.colorScheme.outline)),
                    ),
                  ),
              ],
            ),
    );
  }
}

class _WeightDialog extends StatefulWidget {
  const _WeightDialog({this.initial});
  final double? initial;

  @override
  State<_WeightDialog> createState() => _WeightDialogState();
}

class _WeightDialogState extends State<_WeightDialog> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initial?.toStringAsFixed(1) ?? '',
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text("Today's weight"),
      content: TextField(
        controller: _controller,
        autofocus: true,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: const InputDecoration(suffixText: 'kg'),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(
              context, double.tryParse(_controller.text.trim())),
          child: const Text('Save'),
        ),
      ],
    );
  }
}
