import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../../core/network/connectivity_service.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/tournament_theme.dart';
import '../../../../core/widgets/async_state_view.dart';
import '../../../../core/widgets/cache_banner.dart';
import '../../../../core/widgets/stage_placeholder_view.dart';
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
      appBar: AppBar(
        title: const Text('Torneos'),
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

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Row(
          children: <Widget>[
            Container(
              width: 8,
              height: 104,
              color: palette.primary,
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            tournament.tourName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context)
                                .textTheme
                                .titleMedium
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: palette.primary.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            tournament.modality,
                            style: Theme.of(context)
                                .textTheme
                                .labelSmall
                                ?.copyWith(
                                  color: palette.primary,
                                  fontWeight: FontWeight.w700,
                                ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      <String?>[
                        tournament.status,
                        tournament.categoryName,
                      ].whereType<String>().where((s) => s.isNotEmpty).join(' · '),
                      style: Theme.of(context)
                          .textTheme
                          .bodySmall
                          ?.copyWith(color: Colors.black54),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: <Widget>[
                        const Icon(Icons.group_outlined, size: 16, color: Colors.black54),
                        const SizedBox(width: 4),
                        Text(
                          '${tournament.participantsCount} inscritos',
                          style: Theme.of(context)
                              .textTheme
                              .bodySmall
                              ?.copyWith(color: Colors.black54)
                              .tabular,
                        ),
                        if (tournament.isEnrolled) ...<Widget>[
                          const Spacer(),
                          Icon(Icons.check_circle, size: 16, color: palette.primary),
                          const SizedBox(width: 4),
                          Text(
                            'Inscrito',
                            style: Theme.of(context)
                                .textTheme
                                .labelSmall
                                ?.copyWith(
                                  color: palette.primary,
                                  fontWeight: FontWeight.w700,
                                ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const Padding(
              padding: EdgeInsets.only(right: 8),
              child: Icon(Icons.chevron_right, color: Colors.black38),
            ),
          ],
        ),
      ),
    );
  }
}
