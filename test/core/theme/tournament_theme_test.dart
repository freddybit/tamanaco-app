import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tamanaco_app/core/theme/app_theme.dart';
import 'package:tamanaco_app/core/theme/tournament_theme.dart';

void main() {
  test('parses hex colors and picks readable contrast foreground', () {
    final theme = TournamentTheme.fromHex(
      primaryColor: '#112233',
      secondaryColor: '#F5E663',
      tertiaryColor: 'invalid',
    );

    expect(theme.primary, const Color(0xFF112233));
    expect(theme.onPrimary, Colors.white);
    expect(theme.secondary, const Color(0xFFF5E663));
    expect(theme.onSecondary, Colors.black87);
    expect(theme.tertiary, AppTheme.brandPrimary);
  });
}
