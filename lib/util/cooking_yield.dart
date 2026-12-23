/// Cooking yield = cooked weight ÷ raw weight, for common meats.
///
/// Meat packages (and most raw-meat database entries) list nutrition for the
/// RAW weight, but people usually weigh their food AFTER cooking — and meat
/// loses ~15–55% of its weight as water/fat render out, so a gram of cooked
/// meat carries more calories than a gram of raw. This lets the app offer a
/// "g (cooked)" unit: the user weighs the cooked food, and we convert back to
/// the raw-equivalent grams the nutrition data is based on.
///
/// Returns the yield (0–1) for a detected meat, or null when the food isn't a
/// recognized meat or its data already looks cooked (then plain grams apply).
double? cookedYield(String name) {
  final n = name.toLowerCase();
  // If the entry is already on a cooked basis, plain grams already match what
  // the user weighs — don't offer a (double) conversion.
  if (RegExp(r'\b(cooked|roasted|grilled|fried|baked|braised|smoked|rotisserie)\b')
      .hasMatch(n)) {
    return null;
  }
  for (final e in _yields) {
    if (e.keywords.any(n.contains)) return e.ratio;
  }
  return null;
}

class _Yield {
  final List<String> keywords;
  final double ratio; // cooked / raw
  const _Yield(this.keywords, this.ratio);
}

// Ordered specific → generic; first keyword hit wins. Ratios are typical
// mid-range values (sources vary by cut, fat %, and doneness).
const _yields = <_Yield>[
  _Yield(['bacon'], 0.45),
  _Yield(['shrimp', 'prawn'], 0.85),
  _Yield(['salmon', 'tuna', 'cod', 'tilapia', 'halibut', 'fish'], 0.80),
  _Yield(['chicken breast'], 0.70),
  _Yield(['chicken', 'turkey', 'poultry'], 0.70),
  _Yield(['ground beef', 'beef mince', 'minced beef', 'mince', 'hamburger'], 0.75),
  _Yield(['steak', 'beef', 'brisket', 'veal'], 0.75),
  _Yield(['pork', 'gammon', 'ham'], 0.72),
  _Yield(['lamb', 'mutton'], 0.73),
  _Yield(['sausage', 'chorizo', 'bratwurst'], 0.72),
];
