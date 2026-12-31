import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/app_network_image.dart';
import '../../domain/models/match_flyer_data.dart';

const String kTamanacoLogoAsset = 'assets/images/tamanaco_logo.png';

/// Callback signature for fetching raw bytes of a remote image URL.
typedef FlyerImageBytesLoader = Future<Uint8List?> Function(String url);

/// Decoded `dart:ui` images ready for both live [CustomPaint] preview and
/// offscreen `1080×1920` PNG export.
final class MatchFlyerLoadedImages {
  const MatchFlyerLoadedImages({
    this.tamanacoLogo,
    this.tournamentLogo,
    this.sponsorLogo,
    this.playerPhotos = const <String, ui.Image>{},
    this.hadPlayerPhotoFallback = false,
  });

  final ui.Image? tamanacoLogo;
  final ui.Image? tournamentLogo;
  final ui.Image? sponsorLogo;
  final Map<String, ui.Image> playerPhotos;
  final bool hadPlayerPhotoFallback;

  void dispose() {
    final unique = <ui.Image>{
      if (tamanacoLogo != null) tamanacoLogo!,
      if (tournamentLogo != null) tournamentLogo!,
      if (sponsorLogo != null) sponsorLogo!,
      ...playerPhotos.values,
    };
    for (final img in unique) {
      img.dispose();
    }
  }
}

/// Extracts a managed object storage key from a public URL so authenticated
/// `/storage/media?key=...` can be used as a fallback if direct fetch fails.
String? extractManagedStorageKey(String url) {
  final trimmed = url.trim();
  if (trimmed.isEmpty ||
      trimmed.startsWith('/') ||
      trimmed.toLowerCase().startsWith('data:')) {
    return null;
  }
  final clean = trimmed.split(RegExp(r'[?#]')).first;
  final match = RegExp(
    r'((?:players|clubs|tournaments/(?:logos|banners|sponsors)|tournaments)/[^?#]+)$',
    caseSensitive: false,
  ).firstMatch(clean);
  return match?.group(1);
}

Future<ui.Image?> _decodeImageBytes(Uint8List bytes) async {
  try {
    final codec = await ui.instantiateImageCodec(bytes);
    final frame = await codec.getNextFrame();
    codec.dispose();
    return frame.image;
  } catch (_) {
    return null;
  }
}

Future<Uint8List?> _defaultLoadRemoteBytes(
  String resolvedUrl, {
  Dio? authenticatedDio,
}) async {
  if (resolvedUrl.toLowerCase().startsWith('data:image/')) {
    final commaIndex = resolvedUrl.indexOf(',');
    if (commaIndex == -1) return null;
    try {
      return base64Decode(resolvedUrl.substring(commaIndex + 1));
    } on FormatException {
      return null;
    }
  }

  final directDio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 5),
      receiveTimeout: const Duration(seconds: 6),
      responseType: ResponseType.bytes,
    ),
  );
  try {
    final response = await directDio.get<List<int>>(resolvedUrl);
    final data = response.data;
    if (data != null && data.isNotEmpty) {
      return Uint8List.fromList(data);
    }
  } catch (_) {
    // Fall through to authenticated /storage/media proxy if available.
  } finally {
    directDio.close();
  }

  if (authenticatedDio != null) {
    final key = extractManagedStorageKey(resolvedUrl);
    if (key != null) {
      try {
        final response = await authenticatedDio.get<List<int>>(
          '/storage/media',
          queryParameters: <String, Object?>{'key': key},
          options: Options(
            responseType: ResponseType.bytes,
            receiveTimeout: const Duration(seconds: 6),
          ),
        );
        final data = response.data;
        if (data != null && data.isNotEmpty) {
          return Uint8List.fromList(data);
        }
      } catch (_) {
        return null;
      }
    }
  }
  return null;
}

/// Loads all local and remote images referenced by [data] into decoded
/// [ui.Image] objects. Fails silently per image and reports whether any player
/// photo had to fall back to stylized initials.
Future<MatchFlyerLoadedImages> loadMatchFlyerImages(
  MatchFlyerData data, {
  Dio? authenticatedDio,
  FlyerImageBytesLoader? bytesLoader,
}) async {
  ui.Image? tamanacoLogo;
  try {
    final assetData = await rootBundle.load(kTamanacoLogoAsset);
    tamanacoLogo = await _decodeImageBytes(assetData.buffer.asUint8List());
  } catch (_) {
    tamanacoLogo = null;
  }

  final resolvedUrls = <String>{};
  final rawToResolved = <String, String>{};

  void registerUrl(String? raw) {
    if (raw == null || raw.trim().isEmpty) return;
    final resolved = resolveRemoteImageUrl(raw);
    if (resolved != null) {
      rawToResolved[raw] = resolved;
      resolvedUrls.add(resolved);
    }
  }

  registerUrl(data.tournamentLogoUrl);
  registerUrl(data.sponsorImageUrl);

  final playerRawUrls = <String>{};
  for (final pl in <MatchFlyerPlayer>[
    ...data.slot1.players,
    ...data.slot2.players,
  ]) {
    if (pl.photoUrl != null && pl.photoUrl!.trim().isNotEmpty) {
      playerRawUrls.add(pl.photoUrl!);
      registerUrl(pl.photoUrl);
    }
  }

  final decodedByResolved = <String, ui.Image>{};
  await Future.wait(
    resolvedUrls.map((resolved) async {
      final bytes = bytesLoader != null
          ? await bytesLoader(resolved)
          : await _defaultLoadRemoteBytes(
              resolved,
              authenticatedDio: authenticatedDio,
            );
      if (bytes == null || bytes.isEmpty) return;
      final img = await _decodeImageBytes(bytes);
      if (img != null) {
        decodedByResolved[resolved] = img;
      }
    }),
  );

  final tourResolved = data.tournamentLogoUrl != null
      ? rawToResolved[data.tournamentLogoUrl!]
      : null;
  final sponsorResolved = data.sponsorImageUrl != null
      ? rawToResolved[data.sponsorImageUrl!]
      : null;

  final playerPhotos = <String, ui.Image>{};
  var hadPlayerPhotoFallback = false;
  for (final rawUrl in playerRawUrls) {
    final resolved = rawToResolved[rawUrl];
    final img = resolved != null ? decodedByResolved[resolved] : null;
    if (img != null) {
      playerPhotos[rawUrl] = img;
    } else {
      hadPlayerPhotoFallback = true;
    }
  }

  return MatchFlyerLoadedImages(
    tamanacoLogo: tamanacoLogo,
    tournamentLogo:
        tourResolved != null ? decodedByResolved[tourResolved] : null,
    sponsorLogo:
        sponsorResolved != null ? decodedByResolved[sponsorResolved] : null,
    playerPhotos: playerPhotos,
    hadPlayerPhotoFallback: hadPlayerPhotoFallback,
  );
}

/// Renders [data] offscreen at the exact `1080 × 1920` PNG resolution matching
/// Instagram / WhatsApp Stories 9:16.
Future<Uint8List> renderMatchFlyerToPngBytes({
  required MatchFlyerData data,
  required MatchFlyerLoadedImages images,
}) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(
    recorder,
    const Rect.fromLTWH(0, 0, kFlyerWidth, kFlyerHeight),
  );
  MatchFlyerPainter.paintFlyer(canvas, data: data, images: images);

  final picture = recorder.endRecording();
  final image = await picture.toImage(
    kFlyerWidth.toInt(),
    kFlyerHeight.toInt(),
  );
  try {
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    if (byteData == null) {
      throw StateError('No se pudo codificar el flyer a PNG.');
    }
    return byteData.buffer.asUint8List();
  } finally {
    image.dispose();
    picture.dispose();
  }
}

/// Responsive `9:16` preview widget backed by [MatchFlyerPainter], ensuring
/// pixel-for-pixel parity with the exported `1080×1920` PNG.
class MatchFlyerCanvas extends StatelessWidget {
  const MatchFlyerCanvas({
    super.key,
    required this.data,
    required this.images,
    this.borderRadius = 16,
  });

  final MatchFlyerData data;
  final MatchFlyerLoadedImages images;
  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: kFlyerWidth / kFlyerHeight,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius),
        child: CustomPaint(
          painter: MatchFlyerPainter(data: data, images: images),
          isComplex: true,
          willChange: false,
        ),
      ),
    );
  }
}

/// Paints the full 5-layer sports match flyer in `1080×1920` logical coordinates.
class MatchFlyerPainter extends CustomPainter {
  const MatchFlyerPainter({
    required this.data,
    required this.images,
  });

  final MatchFlyerData data;
  final MatchFlyerLoadedImages images;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.scale(size.width / kFlyerWidth, size.height / kFlyerHeight);
    paintFlyer(canvas, data: data, images: images);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant MatchFlyerPainter oldDelegate) {
    return oldDelegate.data != data || oldDelegate.images != images;
  }

  /// Entry point shared by both live preview and offscreen `1080×1920` export.
  static void paintFlyer(
    Canvas canvas, {
    required MatchFlyerData data,
    required MatchFlyerLoadedImages images,
  }) {
    final p = data.primaryColor;
    final s = data.secondaryColor;
    final t = data.tertiaryColor;

    // 1. Dynamic dark sports background with 135° gradient & polygonal slashes
    final bgPaint = Paint()
      ..shader = ui.Gradient.linear(
        Offset.zero,
        const Offset(kFlyerWidth, kFlyerHeight),
        <Color>[kFlyerBaseDark, p, kFlyerBaseDarkBottom],
        const <double>[0.0, 0.45, 1.0],
      );
    canvas.drawRect(
      const Rect.fromLTWH(0, 0, kFlyerWidth, kFlyerHeight),
      bgPaint,
    );

    // Top-left translucent polygon (secondary @ 16%)
    final topLeftPoly = Path()
      ..moveTo(0, 0)
      ..lineTo(740, 0)
      ..lineTo(220, 920)
      ..lineTo(0, 760)
      ..close();
    canvas.drawPath(topLeftPoly, Paint()..color = s.withValues(alpha: 0.16));

    // Bottom-right translucent polygon (tertiary @ 14%)
    final bottomRightPoly = Path()
      ..moveTo(kFlyerWidth, 1140)
      ..lineTo(kFlyerWidth, 1520)
      ..lineTo(420, kFlyerHeight)
      ..lineTo(240, kFlyerHeight)
      ..close();
    canvas.drawPath(
      bottomRightPoly,
      Paint()..color = t.withValues(alpha: 0.14),
    );

    // Sharp top-right accent stripe (tertiary @ 85%)
    final accentStripe = Path()
      ..moveTo(820, 0)
      ..lineTo(860, 0)
      ..lineTo(540, 310)
      ..lineTo(500, 310)
      ..close();
    canvas.drawPath(accentStripe, Paint()..color = t.withValues(alpha: 0.85));

    // Subtle tennis court texture
    _drawCourtTexture(canvas);

    // Soft radial glow behind matchup (center x=540, y=860)
    final glowPaint = Paint()
      ..shader = ui.Gradient.radial(
        const Offset(540, 860),
        540,
        <Color>[
          s.withValues(alpha: 0.34),
          s.withValues(alpha: 0.34),
          kFlyerBaseDark.withValues(alpha: 0),
        ],
        const <double>[0.0, 0.111, 1.0],
      );
    canvas.drawRect(
      const Rect.fromLTWH(0, 320, kFlyerWidth, 1080),
      glowPaint,
    );

    // 2. Header: transparent tournament logo, uppercase title, skewed phase ribbon
    final tourLogo = images.tournamentLogo ?? images.tamanacoLogo;
    if (tourLogo != null) {
      _drawImageContainWithShadow(
        canvas,
        tourLogo,
        const Rect.fromLTWH(340, 44, 400, 236),
        shadowSigma: 14,
      );
    }

    _drawFittedText(
      canvas,
      text: data.tournamentName.toUpperCase(),
      center: const Offset(540, 336),
      maxWidth: 920,
      startSize: 62,
      minSize: 34,
      fontWeight: FontWeight.w900,
      color: Colors.white,
      maxLines: 2,
    );

    // Skewed phase band (skewX(-12°) visual plate, horizontal gradient t -> s)
    final phasePath = _skewedPlatePath(540, 412, 860, 72, 20);
    final bandPaint = Paint()
      ..shader = ui.Gradient.linear(
        const Offset(110, 412),
        const Offset(970, 484),
        <Color>[t, s],
      );
    canvas.drawPath(phasePath, bandPaint);

    _drawFittedText(
      canvas,
      text: data.phaseSubtitle,
      center: const Offset(540, 448),
      maxWidth: 800,
      startSize: 28,
      minSize: 18,
      fontWeight: FontWeight.w800,
      color: pickFlyerContrastColor(t),
      maxLines: 1,
    );

    // 3. Matchup Center: avatars, VS medallion, skewed nameplates, GANADOR tag
    const leftCx = 278.0;
    const rightCx = 802.0;
    const avatarCy = 788.0;

    _drawSlotAvatars(
      canvas,
      cx: leftCx,
      cy: avatarCy,
      slot: data.slot1,
      photoMap: images.playerPhotos,
      primary: p,
      secondary: s,
      tertiary: t,
    );
    _drawSlotAvatars(
      canvas,
      cx: rightCx,
      cy: avatarCy,
      slot: data.slot2,
      photoMap: images.playerPhotos,
      primary: p,
      secondary: s,
      tertiary: t,
    );

    // Central VS medallion
    final vsPath = _skewedPlatePath(540, 738, 128, 98, 18);
    canvas.drawPath(
      vsPath,
      Paint()
        ..color = t.withValues(alpha: 0.55)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14),
    );
    canvas.drawPath(vsPath, Paint()..color = Colors.white);
    canvas.drawPath(
      vsPath,
      Paint()
        ..color = t
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6,
    );
    _drawCenteredSingleLineText(
      canvas,
      text: 'VS',
      center: const Offset(540, 787),
      fontSize: 46,
      fontWeight: FontWeight.w900,
      color: kFlyerBaseDark,
    );

    // Skewed nameplates
    _drawNamePlate(
      canvas,
      cx: leftCx,
      slot: data.slot1,
      secondary: s,
      tertiary: t,
    );
    _drawNamePlate(
      canvas,
      cx: rightCx,
      slot: data.slot2,
      secondary: s,
      tertiary: t,
    );

    // 4. Lower main skewed panel (900 × 296, y=1188, skewPx=26 ≈ skewX(-8°))
    const panelY = 1188.0;
    const panelH = 296.0;
    final panelPath = _skewedPlatePath(540, panelY, 900, panelH, 26);

    canvas.drawPath(
      panelPath,
      Paint()
        ..color = Colors.black.withValues(alpha: 0.48)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 18),
    );
    canvas.drawPath(
      panelPath,
      Paint()..color = Colors.white.withValues(alpha: 0.96),
    );
    canvas.drawPath(
      panelPath,
      Paint()
        ..color = data.isFinished ? kFlyerFinishedGreen : t
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6,
    );

    if (data.showsScorePanel) {
      _drawCenteredSingleLineText(
        canvas,
        text: 'MARCADOR OFICIAL',
        center: const Offset(540, panelY + 56),
        fontSize: 22,
        fontWeight: FontWeight.w700,
        color: const Color(0xFF475569),
      );
      _drawFittedText(
        canvas,
        text: data.scoreDisplay.trim().isEmpty ? '—' : data.scoreDisplay,
        center: const Offset(540, panelY + 150),
        maxWidth: 810,
        startSize: 104,
        minSize: 48,
        fontWeight: FontWeight.w900,
        color: kFlyerBaseDark,
        maxLines: 1,
        tabularFigures: true,
      );
    } else {
      _drawCenteredSingleLineText(
        canvas,
        text: 'FECHA Y SEDE',
        center: const Offset(540, panelY + 56),
        fontSize: 22,
        fontWeight: FontWeight.w700,
        color: const Color(0xFF475569),
      );
      _drawFittedText(
        canvas,
        text: data.scheduleLine.toUpperCase(),
        center: const Offset(540, panelY + 130),
        maxWidth: 800,
        startSize: 56,
        minSize: 30,
        fontWeight: FontWeight.w900,
        color: kFlyerBaseDark,
        maxLines: 1,
        tabularFigures: true,
      );
      if (data.courtLine.trim().isNotEmpty) {
        _drawFittedText(
          canvas,
          text: data.courtLine.toUpperCase(),
          center: const Offset(540, panelY + 190),
          maxWidth: 760,
          startSize: 36,
          minSize: 22,
          fontWeight: FontWeight.w800,
          color: p,
          maxLines: 1,
        );
      }
    }

    // Status badge pill at bottom edge of panel
    final Color badgeBg;
    final Color badgeInk;
    if (data.statusBadgeText == 'FINALIZADO') {
      badgeBg = kFlyerFinishedGreen;
      badgeInk = Colors.white;
    } else if (data.statusBadgeText == 'WALKOVER' ||
        data.statusBadgeText == 'RETIRO') {
      badgeBg = kFlyerWarningAmber;
      badgeInk = Colors.white;
    } else {
      badgeBg = t;
      badgeInk = pickFlyerContrastColor(t);
    }

    final badgePath = _skewedPlatePath(540, panelY + 224, 360, 54, 14);
    canvas.drawPath(badgePath, Paint()..color = badgeBg);
    _drawCenteredSingleLineText(
      canvas,
      text: data.statusBadgeText,
      center: const Offset(540, panelY + 251),
      fontSize: 24,
      fontWeight: FontWeight.w900,
      color: badgeInk,
    );

    // 5. Footer under subtle white divider
    canvas.drawLine(
      const Offset(140, 1544),
      const Offset(940, 1544),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.22)
        ..strokeWidth = 2,
    );

    final tamLogo = images.tamanacoLogo;
    final sponsorLogo = images.sponsorLogo;

    if (sponsorLogo != null) {
      if (tamLogo != null) {
        _drawImageContainWithShadow(
          canvas,
          tamLogo,
          const Rect.fromLTWH(110, 1582, 220, 180),
          shadowSigma: 10,
        );
      }
      _drawLeftAlignedText(
        canvas,
        text: 'TAMANACO',
        origin: const Offset(344, 1658),
        fontSize: 26,
        fontWeight: FontWeight.w900,
        color: Colors.white,
      );
      _drawLeftAlignedText(
        canvas,
        text: 'ASOCIACIÓN DEPORTIVA',
        origin: const Offset(344, 1694),
        fontSize: 18,
        fontWeight: FontWeight.w700,
        color: Colors.white.withValues(alpha: 0.78),
      );

      _drawCenteredSingleLineText(
        canvas,
        text: 'PRESENTADO POR',
        center: const Offset(764, 1642),
        fontSize: 16,
        fontWeight: FontWeight.w700,
        color: Colors.white.withValues(alpha: 0.70),
      );
      final sponsorCard = RRect.fromRectAndRadius(
        const Rect.fromLTWH(646, 1664, 236, 96),
        const Radius.circular(16),
      );
      canvas.drawRRect(
        sponsorCard,
        Paint()..color = Colors.white.withValues(alpha: 0.95),
      );
      _drawImageContain(
        canvas,
        sponsorLogo,
        const Rect.fromLTWH(662, 1674, 204, 76),
      );
    } else {
      if (tamLogo != null) {
        _drawImageContainWithShadow(
          canvas,
          tamLogo,
          const Rect.fromLTWH(390, 1572, 300, 186),
          shadowSigma: 10,
        );
      }
      _drawCenteredSingleLineText(
        canvas,
        text: 'TAMANACO',
        center: const Offset(540, 1802),
        fontSize: 32,
        fontWeight: FontWeight.w900,
        color: Colors.white,
      );
      _drawCenteredSingleLineText(
        canvas,
        text: 'ASOCIACIÓN DEPORTIVA',
        center: const Offset(540, 1838),
        fontSize: 20,
        fontWeight: FontWeight.w700,
        color: Colors.white.withValues(alpha: 0.78),
      );
    }
  }

  static void _drawCourtTexture(Canvas canvas) {
    final linePaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.055)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3;

    // Outer court boundary
    canvas.drawRect(const Rect.fromLTWH(110, 320, 860, 1280), linePaint);
    // Singles sidelines
    canvas.drawRect(const Rect.fromLTWH(215, 320, 650, 1280), linePaint);
    // Service lines
    canvas.drawLine(const Offset(215, 650), const Offset(865, 650), linePaint);
    canvas.drawLine(
      const Offset(215, 1270),
      const Offset(865, 1270),
      linePaint,
    );
    // Center service line
    canvas.drawLine(const Offset(540, 650), const Offset(540, 1270), linePaint);
    // Center marks
    canvas.drawLine(const Offset(540, 320), const Offset(540, 354), linePaint);
    canvas.drawLine(
      const Offset(540, 1566),
      const Offset(540, 1600),
      linePaint,
    );

    // Dashed net line at y = 960
    final netPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.055)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4;
    const dashLen = 16.0;
    const gapLen = 14.0;
    var x = 80.0;
    while (x < 1000.0) {
      final endX = math.min(x + dashLen, 1000.0);
      canvas.drawLine(Offset(x, 960), Offset(endX, 960), netPaint);
      x += dashLen + gapLen;
    }
  }

  static Path _skewedPlatePath(
    double cx,
    double y,
    double w,
    double h,
    double skewPx,
  ) {
    final x0 = cx - w / 2;
    return Path()
      ..moveTo(x0 + skewPx, y)
      ..lineTo(x0 + w + skewPx, y)
      ..lineTo(x0 + w - skewPx, y + h)
      ..lineTo(x0 - skewPx, y + h)
      ..close();
  }

  static void _drawSlotAvatars(
    Canvas canvas, {
    required double cx,
    required double cy,
    required MatchFlyerSlot slot,
    required Map<String, ui.Image> photoMap,
    required Color primary,
    required Color secondary,
    required Color tertiary,
  }) {
    if (slot.players.length >= 2) {
      const r = 104.0;
      const offset = 74.0;
      final p1 = slot.players[0];
      final p2 = slot.players[1];
      _drawCircularAvatar(
        canvas,
        cx: cx - offset,
        cy: cy + 8,
        r: r,
        image: p1.photoUrl != null ? photoMap[p1.photoUrl!] : null,
        initials: p1.initials,
        primary: primary,
        secondary: secondary,
        tertiary: tertiary,
        isWinner: slot.isWinner,
      );
      _drawCircularAvatar(
        canvas,
        cx: cx + offset,
        cy: cy - 8,
        r: r,
        image: p2.photoUrl != null ? photoMap[p2.photoUrl!] : null,
        initials: p2.initials,
        primary: primary,
        secondary: secondary,
        tertiary: tertiary,
        isWinner: slot.isWinner,
      );
      return;
    }

    final p = slot.players.isNotEmpty
        ? slot.players.first
        : const MatchFlyerPlayer(fullName: 'Por definir', initials: 'PD');
    _drawCircularAvatar(
      canvas,
      cx: cx,
      cy: cy,
      r: 144,
      image: p.photoUrl != null ? photoMap[p.photoUrl!] : null,
      initials: p.initials,
      primary: primary,
      secondary: secondary,
      tertiary: tertiary,
      isWinner: slot.isWinner,
    );
  }

  static void _drawCircularAvatar(
    Canvas canvas, {
    required double cx,
    required double cy,
    required double r,
    required ui.Image? image,
    required String initials,
    required Color primary,
    required Color secondary,
    required Color tertiary,
    required bool isWinner,
  }) {
    final center = Offset(cx, cy);

    // Outer luminous glow + ring
    canvas.drawCircle(
      center,
      r + 10,
      Paint()
        ..color = isWinner
            ? tertiary.withValues(alpha: 0.72)
            : secondary.withValues(alpha: 0.45)
        ..maskFilter = MaskFilter.blur(
          BlurStyle.normal,
          isWinner ? 22 : 15,
        ),
    );
    canvas.drawCircle(
      center,
      r + 10,
      Paint()..color = isWinner ? tertiary : secondary,
    );

    // Dark inner gap ring for crisp double-glow border
    canvas.drawCircle(center, r + 5, Paint()..color = kFlyerBaseDark);

    // Avatar interior clipped to circle
    canvas.save();
    final clipPath = Path()..addOval(Rect.fromCircle(center: center, radius: r));
    canvas.clipPath(clipPath);

    final destRect = Rect.fromCircle(center: center, radius: r);
    if (image != null) {
      _drawImageCover(canvas, image, destRect);
    } else {
      final gradPaint = Paint()
        ..shader = ui.Gradient.linear(
          destRect.topLeft,
          destRect.bottomRight,
          <Color>[primary, const Color(0xFF0F172A)],
        );
      canvas.drawRect(destRect, gradPaint);

      canvas.drawCircle(
        Offset(cx + r * 0.45, cy - r * 0.45),
        r * 0.85,
        Paint()
          ..color = tertiary.withValues(alpha: 0.25)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4,
      );

      _drawCenteredSingleLineText(
        canvas,
        text: initials,
        center: Offset(cx, cy + 2),
        fontSize: (r * 0.62).roundToDouble(),
        fontWeight: FontWeight.w900,
        color: Colors.white,
      );
    }
    canvas.restore();

    // Fine translucent white rim
    canvas.drawCircle(
      center,
      r,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.65)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );
  }

  static void _drawNamePlate(
    Canvas canvas, {
    required double cx,
    required MatchFlyerSlot slot,
    required Color secondary,
    required Color tertiary,
  }) {
    final platePath = _skewedPlatePath(cx, 976, 430, 124, 18);
    canvas.drawPath(
      platePath,
      Paint()..color = kFlyerBaseDark.withValues(alpha: 0.88),
    );
    canvas.drawPath(
      platePath,
      Paint()
        ..color = slot.isWinner ? tertiary : secondary.withValues(alpha: 0.85)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4,
    );

    _drawFittedText(
      canvas,
      text: slot.plateTitle.toUpperCase(),
      center: Offset(cx, 1038),
      maxWidth: 384,
      startSize: 34,
      minSize: 20,
      fontWeight: FontWeight.w800,
      color: Colors.white,
      maxLines: 2,
    );

    if (slot.isWinner) {
      final tagPath = _skewedPlatePath(cx, 1110, 196, 36, 10);
      canvas.drawPath(tagPath, Paint()..color = tertiary);
      _drawCenteredSingleLineText(
        canvas,
        text: 'GANADOR',
        center: Offset(cx, 1128),
        fontSize: 18,
        fontWeight: FontWeight.w800,
        color: pickFlyerContrastColor(tertiary),
      );
    }
  }

  static void _drawImageCover(Canvas canvas, ui.Image image, Rect dest) {
    final iw = image.width.toDouble();
    final ih = image.height.toDouble();
    if (iw <= 0 || ih <= 0) return;
    final scale = math.max(dest.width / iw, dest.height / ih);
    final sw = dest.width / scale;
    final sh = dest.height / scale;
    final src = Rect.fromLTWH((iw - sw) / 2, (ih - sh) / 2, sw, sh);
    canvas.drawImageRect(
      image,
      src,
      dest,
      Paint()..filterQuality = FilterQuality.high,
    );
  }

  static void _drawImageContain(Canvas canvas, ui.Image image, Rect dest) {
    final iw = image.width.toDouble();
    final ih = image.height.toDouble();
    if (iw <= 0 || ih <= 0) return;
    final scale = math.min(dest.width / iw, dest.height / ih);
    final rw = iw * scale;
    final rh = ih * scale;
    final dst = Rect.fromLTWH(
      dest.left + (dest.width - rw) / 2,
      dest.top + (dest.height - rh) / 2,
      rw,
      rh,
    );
    canvas.drawImageRect(
      image,
      Rect.fromLTWH(0, 0, iw, ih),
      dst,
      Paint()..filterQuality = FilterQuality.high,
    );
  }

  static void _drawImageContainWithShadow(
    Canvas canvas,
    ui.Image image,
    Rect dest, {
    double shadowSigma = 12,
  }) {
    final iw = image.width.toDouble();
    final ih = image.height.toDouble();
    if (iw <= 0 || ih <= 0) return;
    final scale = math.min(dest.width / iw, dest.height / ih);
    final rw = iw * scale;
    final rh = ih * scale;
    final dst = Rect.fromLTWH(
      dest.left + (dest.width - rw) / 2,
      dest.top + (dest.height - rh) / 2,
      rw,
      rh,
    );
    final src = Rect.fromLTWH(0, 0, iw, ih);

    // Alpha-preserving soft dark drop shadow for transparent PNG logos
    canvas.drawImageRect(
      image,
      src,
      dst.shift(const Offset(0, 4)),
      Paint()
        ..colorFilter = ColorFilter.mode(
          Colors.black.withValues(alpha: 0.45),
          BlendMode.srcIn,
        )
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, shadowSigma),
    );
    canvas.drawImageRect(
      image,
      src,
      dst,
      Paint()..filterQuality = FilterQuality.high,
    );
  }

  static TextStyle _interStyle({
    required double fontSize,
    required FontWeight fontWeight,
    required Color color,
    bool tabularFigures = false,
    double height = 1.12,
  }) {
    final base = TextStyle(
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color,
      height: height,
      fontFeatures: tabularFigures
          ? const <FontFeature>[FontFeature.tabularFigures()]
          : null,
    );
    if (!AppTheme.useGoogleFonts) {
      return base;
    }
    return GoogleFonts.inter(textStyle: base);
  }

  static void _drawFittedText(
    Canvas canvas, {
    required String text,
    required Offset center,
    required double maxWidth,
    required double startSize,
    required double minSize,
    required FontWeight fontWeight,
    required Color color,
    int maxLines = 2,
    bool tabularFigures = false,
  }) {
    final content = text.trim();
    if (content.isEmpty) return;

    var size = startSize;
    TextPainter? bestPainter;

    while (size >= minSize) {
      final tp = TextPainter(
        text: TextSpan(
          text: content,
          style: _interStyle(
            fontSize: size,
            fontWeight: fontWeight,
            color: color,
            tabularFigures: tabularFigures,
          ),
        ),
        textAlign: TextAlign.center,
        textDirection: TextDirection.ltr,
        maxLines: maxLines,
        ellipsis: '…',
      )..layout(maxWidth: maxWidth);

      bestPainter = tp;
      if (!tp.didExceedMaxLines && tp.width <= maxWidth * 1.03) {
        break;
      }
      size -= 3;
    }

    final tp = bestPainter ??
        (TextPainter(
          text: TextSpan(
            text: content,
            style: _interStyle(
              fontSize: minSize,
              fontWeight: fontWeight,
              color: color,
              tabularFigures: tabularFigures,
            ),
          ),
          textAlign: TextAlign.center,
          textDirection: TextDirection.ltr,
          maxLines: maxLines,
          ellipsis: '…',
        )..layout(maxWidth: maxWidth));

    tp.paint(
      canvas,
      Offset(center.dx - tp.width / 2, center.dy - tp.height / 2),
    );
  }

  static void _drawCenteredSingleLineText(
    Canvas canvas, {
    required String text,
    required Offset center,
    required double fontSize,
    required FontWeight fontWeight,
    required Color color,
    bool tabularFigures = false,
  }) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: _interStyle(
          fontSize: fontSize,
          fontWeight: fontWeight,
          color: color,
          tabularFigures: tabularFigures,
          height: 1.0,
        ),
      ),
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();

    tp.paint(
      canvas,
      Offset(center.dx - tp.width / 2, center.dy - tp.height / 2),
    );
  }

  static void _drawLeftAlignedText(
    Canvas canvas, {
    required String text,
    required Offset origin,
    required double fontSize,
    required FontWeight fontWeight,
    required Color color,
  }) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: _interStyle(
          fontSize: fontSize,
          fontWeight: fontWeight,
          color: color,
          height: 1.0,
        ),
      ),
      textAlign: TextAlign.left,
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();

    tp.paint(canvas, Offset(origin.dx, origin.dy - tp.height / 2));
  }
}
