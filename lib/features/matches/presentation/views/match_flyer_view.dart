import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../../core/network/dio_client.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../tournaments/domain/models/portal_tournament.dart';
import '../../../tournaments/presentation/view_models/tournaments_view_model.dart';
import '../../domain/models/match_flyer_data.dart';
import '../widgets/match_flyer_canvas.dart';

/// Callback override used in widget tests to intercept PNG share payloads.
typedef MatchFlyerShareCallback = Future<void> Function(
  Uint8List pngBytes,
  String filename,
  String shareText,
);

/// Native `9:16` (`1080×1920`) match flyer preview and PNG exporter **strictly
/// for the signed-in player's own matches**.
///
/// Mirrors `front-tamanaco`'s `match-flyer-modal` and `match-flyer-renderer.util.ts`
/// 1:1 using [MatchFlyerCanvas] for both live preview and offscreen PNG rendering.
class MatchFlyerView extends StatefulWidget {
  const MatchFlyerView({
    super.key,
    required this.data,
    this.tourKey,
    this.matchKey,
    this.hydrateFromTournamentDetail = false,
    this.imageBytesLoader,
    this.onShareOverride,
  });

  final MatchFlyerData data;

  /// Optional tournament/match keys used to enrich branding and player photos
  /// from `GET /tournaments/portal/:tourKey` (or offline cache) when opened
  /// from compact list endpoints like `PendingResultsView`.
  final int? tourKey;
  final int? matchKey;
  final bool hydrateFromTournamentDetail;

  /// Optional test hook for decoding remote images without hitting the network.
  final FlyerImageBytesLoader? imageBytesLoader;

  /// Optional test hook for verifying exported PNG bytes without OS share sheet.
  final MatchFlyerShareCallback? onShareOverride;

  @override
  State<MatchFlyerView> createState() => _MatchFlyerViewState();
}

class _MatchFlyerViewState extends State<MatchFlyerView> {
  late MatchFlyerData _baseData;
  late final TextEditingController _scheduleController;
  late final TextEditingController _courtController;

  MatchFlyerLoadedImages _images = const MatchFlyerLoadedImages();
  bool _isLoadingAssets = true;
  bool _isSharing = false;
  bool _fallbackNotified = false;
  bool _userEditedSchedule = false;
  bool _userEditedCourt = false;
  int _loadEpoch = 0;

  @override
  void initState() {
    super.initState();
    _baseData = widget.data;
    final initialSchedule =
        _baseData.scheduleLine.toLowerCase() == 'fecha por confirmar'
            ? ''
            : _baseData.scheduleLine;
    _scheduleController = TextEditingController(text: initialSchedule);
    _courtController = TextEditingController(text: _baseData.courtLine);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _loadAssets(_baseData);
      if (widget.hydrateFromTournamentDetail &&
          widget.tourKey != null &&
          widget.matchKey != null) {
        _hydrateFromTournamentDetail(widget.tourKey!, widget.matchKey!);
      }
    });
  }

  @override
  void dispose() {
    _scheduleController.dispose();
    _courtController.dispose();
    _images.dispose();
    super.dispose();
  }

  MatchFlyerData get _effectiveData {
    if (_baseData.isFinished || _baseData.showsScorePanel) {
      return _baseData;
    }
    final customSchedule = _scheduleController.text.trim();
    final customCourt = _courtController.text.trim();
    return _baseData.copyWith(
      scheduleLine: customSchedule.isNotEmpty
          ? customSchedule
          : (_userEditedSchedule ? 'Fecha por confirmar' : _baseData.scheduleLine),
      courtLine: _userEditedCourt ? customCourt : _baseData.courtLine,
    );
  }

  Future<void> _loadAssets(MatchFlyerData target) async {
    final epoch = ++_loadEpoch;
    final dio = context.read<DioClient?>()?.dio;
    if (mounted) {
      setState(() => _isLoadingAssets = true);
    }

    final loaded = await loadMatchFlyerImages(
      target,
      authenticatedDio: dio,
      bytesLoader: widget.imageBytesLoader,
    );

    if (!mounted || epoch != _loadEpoch) {
      loaded.dispose();
      return;
    }

    final previous = _images;
    setState(() {
      _images = loaded;
      _isLoadingAssets = false;
    });
    previous.dispose();

    if (loaded.hadPlayerPhotoFallback && !_fallbackNotified && mounted) {
      _fallbackNotified = true;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Una o más fotos no pudieron descargarse y se reemplazaron por iniciales.',
          ),
        ),
      );
    }
  }

  Future<void> _hydrateFromTournamentDetail(int tourKey, int matchKey) async {
    final tournamentsVm = context.read<TournamentsViewModel?>();
    if (tournamentsVm == null) return;

    try {
      final result =
          await tournamentsVm.repository.fetchTournamentDetail(tourKey);
      if (!mounted) return;
      final detail = result.detail;

      PortalStageMatch? matched;
      for (final m in detail.myMatches) {
        if (m.matchKey == matchKey) {
          matched = m;
          break;
        }
      }
      if (matched == null) {
        for (final st in detail.stages) {
          for (final m in st.matches) {
            if (m.matchKey == matchKey) {
              matched = m;
              break;
            }
          }
          if (matched != null) break;
        }
      }

      if (matched == null) return;

      final proposal = matched.activeProposal;
      final effectiveStatus = matched.status.toUpperCase() == 'PENDING' &&
              proposal?.proposedStatus != null
          ? proposal!.proposedStatus!
          : matched.status;
      final effectiveSets = matched.sets.isNotEmpty
          ? matched.sets
          : (proposal?.proposedSets ?? const []);
      final s1Winner = matched.winnerParticipationKey != null
          ? matched.winnerParticipationKey == matched.slot1ParticipationKey
          : proposal?.winnerSlot == 1;
      final s2Winner = matched.winnerParticipationKey != null
          ? matched.winnerParticipationKey == matched.slot2ParticipationKey
          : proposal?.winnerSlot == 2;

      final enriched = buildMatchFlyerData(
        tourName: detail.tournament.tourName,
        modality: detail.tournament.modality,
        logoUrl: detail.tournament.logoUrl,
        sponsorImageUrl: detail.tournament.sponsorImageUrl,
        primaryColor: detail.tournament.primaryColor,
        secondaryColor: detail.tournament.secondaryColor,
        tertiaryColor: detail.tournament.tertiaryColor,
        categoryName: detail.tournament.categoryName,
        stageKey: matched.stageKey,
        stageName: matched.stageName,
        stageFormat: matched.stageFormat,
        roundNumber: matched.roundNumber,
        stages: detail.stages,
        participations: detail.participations,
        status: effectiveStatus,
        isWalkover: matched.isWalkover ||
            effectiveStatus.toUpperCase() == 'WALKOVER',
        isRetired:
            matched.isRetired || effectiveStatus.toUpperCase() == 'RETIRED',
        slot1ParticipationKey: matched.slot1ParticipationKey,
        slot2ParticipationKey: matched.slot2ParticipationKey,
        slot1Label: matched.sideALabel,
        slot2Label: matched.sideBLabel,
        slot1SeedNumber: matched.slot1SeedNumber,
        slot2SeedNumber: matched.slot2SeedNumber,
        slot1IsWinner: s1Winner,
        slot2IsWinner: s2Winner,
        sets: effectiveSets,
        fallbackScoreLabel: matched.scoreLabel ?? proposal?.scoreFormatted,
        scheduledAt: matched.scheduledAt,
        pitchName: matched.pitchName,
      );

      setState(() {
        _baseData = enriched;
        if (!_userEditedSchedule &&
            enriched.scheduleLine.toLowerCase() != 'fecha por confirmar') {
          _scheduleController.text = enriched.scheduleLine;
        }
        if (!_userEditedCourt && enriched.courtLine.isNotEmpty) {
          _courtController.text = enriched.courtLine;
        }
      });

      await _loadAssets(enriched);
    } catch (_) {
      // Non-fatal: keep rendering with initial data already provided.
    }
  }

  Future<void> _shareFlyer() async {
    if (_isSharing) return;
    final data = _effectiveData;
    setState(() => _isSharing = true);
    try {
      final pngBytes = await renderMatchFlyerToPngBytes(
        data: data,
        images: _images,
      );
      final filename = data.filename;
      final shareText =
          '${data.tournamentName}: ${data.slot1.label} vs ${data.slot2.label}';

      if (widget.onShareOverride != null) {
        await widget.onShareOverride!(pngBytes, filename, shareText);
      } else {
        final xFile = XFile.fromData(
          pngBytes,
          mimeType: 'image/png',
          name: filename,
        );
        await SharePlus.instance.share(
          ShareParams(
            files: <XFile>[xFile],
            text: shareText,
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('No se pudo exportar el flyer: $e')),
      );
    } finally {
      if (mounted) {
        setState(() => _isSharing = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = _effectiveData;
    final showScheduleOverrides = !data.isFinished && !data.showsScorePanel;
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Flyer 9:16'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 310),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(16),
                          boxShadow: <BoxShadow>[
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.24),
                              blurRadius: 20,
                              offset: const Offset(0, 8),
                            ),
                          ],
                        ),
                        child: Stack(
                          children: <Widget>[
                            MatchFlyerCanvas(
                              data: data,
                              images: _images,
                              borderRadius: 16,
                            ),
                            if (_isLoadingAssets)
                              Positioned(
                                top: 10,
                                right: 10,
                                child: Container(
                                  padding: const EdgeInsets.all(6),
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.5),
                                    shape: BoxShape.circle,
                                  ),
                                  child: const SizedBox(
                                    width: 14,
                                    height: 14,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Card(
                    margin: EdgeInsets.zero,
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: <Widget>[
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 9,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: scheme.primaryContainer,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  '1080 × 1920 px · PNG · 9:16',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: scheme.onPrimaryContainer,
                                  ).tabular,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            data.filename,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.headingColor(context),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Historia Instagram / WhatsApp con la paleta oficial del torneo.',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppTheme.textMuted(context),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (showScheduleOverrides) ...<Widget>[
                    const SizedBox(height: 14),
                    TextField(
                      controller: _scheduleController,
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(
                        labelText: 'Fecha y hora (opcional)',
                        hintText: 'Ej. 30 DIC · 4:00 PM',
                        prefixIcon: Icon(Icons.schedule_outlined),
                      ),
                      onChanged: (_) {
                        setState(() => _userEditedSchedule = true);
                      },
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _courtController,
                      textInputAction: TextInputAction.done,
                      decoration: const InputDecoration(
                        labelText: 'Cancha (opcional)',
                        hintText: 'Ej. Cancha Central',
                        prefixIcon: Icon(Icons.sports_tennis_outlined),
                      ),
                      onChanged: (_) {
                        setState(() => _userEditedCourt = true);
                      },
                    ),
                  ],
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: ElevatedButton.icon(
                      onPressed: _isSharing ? null : _shareFlyer,
                      icon: _isSharing
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.share_outlined),
                      label: Text(
                        _isSharing
                            ? 'Generando PNG 1080×1920...'
                            : 'Compartir PNG 9:16',
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
