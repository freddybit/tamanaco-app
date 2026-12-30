import 'package:flutter/material.dart';

/// Base design tokens and Material 3 theme for Tamanaco Tennis Mobile.
final class AppTheme {
  const AppTheme._();

  static const Color brandPrimary = Color(0xFF1B5E3A);
  static const Color brandSecondary = Color(0xFFC8A951);
  static const Color brandSurface = Color(0xFFF6F7F6);
  static const Color brandDanger = Color(0xFFB3261E);
  static const Color brandWarning = Color(0xFFB26A00);

  /// Minimum interactive tap target recommended by repository rules (44×44 px).
  static const double minTapTarget = 44;

  static ThemeData light() {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: brandPrimary,
      primary: brandPrimary,
      secondary: brandSecondary,
      error: brandDanger,
      surface: Colors.white,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: brandSurface,
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.white,
        foregroundColor: colorScheme.onSurface,
        elevation: 0,
        scrolledUnderElevation: 1,
        centerTitle: false,
      ),
      cardTheme: CardThemeData(
        color: Colors.white,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: Colors.black.withValues(alpha: 0.08)),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          minimumSize: const Size(minTapTarget, minTapTarget),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(minTapTarget, minTapTarget),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: const Size(minTapTarget, minTapTarget),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: Colors.white,
        indicatorColor: colorScheme.primary.withValues(alpha: 0.14),
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        height: 68,
      ),
    );
  }
}

/// Extension to apply `tabular-nums` effortlessly to scores, standings, stats,
/// and account amounts.
extension TabularFiguresTextStyle on TextStyle {
  TextStyle get tabular => copyWith(
        fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
      );
}
