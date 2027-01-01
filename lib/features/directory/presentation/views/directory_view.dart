import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../../core/network/connectivity_service.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/app_network_image.dart';
import '../../../../core/widgets/async_state_view.dart';
import '../../../../core/widgets/cache_banner.dart';
import '../../../../core/widgets/drill_down_filter_sheet.dart';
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

  String _directoryFilterSummary(DirectoryViewModel vm) {
    final parts = <String>[];
    if (vm.sexFilter == 'M') {
      parts.add('Masculino');
    } else if (vm.sexFilter == 'F') {
      parts.add('Femenino');
    }
    if (vm.clubFilter != null) {
      for (final club in vm.clubs) {
        if (club.clubKey == vm.clubFilter) {
          parts.add(club.clubName);
          break;
        }
      }
    }
    return parts.isEmpty ? 'Todos' : parts.join(' · ');
  }

  Future<void> _openFilterSheet(
    BuildContext context,
    DirectoryViewModel vm,
  ) async {
    final categories = <DrillDownFilterCategory>[
      DrillDownFilterCategory(
        id: 'sex',
        title: 'Sexo',
        defaultLabel: 'Todos',
        selectedValue: vm.sexFilter,
        options: const <DrillDownFilterOption>[
          DrillDownFilterOption(value: null, label: 'Todos'),
          DrillDownFilterOption(value: 'M', label: 'Masculino'),
          DrillDownFilterOption(value: 'F', label: 'Femenino'),
        ],
      ),
      if (vm.clubs.isNotEmpty)
        DrillDownFilterCategory(
          id: 'club',
          title: 'Club',
          defaultLabel: 'Todos los clubes',
          selectedValue: vm.clubFilter?.toString(),
          searchable: true,
          searchHint: 'Buscar club...',
          options: <DrillDownFilterOption>[
            const DrillDownFilterOption(
              value: null,
              label: 'Todos los clubes',
            ),
            ...vm.clubs.map(
              (club) => DrillDownFilterOption(
                value: club.clubKey.toString(),
                label: club.clubName,
              ),
            ),
          ],
        ),
    ];

    final result = await showDrillDownFilterSheet(
      context: context,
      title: 'Filtrar jugadores',
      categories: categories,
    );
    if (result == null || !mounted) return;
    _debounce?.cancel();
    final rawClub = result['club'];
    await vm.applyFilters(
      search: _searchController.text,
      sexFilter: result['sex'],
      clubFilter: rawClub != null ? int.tryParse(rawClub) : null,
      updateSex: true,
      updateClub: true,
    );
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<DirectoryViewModel?>();
    final isOnline = context.watch<ConnectivityService?>()?.isOnline ?? true;

    if (vm == null) {
      return const StagePlaceholderView(
        title: 'Jugadores',
        subtitle: 'Listado público de jugadores en modo solo lectura.',
        icon: Icons.groups_outlined,
      );
    }

    final resultCountLabel = vm.players.length == 1
        ? '1 jugador encontrado'
        : '${vm.players.length} jugadores encontrados';

    return Scaffold(
      appBar: TamanacoAppBar(
        title: 'Jugadores',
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
                  const SizedBox(height: 10),
                  FilterTriggerButton(
                    key: const ValueKey<String>('directory-filter-button'),
                    activeCount: vm.activeFilterCount,
                    summaryLabel: _directoryFilterSummary(vm),
                    onTap: () => _openFilterSheet(context, vm),
                  ),
                  if (vm.status == ViewStatus.success ||
                      vm.hasActiveFilters) ...<Widget>[
                    const SizedBox(height: 6),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            vm.status == ViewStatus.loading
                                ? 'Buscando...'
                                : resultCountLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.textMuted(context),
                            ).tabular,
                          ),
                        ),
                        if (vm.hasActiveFilters) ...<Widget>[
                          const SizedBox(width: 8),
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
