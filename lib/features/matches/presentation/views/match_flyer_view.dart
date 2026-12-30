import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:share_plus/share_plus.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/tournament_theme.dart';

/// Client-side `9:16` PNG flyer generator **strictly for own matches**.
/// Mirrors the web `match-flyer-renderer` workflow using Flutter's [RepaintBoundary]
/// and native OS sharing via `share_plus`.
class MatchFlyerView extends StatefulWidget {
  const MatchFlyerView({
    super.key,
    required this.tourName,
    required this.stageName,
    required this.modality,
    required this.sideALabel,
    required this.sideBLabel,
    required this.scoreLabel,
    this.primaryColor,
    this.secondaryColor,
  });

  final String tourName;
  final String stageName;
  final String modality;
  final String sideALabel;
  final String sideBLabel;
  final String scoreLabel;
  final String? primaryColor;
  final String? secondaryColor;

  @override
  State<MatchFlyerView> createState() => _MatchFlyerViewState();
}

class _MatchFlyerViewState extends State<MatchFlyerView> {
  final _boundaryKey = GlobalKey();
  bool _isSharing = false;

  Future<void> _shareFlyer() async {
    final boundary = _boundaryKey.currentContext?.findRenderObject()
        as RenderRepaintBoundary?;
    if (boundary == null) return;

    setState(() => _isSharing = true);
    try {
      final image = await boundary.toImage(pixelRatio: 3.0);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) return;

      final bytes = byteData.buffer.asUint8List();
      final xFile = XFile.fromData(
        bytes,
        mimeType: 'image/png',
        name: 'tamanaco-match-flyer.png',
      );
      await SharePlus.instance.share(
        ShareParams(
          files: <XFile>[xFile],
          text: '${widget.tourName}: ${widget.sideALabel} vs ${widget.sideBLabel}',
        ),
      );
    } on Exception catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('No se pudo compartir el flyer: $e')),
      );
    } finally {
      if (mounted) {
        setState(() => _isSharing = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = TournamentTheme.fromHex(
      primaryColor: widget.primaryColor,
      secondaryColor: widget.secondaryColor,
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Flyer 9:16')),
      body: SafeArea(
        child: Column(
          children: <Widget>[
            Expanded(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: AspectRatio(
                    aspectRatio: 9 / 16,
                    child: RepaintBoundary(
                      key: _boundaryKey,
                      child: Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(20),
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: <Color>[
                              palette.primary,
                              palette.primary.withValues(alpha: 0.85),
                              const Color(0xFF10241A),
                            ],
                          ),
                        ),
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: <Widget>[
                            Column(
                              children: <Widget>[
                                Image.asset(
                                  'assets/images/tamanaco_logo.png',
                                  width: 72,
                                  fit: BoxFit.contain,
                                  semanticLabel: 'Logo Tamanaco',
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  'TAMANACO TENNIS',
                                  style: TextStyle(
                                    color: palette.secondary,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 2,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  widget.tourName,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 20,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '${widget.stageName} · ${widget.modality}',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: Colors.white.withValues(alpha: 0.78),
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                            Column(
                              children: <Widget>[
                                Text(
                                  widget.sideALabel,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 18,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 8),
                                  child: Text(
                                    'VS',
                                    style: TextStyle(
                                      color: palette.secondary,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 3,
                                    ),
                                  ),
                                ),
                                Text(
                                  widget.sideBLabel,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 18,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                if (widget.scoreLabel.trim().isNotEmpty) ...<Widget>[
                                  const SizedBox(height: 18),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 16,
                                      vertical: 8,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(alpha: 0.14),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Text(
                                      widget.scoreLabel,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 20,
                                        fontWeight: FontWeight.w800,
                                      ).tabular,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            Text(
                              'Partido propio · Portal del Jugador',
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.65),
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
              child: SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _isSharing ? null : _shareFlyer,
                  icon: _isSharing
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.share_outlined),
                  label: const Text('Compartir PNG 9:16'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
