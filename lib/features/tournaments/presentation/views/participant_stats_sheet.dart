import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/network/api_exception.dart';
import '../../../../core/network/connectivity_service.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/tournament_theme.dart';
import '../../../../core/widgets/app_network_image.dart';
import '../../../../core/widgets/async_state_view.dart';
import '../../../../core/widgets/cache_banner.dart';
import '../../../../core/widgets/shimmer_skeleton.dart';
import '../../domain/models/portal_tournament.dart';
import '../view_models/tournaments_view_model.dart';

/// Opens a scrollable bottom sheet displaying standing details and detailed
/// tournament statistics for a specific participant
/// (`GET /tournaments/portal/:tourKey/participants/:parKey/stats`).
Future<void> showParticipantStatsSheet(
  BuildContext context, {
  required int tourKey,
  int? partKey,
  required String participantLabel,
  List<PortalParticipantPlayer> players = const <PortalParticipantPlayer>[],
  required TournamentTheme palette,
  PortalStandingRow? standingRow,
  String? standingContextLabel,
  List<String> appliedTiebreakers = const <String>[],
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
    ),
    builder: (_) => _ParticipantStatsSheet(
      tourKey: tourKey,
      partKey: partKey,
      participantLabel: participantLabel,
      initialPlayers: players,
      palette: palette,
      standingRow: standingRow,
      standingContextLabel: standingContextLabel,
      appliedTiebreakers: appliedTiebreakers,
    ),
  );
}

class _ParticipantStatsSheet extends StatefulWidget {
  const _ParticipantStatsSheet({
    required this.tourKey,
    this.partKey,
    required this.participantLabel,
    required this.initialPlayers,
    required this.palette,
    this.standingRow,
    this.standingContextLabel,
    this.appliedTiebreakers = const <String>[],
  });

  final int tourKey;
  final int? partKey;
  final String participantLabel;
  final List<PortalParticipantPlayer> initialPlayers;
  final TournamentTheme palette;
  final PortalStandingRow? standingRow;
  final String? standingContextLabel;
  final List<String> appliedTiebreakers;

  @override
  State<_ParticipantStatsSheet> createState() => _ParticipantStatsSheetState();
}

class _ParticipantStatsSheetState extends State<_ParticipantStatsSheet> {
  ViewStatus _status = ViewStatus.loading;
  ParticipantTournamentStats? _stats;
  bool _isFromCache = false;
  DateTime? _cachedAt;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (widget.partKey == null) {
      setState(() => _status = ViewStatus.empty);
      return;
    }

    final vm = context.read<TournamentsViewModel?>();
    if (vm == null) {
      setState(() => _status = ViewStatus.empty);
      return;
    }

    setState(() {
      _status = ViewStatus.loading;
      _errorMessage = null;
    });

    try {
      final result = await vm.repository.fetchParticipantStats(
        widget.tourKey,
        widget.partKey!,
      );
      if (!mounted) return;
      setState(() {
        _stats = result.stats;
        _isFromCache = result.isFromCache;
        _cachedAt = result.cachedAt;
        _status = ViewStatus.success;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.message;
        _status = ViewStatus.error;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'No se pudieron cargar las estadísticas del jugador.';
        _status = ViewStatus.error;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isOnline = context.watch<ConnectivityService?>()?.isOnline ?? true;
    final isDark = AppTheme.isDark(context);
    final stats = _stats;
    final primary = isDark
        ? Theme.of(context).colorScheme.primary
        : widget.palette.primary;
    final secondary = isDark
        ? Theme.of(context).colorScheme.secondary
        : widget.palette.secondary;

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.78,
      minChildSize: 0.45,
      maxChildSize: 0.94,
      builder: (context, scrollController) {
        return Column(
          children: <Widget>[
            Container(
              width: 40,
              height: 4,
              margin: const EdgeInsets.only(top: 10, bottom: 8),
              decoration: BoxDecoration(
                color: AppTheme.borderColor(context),
                borderRadius: BorderRadius.circular(999),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 8, 10),
              child: Row(
                children: <Widget>[
                  _ParticipantsAvatarStack(
                    players: widget.initialPlayers,
                    fallbackName: widget.participantLabel,
                    ringColor: primary,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          stats?.label.isNotEmpty == true
                              ? stats!.label
                              : widget.participantLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.headingColor(context),
                          ),
                        ),
                        if (stats != null)
                          Text(
                            <String?>[
                              stats.tourName,
                              stats.modality,
                              stats.categoryName,
                            ]
                                .whereType<String>()
                                .where((s) => s.isNotEmpty)
                                .join(' · '),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              color: AppTheme.textMuted(context),
                            ),
                          ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Cerrar',
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            CacheBanner(
              isFromCache: _isFromCache,
              isOnline: isOnline,
              cachedAt: _cachedAt,
              onRefresh: isOnline && widget.partKey != null ? _load : null,
            ),
            Expanded(
              child: ListView(
                controller: scrollController,
                padding: const EdgeInsets.all(16),
                children: <Widget>[
                  if (widget.standingRow != null) ...<Widget>[
                    _StandingRowModalSummary(
                      row: widget.standingRow!,
                      contextLabel: widget.standingContextLabel,
                      appliedTiebreakers: widget.appliedTiebreakers,
                    ),
                    if (widget.partKey != null) const SizedBox(height: 16),
                  ],
                  if (widget.partKey != null) ...<Widget>[
                    if (_status == ViewStatus.success && stats != null) ...<Widget>[
                      if (stats.players.isNotEmpty ||
                          stats.totals.byes > 0 ||
                          stats.totals.pending > 0) ...<Widget>[
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: <Widget>[
                                ...stats.players.map(
                                  (pl) => Chip(
                                    avatar: Icon(
                                      Icons.person_outline,
                                      size: 14,
                                      color: Theme.of(context)
                                          .colorScheme
                                          .primary,
                                    ),
                                    label: Text(
                                      pl.rankingPosition != null
                                          ? '${pl.fullName} · #${pl.rankingPosition}'
                                          : pl.fullName,
                                    ),
                                    visualDensity: VisualDensity.compact,
                                  ),
                                ),
                                if (stats.totals.byes > 0)
                                  Chip(
                                    label: Text('${stats.totals.byes} BYE'),
                                    visualDensity: VisualDensity.compact,
                                  ),
                                if (stats.totals.pending > 0)
                                  Chip(
                                    label: Text(
                                      '${stats.totals.pending} pendiente(s)',
                                    ),
                                    backgroundColor: isDark
                                        ? AppTheme.darkWarningSoft
                                        : AppTheme.brandWarningSoft,
                                    labelStyle: TextStyle(
                                      color: isDark
                                          ? AppTheme.darkWarning
                                          : AppTheme.brandWarning,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 12,
                                    ),
                                    visualDensity: VisualDensity.compact,
                                  ),
                              ],
                            ),
                            const SizedBox(height: 14),
                          ],
                          _EffectivenessBarCard(
                            title: 'Partidos',
                            pct: stats.totals.winPct,
                            color: primary,
                            statsLine:
                                'PJ ${stats.totals.played} · PG ${stats.totals.won} · PP ${stats.totals.lost}',
                          ),
                          const SizedBox(height: 10),
                          _EffectivenessBarCard(
                            title: 'Sets',
                            pct: stats.totals.setsWinPct,
                            color: secondary,
                            statsLine:
                                'SJ ${stats.totals.setsPlayed} · SG ${stats.totals.setsWon} · SP ${stats.totals.setsLost} · Dif ${stats.totals.setsDiff >= 0 ? '+' : ''}${stats.totals.setsDiff}',
                          ),
                          const SizedBox(height: 10),
                          _EffectivenessBarCard(
                            title: 'Games',
                            pct: stats.totals.gamesWinPct,
                            color: AppTheme.headingColor(context),
                            statsLine:
                                'GJ ${stats.totals.gamesPlayed} · GG ${stats.totals.gamesWon} · GP ${stats.totals.gamesLost} · Dif ${stats.totals.gamesDiff >= 0 ? '+' : ''}${stats.totals.gamesDiff}',
                          ),
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: <Widget>[
                              _MiniMetricBadge(
                                label:
                                    'WO: ${stats.totals.walkoverWins}-${stats.totals.walkoverLosses}',
                              ),
                              _MiniMetricBadge(
                                label:
                                    'Retiros: ${stats.totals.retiredWins}-${stats.totals.retiredLosses}',
                              ),
                              _MiniMetricBadge(
                                label:
                                    'TB: ${stats.totals.tiebreaksWon}-${stats.totals.tiebreaksLost}',
                              ),
                              if (stats.totals.superTiebreaksWon > 0 ||
                                  stats.totals.superTiebreaksLost > 0)
                                _MiniMetricBadge(
                                  label:
                                      'Super TB: ${stats.totals.superTiebreaksWon}-${stats.totals.superTiebreaksLost}',
                                ),
                              _MiniMetricBadge(
                                label:
                                    'Prom. games/PJ: ${stats.totals.avgGamesWonPerMatch.toStringAsFixed(1)} - ${stats.totals.avgGamesLostPerMatch.toStringAsFixed(1)}',
                              ),
                            ],
                          ),
                          if (stats.stages.isNotEmpty) ...<Widget>[
                            const SizedBox(height: 18),
                            Text(
                              'Desglose por fase',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w800,
                                color: AppTheme.headingColor(context),
                              ),
                            ),
                            const SizedBox(height: 8),
                            ...stats.stages.map(
                              (st) => Card(
                                margin: const EdgeInsets.only(bottom: 8),
                                child: Padding(
                                  padding: const EdgeInsets.all(12),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: <Widget>[
                                      Row(
                                        children: <Widget>[
                                          Expanded(
                                            child: Text(
                                              st.stageName,
                                              style: TextStyle(
                                                fontWeight: FontWeight.w700,
                                                color: AppTheme.headingColor(
                                                  context,
                                                ),
                                              ),
                                            ),
                                          ),
                                          Text(
                                            '${st.winPct.toStringAsFixed(1)}%',
                                            style: TextStyle(
                                              color: primary,
                                              fontWeight: FontWeight.w800,
                                            ).tabular,
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        'P: ${st.won}-${st.lost} · Sets: ${st.setsWon}-${st.setsLost} · Games: ${st.gamesWon}-${st.gamesLost}',
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          color: AppTheme.textMuted(context),
                                        ).tabular,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ],
                          const SizedBox(height: 18),
                          Text(
                            'Partidos en este torneo (${stats.matches.length})',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w800,
                              color: AppTheme.headingColor(context),
                            ),
                          ),
                          const SizedBox(height: 8),
                          if (stats.matches.isEmpty)
                            Card(
                              child: Padding(
                                padding: const EdgeInsets.all(16),
                                child: Center(
                                  child: Text(
                                    'Aún no hay partidos disputados en este torneo.',
                                    style: TextStyle(
                                      color: AppTheme.textMuted(context),
                                    ),
                                  ),
                                ),
                              ),
                            )
                          else
                            ...stats.matches.map((m) {
                              final (badge, color) = switch (m.outcome) {
                                'WIN' => (
                                    'Victoria',
                                    isDark
                                        ? AppTheme.darkSecondary
                                        : AppTheme.brandSecondary,
                                  ),
                                'LOSS' => (
                                    'Derrota',
                                    isDark
                                        ? AppTheme.darkDanger
                                        : AppTheme.brandDanger,
                                  ),
                                'BYE' => ('BYE', AppTheme.textMuted(context)),
                                _ => (
                                    'Pendiente',
                                    isDark
                                        ? AppTheme.darkWarning
                                        : AppTheme.brandWarning,
                                  ),
                              };
                              final stagePrefix = m.parentStageName != null
                                  ? '${m.parentStageName} · ${m.stageName}'
                                  : m.stageName;
                              return Card(
                                margin: const EdgeInsets.only(bottom: 8),
                                child: ListTile(
                                  title: Text(
                                    'vs ${m.opponentLabel}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: AppTheme.headingColor(context),
                                    ),
                                  ),
                                  subtitle: Text(
                                    '$stagePrefix · R${m.roundNumber}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  trailing: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: <Widget>[
                                      Text(
                                        badge,
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w800,
                                          color: color,
                                        ),
                                      ),
                                      Text(
                                        m.scoreFormatted,
                                        style: const TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                        ).tabular,
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            }),
                    ] else if (!(_status == ViewStatus.empty &&
                        widget.standingRow != null)) ...<Widget>[
                      AsyncStateView(
                        status: _status,
                        skeletonPreset: SkeletonPreset.detail,
                        errorMessage: _errorMessage,
                        onRetry: _load,
                        child: const SizedBox.shrink(),
                      ),
                    ],
                  ],
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _ParticipantsAvatarStack extends StatelessWidget {
  const _ParticipantsAvatarStack({
    required this.players,
    required this.fallbackName,
    required this.ringColor,
  });

  final List<PortalParticipantPlayer> players;
  final String fallbackName;
  final Color ringColor;

  @override
  Widget build(BuildContext context) {
    if (players.isEmpty) {
      return PlayerAvatar(
        name: fallbackName,
        radius: 22,
        ringColor: ringColor,
      );
    }
    if (players.length == 1) {
      return PlayerAvatar(
        name: players.first.fullName,
        photoUrl: players.first.photoUrl,
        radius: 22,
        ringColor: ringColor,
      );
    }
    return SizedBox(
      width: 62,
      height: 44,
      child: Stack(
        children: <Widget>[
          Positioned(
            left: 0,
            child: PlayerAvatar(
              name: players[0].fullName,
              photoUrl: players[0].photoUrl,
              radius: 20,
              ringColor: Colors.white,
            ),
          ),
          Positioned(
            left: 20,
            child: PlayerAvatar(
              name: players[1].fullName,
              photoUrl: players[1].photoUrl,
              radius: 20,
              ringColor: ringColor,
            ),
          ),
        ],
      ),
    );
  }
}

class _EffectivenessBarCard extends StatelessWidget {
  const _EffectivenessBarCard({
    required this.title,
    required this.pct,
    required this.color,
    required this.statsLine,
  });

  final String title;
  final double pct;
  final Color color;
  final String statsLine;

  @override
  Widget build(BuildContext context) {
    final clamped = (pct / 100).clamp(0.0, 1.0);
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Text(
                  title,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: AppTheme.headingColor(context),
                  ),
                ),
                const Spacer(),
                Text(
                  '${pct.toStringAsFixed(1)}%',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: color,
                  ).tabular,
                ),
              ],
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                value: clamped,
                minHeight: 7,
                backgroundColor: color.withValues(alpha: 0.14),
                valueColor: AlwaysStoppedAnimation<Color>(color),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              statsLine,
              style: TextStyle(
                fontSize: 12.5,
                color: AppTheme.textMuted(context),
              ).tabular,
            ),
          ],
        ),
      ),
    );
  }
}

class _MiniMetricBadge extends StatelessWidget {
  const _MiniMetricBadge({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppTheme.subtleSurface(context),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppTheme.borderColor(context)),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: AppTheme.textPrimary(context),
        ).tabular,
      ),
    );
  }
}

class _StandingRowModalSummary extends StatelessWidget {
  const _StandingRowModalSummary({
    required this.row,
    this.contextLabel,
    this.appliedTiebreakers = const <String>[],
  });

  final PortalStandingRow row;
  final String? contextLabel;
  final List<String> appliedTiebreakers;

  @override
  Widget build(BuildContext context) {
    final isDark = AppTheme.isDark(context);
    final green = isDark ? AppTheme.darkSecondary : AppTheme.brandSecondary;
    final warning = isDark ? AppTheme.darkWarning : AppTheme.brandWarning;
    final muted = AppTheme.textMuted(context);
    final qualifiedBg =
        isDark ? const Color(0xFF0F2E20) : const Color(0xFFE6F7ED);

    final hasExtraDetails = row.qualified ||
        row.isTied ||
        row.manualTiebreakRank != null ||
        row.walkoverWins > 0 ||
        row.walkoverLosses > 0 ||
        appliedTiebreakers.isNotEmpty;

    return Card(
      margin: EdgeInsets.zero,
      color: row.qualified ? qualifiedBg : AppTheme.cardColor(context),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: row.qualified
              ? green.withValues(alpha: 0.45)
              : row.isTied
                  ? warning.withValues(alpha: 0.45)
                  : AppTheme.borderColor(context),
          width: row.qualified ? 1.4 : 1,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                Container(
                  width: 34,
                  height: 34,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: row.qualified
                        ? green
                        : Theme.of(context).colorScheme.primary,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '#${row.position}',
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ).tabular,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        contextLabel?.isNotEmpty == true
                            ? contextLabel!
                            : 'Posición en tabla',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.headingColor(context),
                        ),
                      ),
                      Text(
                        'Posición #${row.position} · ${row.played} PJ',
                        style: TextStyle(
                          fontSize: 12,
                          color: muted,
                        ).tabular,
                      ),
                    ],
                  ),
                ),
                Text(
                  '${row.points} Pts',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: row.qualified
                        ? green
                        : AppTheme.headingColor(context),
                  ).tabular,
                ),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppTheme.cardColor(context).withValues(
                  alpha: isDark ? 0.55 : 0.85,
                ),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppTheme.borderColor(context)),
              ),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: _StandingStatCell(
                      label: 'Partidos',
                      value: '${row.won}G - ${row.lost}P',
                      subtitle: '${row.winPct.toStringAsFixed(0)}% vic.',
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _StandingStatCell(
                      label: 'Sets',
                      value: '${row.setsWon}G - ${row.setsLost}P',
                      subtitle: 'Dif. ${_signedInt(row.setsDiff)}',
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _StandingStatCell(
                      label: 'Games',
                      value: '${row.gamesWon}G - ${row.gamesLost}P',
                      subtitle: 'Dif. ${_signedInt(row.gamesDiff)}',
                    ),
                  ),
                ],
              ),
            ),
            if (hasExtraDetails) ...<Widget>[
              const SizedBox(height: 10),
              Wrap(
                spacing: 12,
                runSpacing: 6,
                children: <Widget>[
                  if (row.qualified)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Icon(
                          Icons.verified_rounded,
                          size: 15,
                          color: green,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          row.qualifiedVia == 'BEST_RUNNER_UP'
                              ? 'Clasificado (Mejor 2°)'
                              : 'Clasificado',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: green,
                          ),
                        ),
                      ],
                    ),
                  if (row.isTied)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Icon(
                          Icons.balance_rounded,
                          size: 15,
                          color: warning,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          'Empate en posición',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: warning,
                          ),
                        ),
                      ],
                    ),
                  if (row.manualTiebreakRank != null)
                    Text(
                      'Desempate manual #${row.manualTiebreakRank}',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.textPrimary(context),
                      ).tabular,
                    ),
                  if (row.walkoverWins > 0 || row.walkoverLosses > 0)
                    Text(
                      'W.O.: ${row.walkoverWins}G - ${row.walkoverLosses}P',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.textPrimary(context),
                      ).tabular,
                    ),
                ],
              ),
              if (appliedTiebreakers.isNotEmpty) ...<Widget>[
                const SizedBox(height: 6),
                Text(
                  'Desempate: ${_formatTiebreakers(appliedTiebreakers)}',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: muted,
                  ),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

class _StandingStatCell extends StatelessWidget {
  const _StandingStatCell({
    required this.label,
    required this.value,
    required this.subtitle,
  });

  final String label;
  final String value;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: AppTheme.textMuted(context),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w800,
            color: AppTheme.headingColor(context),
          ).tabular,
        ),
        Text(
          subtitle,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 10.5,
            color: AppTheme.textMuted(context),
          ).tabular,
        ),
      ],
    );
  }
}

String _signedInt(int value) => value > 0 ? '+$value' : '$value';

String _formatTiebreakers(List<String> keys) {
  return keys.map((key) {
    return switch (key.toUpperCase()) {
      'POINTS' => 'Puntos',
      'HEAD_TO_HEAD' => 'Enfrentamiento directo',
      'SETS_DIFF' => 'Dif. sets',
      'SETS_WON' => 'Sets ganados',
      'SETS_WIN_PCT' => '% sets',
      'GAMES_DIFF' => 'Dif. games',
      'GAMES_WON' => 'Games ganados',
      'GAMES_WIN_PCT' => '% games',
      'WIN_PCT' => '% victorias',
      'RANKING' => 'Ranking',
      _ => key,
    };
  }).join(' · ');
}
