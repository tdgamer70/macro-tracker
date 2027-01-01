import 'dart:convert';
import 'package:http/http.dart' as http;

import '../models/food.dart';
import '../util/text.dart';
import 'food_ranker.dart';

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

  /// Products matching [query], most scanned first. This is their newer search
  /// service; the old one (cgi/search.pl) is often refused with a 503.
  Future<List<FoodCandidate>> search(String query) async {
    final uri = Uri.https('search.openfoodfacts.org', '/search', {
      // Their query language treats these as operators.
      'q': query.replaceAll(RegExp(r'[^\p{L}\p{N}&%\s]', unicode: true), ' '),
      'page_size': '50',
      'langs': 'en',
      'sort_by': '-unique_scans_n',
      'fields': '$_fields,unique_scans_n',
    });
    final res = await _client
        .get(uri, headers: _headers)
        .timeout(const Duration(seconds: 6));
    if (res.statusCode != 200) {
      throw Exception('Open Food Facts search failed (${res.statusCode})');
    }
    final body = jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
    return [
      for (final p in body['hits'] as List<dynamic>? ?? [])
        if (_parseProduct(p as Map<String, dynamic>) case final food?)
          FoodCandidate(food,
              scans: (p['unique_scans_n'] as num?)?.toInt() ?? 0,
              local: _isUsBarcode(food.sourceId))
    ];
  }

  /// US and Canadian barcodes: 12 digits, or 8 starting with 0.
  static bool _isUsBarcode(String code) {
    final digits = code.replaceFirst(RegExp('^0+'), '');
    return code.startsWith('0') &&
        (code.length == 8 || code.length >= 12) &&
        digits.length >= 6 &&
        digits.length <= 12;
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
    double? num100(String key) => (n[key] as num?)?.toDouble();

    final kj = num100('energy_100g');
    // A real zero (water, diet soda) is fine; missing calories are not.
    final kcal =
        num100('energy-kcal_100g') ?? (kj == null ? null : kj / 4.184);
    if (kcal == null) return null;

    final servings = <ServingOption>[];
    final servingText = (p['serving_size'] as String?)?.trim();
    final amount = _parseAmount(servingText);
    if (amount != null && amount.$1 > 0) {
      final (size, unit) = amount;
      // Keep a description like "3 cookies (34 g)"; "34 g" alone says nothing.
      final what = RegExp(r'^(\d[\d./ ]*[a-zA-Z][a-zA-Z ]*?)\s*\(')
          .firstMatch(servingText!)
          ?.group(1);
      servings.add(ServingOption(
          '${what?.toLowerCase() ?? '1 serving'} (${size.round()} $unit)',
          size));
    }

    return Food(
      source: 'off',
      sourceId: (p['code'] ?? '').toString(),
      name: unshout(name),
      brand: _firstBrand(p['brands']),
      per100g: Nutrients(
        kcal: kcal,
        protein: num100('proteins_100g') ?? 0,
        carbs: num100('carbohydrates_100g') ?? 0,
        fat: num100('fat_100g') ?? 0,
      ),
      servings: servings,
    );
  }

  /// Brands come as "Oreo, Nabisco" from one service and ["xx:Oreo"] from the
  /// other.
  static String? _firstBrand(Object? brands) {
    final first = brands is List
        ? (brands.isEmpty ? null : brands.first as String?)
        : (brands as String?)?.split(',').first;
    final name = first?.replaceFirst(RegExp(r'^[a-z]{2}:'), '').trim() ?? '';
    if (name.isEmpty || name == 'unknown') return null;
    // Some come only as an id: "reese-s", "blue-diamond".
    if (!RegExp(r'^[a-z0-9]+(-[a-z0-9]+)*$').hasMatch(name)) {
      return unshout(name);
    }
    return name
        .replaceAll(RegExp(r'-s\b'), "'s")
        .split('-')
        .map((w) => w[0].toUpperCase() + w.substring(1))
        .join(' ');
  }

  /// The metric amount in strings like "30 g", "1 portion (30g)", "1 can
  /// (355 ml)".
  static (double, String)? _parseAmount(String? s) {
    final m = RegExp(r'(\d+(?:[.,]\d+)?)\s*(g|ml)\b', caseSensitive: false)
        .firstMatch(s ?? '');
    if (m == null) return null;
    final size = double.tryParse(m.group(1)!.replaceAll(',', '.'));
    return size == null
        ? null
        : (size, m.group(2)!.toLowerCase() == 'g' ? 'g' : 'mL');
  }
}
