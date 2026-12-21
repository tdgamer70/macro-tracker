import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../models/diary.dart';
import '../../models/draft_item.dart';
import '../../services/ai_recognizer.dart';
import '../../state/settings_provider.dart';
import '../../theme.dart';
import '../premium/paywall_screen.dart';
import '../search/manual_entry_screen.dart';
import 'ai_review_screen.dart';

/// A sensible default meal for "now", so AI logging lands in the right slot.
MealType defaultMealForNow([DateTime? now]) {
  final h = (now ?? DateTime.now()).hour;
  if (h < 11) return MealType.breakfast;
  if (h < 16) return MealType.lunch;
  if (h < 21) return MealType.dinner;
  return MealType.snack;
}

/// Entry point for AI logging: gate on premium, offer photo / text, then review.
Future<void> startAiLog(BuildContext context) async {
  final settings = context.read<SettingsProvider>();
  if (!settings.premiumUnlocked) {
    await Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const PaywallScreen()));
    if (!context.mounted || !context.read<SettingsProvider>().premiumUnlocked) {
      return;
    }
  }

  final choice = await showModalBottomSheet<_Choice>(
    context: context,
    isScrollControlled: true,
    builder: (_) => const _AiLogSheet(),
  );
  if (choice == null || !context.mounted) return;

  final meal = defaultMealForNow();
  final recognizer = context.read<AiFoodRecognizer>();

  if (choice.mode == _Mode.text) {
    await _run(context, meal, 'text log',
        () => recognizer.fromText(choice.text!), choice.text);
    return;
  }

  final source =
      choice.mode == _Mode.camera ? ImageSource.camera : ImageSource.gallery;
  XFile? file;
  try {
    file = await ImagePicker()
        .pickImage(source: source, imageQuality: 70, maxWidth: 1280);
  } catch (_) {
    if (context.mounted) _snack(context, 'Could not open the camera or photos.');
    return;
  }
  if (file == null || !context.mounted) return;
  final bytes = await file.readAsBytes();
  if (!context.mounted) return;
  await _run(context, meal, 'photo', () => recognizer.fromImage(bytes), null);
}

Future<void> _run(
  BuildContext context,
  MealType meal,
  String label,
  Future<List<DraftItem>> Function() job,
  String? prefill,
) async {
  showDialog(
    context: context,
    barrierDismissible: false,
    builder: (_) => const Center(child: CircularProgressIndicator()),
  );
  List<DraftItem> items;
  try {
    items = await job();
  } catch (_) {
    if (context.mounted) Navigator.of(context).pop(); // close loader
    if (context.mounted) {
      _offerManual(context, meal, prefill, "Couldn't analyze that.");
    }
    return;
  }
  if (context.mounted) Navigator.of(context).pop(); // close loader
  if (!context.mounted) return;

  if (items.isEmpty) {
    _offerManual(context, meal, prefill, 'Nothing recognized.');
    return;
  }
  Navigator.of(context).push(MaterialPageRoute(
    builder: (_) =>
        AiReviewScreen(items: items, meal: meal, sourceLabel: label),
  ));
}

void _offerManual(
    BuildContext context, MealType meal, String? prefill, String msg) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text('$msg You can add it manually.'),
      action: SnackBarAction(
        label: 'Add',
        onPressed: () => Navigator.of(context).push(MaterialPageRoute(
          builder: (_) =>
              ManualEntryScreen(meal: meal, prefillName: prefill),
        )),
      ),
    ),
  );
}

void _snack(BuildContext context, String text) =>
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

enum _Mode { text, camera, gallery }

class _Choice {
  final _Mode mode;
  final String? text;
  const _Choice(this.mode, [this.text]);
}

class _AiLogSheet extends StatefulWidget {
  const _AiLogSheet();

  @override
  State<_AiLogSheet> createState() => _AiLogSheetState();
}

class _AiLogSheetState extends State<_AiLogSheet> {
  final _text = TextEditingController();

  @override
  void initState() {
    super.initState();
    _text.addListener(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final insets = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + insets),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.auto_awesome, color: AppColors.seed),
              const SizedBox(width: 8),
              Text('AI log',
                  style: theme.textTheme.titleLarge
                      ?.copyWith(fontWeight: FontWeight.w700)),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _text,
            autofocus: false,
            minLines: 1,
            maxLines: 3,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              hintText: 'Describe your meal, e.g. "2 eggs and toast"',
              prefixIcon: Icon(Icons.edit_note),
            ),
          ),
          const SizedBox(height: 10),
          FilledButton.icon(
            onPressed: _text.text.trim().isEmpty
                ? null
                : () =>
                    Navigator.pop(context, _Choice(_Mode.text, _text.text.trim())),
            icon: const Icon(Icons.auto_awesome),
            label: const Text('Analyze description'),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(46),
              backgroundColor: AppColors.seed,
            ),
          ),
          const SizedBox(height: 16),
          Row(children: [
            Expanded(child: Divider(color: theme.colorScheme.outlineVariant)),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Text('or', style: theme.textTheme.bodySmall),
            ),
            Expanded(child: Divider(color: theme.colorScheme.outlineVariant)),
          ]),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () =>
                      Navigator.pop(context, const _Choice(_Mode.camera)),
                  icon: const Icon(Icons.photo_camera),
                  label: const Text('Photo'),
                  style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(46)),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () =>
                      Navigator.pop(context, const _Choice(_Mode.gallery)),
                  icon: const Icon(Icons.photo_library_outlined),
                  label: const Text('Library'),
                  style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(46)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}
