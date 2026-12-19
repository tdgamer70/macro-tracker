import 'dart:convert';
import 'package:http/http.dart' as http;

import '../models/food.dart';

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

  Future<List<Food>> search(String query, {int pageSize = 25}) async {
    if (query.trim().isEmpty) return [];
    final uri = Uri.https(_host, '/fdc/v1/foods/search', {
      'query': query,
      'pageSize': '$pageSize',
      'api_key': _apiKey,
      'dataType': 'Foundation,SR Legacy,Branded',
    });

    final res = await _client.get(uri).timeout(const Duration(seconds: 12));
    if (res.statusCode != 200) {
      throw Exception('USDA search failed (${res.statusCode})');
    }
    final body = jsonDecode(res.body) as Map<String, dynamic>;
    final foods = (body['foods'] as List<dynamic>? ?? []);
    final out = <Food>[];
    for (final f in foods) {
      final food = _parseFood(f as Map<String, dynamic>);
      if (food != null) out.add(food);
    }
    return out;
  }

  Food? _parseFood(Map<String, dynamic> f) {
    final name = (f['description'] as String?)?.trim();
    if (name == null || name.isEmpty) return null;

    final nutrients = (f['foodNutrients'] as List<dynamic>? ?? []);
    final byNumber = <String, double>{};
    for (final n in nutrients) {
      final map = n as Map<String, dynamic>;
      final number = map['nutrientNumber']?.toString();
      final value = map['value'];
      if (number != null && value is num) byNumber[number] = value.toDouble();
    }

    final kcal = byNumber['208'] ?? byNumber['957'] ?? byNumber['958'] ?? 0;
    final per100g = Nutrients(
      kcal: kcal,
      protein: byNumber['203'] ?? 0,
      carbs: byNumber['205'] ?? 0,
      fat: byNumber['204'] ?? 0,
    );
    if (per100g.kcal == 0 && per100g.protein == 0 &&
        per100g.carbs == 0 && per100g.fat == 0) {
      return null; // no usable nutrition
    }

    final servings = <ServingOption>[];
    final servingSize = f['servingSize'];
    final servingUnit = (f['servingSizeUnit'] as String?)?.toLowerCase();
    if (servingSize is num && servingSize > 0 && servingUnit == 'g') {
      servings.add(
        ServingOption('1 serving (${servingSize.round()} g)',
            servingSize.toDouble()),
      );
    }

    final brand = (f['brandName'] ?? f['brandOwner']) as String?;
    return Food(
      source: 'usda',
      sourceId: (f['fdcId'] ?? '').toString(),
      name: name,
      brand: brand,
      per100g: per100g,
      servings: servings,
    );
  }
}
