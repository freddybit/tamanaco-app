import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/async_state_view.dart';
import '../../../profile/domain/models/player_profile.dart';
import '../../domain/models/directory_player.dart';
import '../view_models/directory_view_model.dart';

/// Public read-only sports profile opened from the Directory tab.
/// Never displays sensitive documents, phone numbers, emails, or financial data.
class DirectoryPlayerDetailView extends StatefulWidget {
  const DirectoryPlayerDetailView({
    super.key,
    required this.profileKey,
    this.initialPlayer,
  });

  final int profileKey;
  final DirectoryPlayer? initialPlayer;

  @override
  State<DirectoryPlayerDetailView> createState() =>
      _DirectoryPlayerDetailViewState();
}

class _DirectoryPlayerDetailViewState extends State<DirectoryPlayerDetailView> {
  ViewStatus _status = ViewStatus.loading;
  DirectoryPlayer? _player;
  PlayerMatchHistory? _history;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _player = widget.initialPlayer;
    _load();
  }

  Future<void> _load() async {
    final vm = context.read<DirectoryViewModel?>();
    if (vm == null) {
      setState(() {
        _status = _player == null ? ViewStatus.empty : ViewStatus.success;
      });
      return;
    }

    setState(() {
      _status = ViewStatus.loading;
      _errorMessage = null;
    });

    try {
      final detail = await vm.repository.fetchPlayerDetail(widget.profileKey);
      if (!mounted) return;
      setState(() {
        _player = detail.player;
        _history = detail.history;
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
    final player = _player;
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(player?.fullName.isNotEmpty == true ? player!.fullName : 'Jugador'),
      ),
      body: SafeArea(
        child: AsyncStateView(
          status: _status,
          errorMessage: _errorMessage,
          onRetry: _load,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: <Widget>[
              if (player != null)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            CircleAvatar(
                              radius: 26,
                              backgroundColor:
                                  scheme.primary.withValues(alpha: 0.14),
                              child: Icon(
                                Icons.person,
                                color: scheme.primary,
                                size: 28,
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    player.fullName,
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleMedium
                                        ?.copyWith(fontWeight: FontWeight.w700),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    player.age != null
                                        ? '${player.sex} · ${player.age} años'
                                        : player.sex,
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodySmall
                                        ?.copyWith(color: Colors.black54),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        if (player.clubs.isNotEmpty ||
                            player.tennisCategories.isNotEmpty) ...<Widget>[
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: <Widget>[
                              ...player.clubs.map(
                                (c) => Chip(
                                  label: Text(c.clubName),
                                  visualDensity: VisualDensity.compact,
                                  side: BorderSide.none,
                                ),
                              ),
                              ...player.tennisCategories.map(
                                (cat) => Chip(
                                  label: Text(cat.categoryName),
                                  visualDensity: VisualDensity.compact,
                                  side: BorderSide.none,
                                  backgroundColor:
                                      scheme.primary.withValues(alpha: 0.08),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              const SizedBox(height: 16),
              if (_history != null) ...<Widget>[
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: <Widget>[
                        _StatCell(label: 'Jugados', value: '${_history!.summary.played}'),
                        _StatCell(label: 'Victorias', value: '${_history!.summary.won}'),
                        _StatCell(label: 'Derrotas', value: '${_history!.summary.lost}'),
                        _StatCell(
                          label: 'Racha',
                          value: '${_history!.summary.currentWinStreak}',
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Últimos partidos',
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        color: Colors.black54,
                      ),
                ),
                const SizedBox(height: 8),
                if (_history!.matches.isEmpty)
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(20),
                      child: Center(
                        child: Text('Este jugador aún no tiene partidos registrados.'),
                      ),
                    ),
                  )
                else
                  ..._history!.matches.take(20).map(
                        (match) => Card(
                          margin: const EdgeInsets.only(bottom: 8),
                          child: ListTile(
                            title: Text(
                              'vs ${match.opponentLabel.isNotEmpty ? match.opponentLabel : 'Por definir'}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            subtitle: Text(
                              '${match.tourName} · ${match.stageName}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            trailing: Text(
                              match.scoreFormatted.isNotEmpty
                                  ? match.scoreFormatted
                                  : match.outcome,
                              style: Theme.of(context)
                                  .textTheme
                                  .bodyMedium
                                  ?.copyWith(fontWeight: FontWeight.w700)
                                  .tabular,
                            ),
                          ),
                        ),
                      ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _StatCell extends StatelessWidget {
  const _StatCell({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: <Widget>[
          Text(
            value,
            style: Theme.of(context)
                .textTheme
                .titleLarge
                ?.copyWith(fontWeight: FontWeight.w700)
                .tabular,
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Colors.black54,
                ),
          ),
        ],
      ),
    );
  }
}
