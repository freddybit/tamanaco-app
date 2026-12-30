import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/network/connectivity_service.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/tournament_theme.dart';
import '../../../../core/widgets/async_state_view.dart';
import '../../../../core/widgets/cache_banner.dart';
import '../../domain/models/portal_tournament.dart';
import '../view_models/tournaments_view_model.dart';

/// Dynamic-themed detail view for `/tournaments/portal/:tourKey` with offline support.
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
    } on Exception catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.toString();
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
            title: Text(summary?.tourName ?? 'Detalle de Torneo'),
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
              tabs: const <Tab>[
                Tab(text: 'Mis partidos'),
                Tab(text: 'Fases'),
                Tab(text: 'Tabla'),
                Tab(text: 'Inscritos'),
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
                        : TabBarView(
                            children: <Widget>[
                              _MyMatchesTab(matches: _detail!.myMatches),
                              _StagesTab(stages: _detail!.stages),
                              _StandingsTab(rows: _detail!.globalStandings),
                              _ParticipantsTab(
                                participants: _detail!.participations,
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
              style: const TextStyle(fontWeight: FontWeight.w700),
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
          style: const TextStyle(fontWeight: FontWeight.w600),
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
                    ?.copyWith(fontWeight: FontWeight.w700)
                    .tabular,
              ),
      ),
    );
  }
}

class _StandingsTab extends StatelessWidget {
  const _StandingsTab({required this.rows});

  final List<PortalStandingRow> rows;

  @override
  Widget build(BuildContext context) {
    if (rows.isEmpty) {
      return const Center(
        child: Text('Aún no hay tabla de posiciones disponible.'),
      );
    }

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
                      cells: <DataCell>[
                        DataCell(Text('${r.position}', style: const TextStyle().tabular)),
                        DataCell(Text(r.label)),
                        DataCell(Text('${r.played}', style: const TextStyle().tabular)),
                        DataCell(Text('${r.won}', style: const TextStyle().tabular)),
                        DataCell(Text('${r.lost}', style: const TextStyle().tabular)),
                        DataCell(
                          Text(
                            '${r.points}',
                            style: const TextStyle(fontWeight: FontWeight.w700).tabular,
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
  const _ParticipantsTab({required this.participants});

  final List<PortalParticipant> participants;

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
        return Card(
          margin: const EdgeInsets.only(bottom: 8),
          child: ListTile(
            leading: CircleAvatar(
              child: Text('${index + 1}', style: const TextStyle().tabular),
            ),
            title: Text(p.label),
          ),
        );
      },
    );
  }
}
