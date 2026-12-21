/// Median of [xs], or null if empty. Used to learn a user's typical portion of
/// a food from their own logging history (robust to the odd outlier logged).
double? median(List<double> xs) {
  if (xs.isEmpty) return null;
  final s = [...xs]..sort();
  final n = s.length;
  if (n.isOdd) return s[n ~/ 2];
  return (s[n ~/ 2 - 1] + s[n ~/ 2]) / 2;
}

/// Learns a per-user bias correction for AI estimates from their own
/// corrections: each [ratios] element is (what the user confirmed) / (what the
/// AI first estimated) for one logged item. The median of recent ratios is the
/// standing multiplicative bias — e.g. 1.12 means this user's AI estimates run
/// ~12% low, so future drafts are scaled up by that.
///
/// Returns null (caller should treat as "no correction", factor 1.0) until there
/// are at least [minSamples] observations — never calibrate on noise. The result
/// is clamped to [lo, hi] so one freak meal can't blow up the factor.
double? calibrationFactorFromRatios(
  List<double> ratios, {
  int minSamples = 6,
  double lo = 0.6,
  double hi = 1.6,
}) {
  final valid = [
    for (final r in ratios)
      if (r.isFinite && r > 0) r,
  ];
  if (valid.length < minSamples) return null;
  final m = median(valid)!;
  return m.clamp(lo, hi);
}
