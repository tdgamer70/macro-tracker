/// How the diary presents progress. Phase 4's differentiated modes.
enum TrackingMode {
  /// Calories front and centre, macro bars below (the default).
  standard('Standard', 'Calories & macros, the usual way'),

  /// Protein is the headline; good for muscle-gain / high-protein diets.
  protein('Protein-forward', 'Puts protein front and centre'),

  /// Protein-forward plus a gentle nudge to eat enough — built for appetite
  /// suppression on GLP-1 medications (Ozempic, Wegovy, Mounjaro…).
  glp1('GLP-1 support', 'Protein focus + a nudge to eat enough'),

  /// Numbers-optional, non-judgemental. Hides calorie/gram counts and the
  /// "over budget" framing; shows gentle progress only. For an ED-sensitive
  /// experience.
  gentle('Gentle', 'Numbers-optional, no over-budget warnings');

  final String label;
  final String description;
  const TrackingMode(this.label, this.description);

  bool get hideNumbers => this == TrackingMode.gentle;
  bool get emphasizeProtein =>
      this == TrackingMode.protein || this == TrackingMode.glp1;
  bool get encourageIntake => this == TrackingMode.glp1;

  static TrackingMode fromName(String? s) =>
      values.firstWhere((m) => m.name == s, orElse: () => standard);
}
