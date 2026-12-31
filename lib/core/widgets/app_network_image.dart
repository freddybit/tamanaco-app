import 'dart:convert';

import 'package:flutter/material.dart';

import '../config/env.dart';
import '../theme/app_theme.dart';
import '../theme/tournament_theme.dart';

/// Resolves image URLs returned by the backend safely for mobile rendering.
///
/// - Full `http(s)://` URLs are returned as-is.
/// - `data:image/...` URIs are supported via `Image.memory` (see helpers).
/// - Web-only static paths like `/images/logos/tamanaco-logo.webp` return `null`
///   so callers cleanly fall back to the bundled Flutter asset.
/// - Other leading `/` paths are prefixed with `Env.normalizedApiBaseUrl`.
String? resolveRemoteImageUrl(String? rawUrl) {
  if (rawUrl == null) return null;
  final trimmed = rawUrl.trim();
  if (trimmed.isEmpty) return null;

  if (trimmed.startsWith('http://') ||
      trimmed.startsWith('https://') ||
      trimmed.toLowerCase().startsWith('data:image/')) {
    return trimmed;
  }

  if (trimmed.startsWith('/images/')) {
    return null;
  }

  if (trimmed.startsWith('/') && Env.isApiConfigured) {
    return '${Env.normalizedApiBaseUrl}$trimmed';
  }

  return null;
}

/// Returns an [ImageProvider] for `http(s)://` URLs or `data:image/...` URIs,
/// or `null` when [rawUrl] cannot be resolved to a displayable image.
ImageProvider<Object>? resolveRemoteImageProvider(String? rawUrl) =>
    _imageProviderFor(rawUrl);

ImageProvider<Object>? _imageProviderFor(String? rawUrl) {
  final resolved = resolveRemoteImageUrl(rawUrl);
  if (resolved == null) return null;

  if (resolved.toLowerCase().startsWith('data:image/')) {
    final commaIndex = resolved.indexOf(',');
    if (commaIndex == -1) return null;
    try {
      final bytes = base64Decode(resolved.substring(commaIndex + 1));
      return MemoryImage(bytes);
    } on FormatException {
      return null;
    }
  }
  return NetworkImage(resolved);
}

/// Opens a zoomable fullscreen lightbox dialog for a player or tournament photo.
Future<void> showPhotoLightbox(
  BuildContext context, {
  required String imageUrl,
  required String title,
}) async {
  final resolved = resolveRemoteImageUrl(imageUrl);
  if (resolved == null) return;

  final provider = _imageProviderFor(resolved);
  if (provider == null) return;

  await showDialog<void>(
    context: context,
    barrierColor: Colors.black.withValues(alpha: 0.92),
    builder: (dialogContext) => Dialog.fullscreen(
      backgroundColor: Colors.transparent,
      child: SafeArea(
        child: Stack(
          children: <Widget>[
            Positioned.fill(
              child: InteractiveViewer(
                minScale: 0.8,
                maxScale: 4.0,
                child: Center(
                  child: Image(
                    image: provider,
                    fit: BoxFit.contain,
                    errorBuilder: (_, _, _) => const Column(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Icon(
                          Icons.broken_image_outlined,
                          size: 48,
                          color: Colors.white70,
                        ),
                        SizedBox(height: 8),
                        Text(
                          'No se pudo cargar la imagen',
                          style: TextStyle(color: Colors.white70),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              top: 8,
              left: 16,
              right: 8,
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Cerrar',
                    style: IconButton.styleFrom(
                      backgroundColor: Colors.black.withValues(alpha: 0.45),
                      foregroundColor: Colors.white,
                      minimumSize: const Size(
                        AppTheme.minTapTarget,
                        AppTheme.minTapTarget,
                      ),
                    ),
                    onPressed: () => Navigator.of(dialogContext).pop(),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Circular player avatar that displays `photoUrl` when available and falls
/// back cleanly to 2-letter initials on loading failure or missing photo.
class PlayerAvatar extends StatelessWidget {
  const PlayerAvatar({
    super.key,
    required this.name,
    this.photoUrl,
    this.radius = 24,
    this.ringColor,
    this.backgroundColor,
    this.foregroundColor,
    this.heroTag,
  });

  final String name;
  final String? photoUrl;
  final double radius;
  final Color? ringColor;
  final Color? backgroundColor;
  final Color? foregroundColor;
  final String? heroTag;

  String get _initials {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return 'J';
    if (parts.length == 1) {
      return parts.first
          .substring(0, parts.first.length >= 2 ? 2 : 1)
          .toUpperCase();
    }
    return '${parts.first[0]}${parts[1][0]}'.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final bg = backgroundColor ?? scheme.primaryContainer;
    final fg = foregroundColor ?? scheme.primary;
    final size = radius * 2;
    final resolved = resolveRemoteImageUrl(photoUrl);

    Widget fallback() => Container(
          width: size,
          height: size,
          color: bg,
          alignment: Alignment.center,
          child: Text(
            _initials,
            style: TextStyle(
              color: fg,
              fontWeight: FontWeight.w800,
              fontSize: (radius * 0.68).clamp(11, 28),
            ),
          ),
        );

    Widget imageContent;
    if (resolved == null) {
      imageContent = fallback();
    } else if (resolved.toLowerCase().startsWith('data:image/')) {
      final provider = _imageProviderFor(resolved);
      imageContent = provider == null
          ? fallback()
          : Image(
              image: provider,
              width: size,
              height: size,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => fallback(),
            );
    } else {
      imageContent = Image.network(
        resolved,
        width: size,
        height: size,
        fit: BoxFit.cover,
        loadingBuilder: (context, child, loadingProgress) {
          if (loadingProgress == null) return child;
          return fallback();
        },
        errorBuilder: (_, _, _) => fallback(),
      );
    }

    final avatar = Container(
      width: size + (ringColor != null ? 4 : 0),
      height: size + (ringColor != null ? 4 : 0),
      padding: EdgeInsets.all(ringColor != null ? 2 : 0),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: ringColor != null
            ? Border.all(color: ringColor!, width: 1.8)
            : null,
      ),
      child: ClipOval(child: imageContent),
    );

    if (heroTag == null || heroTag!.isEmpty) {
      return avatar;
    }
    return Hero(tag: heroTag!, child: avatar);
  }
}

/// Tournament banner image with branded blue/green gradient fallback and dark
/// scrim when displaying an overlay.
class TournamentBannerImage extends StatelessWidget {
  const TournamentBannerImage({
    super.key,
    this.bannerUrl,
    required this.palette,
    this.height = 112,
    this.showScrim = true,
  });

  final String? bannerUrl;
  final TournamentTheme palette;
  final double height;
  final bool showScrim;

  @override
  Widget build(BuildContext context) {
    final resolved = resolveRemoteImageUrl(bannerUrl);

    Widget fallbackGradient() => Container(
          height: height,
          width: double.infinity,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: <Color>[
                palette.primary,
                Color.lerp(palette.primary, palette.secondary, 0.55) ??
                    palette.secondary,
              ],
            ),
          ),
        );

    return SizedBox(
      height: height,
      width: double.infinity,
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          fallbackGradient(),
          if (resolved != null &&
              !resolved.toLowerCase().startsWith('data:image/'))
            Image.network(
              resolved,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => const SizedBox.shrink(),
            )
          else if (resolved != null)
            Builder(
              builder: (_) {
                final provider = _imageProviderFor(resolved);
                if (provider == null) return const SizedBox.shrink();
                return Image(
                  image: provider,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => const SizedBox.shrink(),
                );
              },
            ),
          if (showScrim && resolved != null)
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: <Color>[
                    Colors.black.withValues(alpha: 0.14),
                    Colors.black.withValues(alpha: 0.56),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Rounded tournament logo that displays the remote `logoUrl` or gracefully
/// falls back to the bundled Tamanaco logo asset.
class TournamentLogoImage extends StatelessWidget {
  const TournamentLogoImage({
    super.key,
    this.logoUrl,
    this.size = 48,
    this.borderRadius = 12,
    this.borderColor,
    this.heroTag,
  });

  final String? logoUrl;
  final double size;
  final double borderRadius;
  final Color? borderColor;
  final String? heroTag;

  @override
  Widget build(BuildContext context) {
    final resolved = resolveRemoteImageUrl(logoUrl);
    final isDark = AppTheme.isDark(context);

    Widget assetFallback() => Padding(
          padding: const EdgeInsets.all(4),
          child: Image.asset(
            'assets/images/tamanaco_logo.png',
            fit: BoxFit.contain,
            semanticLabel: 'Logo Tamanaco',
          ),
        );

    Widget content;
    if (resolved == null) {
      content = assetFallback();
    } else if (resolved.toLowerCase().startsWith('data:image/')) {
      final provider = _imageProviderFor(resolved);
      content = provider == null
          ? assetFallback()
          : Image(
              image: provider,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => assetFallback(),
            );
    } else {
      content = Image.network(
        resolved,
        fit: BoxFit.cover,
        loadingBuilder: (context, child, loadingProgress) {
          if (loadingProgress == null) return child;
          return assetFallback();
        },
        errorBuilder: (_, _, _) => assetFallback(),
      );
    }

    final logo = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(color: borderColor ?? AppTheme.borderColor(context)),
        boxShadow: isDark
            ? null
            : <BoxShadow>[
                BoxShadow(
                  color: AppTheme.brandNavy.withValues(alpha: 0.08),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
      ),
      clipBehavior: Clip.antiAlias,
      child: content,
    );

    if (heroTag == null || heroTag!.isEmpty) {
      return logo;
    }
    return Hero(tag: heroTag!, child: logo);
  }
}
