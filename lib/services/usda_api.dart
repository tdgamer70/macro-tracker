import 'dart:convert';
import 'package:http/http.dart' as http;

import '../models/food.dart';
import '../util/text.dart';
import 'food_ranker.dart';

/// Client for USDA FoodData Central (public domain, free API).
///
/// Get a free key at https://fdc.nal.usda.gov/api-key-signup.html. Put it in the
/// gitignored env.json (copy env.example.json) and run with:
///   flutter run --dart-define-from-file=env.json
/// Or pass it inline: flutter run --dart-define=USDA_API_KEY=your_key
/// Without one it falls back to DEMO_KEY (heavily rate-limited: ~30 req/hour).
class UsdaApi {
  UsdaApi({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;
  static const _apiKey =
      String.fromEnvironment('USDA_API_KEY', defaultValue: 'DEMO_KEY');
  static const _host = 'api.nal.usda.gov';

  /// Plain foods: bananas, rice, chicken breast. Includes the survey data,
  /// which knows everyday portions like "1 banana (126 g)".
  Future<List<FoodCandidate>> searchGeneric(String query) =>
      _search(query, ['Foundation', 'SR Legacy', 'Survey (FNDDS)']);

  /// Packaged and restaurant products.
  Future<List<FoodCandidate>> searchBranded(String query) =>
      _search(query, ['Branded'], allWords: true);

  Future<List<FoodCandidate>> _search(String query, List<String> dataTypes,
      {bool allWords = false}) async {
    final uri = Uri.https(_host, '/fdc/v1/foods/search', {'api_key': _apiKey});
    final res = await _client
        .post(uri,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'query': query,
              'dataType': dataTypes,
              'pageSize': 50,
              if (allWords) 'requireAllWords': true,
            }))
        .timeout(const Duration(seconds: 8));
    if (res.statusCode != 200) {
      throw Exception('USDA search failed (${res.statusCode})');
    }
    final body = jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
    return [
      for (final f in body['foods'] as List<dynamic>? ?? [])
        if (_parseFood(f as Map<String, dynamic>) case final food?)
          FoodCandidate(food,
              generic: f['dataType'] != 'Branded' &&
                  !_makerName.hasMatch(f['description'] as String),
              typical: _nfs.hasMatch(f['description'] as String),
              local: f['marketCountry'] == 'United States')
    ];
  }

  /// "Not (further) specified": USDA's entry for the typical version of a food.
  static final _nfs = RegExp(r',? (NFS\b|NS as to [^,]+)');

  /// The reference data holds some products too, with the maker in capitals:
  /// "Candies, REESE'S BITES".
  static final _makerName = RegExp(r'\b(?!USDA)[A-Z]{4,}');

  Food? _parseFood(Map<String, dynamic> f) {
    final description =
        (f['description'] as String?)?.replaceAll(_nfs, '').trim();
    if (description == null || description.isEmpty) return null;
    final brand = ((f['brandName'] ?? f['brandOwner']) as String?)?.trim();

    final byNumber = <String, double>{};
    for (final n in f['foodNutrients'] as List<dynamic>? ?? []) {
      final map = n as Map<String, dynamic>;
      final number = map['nutrientNumber']?.toString();
      final value = map['value'];
      if (number != null && value is num) byNumber[number] = value.toDouble();
    }
    final kcal = byNumber['208'] ?? byNumber['957'] ?? byNumber['958'];
    // A real zero (water, diet soda) is fine; missing calories are not.
    if (kcal == null) return null;

    return Food(
      source: 'usda',
      sourceId: (f['fdcId'] ?? '').toString(),
      name: _tidyName(description, brand),
      brand: brand == null || brand.isEmpty ? null : unshout(brand),
      per100g: Nutrients(
        kcal: kcal,
        protein: byNumber['203'] ?? 0,
        carbs: byNumber['205'] ?? 0,
        fat: byNumber['204'] ?? 0,
      ),
      servings: _servings(f),
    );
  }

  List<ServingOption> _servings(Map<String, dynamic> f) {
    final out = <ServingOption>[];
    final size = f['servingSize'];
    // Labels write grams as g, GRM and (wrongly) MG, millilitres as ml or MLT.
    final unit = switch ((f['servingSizeUnit'] as String?)?.toLowerCase()) {
      'g' || 'grm' => 'g',
      'mg' when size is num && size <= 250 => 'g',
      'ml' || 'mlt' => 'mL',
      _ => null,
    };
    if (size is num && size >= 1 && unit != null) {
      final text = (f['householdServingFullText'] as String?)?.trim() ?? '';
      final label = RegExp(r'^[\d./ ]+[a-zA-Z]').hasMatch(text)
          ? _tidyServing(text)
          : '1 serving';
      out.add(ServingOption('$label (${size.round()} $unit)', size.toDouble()));
    }
    for (final m in f['foodMeasures'] as List<dynamic>? ?? []) {
      final map = m as Map<String, dynamic>;
      final text =
          (map['disseminationText'] as String?)?.replaceAll(_nfs, '');
      final grams = map['gramWeight'];
      if (text == null || grams is! num || grams <= 0) continue;
      if (RegExp('^(Quantity not|Guideline amount|1 (cubic|surface) inch)')
          .hasMatch(text)) {
        continue;
      }
      out.add(ServingOption('$text (${grams.round()} g)', grams.toDouble()));
      if (out.length == 6) break;
    }
    return out;
  }

  /// "1.5 ONZ" -> "1.5 oz", "0.667 cup | about" -> "0.667 cup".
  static String _tidyServing(String s) => s
      .toLowerCase()
      .split('|')
      .first
      .trim()
      .replaceAll(RegExp(r'\bonz\b'), 'oz')
      .replaceAll(RegExp(r'\boza\b'), 'fl oz')
      .replaceAll(RegExp(r'\bgrm\b'), 'g');

  /// "OREO CHEESECAKE, OREO" -> "Oreo Cheesecake".
  static String _tidyName(String name, String? brand) {
    final parts = name.split(',').map((p) => p.trim()).toList();
    if (parts.length > 1) {
      final last = parts.last.toLowerCase();
      final rest = parts.sublist(0, parts.length - 1).join(', ');
      if (last == brand?.toLowerCase() || rest.toLowerCase().contains(last)) {
        return unshout(rest);
      }
    }
    return unshout(name);
  }
}
