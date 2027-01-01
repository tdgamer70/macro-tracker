import 'dart:math' as math;

import '../models/food.dart';

/// A search hit plus what its source knows about how good a match it is.
class FoodCandidate {
  const FoodCandidate(
    this.food, {
    this.scans = 0,
    this.generic = false,
    this.typical = false,
    this.local = false,
    this.mine = false,
  });

  final Food food;

  /// How often people scan this product (Open Food Facts popularity).
  final int scans;

  /// A plain food ("Banana, raw") from USDA's reference data, not a product.
  final bool generic;

  /// The source's entry for the usual version of a food.
  final bool typical;

  /// Sold in the user's own region.
  final bool local;

  /// Something this profile has logged or favorited before.
  final bool mine;
}

/// Whole searches where people say one thing and the databases say another.
const _aliases = {
  'coke': 'coca cola',
  'mayo': 'mayonnaise',
  'oj': 'orange juice',
  'pb': 'peanut butter',
  'fries': 'french fries',
  'pbj': 'peanut butter and jelly sandwich',
};

/// The query to actually search for.
String canonicalQuery(String query) {
  final q = query.trim().replaceAll(RegExp(r'\s+'), ' ');
  return _aliases[q.toLowerCase()] ?? q;
}

/// Words that don't make a food a different food: "Oreo Original" is an Oreo.
final _neutral = _words('''
  original classic regular plain raw fresh the a and or of with in from brand
  food all oz fl g ml lb ct pack size type variety each cooked usda commercially
  prepared kind natural''');

/// Words that usually just say what the product is: "Oreo Cookies", "Red Bull
/// Energy Drink".
final _describing = _words('''
  cereal bar snack cookie biscuit sandwich chip crisp candy drink energy soda
  beverage tortilla spread chocolate''');

/// Details of the everyday version: "Egg, whole", "Bread, white".
final _usual = _words('''
  whole white large medium grade boneless skinless salted stick cheese yellow
  ripe firm''');

/// Fine print in USDA names that says nothing about which food it is.
final _finePrint = RegExp(
    r'no added fat|prepared with [^,]*(nigari|sulfate)[^,]*|\(Includes foods[^)]*\)');

/// USDA files some foods under a group: "Fish, salmon, raw" is salmon.
final _groups = _words('''
  fish crustacean mollusk nut seed spice vegetable beverage cereal candy snack
  cheese potato restaurant beef pork''');

Set<String> _words(String s) =>
    {for (final w in s.trim().split(RegExp(r'\s+'))) _stem(w)};

const _accents = {
  'à': 'a', 'á': 'a', 'â': 'a', 'ä': 'a', 'ã': 'a', 'å': 'a', 'ç': 'c', //
  'è': 'e', 'é': 'e', 'ê': 'e', 'ë': 'e', 'ì': 'i', 'í': 'i', 'î': 'i',
  'ï': 'i', 'ñ': 'n', 'ò': 'o', 'ó': 'o', 'ô': 'o', 'ö': 'o', 'õ': 'o',
  'ù': 'u', 'ú': 'u', 'û': 'u', 'ü': 'u',
};

String _stem(String w) {
  if (w.length > 4 && w.endsWith('ies')) return '${w.substring(0, w.length - 3)}y';
  if (w.length > 4 && w.endsWith('oes')) return w.substring(0, w.length - 2);
  if (w.length > 3 && w.endsWith('s') && !w.endsWith('ss')) {
    return w.substring(0, w.length - 1);
  }
  return w;
}

/// Comparable words: "Reese's Cups" and "reeses cup" come out the same.
List<String> foodWords(String text) {
  final plain = text
      .toLowerCase()
      .split('')
      .map((c) => _accents[c] ?? c)
      .join()
      .replaceAll(RegExp("['’`®™]"), '');
  return [
    for (final m in RegExp(r'[a-z0-9&]+%?').allMatches(plain)) _stem(m[0]!)
  ];
}

/// How well [word] satisfies the query word [q], from 0 to 1. [typing] is true
/// for the last word, which may not be finished yet.
double _wordMatch(String q, String word, {required bool typing}) {
  if (q == word) return 1;
  if (typing && q.length >= 3 && word.startsWith(q)) return 0.85;
  if (q.length >= 5 && _withinOneEdit(q, word)) return 0.7;
  return 0;
}

/// "500ml" or "12", but not "2%", which tells milks apart.
bool _isAmount(String w) => RegExp(r'^\d').hasMatch(w) && !w.endsWith('%');

bool _withinOneEdit(String a, String b) {
  if ((a.length - b.length).abs() > 1) return false;
  var i = 0;
  while (i < a.length && i < b.length && a[i] == b[i]) {
    i++;
  }
  final ra = a.substring(i), rb = b.substring(i);
  if (ra.isEmpty || rb.isEmpty) return true;
  return ra.substring(1) == rb.substring(1) || // swapped for another letter
      ra.substring(1) == rb || // one extra
      ra == rb.substring(1) || // one missing
      (ra.length > 1 &&
          rb.length > 1 &&
          ra[0] == rb[1] &&
          ra[1] == rb[0] &&
          ra.substring(2) == rb.substring(2)); // two swapped
}

/// Score of [c] for [query]; null if it doesn't contain what was asked for.
double? scoreFood(String query, FoodCandidate c) {
  final wanted = foodWords(query);
  if (wanted.isEmpty) return null;
  final food = c.food;
  final brand = foodWords(food.brand ?? '').toSet();

  // USDA names run from the food to its details: "Milk, reduced fat (2%)".
  // A restaurant or maker comes in brackets: "Whopper (Burger King)".
  final text = food.name.replaceAll(_finePrint, '');
  final bracketed = RegExp(r'\(([^)]*)\)').allMatches(text);
  if (c.generic) {
    for (final m in bracketed) {
      brand.addAll(foodWords(m[1]!));
    }
  }
  final parts = text.split(',');
  var head = foodWords(parts.first);
  var tail = foodWords(parts.skip(1).join(' '));
  final name = [...head, ...tail];
  if (c.generic &&
      parts.length > 1 &&
      head.every(_groups.contains) &&
      !head.any(wanted.contains)) {
    head = foodWords(parts[1]);
    tail = foodWords(parts.skip(2).join(' '));
  }

  var matched = 0.0;
  final used = <String>{};
  for (var i = 0; i < wanted.length; i++) {
    final typing = i == wanted.length - 1;
    var best = 0.0;
    String? bestWord;
    for (final w in name.followedBy(brand)) {
      final m = _wordMatch(wanted[i], w, typing: typing);
      if (m > best) (best, bestWord) = (m, w);
    }
    if (best == 0) {
      // "pop tart" vs "Poptarts", "kitkat" vs "Kit Kat".
      final joined = name.join();
      if (wanted[i].length < 3 || !joined.contains(wanted[i])) return null;
      best = 0.6;
    }
    matched += best;
    if (bestWord != null) used.add(bestWord);
  }
  var score = 100 * matched / wanted.length;

  // Every extra word means a different food: "Oreo Cheesecake" isn't an Oreo.
  // Details after the comma matter less than the food itself.
  double cost(String w, double full) {
    if (used.contains(w) || _neutral.contains(w) || _isAmount(w)) return 0;
    final describes = !c.generic && _describing.contains(w);
    if (describes || brand.contains(w)) return math.min(5, full);
    return full;
  }

  final added = tail.contains('with')
      ? tail.sublist(tail.indexOf('with')).toSet()
      : const <String>{};
  score -= math.min(
      60, head.toSet().fold<double>(0, (sum, w) => sum + cost(w, 16)));
  score -= math.min(
      24,
      tail.toSet().fold<double>(
          0,
          (sum, w) =>
              sum + (_usual.contains(w) ? 0 : cost(w, added.contains(w) ? 10 : 4))));

  // Asked for by name, not just by brand or as a detail.
  final inHead = head.where(used.contains).length;
  if (inHead == 0) {
    score -= 18;
  } else if (head.isNotEmpty && used.contains(head.first)) {
    score += 8;
  }

  if (c.generic) score += 22;
  if (c.typical) score += 3;
  // "Whopper" the burger before "Whoppers" the candy.
  if (food.name.toLowerCase().split(RegExp(r'[^a-z0-9]+')).contains(
      query.toLowerCase().split(' ').last)) {
    score += 3;
  }
  score += math.min(14, 5 * math.log(1 + c.scans) / math.ln10);
  if (c.local) score += 10;
  if (c.mine) score += 40;
  if (food.servings.length > 2) score += 4; // more than just grams
  if (!_plausible(food.per100g)) score -= 25;
  return score;
}

/// Whether the calories roughly agree with the macros; crowd-sourced entries
/// often don't.
bool _plausible(Nutrients n) {
  if (n.kcal > 905 || n.protein + n.carbs + n.fat > 105) return false;
  final fromMacros = 4 * n.protein + 4 * n.carbs + 9 * n.fat;
  // Fewer is normal (fiber, sweeteners), and so is more in alcohol.
  return (n.kcal - fromMacros).abs() <= math.max(45, 0.3 * n.kcal) ||
      (fromMacros < n.kcal && n.protein + n.fat < 1);
}

/// What a name boils down to, so "OREO Original 154g" and "Oreo" are the same.
String _sameFoodKey(Food f) {
  final words = foodWords(f.name)
      .where((w) => !_neutral.contains(w) && !_isAmount(w))
      .toSet()
      .toList()
    ..sort();
  return words.join(' ');
}

/// Best matches first, with repeat listings of the same food merged.
List<Food> rankFoods(String query, Iterable<FoodCandidate> candidates,
    {int limit = 40}) {
  final matches = <(FoodCandidate, double, String)>[];
  final calories = <String, List<double>>{};
  for (final c in candidates) {
    final score = scoreFood(query, c);
    if (score == null) continue;
    final key = _sameFoodKey(c.food);
    matches.add((c, score, key));
    (calories[key] ??= []).add(c.food.per100g.kcal);
  }
  for (final list in calories.values) {
    list.sort();
  }

  // Listings of one product should agree; the odd one out is usually a typo.
  // (Plain foods differ for good reason: cooked pasta against dry.)
  final scored = <(double, int, FoodCandidate, String)>[];
  for (final (c, score, key) in matches) {
    final all = calories[key]!;
    final usual = all[all.length ~/ 2];
    final odd = all.length >= 3 &&
        !c.mine &&
        !c.generic &&
        (c.food.per100g.kcal - usual).abs() > math.max(10, 0.2 * usual);
    scored.add((odd ? score - 20 : score, scored.length, c, key));
  }
  scored.sort((a, b) {
    final byScore = b.$1.compareTo(a.$1);
    return byScore != 0 ? byScore : a.$2.compareTo(b.$2);
  });

  final kept = <String, List<double>>{};
  final out = <Food>[];
  for (final (_, _, c, key) in scored) {
    final kcal = c.food.per100g.kcal;
    final same = kept[key] ??= [];
    if (same.any((k) => (k - kcal).abs() <= math.max(5, 0.12 * k))) continue;
    same.add(kcal);
    out.add(c.food);
    if (out.length == limit) break;
  }
  return out;
}
