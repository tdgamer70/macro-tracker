import 'package:intl/intl.dart';

final _dayFormat = DateFormat('yyyy-MM-dd');
final _prettyFormat = DateFormat('EEE, MMM d');

/// Canonical day key used as the primary key for a day's diary/weight.
String dayKey(DateTime d) => _dayFormat.format(DateTime(d.year, d.month, d.day));

DateTime parseDayKey(String key) => _dayFormat.parse(key);

String prettyDay(String key) {
  final today = dayKey(DateTime.now());
  final yesterday = dayKey(DateTime.now().subtract(const Duration(days: 1)));
  if (key == today) return 'Today';
  if (key == yesterday) return 'Yesterday';
  return _prettyFormat.format(parseDayKey(key));
}
