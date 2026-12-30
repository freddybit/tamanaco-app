import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/network/api_exception.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/app_network_image.dart';
import '../../../../core/widgets/async_state_view.dart';
import '../../../../core/widgets/shimmer_skeleton.dart';
import '../../../../core/widgets/tamanaco_app_bar.dart';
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
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.message;
        _status = ViewStatus.error;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'No se pudo cargar la ficha del jugador.';
        _status = ViewStatus.error;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final player = _player;
    final isDark = AppTheme.isDark(context);
    final scheme = Theme.of(context).colorScheme;
    final secondaryPhotoUrl = resolveRemoteImageUrl(player?.photoTwoUrl);
    final primaryPhotoUrl = player?.photoOneUrl;
    final canZoomPrimary = resolveRemoteImageUrl(primaryPhotoUrl) != null;

    return Scaffold(
      appBar: TamanacoAppBar(
        title: player?.fullName.isNotEmpty == true
            ? player!.fullName
            : 'Jugador',
        subtitle: 'Ficha deportiva pública',
      ),
      body: SafeArea(
        child: AsyncStateView(
          status: _status,
          skeletonPreset: SkeletonPreset.profile,
          errorMessage: _errorMessage,
          onRetry: _load,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: <Widget>[
              if (player != null)
                Card(
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Container(
                        height: 6,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: <Color>[scheme.primary, scheme.secondary],
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Row(
                              children: <Widget>[
                                GestureDetector(
                                  onTap: canZoomPrimary
                                      ? () => showPhotoLightbox(
                                            context,
                                            imageUrl: primaryPhotoUrl!,
                                            title: player.fullName,
                                          )
                                      : null,
                                  child: PlayerAvatar(
                                    name: player.fullName,
                                    photoUrl: primaryPhotoUrl,
                                    radius: 36,
                                    ringColor: scheme.primary,
                                    heroTag:
                                        'player-avatar-${player.profileKey}',
                                  ),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: <Widget>[
                                      Text(
                                        player.fullName,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 18,
                                          fontWeight: FontWeight.w800,
                                          color: AppTheme.headingColor(context),
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        player.age != null
                                            ? '${player.sex} · ${player.age} años'
                                            : player.sex,
                                        style: TextStyle(
                                          fontSize: 13,
                                          color: AppTheme.textMuted(context),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                if (secondaryPhotoUrl != null) ...<Widget>[
                                  const SizedBox(width: 8),
                                  GestureDetector(
                                    onTap: () => showPhotoLightbox(
                                      context,
                                      imageUrl: player.photoTwoUrl!,
                                      title: player.fullName,
                                    ),
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(10),
                                      child: Image.network(
                                        secondaryPhotoUrl,
                                        width: 52,
                                        height: 52,
                                        fit: BoxFit.cover,
                                        errorBuilder: (_, _, _) =>
                                            const SizedBox.shrink(),
                                      ),
                                    ),
                                  ),
                                ],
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
                                    ),
                                  ),
                                  ...player.tennisCategories.map(
                                    (cat) => Chip(
                                      label: Text(cat.categoryName),
                                      visualDensity: VisualDensity.compact,
                                      backgroundColor: isDark
                                          ? AppTheme.darkSecondarySoft
                                          : AppTheme.brandSecondarySoft,
                                      side: BorderSide(
                                        color: isDark
                                            ? AppTheme.darkSecondaryBorder
                                            : AppTheme.brandSecondaryBorder,
                                      ),
                                      labelStyle: TextStyle(
                                        color: isDark
                                            ? AppTheme.darkSecondary
                                            : AppTheme.brandSecondary,
                                        fontWeight: FontWeight.w700,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 16),
              if (_history != null) ...<Widget>[
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: <Widget>[
                        _StatCell(
                          label: 'Jugados',
                          value: '${_history!.summary.played}',
                        ),
                        _StatCell(
                          label: 'Victorias',
                          value: '${_history!.summary.won}',
                          color: isDark
                              ? AppTheme.darkSecondary
                              : AppTheme.brandSecondary,
                        ),
                        _StatCell(
                          label: 'Derrotas',
                          value: '${_history!.summary.lost}',
                          color: isDark
                              ? AppTheme.darkDanger
                              : AppTheme.brandDanger,
                        ),
                        _StatCell(
                          label: 'Racha',
                          value: '${_history!.summary.currentWinStreak}',
                          color: scheme.primary,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Últimos partidos',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textMuted(context),
                  ),
                ),
                const SizedBox(height: 8),
                if (_history!.matches.isEmpty)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Center(
                        child: Text(
                          'Este jugador aún no tiene partidos registrados.',
                          style: TextStyle(color: AppTheme.textMuted(context)),
                        ),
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
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: AppTheme.headingColor(context),
                              ),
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
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 13,
                              ).tabular,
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
  const _StatCell({required this.label, required this.value, this.color});

  final String label;
  final String value;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: <Widget>[
          Text(
            value,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: color ?? AppTheme.headingColor(context),
            ).tabular,
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              color: AppTheme.textMuted(context),
            ),
          ),
        ],
      ),
    );
  }
}
