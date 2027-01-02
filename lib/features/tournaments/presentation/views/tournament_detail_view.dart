import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../../core/network/api_exception.dart';
import '../../../../core/network/connectivity_service.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/tournament_theme.dart';
import '../../../../core/widgets/app_network_image.dart';
import '../../../../core/widgets/async_state_view.dart';
import '../../../../core/widgets/cache_banner.dart';
import '../../../../core/widgets/offline_guard.dart';
import '../../../../core/widgets/shimmer_skeleton.dart';
import '../../../matches/domain/models/match_flyer_data.dart';
import '../../../matches/domain/models/pending_results.dart';
import '../../../matches/presentation/view_models/matches_view_model.dart';
import '../../../matches/presentation/views/match_flyer_view.dart';
import '../../../matches/presentation/views/report_result_sheet.dart';
import '../../domain/models/portal_tournament.dart';
import '../view_models/tournaments_view_model.dart';
import 'participant_stats_sheet.dart';

/// Dynamic-themed detail view for `/tournaments/portal/:tourKey` with a
/// collapsible `SliverAppBar`, 5 pinned tabs (`Mis partidos`, `Grupos`,
/// `Tabla`, `Llaves`, `Inscritos`), Round-Robin cross-matrix, zoomable bracket
/// tree, own-match quick actions, clickable participant stats, and offline
/// support.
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
      if (_detail == null) _status = ViewStatus.loading;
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
        _status = _detail == null ? ViewStatus.error : ViewStatus.success;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'No se pudo cargar el detalle del torneo.';
        _status = _detail == null ? ViewStatus.error : ViewStatus.success;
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

    if (_status != ViewStatus.success || _detail == null) {
      return Theme(
        data: dynamicTheme,
        child: Scaffold(
          appBar: AppBar(
            backgroundColor: palette.primary,
            foregroundColor: palette.onPrimary,
            title: Text(
              summary?.tourName ?? 'Detalle de Torneo',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          body: SafeArea(
            child: AsyncStateView(
              status: _status,
              skeletonPreset: SkeletonPreset.detail,
              errorMessage: _errorMessage,
              onRetry: _load,
              child: const SizedBox.shrink(),
            ),
          ),
        ),
      );
    }

    final detail = _detail!;

    return Theme(
      data: dynamicTheme,
      child: DefaultTabController(
        length: 5,
        child: Scaffold(
          body: SafeArea(
            top: false,
            child: Column(
              children: <Widget>[
                Expanded(
                  child: NestedScrollView(
                    headerSliverBuilder: (context, _) => <Widget>[
                      SliverAppBar(
                        expandedHeight: 204,
                        pinned: true,
                        stretch: true,
                        backgroundColor: palette.primary,
                        foregroundColor: palette.onPrimary,
                        actions: <Widget>[
                          if (isOnline)
                            IconButton(
                              tooltip: 'Actualizar',
                              icon: const Icon(Icons.refresh),
                              onPressed: _load,
                            ),
                        ],
                        flexibleSpace: FlexibleSpaceBar(
                          collapseMode: CollapseMode.pin,
                          background: _CollapsibleHeroBackground(
                            summary: detail.tournament,
                            participantsCount: detail.participations.length,
                            isEnrolled: detail.isEnrolled,
                            palette: palette,
                          ),
                        ),
                        bottom: PreferredSize(
                          preferredSize: const Size.fromHeight(46),
                          child: Container(
                            color: palette.primary.withValues(alpha: 0.96),
                            child: TabBar(
                              isScrollable: true,
                              tabAlignment: TabAlignment.start,
                              labelColor: palette.onPrimary,
                              unselectedLabelColor:
                                  palette.onPrimary.withValues(alpha: 0.74),
                              indicatorColor: palette.secondary,
                              indicatorWeight: 3,
                              onTap: (_) => HapticFeedback.selectionClick(),
                              tabs: const <Tab>[
                                Tab(height: 46, text: 'Mis partidos'),
                                Tab(height: 46, text: 'Grupos'),
                                Tab(height: 46, text: 'Tabla'),
                                Tab(height: 46, text: 'Llaves'),
                                Tab(height: 46, text: 'Inscritos'),
                              ],
                            ),
                          ),
                        ),
                      ),
                      if (_isFromCache || !isOnline)
                        SliverToBoxAdapter(
                          child: CacheBanner(
                            isFromCache: _isFromCache,
                            isOnline: isOnline,
                            cachedAt: _cachedAt,
                            onRefresh: isOnline ? _load : null,
                          ),
                        ),
                    ],
                    body: TabBarView(
                      children: <Widget>[
                        _MyMatchesTab(
                          tournament: detail.tournament,
                          matches: detail.myMatches,
                          participations: detail.participations,
                          stages: detail.stages,
                          isOnline: isOnline,
                          palette: palette,
                          onReload: _load,
                        ),
                        _GroupsTab(
                          tourKey: detail.tournament.tourKey,
                          standingsByStage: detail.standingsByStage,
                          stages: detail.stages,
                          participants: detail.participations,
                          myParticipationKey: detail.myParticipationKey,
                          palette: palette,
                        ),
                        _StandingsTab(
                          tourKey: detail.tournament.tourKey,
                          rows: detail.globalStandings,
                          participants: detail.participations,
                          myParticipationKey: detail.myParticipationKey,
                          palette: palette,
                        ),
                        _BracketsTab(
                          stages: detail.stages,
                          myParticipationKey: detail.myParticipationKey,
                          palette: palette,
                        ),
                        _ParticipantsTab(
                          tourKey: detail.tournament.tourKey,
                          participants: detail.participations,
                          myParticipationKey: detail.myParticipationKey,
                          palette: palette,
                        ),
                      ],
                    ),
                  ),
                ),
                if (resolveRemoteImageUrl(detail.tournament.sponsorImageUrl) !=
                    null)
                  _SponsorFooter(
                    sponsorImageUrl: detail.tournament.sponsorImageUrl!,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CollapsibleHeroBackground extends StatelessWidget {
  const _CollapsibleHeroBackground({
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
    final topPadding = MediaQuery.of(context).padding.top;
    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        TournamentBannerImage(
          bannerUrl: summary.bannerUrl,
          palette: palette,
          height: 204 + topPadding,
          showScrim: false,
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: <Color>[
                Colors.black.withValues(alpha: 0.25),
                palette.primary.withValues(alpha: 0.88),
              ],
            ),
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(16, topPadding + 48, 16, 56),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: <Widget>[
              TournamentLogoImage(
                logoUrl: summary.logoUrl,
                size: 64,
                borderRadius: 16,
                borderColor: Colors.white,
                heroTag: 'tour-logo-${summary.tourKey}',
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
                        color: Colors.white.withValues(alpha: 0.92),
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      summary.tourName,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        height: 1.15,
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
        color: bg ?? Colors.white.withValues(alpha: 0.24),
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
      color: AppTheme.cardColor(context),
      padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          Text(
            'Patrocinado por',
            style: TextStyle(
              fontSize: 11,
              color: AppTheme.textMuted(context),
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

class _GroupsTab extends StatelessWidget {
  const _GroupsTab({
    required this.tourKey,
    required this.standingsByStage,
    required this.stages,
    required this.participants,
    this.myParticipationKey,
    required this.palette,
  });

  final int tourKey;
  final List<PortalStageStandings> standingsByStage;
  final List<PortalStageSummary> stages;
  final List<PortalParticipant> participants;
  final int? myParticipationKey;
  final TournamentTheme palette;

  @override
  Widget build(BuildContext context) {
    if (standingsByStage.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'Este torneo no tiene fase de grupos disponible aún.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppTheme.textMuted(context)),
          ),
        ),
      );
    }

    final stageByKey = <int, PortalStageSummary>{
      for (final s in stages) s.stageKey: s,
    };

    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
      children: standingsByStage.expand((stageSt) {
        return <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
            child: Text(
              stageSt.stageName,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: AppTheme.headingColor(context),
              ),
            ),
          ),
          ...stageSt.groups.map((group) {
            final groupKeys = group.rows
                .map((r) => r.participationKey)
                .whereType<int>()
                .toSet();
            final groupStage = stageByKey[group.groupStageKey];
            final groupMatches = groupStage != null && groupStage.matches.isNotEmpty
                ? groupStage.matches
                : stages
                    .expand((s) => s.matches)
                    .where((m) =>
                        !m.isBye &&
                        m.slot1ParticipationKey != null &&
                        m.slot2ParticipationKey != null &&
                        groupKeys.contains(m.slot1ParticipationKey) &&
                        groupKeys.contains(m.slot2ParticipationKey))
                    .toList(growable: false);

            return Card(
              margin: const EdgeInsets.only(bottom: 16),
              clipBehavior: Clip.antiAlias,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 14, 14, 6),
                    child: Row(
                      children: <Widget>[
                        Icon(
                          Icons.grid_view_rounded,
                          size: 18,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            group.groupName,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: AppTheme.headingColor(context),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  _StandingsTable(
                    tourKey: tourKey,
                    rows: group.rows,
                    participants: participants,
                    myParticipationKey: myParticipationKey,
                    palette: palette,
                    standingContextLabel: group.groupName,
                    appliedTiebreakers: stageSt.appliedTiebreakers,
                  ),
                  if (group.rows.length >= 2 && groupMatches.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(10, 12, 10, 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Padding(
                            padding: const EdgeInsets.only(left: 2),
                            child: Text(
                              'Matriz cruzada',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.textMuted(context),
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          _RoundRobinCrossMatrix(
                            rows: group.rows,
                            matches: groupMatches,
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            );
          }),
        ];
      }).toList(growable: false),
    );
  }
}

class _StandingsTable extends StatelessWidget {
  const _StandingsTable({
    required this.tourKey,
    required this.rows,
    required this.participants,
    this.myParticipationKey,
    required this.palette,
    this.standingContextLabel,
    this.appliedTiebreakers = const <String>[],
  });

  final int tourKey;
  final List<PortalStandingRow> rows;
  final List<PortalParticipant> participants;
  final int? myParticipationKey;
  final TournamentTheme palette;
  final String? standingContextLabel;
  final List<String> appliedTiebreakers;

  @override
  Widget build(BuildContext context) {
    final isDark = AppTheme.isDark(context);
    final green = isDark ? AppTheme.darkSecondary : AppTheme.brandSecondary;
    final participantByKey = <int, PortalParticipant>{
      for (final p in participants) p.partKey: p,
    };
    final headerStyle = TextStyle(
      fontSize: 11.5,
      fontWeight: FontWeight.w700,
      color: AppTheme.textMuted(context),
    );
    final borderColor = AppTheme.borderColor(context);
    final hasQualified = rows.any((r) => r.qualified);
    final hasBestRunnerUp =
        rows.any((r) => r.qualifiedVia == 'BEST_RUNNER_UP');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 6, 10, 8),
          child: Row(
            children: <Widget>[
              SizedBox(
                width: 28,
                child: Text('#', style: headerStyle),
              ),
              Expanded(
                child: Text(
                  'Jugador',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: headerStyle,
                ),
              ),
              SizedBox(
                width: 34,
                child:
                    Text('PJ', textAlign: TextAlign.right, style: headerStyle),
              ),
              SizedBox(
                width: 44,
                child:
                    Text('Dif', textAlign: TextAlign.right, style: headerStyle),
              ),
              SizedBox(
                width: 38,
                child:
                    Text('Pts', textAlign: TextAlign.right, style: headerStyle),
              ),
              const SizedBox(width: 18),
            ],
          ),
        ),
        Divider(height: 1, color: borderColor),
        for (var i = 0; i < rows.length; i++) ...<Widget>[
          _StandingRowItem(
            row: rows[i],
            tourKey: tourKey,
            participant: rows[i].participationKey != null
                ? participantByKey[rows[i].participationKey!]
                : null,
            isMe: myParticipationKey != null &&
                rows[i].participationKey == myParticipationKey,
            palette: palette,
            standingContextLabel: standingContextLabel,
            appliedTiebreakers: appliedTiebreakers,
          ),
          if (i < rows.length - 1) Divider(height: 1, color: borderColor),
        ],
        if (hasQualified) ...<Widget>[
          Divider(height: 1, color: borderColor),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
            child: Row(
              children: <Widget>[
                Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    color: green,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    hasBestRunnerUp
                        ? 'Clasifica a la siguiente fase · M2° Mejor segundo'
                        : 'Clasifica a la siguiente fase',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.textMuted(context),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _StandingRowItem extends StatelessWidget {
  const _StandingRowItem({
    required this.row,
    required this.tourKey,
    this.participant,
    required this.isMe,
    required this.palette,
    this.standingContextLabel,
    required this.appliedTiebreakers,
  });

  final PortalStandingRow row;
  final int tourKey;
  final PortalParticipant? participant;
  final bool isMe;
  final TournamentTheme palette;
  final String? standingContextLabel;
  final List<String> appliedTiebreakers;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = AppTheme.isDark(context);
    final green = isDark ? AppTheme.darkSecondary : AppTheme.brandSecondary;
    final qualifiedBg =
        isDark ? const Color(0xFF0F2E20) : const Color(0xFFE6F7ED);
    final danger = isDark ? AppTheme.darkDanger : AppTheme.brandDanger;
    final warning = isDark ? AppTheme.darkWarning : AppTheme.brandWarning;
    final muted = AppTheme.textMuted(context);

    final rowBg = row.qualified
        ? qualifiedBg
        : row.isTied
            ? (isDark ? AppTheme.darkWarningSoft : AppTheme.brandWarningSoft)
            : isMe
                ? (isDark
                    ? AppTheme.darkPrimarySoft
                    : AppTheme.brandPrimarySoft)
                : Colors.transparent;

    final barColor = row.qualified
        ? green
        : row.isTied
            ? warning
            : isMe
                ? scheme.primary
                : Colors.transparent;

    final diffColor = row.gamesDiff > 0
        ? green
        : row.gamesDiff < 0
            ? danger
            : muted;

    return Material(
      color: rowBg,
      child: InkWell(
        onTap: () {
          HapticFeedback.selectionClick();
          showParticipantStatsSheet(
            context,
            tourKey: tourKey,
            partKey: row.participationKey,
            participantLabel: row.label,
            players:
                participant?.players ?? const <PortalParticipantPlayer>[],
            palette: palette,
            standingRow: row,
            standingContextLabel: standingContextLabel,
            appliedTiebreakers: appliedTiebreakers,
          );
        },
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Container(width: 4, color: barColor),
              Expanded(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 48),
                  child: Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    child: Row(
                      children: <Widget>[
                        SizedBox(
                          width: 28,
                          child: row.qualified
                              ? Align(
                                  alignment: Alignment.centerLeft,
                                  child: Container(
                                    width: 22,
                                    height: 22,
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      color: green,
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      '${row.position}',
                                      style: const TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w800,
                                        color: Colors.white,
                                      ).tabular,
                                    ),
                                  ),
                                )
                              : Align(
                                  alignment: Alignment.centerLeft,
                                  child: Padding(
                                    padding: const EdgeInsets.only(left: 4),
                                    child: Text(
                                      '${row.position}',
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w800,
                                        color: AppTheme.headingColor(context),
                                      ).tabular,
                                    ),
                                  ),
                                ),
                        ),
                        Expanded(
                          child: Row(
                            children: <Widget>[
                              Flexible(
                                child: Text(
                                  row.label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: (row.qualified || isMe)
                                        ? FontWeight.w800
                                        : FontWeight.w600,
                                    color: isMe
                                        ? scheme.primary
                                        : AppTheme.headingColor(context),
                                  ),
                                ),
                              ),
                              if (isMe)
                                Text(
                                  ' · Tú',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w800,
                                    color: scheme.primary,
                                  ),
                                ),
                              if (row.qualifiedVia == 'BEST_RUNNER_UP')
                                Text(
                                  ' · M2°',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    color: green,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        SizedBox(
                          width: 34,
                          child: Text(
                            '${row.played}',
                            textAlign: TextAlign.right,
                            style: TextStyle(
                              fontSize: 13,
                              color: AppTheme.textPrimary(context),
                            ).tabular,
                          ),
                        ),
                        SizedBox(
                          width: 44,
                          child: Text(
                            _signedInt(row.gamesDiff),
                            textAlign: TextAlign.right,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: diffColor,
                            ).tabular,
                          ),
                        ),
                        SizedBox(
                          width: 38,
                          child: Text(
                            '${row.points}',
                            textAlign: TextAlign.right,
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w800,
                              color: row.qualified
                                  ? green
                                  : AppTheme.headingColor(context),
                            ).tabular,
                          ),
                        ),
                        SizedBox(
                          width: 18,
                          child: Align(
                            alignment: Alignment.centerRight,
                            child: Icon(
                              Icons.chevron_right_rounded,
                              size: 16,
                              color: muted,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

String _signedInt(int value) => value > 0 ? '+$value' : '$value';

class _RoundRobinCrossMatrix extends StatelessWidget {
  const _RoundRobinCrossMatrix({
    required this.rows,
    required this.matches,
  });

  final List<PortalStandingRow> rows;
  final List<PortalStageMatch> matches;

  @override
  Widget build(BuildContext context) {
    final isDark = AppTheme.isDark(context);
    final winBg =
        isDark ? AppTheme.darkSecondarySoft : AppTheme.brandSecondarySoft;
    final winFg = isDark ? AppTheme.darkSecondary : AppTheme.brandSecondary;
    final lossBg = isDark ? AppTheme.darkDangerSoft : AppTheme.brandDangerSoft;
    final lossFg = isDark ? AppTheme.darkDanger : AppTheme.brandDanger;
    final headerBg =
        isDark ? AppTheme.darkPrimarySoft : AppTheme.brandPrimarySoft;
    final neutralBg = AppTheme.subtleSurface(context);
    final border = AppTheme.borderColor(context);

    String shortLabel(String label) {
      final parts = label.trim().split(RegExp(r'\s+'));
      if (parts.isEmpty) return '?';
      if (parts.length == 1) {
        return parts.first.length <= 3
            ? parts.first.toUpperCase()
            : parts.first.substring(0, 3).toUpperCase();
      }
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    }

    PortalStageMatch? findMatch(int? keyA, int? keyB) {
      if (keyA == null || keyB == null) return null;
      for (final m in matches) {
        final matchForward =
            m.slot1ParticipationKey == keyA && m.slot2ParticipationKey == keyB;
        final matchReverse =
            m.slot1ParticipationKey == keyB && m.slot2ParticipationKey == keyA;
        if (matchForward || matchReverse) return m;
      }
      return null;
    }

    String setsFromPerspective(PortalStageMatch match, int? rowKey) {
      if (match.sets.isEmpty) return '';
      final isSlot1 = match.slot1ParticipationKey == rowKey;
      final ordered = List<SetScoreInput>.from(match.sets)
        ..sort((a, b) => a.setNumber.compareTo(b.setNumber));
      return ordered
          .map((s) => isSlot1
              ? '${s.gamesPlayerOne}-${s.gamesPlayerTwo}'
              : '${s.gamesPlayerTwo}-${s.gamesPlayerOne}')
          .join(' ');
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final maxW = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width - 44;
        const minNameColWidth = 104.0;
        const minCellWidth = 46.0;
        final minRequiredWidth = minNameColWidth + rows.length * minCellWidth;
        final fitsWidth = minRequiredWidth <= maxW;

        final columnWidths = <int, TableColumnWidth>{
          0: fitsWidth
              ? const FlexColumnWidth(2.1)
              : const FixedColumnWidth(minNameColWidth),
          for (var i = 0; i < rows.length; i++)
            i + 1: fitsWidth
                ? const FlexColumnWidth(1.0)
                : const FixedColumnWidth(minCellWidth),
        };

        final matrixTable = DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: border, width: 0.9),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: Table(
              columnWidths: columnWidths,
              defaultVerticalAlignment: TableCellVerticalAlignment.middle,
              border: TableBorder(
                horizontalInside: BorderSide(color: border, width: 0.8),
                verticalInside: BorderSide(color: border, width: 0.8),
              ),
              children: <TableRow>[
                TableRow(
                  decoration: BoxDecoration(color: headerBg),
                  children: <Widget>[
                    Container(
                      height: 38,
                      alignment: Alignment.centerLeft,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: Text(
                        'vs',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                      ),
                    ),
                    ...rows.map(
                      (col) => Container(
                        height: 38,
                        alignment: Alignment.center,
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: Text(
                          shortLabel(col.label),
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                ...rows.map((row) {
                  return TableRow(
                    children: <Widget>[
                      Container(
                        height: 46,
                        alignment: Alignment.centerLeft,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: Text(
                          row.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.textPrimary(context),
                          ),
                        ),
                      ),
                      ...rows.map((col) {
                        if (row.participationKey != null &&
                            row.participationKey == col.participationKey) {
                          return Container(
                            height: 46,
                            color: border.withValues(alpha: 0.35),
                            alignment: Alignment.center,
                            child: Text(
                              '—',
                              style: TextStyle(
                                fontSize: 12,
                                color: AppTheme.textMuted(context),
                              ),
                            ),
                          );
                        }
                        final match = findMatch(
                          row.participationKey,
                          col.participationKey,
                        );
                        if (match == null ||
                            match.winnerParticipationKey == null) {
                          return Container(
                            height: 46,
                            color: neutralBg,
                            alignment: Alignment.center,
                            child: Text(
                              '·',
                              style: TextStyle(
                                fontSize: 18,
                                color: AppTheme.textMuted(context),
                              ),
                            ),
                          );
                        }
                        final isWin = match.winnerParticipationKey ==
                            row.participationKey;
                        final setScore =
                            setsFromPerspective(match, row.participationKey);
                        return Tooltip(
                          message: match.scoreLabel ?? '',
                          child: Container(
                            height: 46,
                            color: isWin ? winBg : lossBg,
                            alignment: Alignment.center,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 3,
                              vertical: 2,
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: <Widget>[
                                Text(
                                  isWin ? 'G' : 'P',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w800,
                                    color: isWin ? winFg : lossFg,
                                    height: 1.05,
                                  ),
                                ),
                                if (setScore.isNotEmpty)
                                  FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(
                                      setScore,
                                      maxLines: 1,
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w600,
                                        color: isWin ? winFg : lossFg,
                                        height: 1.15,
                                      ).tabular,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        );
                      }),
                    ],
                  );
                }),
              ],
            ),
          ),
        );

        if (fitsWidth) {
          return SizedBox(width: maxW, child: matrixTable);
        }
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SizedBox(width: minRequiredWidth, child: matrixTable),
        );
      },
    );
  }
}

class _BracketsTab extends StatelessWidget {
  const _BracketsTab({
    required this.stages,
    this.myParticipationKey,
    required this.palette,
  });

  final List<PortalStageSummary> stages;
  final int? myParticipationKey;
  final TournamentTheme palette;

  @override
  Widget build(BuildContext context) {
    if (stages.isEmpty) {
      return Center(
        child: Text(
          'Este torneo aún no tiene llaves ni fases configuradas.',
          style: TextStyle(color: AppTheme.textMuted(context)),
        ),
      );
    }

    final eliminationStages = stages.where((s) {
      final fmt = s.format.toUpperCase();
      return (fmt.contains('ELIMINATION') || fmt.contains('KNOCKOUT')) &&
          s.matches.isNotEmpty;
    }).toList(growable: false);

    final otherStages = stages
        .where((s) => !eliminationStages.contains(s))
        .toList(growable: false);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        ...eliminationStages.map(
          (stage) => _EliminationBracketCard(
            stage: stage,
            myParticipationKey: myParticipationKey,
            palette: palette,
          ),
        ),
        ...otherStages.map(
          (stage) => Card(
            margin: const EdgeInsets.only(bottom: 12),
            child: ExpansionTile(
              title: Text(
                stage.stageName,
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: AppTheme.headingColor(context),
                ),
              ),
              subtitle: Text(
                '${stage.format} · ${stage.matches.length} partidos',
              ),
              children: stage.matches
                  .map(
                    (m) => Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 4,
                      ),
                      child: _SimpleMatchCard(
                        match: m,
                        highlight: myParticipationKey != null &&
                            (m.slot1ParticipationKey == myParticipationKey ||
                                m.slot2ParticipationKey == myParticipationKey),
                      ),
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

class _EliminationBracketCard extends StatelessWidget {
  const _EliminationBracketCard({
    required this.stage,
    this.myParticipationKey,
    required this.palette,
  });

  final PortalStageSummary stage;
  final int? myParticipationKey;
  final TournamentTheme palette;

  @override
  Widget build(BuildContext context) {
    final roundsMap = <int, List<PortalStageMatch>>{};
    for (final m in stage.matches) {
      roundsMap.putIfAbsent(m.roundNumber, () => <PortalStageMatch>[]).add(m);
    }
    final roundNumbers = roundsMap.keys.toList()..sort();

    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Icon(
                  Icons.account_tree_outlined,
                  size: 18,
                  color: Theme.of(context).colorScheme.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    stage.stageName,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.headingColor(context),
                    ),
                  ),
                ),
                Text(
                  'Pellizca para zoom',
                  style: TextStyle(
                    fontSize: 11,
                    color: AppTheme.textMuted(context),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (roundNumbers.isNotEmpty)
              SizedBox(
                height: _estimateBracketHeight(
                  roundsMap[roundNumbers.first]!.length,
                ),
                child: InteractiveViewer(
                constrained: false,
                minScale: 0.6,
                maxScale: 2.2,
                boundaryMargin: const EdgeInsets.all(32),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: roundNumbers.map((round) {
                    final matches = roundsMap[round]!;
                    return Padding(
                      padding: const EdgeInsets.only(right: 16),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Text(
                              _roundLabel(round, roundNumbers.length),
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                                color: AppTheme.textMuted(context),
                              ),
                            ),
                          ),
                          ...matches.map((m) {
                            final isMine = myParticipationKey != null &&
                                (m.slot1ParticipationKey == myParticipationKey ||
                                    m.slot2ParticipationKey == myParticipationKey);
                            return _BracketMatchNode(
                              match: m,
                              isMine: isMine,
                              accentColor: palette.secondary,
                            );
                          }),
                        ],
                      ),
                    );
                  }).toList(growable: false),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  double _estimateBracketHeight(int firstRoundCount) {
    final est = firstRoundCount * 92.0 + 48.0;
    return est.clamp(190.0, 460.0);
  }

  String _roundLabel(int round, int totalRounds) {
    final diff = totalRounds - round;
    if (diff == 0) return 'Final';
    if (diff == 1) return 'Semifinales';
    if (diff == 2) return 'Cuartos';
    return 'Ronda $round';
  }
}

class _BracketMatchNode extends StatelessWidget {
  const _BracketMatchNode({
    required this.match,
    required this.isMine,
    required this.accentColor,
  });

  final PortalStageMatch match;
  final bool isMine;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    final s1Won = match.winnerParticipationKey != null &&
        match.winnerParticipationKey == match.slot1ParticipationKey;
    final s2Won = match.winnerParticipationKey != null &&
        match.winnerParticipationKey == match.slot2ParticipationKey;

    return Container(
      width: 196,
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: isMine
            ? accentColor.withValues(alpha: 0.1)
            : AppTheme.subtleSurface(context),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: isMine ? accentColor : AppTheme.borderColor(context),
          width: isMine ? 1.6 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          _BracketSlotRow(label: match.sideALabel, isWinner: s1Won),
          Divider(height: 8, color: AppTheme.borderColor(context)),
          _BracketSlotRow(label: match.sideBLabel, isWinner: s2Won),
          if (match.scoreLabel != null && match.scoreLabel!.isNotEmpty) ...<Widget>[
            const SizedBox(height: 4),
            Text(
              match.scoreLabel!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                color: Theme.of(context).colorScheme.primary,
              ).tabular,
            ),
          ],
        ],
      ),
    );
  }
}

class _BracketSlotRow extends StatelessWidget {
  const _BracketSlotRow({required this.label, required this.isWinner});

  final String label;
  final bool isWinner;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Expanded(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: isWinner ? FontWeight.w800 : FontWeight.w500,
              color: isWinner
                  ? Theme.of(context).colorScheme.secondary
                  : AppTheme.textPrimary(context),
            ),
          ),
        ),
        if (isWinner)
          Icon(
            Icons.check_circle,
            size: 13,
            color: Theme.of(context).colorScheme.secondary,
          ),
      ],
    );
  }
}

class _SimpleMatchCard extends StatelessWidget {
  const _SimpleMatchCard({required this.match, this.highlight = false});

  final PortalStageMatch match;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: highlight
              ? Theme.of(context).colorScheme.secondary
              : AppTheme.borderColor(context),
          width: highlight ? 1.5 : 1,
        ),
      ),
      child: ListTile(
        title: Text(
          '${match.sideALabel} vs ${match.sideBLabel}',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontWeight: FontWeight.w700,
            color: AppTheme.headingColor(context),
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

class _MyMatchesTab extends StatelessWidget {
  const _MyMatchesTab({
    required this.tournament,
    required this.matches,
    required this.participations,
    required this.stages,
    required this.isOnline,
    required this.palette,
    required this.onReload,
  });

  final PortalTournamentSummary tournament;
  final List<PortalStageMatch> matches;
  final List<PortalParticipant> participations;
  final List<PortalStageSummary> stages;
  final bool isOnline;
  final TournamentTheme palette;
  final Future<void> Function() onReload;

  @override
  Widget build(BuildContext context) {
    if (matches.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'No tienes partidos asignados en este torneo.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppTheme.textMuted(context)),
          ),
        ),
      );
    }

    final matchesVm = context.watch<MatchesViewModel?>();
    final isDark = AppTheme.isDark(context);

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: matches.length,
      itemBuilder: (context, index) {
        final match = matches[index];
        final actions = match.actions;
        final proposal = match.activeProposal;
        final canOpenFlyer = !match.isBye && match.hasBothSlots;

        final statusBadge = _proposalBadge(proposal, actions, isDark);

        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        <String?>[
                          match.stageName,
                          'Ronda ${match.roundNumber}',
                        ].whereType<String>().join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          color: AppTheme.textMuted(context),
                        ),
                      ),
                    ),
                    if (statusBadge != null)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: statusBadge.bg,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          statusBadge.label,
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: statusBadge.fg,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  '${match.sideALabel} vs ${match.sideBLabel}',
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.headingColor(context),
                  ),
                ),
                if (match.scoreLabel != null &&
                    match.scoreLabel!.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 6),
                  Text(
                    match.scoreLabel!,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: Theme.of(context).colorScheme.primary,
                    ).tabular,
                  ),
                ] else if (proposal?.scoreFormatted != null &&
                    proposal!.scoreFormatted!.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 6),
                  Text(
                    'Propuesto: ${proposal.scoreFormatted}',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: Theme.of(context).colorScheme.primary,
                    ).tabular,
                  ),
                ],
                if (matchesVm != null &&
                    actions != null &&
                    (actions.canPropose ||
                        actions.canConfirm ||
                        actions.canDispute ||
                        actions.canEdit ||
                        actions.canCancel)) ...<Widget>[
                  const SizedBox(height: 12),
                  OfflineGuard(
                    isOnline: isOnline,
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: <Widget>[
                        if (actions.canPropose)
                          ElevatedButton.icon(
                            onPressed: matchesVm.isMutating
                                ? null
                                : () => _reportMatch(
                                      context,
                                      matchesVm,
                                      match,
                                    ),
                            icon: const Icon(Icons.edit_note_rounded, size: 18),
                            label: const Text('Reportar resultado'),
                          ),
                        if (actions.canConfirm)
                          ElevatedButton(
                            onPressed: matchesVm.isMutating
                                ? null
                                : () => _confirmMatch(
                                      context,
                                      matchesVm,
                                      match,
                                    ),
                            child: const Text('Confirmar'),
                          ),
                        if (actions.canDispute)
                          OutlinedButton(
                            onPressed: matchesVm.isMutating
                                ? null
                                : () => _disputeMatch(
                                      context,
                                      matchesVm,
                                      match,
                                    ),
                            style: OutlinedButton.styleFrom(
                              foregroundColor:
                                  Theme.of(context).colorScheme.error,
                              side: BorderSide(
                                color: Theme.of(context).colorScheme.error,
                              ),
                            ),
                            child: const Text('Disputar'),
                          ),
                        if (actions.canEdit && proposal != null)
                          OutlinedButton.icon(
                            onPressed: matchesVm.isMutating
                                ? null
                                : () => _reportMatch(
                                      context,
                                      matchesVm,
                                      match,
                                      editingProposal: proposal,
                                    ),
                            icon: const Icon(Icons.edit_outlined, size: 16),
                            label: const Text('Editar'),
                          ),
                        if (actions.canCancel)
                          OutlinedButton.icon(
                            onPressed: matchesVm.isMutating
                                ? null
                                : () => _cancelMatch(
                                      context,
                                      matchesVm,
                                      match,
                                    ),
                            style: OutlinedButton.styleFrom(
                              foregroundColor:
                                  Theme.of(context).colorScheme.error,
                            ),
                            icon: const Icon(Icons.delete_outline, size: 16),
                            label: const Text('Cancelar'),
                          ),
                      ],
                    ),
                  ),
                ],
                if (canOpenFlyer) ...<Widget>[
                  const SizedBox(height: 6),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      onPressed: () {
                        final effectiveStatus =
                            match.status.toUpperCase() == 'PENDING' &&
                                    proposal?.proposedStatus != null
                                ? proposal!.proposedStatus!
                                : match.status;
                        final effectiveSets = match.sets.isNotEmpty
                            ? match.sets
                            : (proposal?.proposedSets ??
                                const <SetScoreInput>[]);
                        final slot1Winner =
                            match.winnerParticipationKey != null
                                ? match.winnerParticipationKey ==
                                    match.slot1ParticipationKey
                                : proposal?.winnerSlot == 1;
                        final slot2Winner =
                            match.winnerParticipationKey != null
                                ? match.winnerParticipationKey ==
                                    match.slot2ParticipationKey
                                : proposal?.winnerSlot == 2;

                        final flyerData = buildMatchFlyerData(
                          tourName: tournament.tourName,
                          modality: tournament.modality,
                          logoUrl: tournament.logoUrl,
                          sponsorImageUrl: tournament.sponsorImageUrl,
                          primaryColor: tournament.primaryColor,
                          secondaryColor: tournament.secondaryColor,
                          tertiaryColor: tournament.tertiaryColor,
                          categoryName: tournament.categoryName,
                          stageKey: match.stageKey,
                          stageName: match.stageName,
                          stageFormat: match.stageFormat,
                          roundNumber: match.roundNumber,
                          stages: stages,
                          participations: participations,
                          status: effectiveStatus,
                          isWalkover: match.isWalkover ||
                              effectiveStatus.toUpperCase() == 'WALKOVER',
                          isRetired: match.isRetired ||
                              effectiveStatus.toUpperCase() == 'RETIRED',
                          slot1ParticipationKey: match.slot1ParticipationKey,
                          slot2ParticipationKey: match.slot2ParticipationKey,
                          slot1Label: match.sideALabel,
                          slot2Label: match.sideBLabel,
                          slot1SeedNumber: match.slot1SeedNumber,
                          slot2SeedNumber: match.slot2SeedNumber,
                          slot1IsWinner: slot1Winner,
                          slot2IsWinner: slot2Winner,
                          sets: effectiveSets,
                          fallbackScoreLabel:
                              match.scoreLabel ?? proposal?.scoreFormatted,
                          scheduledAt: match.scheduledAt,
                          pitchName: match.pitchName,
                        );

                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => MatchFlyerView(data: flyerData),
                          ),
                        );
                      },
                      icon: const Icon(Icons.image_outlined, size: 18),
                      label: const Text('Flyer 9:16'),
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  ({String label, Color bg, Color fg})? _proposalBadge(
    MatchProposalSummary? proposal,
    MatchProposalActions? actions,
    bool isDark,
  ) {
    if (actions?.canConfirm == true) {
      return (
        label: 'Requiere tu confirmación',
        bg: isDark ? AppTheme.darkWarningSoft : AppTheme.brandWarningSoft,
        fg: isDark ? AppTheme.darkWarning : AppTheme.brandWarning,
      );
    }
    if (proposal?.status == 'DISPUTED') {
      return (
        label: 'En disputa',
        bg: isDark ? AppTheme.darkDangerSoft : AppTheme.brandDangerSoft,
        fg: isDark ? AppTheme.darkDanger : AppTheme.brandDanger,
      );
    }
    if (proposal?.status == 'PENDING_CONFIRMATION') {
      return (
        label: 'Pendiente del rival',
        bg: isDark ? AppTheme.darkPrimarySoft : AppTheme.brandPrimarySoft,
        fg: isDark ? AppTheme.darkPrimary : AppTheme.brandPrimary,
      );
    }
    return null;
  }

  PendingResultItem _toPendingItem(PortalStageMatch match) {
    return PendingResultItem(
      tourKey: tournament.tourKey,
      tourName: tournament.tourName,
      modality: tournament.modality,
      stageName: match.stageName ?? 'Fase',
      roundNumber: match.roundNumber,
      matchKey: match.matchKey,
      matchStatus: match.status,
      mySlot: match.mySlot ?? 1,
      slot1Label: match.sideALabel,
      slot2Label: match.sideBLabel,
      proposal: match.activeProposal ??
          const MatchProposalSummary(
            proposalKey: 0,
            status: 'PENDING_CONFIRMATION',
            proposerSlot: 1,
          ),
    );
  }

  Future<void> _reportMatch(
    BuildContext context,
    MatchesViewModel matchesVm,
    PortalStageMatch match, {
    MatchProposalSummary? editingProposal,
  }) async {
    final messenger = ScaffoldMessenger.of(context);
    final ok = await showReportResultSheet(
      context,
      slot1Label: match.sideALabel,
      slot2Label: match.sideBLabel,
      editingProposal: editingProposal,
      onSubmit: ({required status, winnerSlot, sets}) async {
        final success = editingProposal != null
            ? await matchesVm.updateProposal(
                tourKey: tournament.tourKey,
                matchKey: match.matchKey,
                status: status,
                winnerSlot: winnerSlot,
                sets: sets,
              )
            : await matchesVm.submitProposal(
                tourKey: tournament.tourKey,
                matchKey: match.matchKey,
                status: status,
                winnerSlot: winnerSlot,
                sets: sets,
              );
        return success
            ? null
            : (matchesVm.actionError ?? 'No se pudo enviar la propuesta.');
      },
    );
    if (ok && context.mounted) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            editingProposal != null
                ? 'Propuesta actualizada.'
                : 'Resultado enviado.',
          ),
        ),
      );
      await onReload();
    }
  }

  Future<void> _confirmMatch(
    BuildContext context,
    MatchesViewModel matchesVm,
    PortalStageMatch match,
  ) async {
    HapticFeedback.mediumImpact();
    final messenger = ScaffoldMessenger.of(context);
    final ok = await matchesVm.confirmProposal(_toPendingItem(match));
    if (ok && context.mounted) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Resultado confirmado.')),
      );
      await onReload();
    }
  }

  Future<void> _cancelMatch(
    BuildContext context,
    MatchesViewModel matchesVm,
    PortalStageMatch match,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final ok = await matchesVm.deleteProposal(_toPendingItem(match));
    if (ok && context.mounted) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Propuesta cancelada.')),
      );
      await onReload();
    }
  }

  Future<void> _disputeMatch(
    BuildContext context,
    MatchesViewModel matchesVm,
    PortalStageMatch match,
  ) async {
    final controller = TextEditingController();
    final reason = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Disputar resultado'),
        content: TextField(
          controller: controller,
          maxLines: 3,
          maxLength: 500,
          decoration: const InputDecoration(
            hintText: 'Explica el motivo de la discrepancia...',
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            onPressed: () {
              final text = controller.text.trim();
              if (text.isNotEmpty) {
                Navigator.of(dialogContext).pop(text);
              }
            },
            child: const Text('Enviar disputa'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (reason != null && context.mounted) {
      final ok = await matchesVm.disputeProposal(_toPendingItem(match), reason);
      if (ok && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Disputa registrada.')),
        );
        await onReload();
      }
    }
  }
}

class _StandingsTab extends StatelessWidget {
  const _StandingsTab({
    required this.tourKey,
    required this.rows,
    required this.participants,
    this.myParticipationKey,
    required this.palette,
  });

  final int tourKey;
  final List<PortalStandingRow> rows;
  final List<PortalParticipant> participants;
  final int? myParticipationKey;
  final TournamentTheme palette;

  @override
  Widget build(BuildContext context) {
    if (rows.isEmpty) {
      return Center(
        child: Text(
          'Aún no hay tabla de posiciones disponible.',
          style: TextStyle(color: AppTheme.textMuted(context)),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
      children: <Widget>[
        Card(
          clipBehavior: Clip.antiAlias,
          child: _StandingsTable(
            tourKey: tourKey,
            rows: rows,
            participants: participants,
            myParticipationKey: myParticipationKey,
            palette: palette,
            standingContextLabel: 'Tabla general',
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
      return Center(
        child: Text(
          'No hay participantes inscritos aún.',
          style: TextStyle(color: AppTheme.textMuted(context)),
        ),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: participants.length,
      itemBuilder: (context, index) {
        final p = participants[index];
        final isMe =
            myParticipationKey != null && p.partKey == myParticipationKey;
        return Card(
          margin: const EdgeInsets.only(bottom: 10),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(
              color: isMe
                  ? Theme.of(context).colorScheme.secondary
                  : AppTheme.borderColor(context),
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
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: AppTheme.headingColor(context),
              ),
            ),
            subtitle: Text(
              isMe
                  ? 'Tu inscripción · Toca para ver estadísticas'
                  : 'Ver estadísticas en este torneo',
              style: TextStyle(
                fontSize: 12,
                color: isMe
                    ? Theme.of(context).colorScheme.secondary
                    : AppTheme.textMuted(context),
                fontWeight: isMe ? FontWeight.w600 : FontWeight.w400,
              ),
            ),
            trailing: Icon(
              Icons.bar_chart_rounded,
              color: Theme.of(context).colorScheme.primary,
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
