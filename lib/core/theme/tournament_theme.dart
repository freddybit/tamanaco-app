import 'package:flutter/material.dart';

import 'app_theme.dart';

/// Dynamic palette parsed from a tournament's API colors (`primaryColor`,
/// `secondaryColor`, `tertiaryColor`) while guaranteeing readable foreground
/// contrast. Defaults to Tamanaco Blue (primary) and Green (secondary).
final class TournamentTheme {
  const TournamentTheme({
    required this.primary,
    required this.secondary,
    required this.tertiary,
  });

  final Color primary;
  final Color secondary;
  final Color tertiary;

  Color get onPrimary => _contrastText(primary);
  Color get onSecondary => _contrastText(secondary);
  Color get onTertiary => _contrastText(tertiary);

  factory TournamentTheme.fromHex({
    String? primaryColor,
    String? secondaryColor,
    String? tertiaryColor,
  }) {
    return TournamentTheme(
      primary: _parseHex(primaryColor) ?? AppTheme.brandPrimary,
      secondary: _parseHex(secondaryColor) ?? AppTheme.brandSecondary,
      tertiary: _parseHex(tertiaryColor) ?? AppTheme.brandNavy,
    );
  }

  ThemeData applyTo(ThemeData base) {
    final scheme = base.colorScheme.copyWith(
      primary: primary,
      onPrimary: onPrimary,
      secondary: secondary,
      onSecondary: onSecondary,
      tertiary: tertiary,
      onTertiary: onTertiary,
    );
    return base.copyWith(colorScheme: scheme);
  }

  static Color _contrastText(Color background) {
    return background.computeLuminance() > 0.5 ? AppTheme.brandTextMain : Colors.white;
  }

  static Color? _parseHex(String? raw) {
    if (raw == null) {
      return null;
    }
    final cleaned = raw.trim().replaceFirst('#', '');
    if (cleaned.length != 6 && cleaned.length != 8) {
      return null;
    }
    final hex = cleaned.length == 6 ? 'FF$cleaned' : cleaned;
    final value = int.tryParse(hex, radix: 16);
    return value == null ? null : Color(value);
  }
}
