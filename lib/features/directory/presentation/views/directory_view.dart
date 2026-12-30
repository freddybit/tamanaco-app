import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../../core/network/connectivity_service.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/app_network_image.dart';
import '../../../../core/widgets/async_state_view.dart';
import '../../../../core/widgets/cache_banner.dart';
import '../../../../core/widgets/shimmer_skeleton.dart';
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
  Timer? _debounce;
  bool _requestedLoad = false;

  @override
  void dispose() {
    _debounce?.cancel();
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

  void _onSearchChanged(DirectoryViewModel vm, String value) {
    setState(() {});
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      if (!mounted) return;
      vm.applyFilters(search: value);
    });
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

    final resultCountLabel = vm.players.length == 1
        ? '1 jugador encontrado'
        : '${vm.players.length} jugadores encontrados';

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
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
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
                                _debounce?.cancel();
                                _searchController.clear();
                                setState(() {});
                                vm.applyFilters(search: '');
                              },
                            ),
                      isDense: true,
                    ),
                    onSubmitted: (value) {
                      _debounce?.cancel();
                      vm.applyFilters(search: value);
                    },
                    onChanged: (value) => _onSearchChanged(vm, value),
                  ),
                  const SizedBox(height: 8),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: <Widget>[
                        _FilterChip(
                          label: 'Todos',
                          selected: vm.sexFilter == null,
                          onTap: () {
                            HapticFeedback.selectionClick();
                            vm.applyFilters(
                              search: _searchController.text,
                              sexFilter: null,
                              updateSex: true,
                            );
                          },
                        ),
                        const SizedBox(width: 8),
                        _FilterChip(
                          label: 'Masculino',
                          selected: vm.sexFilter == 'M',
                          onTap: () {
                            HapticFeedback.selectionClick();
                            vm.applyFilters(
                              search: _searchController.text,
                              sexFilter: 'M',
                              updateSex: true,
                            );
                          },
                        ),
                        const SizedBox(width: 8),
                        _FilterChip(
                          label: 'Femenino',
                          selected: vm.sexFilter == 'F',
                          onTap: () {
                            HapticFeedback.selectionClick();
                            vm.applyFilters(
                              search: _searchController.text,
                              sexFilter: 'F',
                              updateSex: true,
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                  if (vm.clubs.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 6),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: <Widget>[
                          _FilterChip(
                            label: 'Todos los clubes',
                            selected: vm.clubFilter == null,
                            onTap: () {
                              HapticFeedback.selectionClick();
                              vm.applyFilters(
                                search: _searchController.text,
                                clubFilter: null,
                                updateClub: true,
                              );
                            },
                          ),
                          ...vm.clubs.map(
                            (club) => Padding(
                              padding: const EdgeInsets.only(left: 8),
                              child: _FilterChip(
                                label: club.clubName,
                                selected: vm.clubFilter == club.clubKey,
                                onTap: () {
                                  HapticFeedback.selectionClick();
                                  vm.applyFilters(
                                    search: _searchController.text,
                                    clubFilter: club.clubKey,
                                    updateClub: true,
                                  );
                                },
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  if (vm.status == ViewStatus.success ||
                      vm.hasActiveFilters) ...<Widget>[
                    const SizedBox(height: 6),
                    Row(
                      children: <Widget>[
                        Text(
                          vm.status == ViewStatus.loading
                              ? 'Buscando...'
                              : resultCountLabel,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.textMuted(context),
                          ).tabular,
                        ),
                        const Spacer(),
                        if (vm.hasActiveFilters)
                          TextButton.icon(
                            style: TextButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 8),
                            ),
                            onPressed: () {
                              _debounce?.cancel();
                              _searchController.clear();
                              setState(() {});
                              vm.clearFilters();
                            },
                            icon: const Icon(Icons.filter_alt_off, size: 16),
                            label: const Text('Limpiar'),
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            Expanded(
              child: AsyncStateView(
                status: vm.status,
                skeletonPreset: SkeletonPreset.list,
                errorMessage: vm.errorMessage,
                emptyTitle: 'Sin jugadores encontrados',
                emptySubtitle: 'Prueba cambiando la búsqueda o los filtros.',
                emptyIcon: Icons.person_search_outlined,
                emptyActionLabel:
                    vm.hasActiveFilters ? 'Limpiar filtros' : null,
                emptyActionIcon: Icons.filter_alt_off,
                onEmptyAction: vm.hasActiveFilters
                    ? () {
                        _debounce?.cancel();
                        _searchController.clear();
                        setState(() {});
                        vm.clearFilters();
                      }
                    : null,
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

class _FilterChip extends StatelessWidget {
  const _FilterChip({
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
    final isDark = AppTheme.isDark(context);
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
          ringColor: isDark
              ? AppTheme.darkPrimaryBorder
              : AppTheme.brandPrimaryBorder,
          heroTag: 'player-avatar-${player.profileKey}',
        ),
        title: Text(
          player.fullName,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontWeight: FontWeight.w700,
            color: AppTheme.headingColor(context),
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
          style: TextStyle(
            color: AppTheme.textMuted(context),
            fontSize: 12.5,
          ),
        ),
        trailing: recordText == null
            ? Icon(Icons.chevron_right, color: AppTheme.textMuted(context))
            : Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: isDark
                      ? AppTheme.darkSecondarySoft
                      : AppTheme.brandSecondarySoft,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  recordText,
                  style: TextStyle(
                    fontSize: 12,
                    color: isDark
                        ? AppTheme.darkSecondary
                        : AppTheme.brandSecondary,
                    fontWeight: FontWeight.w800,
                  ).tabular,
                ),
              ),
        onTap: onTap,
      ),
    );
  }
}
