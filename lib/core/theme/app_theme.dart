import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Base design tokens and Material 3 light/dark themes for Tamanaco Tennis Mobile.
/// Aligned with the web palette (`front-tamanaco/src/styles.css`):
/// Blue primary (`#1C47C6` / navy `#041162`) and Green secondary (`#15803D`),
/// with Inter typography matching the web portal.
final class AppTheme {
  const AppTheme._();

  /// Disabled in `test/flutter_test_config.dart` so widget tests never trigger
  /// network requests while fetching fonts.
  static bool useGoogleFonts = true;

  // Light palette tokens.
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
  // Darkened from #64748B to #475569 for stronger outdoor contrast.
  static const Color brandTextMuted = Color(0xFF475569);
  static const Color brandBorder = Color(0xFFE2E8F0);

  static const Color brandDanger = Color(0xFFDC2626);
  static const Color brandDangerSoft = Color(0xFFFEF2F2);
  static const Color brandWarning = Color(0xFFB45309);
  static const Color brandWarningSoft = Color(0xFFFFFBEB);

  // Dark palette tokens.
  static const Color darkSurface = Color(0xFF0B1120);
  static const Color darkCard = Color(0xFF131C31);
  static const Color darkSubtle = Color(0xFF1B2740);
  static const Color darkBorder = Color(0xFF263552);
  static const Color darkTextMain = Color(0xFFF1F5F9);
  static const Color darkTextMuted = Color(0xFF94A3B8);
  static const Color darkPrimary = Color(0xFF60A5FA);
  static const Color darkPrimarySoft = Color(0xFF172554);
  static const Color darkPrimaryBorder = Color(0xFF1E3A8A);
  static const Color darkSecondary = Color(0xFF4ADE80);
  static const Color darkSecondarySoft = Color(0xFF052E16);
  static const Color darkSecondaryBorder = Color(0xFF166534);
  static const Color darkDanger = Color(0xFFF87171);
  static const Color darkDangerSoft = Color(0xFF450A0A);
  static const Color darkWarning = Color(0xFFFBBF24);
  static const Color darkWarningSoft = Color(0xFF451A03);

  /// Minimum interactive tap target recommended by repository rules (44×44 px).
  static const double minTapTarget = 44;

  // Brightness-aware semantic helpers for views and shared widgets.
  static bool isDark(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark;

  static Color headingColor(BuildContext context) =>
      isDark(context) ? darkTextMain : brandNavy;

  static Color textPrimary(BuildContext context) =>
      isDark(context) ? darkTextMain : brandTextMain;

  static Color textMuted(BuildContext context) =>
      isDark(context) ? darkTextMuted : brandTextMuted;

  static Color borderColor(BuildContext context) =>
      isDark(context) ? darkBorder : brandBorder;

  static Color subtleSurface(BuildContext context) =>
      isDark(context) ? darkSubtle : brandSubtle;

  static Color cardColor(BuildContext context) =>
      isDark(context) ? darkCard : Colors.white;

  static TextTheme _buildTextTheme(TextTheme base, Color main, Color muted) {
    final themed = base.apply(bodyColor: main, displayColor: main).copyWith(
          bodySmall: base.bodySmall?.copyWith(color: muted),
          labelSmall: base.labelSmall?.copyWith(color: muted),
        );
    if (!useGoogleFonts) {
      return themed;
    }
    TextStyle? inter(TextStyle? style) =>
        style == null ? null : GoogleFonts.inter(textStyle: style);
    return TextTheme(
      displayLarge: inter(themed.displayLarge),
      displayMedium: inter(themed.displayMedium),
      displaySmall: inter(themed.displaySmall),
      headlineLarge: inter(themed.headlineLarge),
      headlineMedium: inter(themed.headlineMedium),
      headlineSmall: inter(themed.headlineSmall),
      titleLarge: inter(themed.titleLarge),
      titleMedium: inter(themed.titleMedium),
      titleSmall: inter(themed.titleSmall),
      bodyLarge: inter(themed.bodyLarge),
      bodyMedium: inter(themed.bodyMedium),
      bodySmall: inter(themed.bodySmall),
      labelLarge: inter(themed.labelLarge),
      labelMedium: inter(themed.labelMedium),
      labelSmall: inter(themed.labelSmall),
    );
  }

  static TextStyle _textStyle({
    required Color color,
    required double fontSize,
    required FontWeight fontWeight,
    double? letterSpacing,
  }) {
    final base = TextStyle(
      color: color,
      fontSize: fontSize,
      fontWeight: fontWeight,
      letterSpacing: letterSpacing,
    );
    return useGoogleFonts ? GoogleFonts.inter(textStyle: base) : base;
  }

  static ThemeData light() {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: brandPrimary,
      brightness: Brightness.light,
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

    final baseTextTheme = ThemeData(brightness: Brightness.light).textTheme;
    final textTheme = _buildTextTheme(
      baseTextTheme,
      brandTextMain,
      brandTextMuted,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: colorScheme,
      textTheme: textTheme,
      scaffoldBackgroundColor: brandSurface,
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.white,
        foregroundColor: brandNavy,
        elevation: 0,
        scrolledUnderElevation: 1,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
        titleTextStyle: _textStyle(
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
          textStyle: _textStyle(
            color: Colors.white,
            fontSize: 14.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: brandPrimary,
          minimumSize: const Size(minTapTarget, minTapTarget),
          side: const BorderSide(color: brandPrimaryBorder),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          textStyle: _textStyle(
            color: brandPrimary,
            fontSize: 14.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: brandPrimary,
          minimumSize: const Size(minTapTarget, minTapTarget),
          textStyle: _textStyle(
            color: brandPrimary,
            fontSize: 14.5,
            fontWeight: FontWeight.w600,
          ),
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
        labelStyle: _textStyle(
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
            return _textStyle(
              color: brandPrimary,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            );
          }
          return _textStyle(
            color: brandTextMuted,
            fontSize: 12,
            fontWeight: FontWeight.w500,
          );
        }),
      ),
    );
  }

  static ThemeData dark() {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: darkPrimary,
      brightness: Brightness.dark,
      primary: darkPrimary,
      onPrimary: const Color(0xFF0B1120),
      primaryContainer: darkPrimarySoft,
      onPrimaryContainer: const Color(0xFFDBEAFE),
      secondary: darkSecondary,
      onSecondary: const Color(0xFF052E16),
      secondaryContainer: darkSecondarySoft,
      onSecondaryContainer: const Color(0xFFBBF7D0),
      error: darkDanger,
      onError: const Color(0xFF450A0A),
      errorContainer: darkDangerSoft,
      onErrorContainer: const Color(0xFFFECACA),
      surface: darkCard,
      onSurface: darkTextMain,
      outline: darkBorder,
      outlineVariant: darkBorder,
    );

    final baseTextTheme = ThemeData(brightness: Brightness.dark).textTheme;
    final textTheme = _buildTextTheme(
      baseTextTheme,
      darkTextMain,
      darkTextMuted,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: colorScheme,
      textTheme: textTheme,
      scaffoldBackgroundColor: darkSurface,
      appBarTheme: AppBarTheme(
        backgroundColor: darkCard,
        foregroundColor: darkTextMain,
        elevation: 0,
        scrolledUnderElevation: 1,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
        titleTextStyle: _textStyle(
          color: darkTextMain,
          fontSize: 20,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.3,
        ),
      ),
      cardTheme: CardThemeData(
        color: darkCard,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: darkBorder),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: darkCard,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: darkBorder),
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: darkCard,
        surfaceTintColor: Colors.transparent,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: darkSubtle,
        hintStyle: const TextStyle(color: darkTextMuted),
        labelStyle: const TextStyle(color: darkTextMuted),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: darkBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: darkBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: darkPrimary, width: 1.8),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: darkDanger),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: darkPrimary,
          foregroundColor: darkSurface,
          minimumSize: const Size(minTapTarget, minTapTarget),
          elevation: 0,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          textStyle: _textStyle(
            color: darkSurface,
            fontSize: 14.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: darkPrimary,
          minimumSize: const Size(minTapTarget, minTapTarget),
          side: const BorderSide(color: darkPrimaryBorder),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          textStyle: _textStyle(
            color: darkPrimary,
            fontSize: 14.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: darkPrimary,
          minimumSize: const Size(minTapTarget, minTapTarget),
          textStyle: _textStyle(
            color: darkPrimary,
            fontSize: 14.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          minimumSize: const WidgetStatePropertyAll<Size>(Size(minTapTarget, 44)),
          shape: WidgetStatePropertyAll<OutlinedBorder>(
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
          side: const WidgetStatePropertyAll<BorderSide>(
            BorderSide(color: darkBorder),
          ),
          backgroundColor: WidgetStateProperty.resolveWith<Color>((states) {
            if (states.contains(WidgetState.selected)) {
              return darkPrimarySoft;
            }
            return darkCard;
          }),
          foregroundColor: WidgetStateProperty.resolveWith<Color>((states) {
            if (states.contains(WidgetState.selected)) {
              return darkPrimary;
            }
            return darkTextMuted;
          }),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: darkSubtle,
        selectedColor: darkPrimarySoft,
        side: const BorderSide(color: darkBorder),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
        labelStyle: _textStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
          color: darkTextMain,
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: darkBorder,
        thickness: 1,
        space: 1,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: darkCard,
        surfaceTintColor: Colors.transparent,
        indicatorColor: darkPrimarySoft,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        height: 68,
        iconTheme: WidgetStateProperty.resolveWith<IconThemeData>((states) {
          if (states.contains(WidgetState.selected)) {
            return const IconThemeData(color: darkPrimary, size: 24);
          }
          return const IconThemeData(color: darkTextMuted, size: 23);
        }),
        labelTextStyle: WidgetStateProperty.resolveWith<TextStyle>((states) {
          if (states.contains(WidgetState.selected)) {
            return _textStyle(
              color: darkPrimary,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            );
          }
          return _textStyle(
            color: darkTextMuted,
            fontSize: 12,
            fontWeight: FontWeight.w500,
          );
        }),
      ),
      snackBarTheme: const SnackBarThemeData(
        backgroundColor: darkSubtle,
        contentTextStyle: TextStyle(color: darkTextMain),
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
