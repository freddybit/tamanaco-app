import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/network/api_exception.dart';
import '../../../../core/network/connectivity_service.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/tournament_theme.dart';
import '../../../../core/widgets/app_network_image.dart';
import '../../../../core/widgets/async_state_view.dart';
import '../../../../core/widgets/cache_banner.dart';
import '../../domain/models/portal_tournament.dart';
import '../view_models/tournaments_view_model.dart';
import 'participant_stats_sheet.dart';

/// Dynamic-themed detail view for `/tournaments/portal/:tourKey` with banner,
/// logo, player photos, clickable per-player tournament stats, and offline support.
class TournamentDetailView extends StatefulWidget {
  const TournamentDetailView({
    super.key,
    required this.tourKey,
    this.initialSummary,
  });

  final int tourKey;
  final PortalTournamentSummary? initialSummary;

  @override
  State<TournamentDetailView> createState() => _TournamentDetailViewState();
}

class _TournamentDetailViewState extends State<TournamentDetailView> {
  ViewStatus _status = ViewStatus.loading;
  PortalTournamentDetail? _detail;
  bool _isFromCache = false;
  DateTime? _cachedAt;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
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
      final result = await vm.repository.fetchTournamentDetail(widget.tourKey);
      if (!mounted) return;
      setState(() {
        _detail = result.detail;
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
        _errorMessage = 'No se pudo cargar el detalle del torneo.';
        _status = ViewStatus.error;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final summary = _detail?.tournament ?? widget.initialSummary;
    final isOnline = context.watch<ConnectivityService?>()?.isOnline ?? true;
    final palette = TournamentTheme.fromHex(
      primaryColor: summary?.primaryColor,
      secondaryColor: summary?.secondaryColor,
      tertiaryColor: summary?.tertiaryColor,
    );
    final dynamicTheme = palette.applyTo(Theme.of(context));

    return Theme(
      data: dynamicTheme,
      child: DefaultTabController(
        length: 4,
        child: Scaffold(
          appBar: AppBar(
            backgroundColor: palette.primary,
            foregroundColor: palette.onPrimary,
            title: Row(
              children: <Widget>[
                TournamentLogoImage(
                  logoUrl: summary?.logoUrl,
                  size: 32,
                  borderRadius: 8,
                  borderColor: Colors.white.withValues(alpha: 0.4),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    summary?.tourName ?? 'Detalle de Torneo',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: palette.onPrimary,
                      fontWeight: FontWeight.w800,
                      fontSize: 17,
                    ),
                  ),
                ),
              ],
            ),
            actions: <Widget>[
              if (isOnline)
                IconButton(
                  tooltip: 'Actualizar',
                  icon: const Icon(Icons.refresh),
                  onPressed: _load,
                ),
            ],
            bottom: TabBar(
              isScrollable: true,
              labelColor: palette.onPrimary,
              unselectedLabelColor: palette.onPrimary.withValues(alpha: 0.72),
              indicatorColor: palette.secondary,
              indicatorWeight: 3,
              tabs: const <Tab>[
                Tab(text: 'Inscritos'),
                Tab(text: 'Mis partidos'),
                Tab(text: 'Fases'),
                Tab(text: 'Tabla'),
              ],
            ),
          ),
          body: SafeArea(
            child: Column(
              children: <Widget>[
                CacheBanner(
                  isFromCache: _isFromCache,
                  isOnline: isOnline,
                  cachedAt: _cachedAt,
                  onRefresh: isOnline ? _load : null,
                ),
                Expanded(
                  child: AsyncStateView(
                    status: _status,
                    errorMessage: _errorMessage,
                    onRetry: _load,
                    child: _detail == null
                        ? const SizedBox.shrink()
                        : Column(
                            children: <Widget>[
                              _TournamentHeroHeader(
                                summary: _detail!.tournament,
                                participantsCount:
                                    _detail!.participations.length,
                                isEnrolled: _detail!.isEnrolled,
                                palette: palette,
                              ),
                              Expanded(
                                child: TabBarView(
                                  children: <Widget>[
                                    _ParticipantsTab(
                                      tourKey: _detail!.tournament.tourKey,
                                      participants: _detail!.participations,
                                      myParticipationKey:
                                          _detail!.myParticipationKey,
                                      palette: palette,
                                    ),
                                    _MyMatchesTab(matches: _detail!.myMatches),
                                    _StagesTab(stages: _detail!.stages),
                                    _StandingsTab(
                                      tourKey: _detail!.tournament.tourKey,
                                      rows: _detail!.globalStandings,
                                      participants: _detail!.participations,
                                      palette: palette,
                                    ),
                                  ],
                                ),
                              ),
                              if (resolveRemoteImageUrl(
                                    _detail!.tournament.sponsorImageUrl,
                                  ) !=
                                  null)
                                _SponsorFooter(
                                  sponsorImageUrl:
                                      _detail!.tournament.sponsorImageUrl!,
                                ),
                            ],
                          ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TournamentHeroHeader extends StatelessWidget {
  const _TournamentHeroHeader({
    required this.summary,
    required this.participantsCount,
    required this.isEnrolled,
    required this.palette,
  });

  final PortalTournamentSummary summary;
  final int participantsCount;
  final bool isEnrolled;
  final TournamentTheme palette;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 108,
      width: double.infinity,
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          TournamentBannerImage(
            bannerUrl: summary.bannerUrl,
            palette: palette,
            height: 108,
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: <Widget>[
                TournamentLogoImage(
                  logoUrl: summary.logoUrl,
                  size: 62,
                  borderRadius: 16,
                  borderColor: Colors.white,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        <String?>[
                          summary.modality,
                          summary.categoryName,
                        ]
                            .whereType<String>()
                            .where((s) => s.isNotEmpty)
                            .join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.9),
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        summary.tourName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: <Widget>[
                          _HeroChip(label: '$participantsCount inscritos'),
                          if (isEnrolled)
                            _HeroChip(
                              label: 'Inscrito',
                              bg: palette.secondary,
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HeroChip extends StatelessWidget {
  const _HeroChip({required this.label, this.bg});

  final String label;
  final Color? bg;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg ?? Colors.white.withValues(alpha: 0.22),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _SponsorFooter extends StatelessWidget {
  const _SponsorFooter({required this.sponsorImageUrl});

  final String sponsorImageUrl;

  @override
  Widget build(BuildContext context) {
    final resolved = resolveRemoteImageUrl(sponsorImageUrl);
    if (resolved == null) return const SizedBox.shrink();
    return Container(
      width: double.infinity,
      color: Colors.white,
      padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          const Text(
            'Patrocinado por',
            style: TextStyle(
              fontSize: 11,
              color: AppTheme.brandTextMuted,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(width: 10),
          Image.network(
            resolved,
            height: 22,
            fit: BoxFit.contain,
            errorBuilder: (_, _, _) => const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }
}

class _MyMatchesTab extends StatelessWidget {
  const _MyMatchesTab({required this.matches});

  final List<PortalStageMatch> matches;

  @override
  Widget build(BuildContext context) {
    if (matches.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text('No tienes partidos asignados en este torneo.'),
        ),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: matches.length,
      itemBuilder: (context, index) => _MatchTileCard(match: matches[index]),
    );
  }
}

class _StagesTab extends StatelessWidget {
  const _StagesTab({required this.stages});

  final List<PortalStageSummary> stages;

  @override
  Widget build(BuildContext context) {
    if (stages.isEmpty) {
      return const Center(
        child: Text('Este torneo aún no tiene fases configuradas.'),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: stages.length,
      itemBuilder: (context, index) {
        final stage = stages[index];
        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          child: ExpansionTile(
            title: Text(
              stage.stageName,
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                color: AppTheme.brandNavy,
              ),
            ),
            subtitle: Text('${stage.format} · ${stage.matches.length} partidos'),
            children: stage.matches
                .map(
                  (m) => Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 4,
                    ),
                    child: _MatchTileCard(match: m),
                  ),
                )
                .toList(growable: false),
          ),
        );
      },
    );
  }
}

class _MatchTileCard extends StatelessWidget {
  const _MatchTileCard({required this.match});

  final PortalStageMatch match;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        title: Text(
          '${match.sideALabel} vs ${match.sideBLabel}',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontWeight: FontWeight.w700,
            color: AppTheme.brandNavy,
          ),
        ),
        subtitle: Text(
          <String?>[
            match.stageName,
            'Ronda ${match.roundNumber}',
            match.status,
          ].whereType<String>().join(' · '),
        ),
        trailing: match.scoreLabel == null
            ? null
            : Text(
                match.scoreLabel!,
                style: Theme.of(context)
                    .textTheme
                    .bodyMedium
                    ?.copyWith(fontWeight: FontWeight.w800)
                    .tabular,
              ),
      ),
    );
  }
}

class _StandingsTab extends StatelessWidget {
  const _StandingsTab({
    required this.tourKey,
    required this.rows,
    required this.participants,
    required this.palette,
  });

  final int tourKey;
  final List<PortalStandingRow> rows;
  final List<PortalParticipant> participants;
  final TournamentTheme palette;

  @override
  Widget build(BuildContext context) {
    if (rows.isEmpty) {
      return const Center(
        child: Text('Aún no hay tabla de posiciones disponible.'),
      );
    }

    final participantByKey = <int, PortalParticipant>{
      for (final p in participants) p.partKey: p,
    };

    return ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        Card(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              columns: const <DataColumn>[
                DataColumn(label: Text('#')),
                DataColumn(label: Text('Jugador / Pareja')),
                DataColumn(label: Text('PJ'), numeric: true),
                DataColumn(label: Text('PG'), numeric: true),
                DataColumn(label: Text('PP'), numeric: true),
                DataColumn(label: Text('Pts'), numeric: true),
              ],
              rows: rows
                  .map(
                    (r) => DataRow(
                      onSelectChanged: r.participationKey == null
                          ? null
                          : (_) {
                              final part =
                                  participantByKey[r.participationKey!];
                              showParticipantStatsSheet(
                                context,
                                tourKey: tourKey,
                                partKey: r.participationKey!,
                                participantLabel: r.label,
                                players: part?.players ??
                                    const <PortalParticipantPlayer>[],
                                palette: palette,
                              );
                            },
                      cells: <DataCell>[
                        DataCell(
                          Text('${r.position}', style: const TextStyle().tabular),
                        ),
                        DataCell(
                          Text(
                            r.label,
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              color: r.participationKey != null
                                  ? palette.primary
                                  : AppTheme.brandTextMain,
                            ),
                          ),
                        ),
                        DataCell(
                          Text('${r.played}', style: const TextStyle().tabular),
                        ),
                        DataCell(
                          Text('${r.won}', style: const TextStyle().tabular),
                        ),
                        DataCell(
                          Text('${r.lost}', style: const TextStyle().tabular),
                        ),
                        DataCell(
                          Text(
                            '${r.points}',
                            style:
                                const TextStyle(fontWeight: FontWeight.w800).tabular,
                          ),
                        ),
                      ],
                    ),
                  )
                  .toList(growable: false),
            ),
          ),
        ),
      ],
    );
  }
}

class _ParticipantsTab extends StatelessWidget {
  const _ParticipantsTab({
    required this.tourKey,
    required this.participants,
    this.myParticipationKey,
    required this.palette,
  });

  final int tourKey;
  final List<PortalParticipant> participants;
  final int? myParticipationKey;
  final TournamentTheme palette;

  @override
  Widget build(BuildContext context) {
    if (participants.isEmpty) {
      return const Center(child: Text('No hay participantes inscritos aún.'));
    }
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: participants.length,
      itemBuilder: (context, index) {
        final p = participants[index];
        final isMe = myParticipationKey != null && p.partKey == myParticipationKey;
        return Card(
          margin: const EdgeInsets.only(bottom: 10),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(
              color: isMe ? palette.secondary : AppTheme.brandBorder,
              width: isMe ? 1.5 : 1,
            ),
          ),
          child: ListTile(
            minVerticalPadding: 10,
            leading: _ParticipantLeadingAvatar(
              participant: p,
              ringColor: isMe ? palette.secondary : palette.primary,
            ),
            title: Text(
              p.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                color: AppTheme.brandNavy,
              ),
            ),
            subtitle: Text(
              isMe ? 'Tu inscripción · Toca para ver estadísticas' : 'Ver estadísticas en este torneo',
              style: TextStyle(
                fontSize: 12,
                color: isMe ? palette.secondary : AppTheme.brandTextMuted,
                fontWeight: isMe ? FontWeight.w600 : FontWeight.w400,
              ),
            ),
            trailing: Icon(
              Icons.bar_chart_rounded,
              color: palette.primary,
            ),
            onTap: () => showParticipantStatsSheet(
              context,
              tourKey: tourKey,
              partKey: p.partKey,
              participantLabel: p.label,
              players: p.players,
              palette: palette,
            ),
          ),
        );
      },
    );
  }
}

class _ParticipantLeadingAvatar extends StatelessWidget {
  const _ParticipantLeadingAvatar({
    required this.participant,
    required this.ringColor,
  });

  final PortalParticipant participant;
  final Color ringColor;

  @override
  Widget build(BuildContext context) {
    final players = participant.players;
    if (players.isEmpty) {
      return PlayerAvatar(
        name: participant.label,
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
      width: 58,
      height: 44,
      child: Stack(
        children: <Widget>[
          Positioned(
            left: 0,
            child: PlayerAvatar(
              name: players[0].fullName,
              photoUrl: players[0].photoUrl,
              radius: 19,
              ringColor: Colors.white,
            ),
          ),
          Positioned(
            left: 18,
            child: PlayerAvatar(
              name: players[1].fullName,
              photoUrl: players[1].photoUrl,
              radius: 19,
              ringColor: ringColor,
            ),
          ),
        ],
      ),
    );
  }
}
