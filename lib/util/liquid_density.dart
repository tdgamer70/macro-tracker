/// Density (grams per millilitre) for common drinkable/pourable liquids.
///
/// Nutrition is stored per 100 g, but people measure liquids by volume (a glass
/// of milk is "250 mL", not "258 g"). This lets the app offer mL-based units for
/// a detected liquid and convert them to the grams the data is keyed on:
/// grams = mL × density.
///
/// Returns g/mL for a recognized liquid, or null for solids (so no volume units
/// are offered). Guards against solids that merely contain a liquid word
/// ("milk chocolate", "milk powder", "cream cheese").
double? liquidDensity(String name) {
  final n = name.toLowerCase();
  // Solids that contain a liquid keyword — never offer mL for these.
  if (RegExp(r'\b(chocolate|cheese|yogurt|yoghurt|powder|ice cream|cereal|pudding|solid)\b')
      .hasMatch(n)) {
    return null;
  }
  for (final e in _densities) {
    if (e.keywords.any(n.contains)) return e.gPerMl;
  }
  return null;
}

class _Density {
  final List<String> keywords;
  final double gPerMl;
  const _Density(this.keywords, this.gPerMl);
}

// Ordered specific → generic; first keyword hit wins.
const _densities = <_Density>[
  _Density(['olive oil', 'vegetable oil', 'canola', 'avocado oil', 'oil'], 0.92),
  _Density(['maple syrup', 'syrup'], 1.33),
  _Density(['honey'], 1.42),
  _Density(['soy sauce'], 1.15),
  _Density(['vinegar'], 1.01),
  _Density(['skim milk', 'skimmed milk', 'nonfat milk'], 1.035),
  _Density(['almond milk', 'oat milk', 'soy milk', 'milk'], 1.03),
  _Density(['cream', 'half and half', 'half-and-half'], 1.00),
  _Density(['orange juice', 'apple juice', 'juice'], 1.04),
  _Density(['smoothie'], 1.05),
  _Density(['soda', 'cola', 'soft drink', 'lemonade', 'energy drink', 'sports drink', 'gatorade'], 1.04),
  _Density(['beer'], 1.01),
  _Density(['wine'], 0.99),
  _Density(['vodka', 'whiskey', 'rum', 'gin', 'tequila', 'spirit'], 0.94),
  _Density(['coffee', 'espresso', 'tea', 'kombucha'], 1.00),
  _Density(['broth', 'stock', 'bouillon'], 1.00),
  _Density(['water'], 1.00),
  _Density(['drink', 'beverage'], 1.00),
];
