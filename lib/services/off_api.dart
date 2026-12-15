import 'dart:convert';
import 'package:http/http.dart' as http;

import '../models/food.dart';

/// Client for Open Food Facts (ODbL, free; 4M+ barcoded products).
/// A descriptive User-Agent is required by their API terms. We send a generic
/// app identifier only — never any personal/user information.
class OffApi {
  OffApi({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;
  static const _host = 'world.openfoodfacts.org';
  static const _userAgent = 'MacroTracker/0.1 (Flutter; indie dev build)';
  static const _fields =
      'code,product_name,brands,nutriments,serving_size,quantity';

  Map<String, String> get _headers => {'User-Agent': _userAgent};

  Future<List<Food>> search(String query, {int pageSize = 25}) async {
    if (query.trim().isEmpty) return [];
    final uri = Uri.https(_host, '/cgi/search.pl', {
      'search_terms': query,
      'search_simple': '1',
      'action': 'process',
      'json': '1',
      'page_size': '$pageSize',
      'fields': _fields,
    });

    final res = await _client
        .get(uri, headers: _headers)
        .timeout(const Duration(seconds: 12));
    if (res.statusCode != 200) {
      throw Exception('Open Food Facts search failed (${res.statusCode})');
    }
    final body = jsonDecode(res.body) as Map<String, dynamic>;
    final products = (body['products'] as List<dynamic>? ?? []);
    final out = <Food>[];
    for (final p in products) {
      final food = _parseProduct(p as Map<String, dynamic>);
      if (food != null) out.add(food);
    }
    return out;
  }

  /// Look up a single product by its barcode. Returns null if not found.
  Future<Food?> lookupBarcode(String barcode) async {
    final uri = Uri.https(_host, '/api/v2/product/$barcode.json', {
      'fields': _fields,
    });
    final res = await _client
        .get(uri, headers: _headers)
        .timeout(const Duration(seconds: 12));
    if (res.statusCode == 404) return null;
    if (res.statusCode != 200) {
      throw Exception('Open Food Facts lookup failed (${res.statusCode})');
    }
    final body = jsonDecode(res.body) as Map<String, dynamic>;
    if (body['status'] != 1 && body['product'] == null) return null;
    final product = body['product'] as Map<String, dynamic>?;
    if (product == null) return null;
    return _parseProduct({...product, 'code': barcode});
  }

  Food? _parseProduct(Map<String, dynamic> p) {
    final name = (p['product_name'] as String?)?.trim();
    if (name == null || name.isEmpty) return null;

    final n = (p['nutriments'] as Map<String, dynamic>? ?? {});
    double num100(String key) {
      final v = n[key];
      return v is num ? v.toDouble() : 0;
    }

    double kcal = num100('energy-kcal_100g');
    if (kcal == 0) {
      final kj = num100('energy_100g'); // kJ fallback
      if (kj > 0) kcal = kj / 4.184;
    }
    final per100g = Nutrients(
      kcal: kcal,
      protein: num100('proteins_100g'),
      carbs: num100('carbohydrates_100g'),
      fat: num100('fat_100g'),
    );
    if (per100g.kcal == 0 && per100g.protein == 0 &&
        per100g.carbs == 0 && per100g.fat == 0) {
      return null;
    }

    final servings = <ServingOption>[];
    final servingGrams = _parseGrams(p['serving_size'] as String?);
    if (servingGrams != null && servingGrams > 0) {
      servings.add(ServingOption(
          '1 serving (${servingGrams.round()} g)', servingGrams));
    }

    final brands = (p['brands'] as String?)?.split(',').first.trim();
    return Food(
      source: 'off',
      sourceId: (p['code'] ?? '').toString(),
      name: name,
      brand: (brands != null && brands.isNotEmpty) ? brands : null,
      per100g: per100g,
      servings: servings,
    );
  }

  /// Pull a gram value out of strings like "30 g", "1 portion (30g)".
  double? _parseGrams(String? s) {
    if (s == null) return null;
    final m = RegExp(r'([\d]+(?:[.,]\d+)?)\s*g', caseSensitive: false)
        .firstMatch(s);
    if (m == null) return null;
    return double.tryParse(m.group(1)!.replaceAll(',', '.'));
  }
}
