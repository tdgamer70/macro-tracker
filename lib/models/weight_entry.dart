/// A body-weight measurement for a given day (one per day; later the adaptive
/// engine in Phase 2 consumes this series).
class WeightEntry {
  final int? id;
  final String date; // yyyy-MM-dd
  final double kg;

  const WeightEntry({this.id, required this.date, required this.kg});

  double get lb => kg * 2.2046226218;

  Map<String, dynamic> toDb() => {
        if (id != null) 'id': id,
        'date': date,
        'kg': kg,
        'created_at': DateTime.now().millisecondsSinceEpoch,
      };

  factory WeightEntry.fromDb(Map<String, dynamic> m) => WeightEntry(
        id: m['id'] as int?,
        date: m['date'] as String,
        kg: (m['kg'] as num).toDouble(),
      );
}
