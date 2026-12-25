import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../models/diary.dart';
import '../../models/draft_item.dart';
import '../../services/ai_recognizer.dart';
import '../../services/portion_scale.dart';
import '../../state/calibration_provider.dart';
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
    await Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => const PaywallScreen()));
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
  // Learned per-user bias correction, applied to raw AI estimates below.
  final factor = context.read<CalibrationProvider>().factor;

  if (choice.mode == _Mode.text) {
    await _run(context, meal, 'text log', factor,
        () => recognizer.fromText(choice.text!), choice.text);
    return;
  }

  // Don't make the user take a photo this build can't analyze.
  if (!recognizer.isLive) {
    _offerManual(context, meal, choice.text,
        aiFailureMessage(const AiNotConfiguredException()));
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

  // Portion scale: prefer a real LiDAR volume when available, else the
  // reference object the user named.
  final scaleHint =
      await const LidarScale().volumeHint() ?? choice.reference.hint;
  if (!context.mounted) return;

  await _run(
    context,
    meal,
    'photo',
    factor,
    () => recognizer.fromImage(bytes,
        context: choice.text, scaleHint: scaleHint),
    choice.text,
  );
}

Future<void> _run(
  BuildContext context,
  MealType meal,
  String label,
  double factor,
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
  } catch (e) {
    if (context.mounted) Navigator.of(context).pop(); // close loader
    if (context.mounted) {
      _offerManual(context, meal, prefill, aiFailureMessage(e));
    }
    return;
  }
  if (context.mounted) Navigator.of(context).pop(); // close loader
  if (!context.mounted) return;

  if (items.isEmpty) {
    _offerManual(context, meal, prefill, 'Nothing recognized.');
    return;
  }

  // Pre-correct the raw AI estimate by the learned bias factor. aiGrams stays
  // the model's raw number so the calibration loop keeps measuring true bias.
  if (factor != 1.0) {
    for (final it in items) {
      if (it.fromAi) it.grams = it.aiGrams * factor;
    }
  }

  Navigator.of(context).push(MaterialPageRoute(
    builder: (_) => AiReviewScreen(
        items: items,
        meal: meal,
        sourceLabel: label,
        calibrationFactor: factor),
  ));
}

void _offerManual(
    BuildContext context, MealType meal, String? prefill, String msg) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      duration: const Duration(seconds: 12),
      persist: false,
      content: Text('$msg You can add it manually.'),
      action: SnackBarAction(
        label: 'Add',
        onPressed: () => Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => ManualEntryScreen(meal: meal, prefillName: prefill),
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
  final String? text; // description (text mode) or extra context (photo mode)
  final ReferenceObject reference;
  const _Choice(this.mode, {this.text, this.reference = ReferenceObject.none});
}

class _AiLogSheet extends StatefulWidget {
  const _AiLogSheet();

  @override
  State<_AiLogSheet> createState() => _AiLogSheetState();
}

class _AiLogSheetState extends State<_AiLogSheet> {
  final _text = TextEditingController();
  ReferenceObject _reference = ReferenceObject.none;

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

  String? get _trimmed =>
      _text.text.trim().isEmpty ? null : _text.text.trim();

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
              hintText:
                  'Describe your meal, or add context for a photo (e.g. "fried in butter", "hidden mayo")',
              prefixIcon: Icon(Icons.edit_note),
            ),
          ),
          const SizedBox(height: 10),
          FilledButton.icon(
            onPressed: _trimmed == null
                ? null
                : () =>
                    Navigator.pop(context, _Choice(_Mode.text, text: _trimmed)),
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
              child: Text('or snap a photo', style: theme.textTheme.bodySmall),
            ),
            Expanded(child: Divider(color: theme.colorScheme.outlineVariant)),
          ]),
          const SizedBox(height: 8),
          // Portion scale anchor — fixes "a photo has no scale".
          DropdownButtonFormField<ReferenceObject>(
            value: _reference,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'In frame for scale? (optional)',
              prefixIcon: Icon(Icons.straighten),
              isDense: true,
            ),
            items: [
              for (final r in ReferenceObject.values)
                DropdownMenuItem(value: r, child: Text(r.label)),
            ],
            onChanged: (r) =>
                setState(() => _reference = r ?? ReferenceObject.none),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => Navigator.pop(
                      context,
                      _Choice(_Mode.camera,
                          text: _trimmed, reference: _reference)),
                  icon: const Icon(Icons.photo_camera),
                  label: const Text('Photo'),
                  style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(46)),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => Navigator.pop(
                      context,
                      _Choice(_Mode.gallery,
                          text: _trimmed, reference: _reference)),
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
