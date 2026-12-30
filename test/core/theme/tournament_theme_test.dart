import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tamanaco_app/core/theme/app_theme.dart';
import 'package:tamanaco_app/core/theme/tournament_theme.dart';
import 'package:tamanaco_app/core/widgets/app_network_image.dart';

void main() {
  test('parses hex colors, picks contrast foreground, and defaults to blue/green', () {
    final theme = TournamentTheme.fromHex(
      primaryColor: '#112233',
      secondaryColor: '#F5E663',
      tertiaryColor: 'invalid',
    );

    expect(theme.primary, const Color(0xFF112233));
    expect(theme.onPrimary, Colors.white);
    expect(theme.secondary, const Color(0xFFF5E663));
    expect(theme.onSecondary, AppTheme.brandTextMain);
    expect(theme.tertiary, AppTheme.brandNavy);

    final fallback = TournamentTheme.fromHex();
    expect(fallback.primary, AppTheme.brandPrimary);
    expect(fallback.secondary, AppTheme.brandSecondary);
  });

  test('resolveRemoteImageUrl handles https, data URIs, and skips web-only /images/', () {
    expect(
      resolveRemoteImageUrl('https://cdn.example.com/photo.webp'),
      'https://cdn.example.com/photo.webp',
    );
    expect(
      resolveRemoteImageUrl('data:image/png;base64,AAAA'),
      'data:image/png;base64,AAAA',
    );
    expect(resolveRemoteImageUrl('/images/logos/tamanaco-logo.webp'), isNull);
    expect(resolveRemoteImageUrl(''), isNull);
    expect(resolveRemoteImageUrl(null), isNull);
  });
}
