import 'package:flutter/material.dart';

/// App colors. Emerald accent = the "health/vitality" seed; the three macro
/// colors are reused everywhere (bars, dots, labels) so they read at a glance.
class AppColors {
  static const seed = Color(0xFF0F8A5F);
  static const protein = Color(0xFF3B82F6); // blue
  static const carbs = Color(0xFFF59E0B); // amber
  static const fat = Color(0xFFEF4444); // red
}

ThemeData buildTheme(Brightness brightness) {
  final scheme = ColorScheme.fromSeed(
    seedColor: AppColors.seed,
    brightness: brightness,
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: scheme.surface,
    appBarTheme: AppBarTheme(
      backgroundColor: scheme.surface,
      foregroundColor: scheme.onSurface,
      elevation: 0,
      centerTitle: false,
    ),
    inputDecorationTheme: const InputDecorationTheme(
      border: OutlineInputBorder(),
      isDense: true,
    ),
  );
}
