import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/food_repository.dart';
import '../../models/food.dart';
import '../../theme.dart';

/// Barcode lookup.
///
/// Live camera scanning (mobile_scanner / ML Kit) is disabled in this build
/// because MLKit has no arm64 iOS-simulator slice. This screen lets you enter a
/// barcode number and resolves it via Open Food Facts — which works everywhere,
/// including the simulator. To restore the camera scanner for physical-device
/// testing, see PLATFORM_SETUP.md ("Re-enable camera barcode scanning").
class BarcodeScanScreen extends StatefulWidget {
  const BarcodeScanScreen({super.key});

  @override
  State<BarcodeScanScreen> createState() => _BarcodeScanScreenState();
}

class _BarcodeScanScreenState extends State<BarcodeScanScreen> {
  final _controller = TextEditingController();
  bool _looking = false;
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _lookup() async {
    final code = _controller.text.trim();
    if (code.isEmpty || _looking) return;
    setState(() {
      _looking = true;
      _error = null;
    });
    try {
      final food = await context.read<FoodRepository>().lookupBarcode(code);
      if (!mounted) return;
      if (food == null) {
        setState(() {
          _looking = false;
          _error = 'No product found for "$code"';
        });
        return;
      }
      Navigator.of(context).pop(food);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _looking = false;
        _error = 'Lookup failed. Check your connection and try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Barcode')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Icon(Icons.info_outline,
                      color: theme.colorScheme.outline, size: 20),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Live camera scanning runs on a physical iPhone. Here you '
                      'can type a barcode number to test the Open Food Facts '
                      'lookup.',
                      style: theme.textTheme.bodySmall
                          ?.copyWith(color: theme.colorScheme.outline),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _controller,
            autofocus: true,
            keyboardType: TextInputType.number,
            textInputAction: TextInputAction.search,
            onSubmitted: (_) => _lookup(),
            decoration: const InputDecoration(
              labelText: 'Barcode number',
              hintText: 'e.g. 3017620422003',
              prefixIcon: Icon(Icons.qr_code_2),
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(_error!, style: const TextStyle(color: AppColors.fat)),
          ],
          const SizedBox(height: 20),
          FilledButton.icon(
            onPressed: _looking ? null : _lookup,
            icon: _looking
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.search),
            label: const Text('Look up'),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
              backgroundColor: AppColors.seed,
            ),
          ),
        ],
      ),
    );
  }
}
