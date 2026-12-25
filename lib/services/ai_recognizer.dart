import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../models/draft_item.dart';
import '../models/food.dart';

/// Turns a photo or a free-text description into an editable draft of food
/// items. Deliberately an abstraction: the app ships a [MockAiRecognizer] so the
/// whole flow works offline, and swaps in [HttpAiRecognizer] when an AI proxy
/// endpoint is configured (the proxy holds the real model key server-side — the
/// app never embeds it).
abstract class AiFoodRecognizer {
  Future<List<DraftItem>> fromText(String description);

  /// [context] is free-text the user adds at capture (hidden ingredients,
  /// cooking method, "large portion"…). [scaleHint] is a portion-scale anchor
  /// (a reference object in frame, or a LiDAR volume). Both sharpen the estimate.
  Future<List<DraftItem>> fromImage(
    Uint8List jpegBytes, {
    String? context,
    String? scaleHint,
  });

  /// True when backed by a real endpoint (vs the offline mock).
  bool get isLive;
}

/// The AI proxy answered, but with an error status.
class AiServiceException implements Exception {
  const AiServiceException(this.statusCode);
  final int statusCode;

  @override
  String toString() => 'AI service error ($statusCode)';
}

/// Says what actually failed, so "the phone never reached the server" isn't
/// reported as if the photo itself was the problem.
String aiFailureMessage(Object error) {
  if (error is TimeoutException) return 'The photo server took too long.';
  if (error is AiServiceException) {
    return 'The photo server had a problem (error ${error.statusCode}).';
  }
  if (error is http.ClientException) {
    // e.g. "... (OS Error: No route to host, errno = 65) ..."
    final os = RegExp(r'OS Error: ([^,)]+)').firstMatch(error.toString());
    final why = os == null ? '' : ' (${os.group(1)})';
    return "Can't reach the photo server$why. Check Settings > Privacy & "
        'Security > Local Network, and your Wi-Fi.';
  }
  return "Couldn't read the photo server's reply.";
}

/// Offline fallback. Natural-language parsing really works for common foods;
/// photo recognition returns a representative draft to exercise the review UI
/// until a real endpoint is wired.
class MockAiRecognizer implements AiFoodRecognizer {
  @override
  bool get isLive => false;

  @override
  Future<List<DraftItem>> fromText(String description) async {
    await Future<void>.delayed(const Duration(milliseconds: 250));
    return _parseText(description);
  }

  @override
  Future<List<DraftItem>> fromImage(
    Uint8List jpegBytes, {
    String? context,
    String? scaleHint,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 600));
    // Placeholder draft (lower confidence) until a vision endpoint is set. The
    // mock still *reacts* to the user's context so the feature is demoable.
    final ctx = (context ?? '').toLowerCase();
    final sizeMul = RegExp(r'\b(large|big|huge|double)\b').hasMatch(ctx)
        ? 1.3
        : RegExp(r'\b(small|light|half)\b').hasMatch(ctx)
            ? 0.7
            : 1.0;
    final items = <DraftItem>[
      DraftItem(
          name: 'Grilled chicken',
          grams: 150 * sizeMul,
          per100g: const Nutrients(kcal: 165, protein: 31, carbs: 0, fat: 3.6),
          confidence: 0.45),
      DraftItem(
          name: 'White rice (cooked)',
          grams: 180 * sizeMul,
          per100g: const Nutrients(kcal: 130, protein: 2.7, carbs: 28, fat: 0.3),
          confidence: 0.4),
      DraftItem(
          name: 'Broccoli',
          grams: 80 * sizeMul,
          per100g: const Nutrients(kcal: 34, protein: 2.8, carbs: 7, fat: 0.4),
          confidence: 0.4),
    ];
    if (RegExp(r'\b(oil|butter|fried|fry|mayo|dressing|sauce|cheese)\b')
        .hasMatch(ctx)) {
      items.add(DraftItem(
          name: 'Hidden fats (from your note)',
          grams: 14,
          per100g: const Nutrients(kcal: 884, protein: 0, carbs: 0, fat: 100),
          confidence: 0.4));
    }
    return items;
  }

  /// Visible for testing.
  static List<DraftItem> parse(String text) => _parseText(text);

  static List<DraftItem> _parseText(String text) {
    final items = <DraftItem>[];
    final parts = text.toLowerCase().split(RegExp(r',|\band\b|\n|;|\+|\bwith\b'));
    for (final raw in parts) {
      final phrase = raw.trim();
      if (phrase.isEmpty) continue;
      _FoodDef? food;
      for (final f in _foods) {
        if (f.keys.any(phrase.contains)) {
          food = f;
          break;
        }
      }
      if (food == null) continue;
      final gm = RegExp(r'(\d+(?:\.\d+)?)\s*(grams|gram|g|ml)\b').firstMatch(phrase);
      final grams =
          gm != null ? double.parse(gm.group(1)!) : _qty(phrase) * food.unitGrams;
      items.add(DraftItem(
          name: food.display,
          grams: grams,
          per100g: food.per100g,
          confidence: 0.6));
    }
    return items;
  }

  static double _qty(String phrase) {
    final m = RegExp(r'(\d+(?:\.\d+)?)').firstMatch(phrase);
    if (m != null) return double.parse(m.group(1)!);
    const words = {
      'half': 0.5,
      'a ': 1.0,
      'an ': 1.0,
      'one': 1.0,
      'two': 2.0,
      'three': 3.0,
      'four': 4.0,
      'five': 5.0,
      'couple': 2.0,
    };
    for (final e in words.entries) {
      if (phrase.contains(e.key)) return e.value;
    }
    return 1;
  }
}

/// Posts to a configurable AI proxy. Expected response:
/// `{ "items": [ { "name", "grams", "kcal_100g"|"kcal", "protein"..., "confidence" } ] }`
class HttpAiRecognizer implements AiFoodRecognizer {
  HttpAiRecognizer({required this.endpoint, this.authToken, http.Client? client})
      : _client = client ?? http.Client();

  final String endpoint;
  final String? authToken;
  final http.Client _client;

  @override
  bool get isLive => true;

  Map<String, String> get _headers => {
        'Content-Type': 'application/json',
        if (authToken != null && authToken!.isNotEmpty)
          'Authorization': 'Bearer $authToken',
      };

  Future<List<DraftItem>> _post(Map<String, dynamic> body) async {
    // Generous: a sleeping free-tier host can take about a minute to wake.
    final res = await _client
        .post(Uri.parse(endpoint), headers: _headers, body: jsonEncode(body))
        .timeout(const Duration(seconds: 90));
    if (res.statusCode != 200) throw AiServiceException(res.statusCode);
    final decoded = jsonDecode(res.body) as Map<String, dynamic>;
    final items = (decoded['items'] as List<dynamic>? ?? [])
        .map((e) => DraftItem.fromJson(e as Map<String, dynamic>))
        .toList();
    return items;
  }

  @override
  Future<List<DraftItem>> fromText(String description) =>
      _post({'mode': 'text', 'text': description});

  @override
  Future<List<DraftItem>> fromImage(
    Uint8List jpegBytes, {
    String? context,
    String? scaleHint,
  }) =>
      _post({
        'mode': 'image',
        'image_base64': base64Encode(jpegBytes),
        if (context != null && context.isNotEmpty) 'context': context,
        if (scaleHint != null && scaleHint.isNotEmpty) 'scale_hint': scaleHint,
      });
}

class _FoodDef {
  final List<String> keys;
  final String display;
  final Nutrients per100g;
  final double unitGrams; // grams per "1" when counted (1 egg, 1 slice…)
  const _FoodDef(this.keys, this.display, this.per100g, this.unitGrams);
}

const _foods = <_FoodDef>[
  _FoodDef(['egg'], 'Egg', Nutrients(kcal: 143, protein: 13, carbs: 1, fat: 10), 50),
  _FoodDef(['toast', 'bread', 'slice'], 'Bread',
      Nutrients(kcal: 265, protein: 9, carbs: 49, fat: 3), 30),
  _FoodDef(['chicken'], 'Grilled chicken',
      Nutrients(kcal: 165, protein: 31, carbs: 0, fat: 3.6), 120),
  _FoodDef(['rice'], 'Rice (cooked)',
      Nutrients(kcal: 130, protein: 2.7, carbs: 28, fat: 0.3), 150),
  _FoodDef(['oat', 'oatmeal', 'porridge'], 'Oats (dry)',
      Nutrients(kcal: 389, protein: 17, carbs: 66, fat: 7), 40),
  _FoodDef(['banana'], 'Banana',
      Nutrients(kcal: 89, protein: 1.1, carbs: 23, fat: 0.3), 118),
  _FoodDef(['apple'], 'Apple',
      Nutrients(kcal: 52, protein: 0.3, carbs: 14, fat: 0.2), 182),
  _FoodDef(['milk'], 'Milk',
      Nutrients(kcal: 42, protein: 3.4, carbs: 5, fat: 1), 240),
  _FoodDef(['greek yogurt', 'yogurt', 'yoghurt'], 'Greek yogurt',
      Nutrients(kcal: 59, protein: 10, carbs: 3.6, fat: 0.4), 170),
  _FoodDef(['peanut butter'], 'Peanut butter',
      Nutrients(kcal: 588, protein: 25, carbs: 20, fat: 50), 32),
  _FoodDef(['coffee'], 'Black coffee',
      Nutrients(kcal: 1, protein: 0, carbs: 0, fat: 0), 240),
  _FoodDef(['avocado'], 'Avocado',
      Nutrients(kcal: 160, protein: 2, carbs: 9, fat: 15), 150),
  _FoodDef(['almond'], 'Almonds',
      Nutrients(kcal: 579, protein: 21, carbs: 22, fat: 50), 28),
  _FoodDef(['cheese'], 'Cheese',
      Nutrients(kcal: 402, protein: 25, carbs: 1.3, fat: 33), 28),
  _FoodDef(['potato'], 'Potato',
      Nutrients(kcal: 87, protein: 2, carbs: 20, fat: 0.1), 150),
  _FoodDef(['salmon'], 'Salmon',
      Nutrients(kcal: 208, protein: 20, carbs: 0, fat: 13), 150),
  _FoodDef(['pasta'], 'Pasta (cooked)',
      Nutrients(kcal: 158, protein: 6, carbs: 31, fat: 0.9), 200),
];
