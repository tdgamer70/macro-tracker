/// Title-case text that is ALL CAPITALS, as many product listings are. Short
/// names (KFC, OREO) and anything with normal capitals are left alone.
String unshout(String s) => s.length <= 4 || s != s.toUpperCase()
    ? s
    : s.toLowerCase().replaceAllMapped(RegExp(r'(^|[\s(/&-])([a-z])'),
        (m) => '${m[1]}${m[2]!.toUpperCase()}');
