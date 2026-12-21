/// Median of [xs], or null if empty. Used to learn a user's typical portion of
/// a food from their own logging history (robust to the odd outlier logged).
double? median(List<double> xs) {
  if (xs.isEmpty) return null;
  final s = [...xs]..sort();
  final n = s.length;
  if (n.isOdd) return s[n ~/ 2];
  return (s[n ~/ 2 - 1] + s[n ~/ 2]) / 2;
}
