import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../state/settings_provider.dart';
import '../../theme.dart';

/// The paid tier. Everything that costs real money to run lives here; the core
/// tracker (adaptive targets, barcode, manual + recipe logging) stays free.
///
/// Billing is stubbed as a local unlock for now — the real in-app purchase
/// (StoreKit / Play Billing, with a lifetime option) plugs into [_unlock].
class PaywallScreen extends StatelessWidget {
  const PaywallScreen({super.key});

  Future<void> _unlock(BuildContext context) async {
    // TODO(billing): replace with a real IAP purchase + receipt validation.
    await context.read<SettingsProvider>().setPremiumUnlocked(true);
    if (context.mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Go Premium')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const SizedBox(height: 8),
          Icon(Icons.auto_awesome, size: 48, color: AppColors.seed),
          const SizedBox(height: 12),
          Text('Snap it. Log it.',
              textAlign: TextAlign.center,
              style: theme.textTheme.headlineSmall
                  ?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          Text(
            'Premium adds the features with real running cost. The core tracker '
            'stays free forever.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium
                ?.copyWith(color: theme.colorScheme.outline),
          ),
          const SizedBox(height: 24),
          _Feature(Icons.photo_camera, 'AI photo logging',
              'Snap a plate — get an editable macro breakdown.'),
          _Feature(Icons.keyboard_voice_outlined, 'Natural-language logging',
              'Type "2 eggs and toast" and it fills the macros in.'),
          _Feature(Icons.cloud_sync_outlined, 'Cloud sync & backup',
              'Your log on every device (coming soon).'),
          const SizedBox(height: 8),
          Card(
            color: AppColors.seed.withOpacity(0.08),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  Text('Lifetime unlock',
                      style: theme.textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  Text('One payment. No subscription.',
                      style: theme.textTheme.bodySmall
                          ?.copyWith(color: theme.colorScheme.outline)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: () => _unlock(context),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(50),
              backgroundColor: AppColors.seed,
            ),
            child: const Text('Unlock (dev build)'),
          ),
          const SizedBox(height: 8),
          Text(
            'Dev build: unlocks locally for testing. Real in-app purchase is not '
            'wired yet.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall
                ?.copyWith(color: theme.colorScheme.outline),
          ),
        ],
      ),
    );
  }
}

class _Feature extends StatelessWidget {
  const _Feature(this.icon, this.title, this.body);
  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: AppColors.seed),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: theme.textTheme.titleSmall
                        ?.copyWith(fontWeight: FontWeight.w700)),
                Text(body,
                    style: theme.textTheme.bodySmall
                        ?.copyWith(color: theme.colorScheme.outline)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
