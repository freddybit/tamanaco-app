import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../../core/network/connectivity_service.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/tournament_theme.dart';
import '../../../../core/widgets/app_network_image.dart';
import '../../../../core/widgets/async_state_view.dart';
import '../../../../core/widgets/cache_banner.dart';
import '../../../../core/widgets/stage_placeholder_view.dart';
import '../../../../core/widgets/tamanaco_app_bar.dart';
import '../../../auth/presentation/view_models/auth_view_model.dart';
import '../../domain/models/portal_tournament.dart';
import '../view_models/tournaments_view_model.dart';

class TournamentsView extends StatefulWidget {
  const TournamentsView({super.key});

  @override
  State<TournamentsView> createState() => _TournamentsViewState();
}

class _TournamentsViewState extends State<TournamentsView> {
  bool _requestedLoad = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_requestedLoad) {
      _requestedLoad = true;
      final vm = context.read<TournamentsViewModel?>();
      final authVm = context.read<AuthViewModel?>();
      if (vm != null &&
          vm.currentList.isEmpty &&
          (authVm?.isAuthenticated ?? false)) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) vm.load();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<TournamentsViewModel?>();
    final isOnline = context.watch<ConnectivityService?>()?.isOnline ?? true;

    if (vm == null) {
      return const StagePlaceholderView(
        title: 'Torneos',
        subtitle:
            'Mis Torneos y Explorar Torneos con grupos, matriz, tabla y llaves.',
        icon: Icons.emoji_events_outlined,
      );
    }

    return Scaffold(
      appBar: TamanacoAppBar(
        title: 'Torneos',
        subtitle: 'Tamanaco Asociación Deportiva',
        actions: <Widget>[
          if (isOnline)
            IconButton(
              tooltip: 'Actualizar',
              icon: const Icon(Icons.refresh),
              onPressed: vm.load,
            ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: <Widget>[
            CacheBanner(
              isFromCache: vm.isFromCache,
              isOnline: isOnline,
              cachedAt: vm.cachedAt,
              onRefresh: isOnline ? vm.load : null,
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: SizedBox(
                width: double.infinity,
                child: SegmentedButton<TournamentsTab>(
                  segments: const <ButtonSegment<TournamentsTab>>[
                    ButtonSegment(
                      value: TournamentsTab.my,
                      label: Text('Mis Torneos'),
                      icon: Icon(Icons.emoji_events_outlined),
                    ),
                    ButtonSegment(
                      value: TournamentsTab.explore,
                      label: Text('Explorar'),
                      icon: Icon(Icons.explore_outlined),
                    ),
                  ],
                  selected: <TournamentsTab>{vm.activeTab},
                  onSelectionChanged: (selected) {
                    vm.selectTab(selected.first);
                  },
                ),
              ),
            ),
            Expanded(
              child: AsyncStateView(
                status: vm.status,
                errorMessage: vm.errorMessage,
                emptyTitle: vm.activeTab == TournamentsTab.my
                    ? 'Aún no estás inscrito en torneos'
                    : 'No hay torneos disponibles',
                emptySubtitle: vm.activeTab == TournamentsTab.my
                    ? 'Explora los torneos activos en la pestaña Explorar.'
                    : 'Vuelve a consultar más tarde.',
                emptyIcon: Icons.emoji_events_outlined,
                onRetry: vm.load,
                child: RefreshIndicator(
                  onRefresh: vm.load,
                  child: ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                    itemCount: vm.currentList.length,
                    itemBuilder: (context, index) {
                      final tour = vm.currentList[index];
                      return _TournamentCard(
                        tournament: tour,
                        onTap: () => context.push(
                          '/portal/tournaments/${tour.tourKey}',
                          extra: tour,
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TournamentCard extends StatelessWidget {
  const _TournamentCard({
    required this.tournament,
    required this.onTap,
  });

  final PortalTournamentSummary tournament;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = TournamentTheme.fromHex(
      primaryColor: tournament.primaryColor,
      secondaryColor: tournament.secondaryColor,
      tertiaryColor: tournament.tertiaryColor,
    );

    final statusLabel = switch (tournament.status) {
      'OPEN' => 'Inscripción abierta',
      'IN_PROGRESS' => 'En curso',
      'COMPLETED' => 'Finalizado',
      'DRAFT' => 'Borrador',
      _ => tournament.status,
    };

    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Stack(
              clipBehavior: Clip.none,
              children: <Widget>[
                TournamentBannerImage(
                  bannerUrl: tournament.bannerUrl,
                  palette: palette,
                  height: 92,
                ),
                Positioned(
                  left: 14,
                  bottom: -22,
                  child: TournamentLogoImage(
                    logoUrl: tournament.logoUrl,
                    size: 52,
                    borderRadius: 14,
                    borderColor: Colors.white,
                  ),
                ),
                if (tournament.isEnrolled)
                  Positioned(
                    right: 12,
                    top: 10,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.brandSecondary,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Icon(
                            Icons.check_circle,
                            size: 13,
                            color: Colors.white,
                          ),
                          SizedBox(width: 4),
                          Text(
                            'Inscrito',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 30, 14, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    tournament.tourName,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.brandNavy,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: <Widget>[
                      _PillBadge(
                        label: tournament.modality,
                        bg: palette.primary.withValues(alpha: 0.12),
                        fg: palette.primary,
                      ),
                      if (statusLabel.isNotEmpty)
                        _PillBadge(
                          label: statusLabel,
                          bg: AppTheme.brandSubtle,
                          fg: AppTheme.brandTextMain,
                        ),
                      if (tournament.categoryName != null &&
                          tournament.categoryName!.isNotEmpty)
                        _PillBadge(
                          label: tournament.categoryName!,
                          bg: palette.secondary.withValues(alpha: 0.12),
                          fg: palette.secondary,
                        ),
                    ],
                  ),
                  if (tournament.myLabel != null &&
                      tournament.myLabel!.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 8),
                    Text(
                      'Participación: ${tournament.myLabel}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AppTheme.brandTextMain,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  Row(
                    children: <Widget>[
                      const Icon(
                        Icons.group_outlined,
                        size: 16,
                        color: AppTheme.brandTextMuted,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '${tournament.participantsCount} inscritos',
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: AppTheme.brandTextMuted,
                        ).tabular,
                      ),
                      const Spacer(),
                      Text(
                        'Ver torneo',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: palette.primary,
                        ),
                      ),
                      Icon(
                        Icons.chevron_right,
                        size: 18,
                        color: palette.primary,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PillBadge extends StatelessWidget {
  const _PillBadge({
    required this.label,
    required this.bg,
    required this.fg,
  });

  final String label;
  final Color bg;
  final Color fg;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: fg,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
