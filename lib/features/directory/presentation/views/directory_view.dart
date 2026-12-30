import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../../core/network/connectivity_service.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/app_network_image.dart';
import '../../../../core/widgets/async_state_view.dart';
import '../../../../core/widgets/cache_banner.dart';
import '../../../../core/widgets/stage_placeholder_view.dart';
import '../../../../core/widgets/tamanaco_app_bar.dart';
import '../../../auth/presentation/view_models/auth_view_model.dart';
import '../../domain/models/directory_player.dart';
import '../view_models/directory_view_model.dart';

class DirectoryView extends StatefulWidget {
  const DirectoryView({super.key});

  @override
  State<DirectoryView> createState() => _DirectoryViewState();
}

class _DirectoryViewState extends State<DirectoryView> {
  final _searchController = TextEditingController();
  bool _requestedLoad = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_requestedLoad) {
      _requestedLoad = true;
      final vm = context.read<DirectoryViewModel?>();
      final authVm = context.read<AuthViewModel?>();
      if (vm != null &&
          vm.players.isEmpty &&
          (authVm?.isAuthenticated ?? false)) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) vm.load();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<DirectoryViewModel?>();
    final isOnline = context.watch<ConnectivityService?>()?.isOnline ?? true;

    if (vm == null) {
      return const StagePlaceholderView(
        title: 'Directorio',
        subtitle: 'Directorio público de jugadores en modo solo lectura.',
        icon: Icons.groups_outlined,
      );
    }

    return Scaffold(
      appBar: TamanacoAppBar(
        title: 'Directorio',
        subtitle: 'Jugadores activos del club',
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
              child: Column(
                children: <Widget>[
                  TextField(
                    controller: _searchController,
                    textInputAction: TextInputAction.search,
                    decoration: InputDecoration(
                      hintText: 'Buscar jugador por nombre...',
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: _searchController.text.isEmpty
                          ? null
                          : IconButton(
                              tooltip: 'Limpiar búsqueda',
                              icon: const Icon(Icons.close),
                              onPressed: () {
                                _searchController.clear();
                                vm.applyFilters(
                                  search: '',
                                  sexFilter: vm.sexFilter,
                                );
                              },
                            ),
                      isDense: true,
                    ),
                    onSubmitted: (value) => vm.applyFilters(
                      search: value,
                      sexFilter: vm.sexFilter,
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: <Widget>[
                      _SexChip(
                        label: 'Todos',
                        selected: vm.sexFilter == null,
                        onTap: () => vm.applyFilters(
                          search: _searchController.text,
                          sexFilter: null,
                        ),
                      ),
                      const SizedBox(width: 8),
                      _SexChip(
                        label: 'Masculino',
                        selected: vm.sexFilter == 'M',
                        onTap: () => vm.applyFilters(
                          search: _searchController.text,
                          sexFilter: 'M',
                        ),
                      ),
                      const SizedBox(width: 8),
                      _SexChip(
                        label: 'Femenino',
                        selected: vm.sexFilter == 'F',
                        onTap: () => vm.applyFilters(
                          search: _searchController.text,
                          sexFilter: 'F',
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Expanded(
              child: AsyncStateView(
                status: vm.status,
                errorMessage: vm.errorMessage,
                emptyTitle: 'Sin jugadores encontrados',
                emptySubtitle: 'Prueba cambiando la búsqueda o los filtros.',
                emptyIcon: Icons.person_search_outlined,
                onRetry: vm.load,
                child: RefreshIndicator(
                  onRefresh: vm.load,
                  child: ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                    itemCount: vm.players.length,
                    itemBuilder: (context, index) {
                      final player = vm.players[index];
                      return _DirectoryPlayerCard(
                        player: player,
                        onTap: () => context.push(
                          '/portal/players/${player.profileKey}',
                          extra: player,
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

class _SexChip extends StatelessWidget {
  const _SexChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onTap(),
      visualDensity: VisualDensity.compact,
    );
  }
}

class _DirectoryPlayerCard extends StatelessWidget {
  const _DirectoryPlayerCard({
    required this.player,
    required this.onTap,
  });

  final DirectoryPlayer player;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final stats = player.stats;
    final recordText =
        stats != null ? '${stats.matchesWon}G - ${stats.matchesLost}P' : null;
    final clubLabel =
        player.clubs.isNotEmpty ? player.clubs.first.clubName : null;

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        minVerticalPadding: 12,
        leading: PlayerAvatar(
          name: player.fullName,
          photoUrl: player.photoOneUrl,
          radius: 24,
          ringColor: AppTheme.brandPrimaryBorder,
        ),
        title: Text(
          player.fullName,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontWeight: FontWeight.w700,
            color: AppTheme.brandNavy,
          ),
        ),
        subtitle: Text(
          <String?>[
            clubLabel,
            player.tennisCategories.isNotEmpty
                ? player.tennisCategories.first.categoryName
                : null,
          ].whereType<String>().where((s) => s.isNotEmpty).join(' · '),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(color: AppTheme.brandTextMuted, fontSize: 12.5),
        ),
        trailing: recordText == null
            ? const Icon(Icons.chevron_right, color: AppTheme.brandTextMuted)
            : Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: AppTheme.brandSecondarySoft,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  recordText,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppTheme.brandSecondary,
                    fontWeight: FontWeight.w800,
                  ).tabular,
                ),
              ),
        onTap: onTap,
      ),
    );
  }
}
