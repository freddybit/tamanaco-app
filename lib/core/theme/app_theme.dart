import 'package:flutter/material.dart';

/// Base design tokens and Material 3 theme for Tamanaco Tennis Mobile.
/// Aligned with the web palette (`front-tamanaco/src/styles.css`):
/// Blue primary (`#1C47C6` / navy `#041162`) and Green secondary (`#15803D`).
final class AppTheme {
  const AppTheme._();

  static const Color brandNavy = Color(0xFF041162);
  static const Color brandPrimary = Color(0xFF1C47C6);
  static const Color brandPrimarySoft = Color(0xFFEEF2FF);
  static const Color brandPrimaryBorder = Color(0xFFC7D2FE);

  static const Color brandSecondary = Color(0xFF15803D);
  static const Color brandSecondarySoft = Color(0xFFF0FDF4);
  static const Color brandSecondaryBorder = Color(0xFFBBF7D0);

  static const Color brandSurface = Color(0xFFF6F7FB);
  static const Color brandSubtle = Color(0xFFF8FAFC);
  static const Color brandTextMain = Color(0xFF0F172A);
  static const Color brandTextMuted = Color(0xFF64748B);
  static const Color brandBorder = Color(0xFFE2E8F0);

  static const Color brandDanger = Color(0xFFDC2626);
  static const Color brandDangerSoft = Color(0xFFFEF2F2);
  static const Color brandWarning = Color(0xFFB45309);
  static const Color brandWarningSoft = Color(0xFFFFFBEB);

  /// Minimum interactive tap target recommended by repository rules (44×44 px).
  static const double minTapTarget = 44;

  static ThemeData light() {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: brandPrimary,
      primary: brandPrimary,
      onPrimary: Colors.white,
      primaryContainer: brandPrimarySoft,
      onPrimaryContainer: brandNavy,
      secondary: brandSecondary,
      onSecondary: Colors.white,
      secondaryContainer: brandSecondarySoft,
      onSecondaryContainer: const Color(0xFF14532D),
      error: brandDanger,
      onError: Colors.white,
      errorContainer: brandDangerSoft,
      onErrorContainer: const Color(0xFF991B1B),
      surface: Colors.white,
      onSurface: brandTextMain,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: brandSurface,
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.white,
        foregroundColor: brandNavy,
        elevation: 0,
        scrolledUnderElevation: 1,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: brandNavy,
          fontSize: 20,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.3,
        ),
      ),
      cardTheme: CardThemeData(
        color: Colors.white,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: brandBorder),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: brandSubtle,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: brandBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: brandBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: brandPrimary, width: 1.8),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: brandDanger),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: brandPrimary,
          foregroundColor: Colors.white,
          minimumSize: const Size(minTapTarget, minTapTarget),
          elevation: 0,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          textStyle: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: brandPrimary,
          minimumSize: const Size(minTapTarget, minTapTarget),
          side: const BorderSide(color: brandPrimaryBorder),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          textStyle: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: brandPrimary,
          minimumSize: const Size(minTapTarget, minTapTarget),
          textStyle: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          minimumSize: const WidgetStatePropertyAll<Size>(Size(minTapTarget, 44)),
          shape: WidgetStatePropertyAll<OutlinedBorder>(
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
          side: const WidgetStatePropertyAll<BorderSide>(
            BorderSide(color: brandBorder),
          ),
          backgroundColor: WidgetStateProperty.resolveWith<Color>((states) {
            if (states.contains(WidgetState.selected)) {
              return brandPrimarySoft;
            }
            return Colors.white;
          }),
          foregroundColor: WidgetStateProperty.resolveWith<Color>((states) {
            if (states.contains(WidgetState.selected)) {
              return brandPrimary;
            }
            return brandTextMuted;
          }),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: brandSubtle,
        selectedColor: brandPrimarySoft,
        side: const BorderSide(color: brandBorder),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
        labelStyle: const TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
          color: brandTextMain,
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: brandBorder,
        thickness: 1,
        space: 1,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        indicatorColor: brandPrimarySoft,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        height: 68,
        iconTheme: WidgetStateProperty.resolveWith<IconThemeData>((states) {
          if (states.contains(WidgetState.selected)) {
            return const IconThemeData(color: brandPrimary, size: 24);
          }
          return const IconThemeData(color: brandTextMuted, size: 23);
        }),
        labelTextStyle: WidgetStateProperty.resolveWith<TextStyle>((states) {
          if (states.contains(WidgetState.selected)) {
            return const TextStyle(
              color: brandPrimary,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            );
          }
          return const TextStyle(
            color: brandTextMuted,
            fontSize: 12,
            fontWeight: FontWeight.w500,
          );
        }),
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
