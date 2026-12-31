import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../../core/network/connectivity_service.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/tournament_theme.dart';
import '../../../../core/widgets/app_network_image.dart';
import '../../../../core/widgets/async_state_view.dart';
import '../../../../core/widgets/cache_banner.dart';
import '../../../../core/widgets/offline_guard.dart';
import '../../../../core/widgets/shimmer_skeleton.dart';
import '../../../../core/widgets/stage_placeholder_view.dart';
import '../../../../core/widgets/tamanaco_app_bar.dart';
import '../../../auth/presentation/view_models/auth_view_model.dart';
import '../../domain/models/match_flyer_data.dart';
import '../../domain/models/pending_results.dart';
import '../view_models/matches_view_model.dart';
import 'match_flyer_view.dart';
import 'report_result_sheet.dart';

class PendingResultsView extends StatefulWidget {
  const PendingResultsView({super.key});

  @override
  State<PendingResultsView> createState() => _PendingResultsViewState();
}

class _PendingResultsViewState extends State<PendingResultsView>
    with SingleTickerProviderStateMixin {
  bool _requestedLoad = false;
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    final initialTab = context.read<MatchesViewModel?>()?.activeTab;
    _tabController = TabController(
      length: 2,
      vsync: this,
      initialIndex: initialTab == MatchesTab.results ? 1 : 0,
    );
    _tabController.addListener(_handleTabChange);
  }

  @override
  void dispose() {
    _tabController.removeListener(_handleTabChange);
    _tabController.dispose();
    super.dispose();
  }

  void _handleTabChange() {
    if (_tabController.indexIsChanging) return;
    final vm = context.read<MatchesViewModel?>();
    if (vm == null) return;
    final tab =
        _tabController.index == 0 ? MatchesTab.toPlay : MatchesTab.results;
    if (vm.activeTab != tab) {
      HapticFeedback.selectionClick();
      vm.selectTab(tab);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_requestedLoad) {
      _requestedLoad = true;
      final vm = context.read<MatchesViewModel?>();
      final authVm = context.read<AuthViewModel?>();
      if (vm != null && (authVm?.isAuthenticated ?? false)) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) vm.load();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<MatchesViewModel?>();
    final isOnline = context.watch<ConnectivityService?>()?.isOnline ?? true;
    final scheme = Theme.of(context).colorScheme;
    final isDark = AppTheme.isDark(context);

    if (vm == null) {
      return const StagePlaceholderView(
        title: 'Partidos',
        subtitle:
            'Partidos por jugar, resultados pendientes, disputas y flyers 9:16 propios.',
        icon: Icons.sports_tennis_outlined,
      );
    }

    final targetIndex = vm.activeTab == MatchesTab.toPlay ? 0 : 1;
    if (_tabController.index != targetIndex &&
        !_tabController.indexIsChanging) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted &&
            _tabController.index != targetIndex &&
            !_tabController.indexIsChanging) {
          _tabController.animateTo(targetIndex);
        }
      });
    }

    final resultsCount = vm.payload.awaitingMyConfirmation.length +
        vm.payload.submittedByMe.length +
        vm.payload.disputed.length;

    return Scaffold(
      appBar: TamanacoAppBar(
        title: 'Partidos',
        subtitle: 'Por jugar y resultados pendientes',
        actions: <Widget>[
          if (isOnline)
            IconButton(
              tooltip: 'Actualizar',
              icon: const Icon(Icons.refresh),
              onPressed: vm.load,
            ),
        ],
        bottom: TabBar(
          controller: _tabController,
          labelColor: scheme.primary,
          unselectedLabelColor: AppTheme.textMuted(context),
          indicatorColor: scheme.primary,
          onTap: (index) {
            HapticFeedback.selectionClick();
            vm.selectTab(
              index == 0 ? MatchesTab.toPlay : MatchesTab.results,
            );
          },
          tabs: <Tab>[
            Tab(text: 'Por jugar (${vm.toPlayCount})'),
            Tab(text: 'Resultados ($resultsCount)'),
          ],
        ),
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
            if (vm.actionError != null)
              Container(
                width: double.infinity,
                color: isDark
                    ? AppTheme.darkDangerSoft
                    : AppTheme.brandDangerSoft,
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Text(
                  vm.actionError!,
                  style: TextStyle(color: scheme.error),
                ),
              ),
            Expanded(
              child: TabBarView(
                controller: _tabController,
                children: <Widget>[
                  _buildUpcomingTab(context, vm, isOnline),
                  _buildResultsTab(context, vm, isOnline),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildUpcomingTab(
    BuildContext context,
    MatchesViewModel vm,
    bool isOnline,
  ) {
    final tabStatus = vm.statusForTab(MatchesTab.toPlay);
    return AsyncStateView(
      status: tabStatus,
      skeletonPreset: SkeletonPreset.cards,
      errorMessage: vm.errorMessage,
      emptyTitle: 'Sin partidos por jugar',
      emptySubtitle:
          'Cuando te asignen próximos partidos en un torneo aparecerán aquí.',
      emptyIcon: Icons.sports_tennis_outlined,
      onRetry: vm.load,
      child: tabStatus != ViewStatus.success
          ? const SizedBox.shrink()
          : Column(
              children: <Widget>[
                _TournamentFilterBar(
                  totalCount: vm.toPlayCount,
                  tournaments: vm.availableUpcomingTournaments,
                  selectedTourKey: vm.selectedTourKey,
                  onSelected: (tourKey) {
                    HapticFeedback.selectionClick();
                    vm.selectTournamentFilter(tourKey);
                  },
                ),
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: vm.load,
                    child: _buildUpcomingList(context, vm, isOnline),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildResultsTab(
    BuildContext context,
    MatchesViewModel vm,
    bool isOnline,
  ) {
    final tabStatus = vm.statusForTab(MatchesTab.results);
    return AsyncStateView(
      status: tabStatus,
      skeletonPreset: SkeletonPreset.cards,
      errorMessage: vm.errorMessage,
      emptyTitle: 'Todo al día',
      emptySubtitle:
          'No tienes resultados pendientes por confirmar ni en disputa.',
      emptyIcon: Icons.check_circle_outline,
      onRetry: vm.load,
      child: tabStatus != ViewStatus.success
          ? const SizedBox.shrink()
          : RefreshIndicator(
              onRefresh: vm.load,
              child: _buildResultsList(context, vm, isOnline),
            ),
    );
  }

  Widget _buildUpcomingList(
    BuildContext context,
    MatchesViewModel vm,
    bool isOnline,
  ) {
    final matches = vm.filteredUpcomingMatches;
    if (matches.isEmpty) {
      return const SizedBox.shrink();
    }
    final heroMatch = matches.first;
    final remaining = matches.skip(1).toList(growable: false);

    return ListView(
      key: const PageStorageKey<String>('matches-upcoming-list'),
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
      children: <Widget>[
        _NextMatchHeroCard(
          item: heroMatch,
          isOnline: isOnline,
          isBusy: vm.isMutating,
          onOpenTournament: () =>
              context.push('/portal/tournaments/${heroMatch.tourKey}'),
          onReport: heroMatch.hasBothSlots
              ? () => _reportUpcoming(context, vm, heroMatch)
              : null,
          onOpenFlyer: heroMatch.hasBothSlots
              ? () => _openUpcomingFlyer(context, heroMatch)
              : null,
        ),
        if (remaining.isNotEmpty) ...<Widget>[
          const SizedBox(height: 14),
          _SectionHeader(
            title: 'Próximos partidos',
            count: remaining.length,
          ),
          ...remaining.map(
            (item) => _UpcomingMatchCard(
              item: item,
              isOnline: isOnline,
              isBusy: vm.isMutating,
              onTap: () => context.push('/portal/tournaments/${item.tourKey}'),
              onReport: item.hasBothSlots
                  ? () => _reportUpcoming(context, vm, item)
                  : null,
              onOpenFlyer: item.hasBothSlots
                  ? () => _openUpcomingFlyer(context, item)
                  : null,
            ),
          ),
        ],
      ],
    );
  }

  void _openUpcomingFlyer(BuildContext context, UpcomingMatchItem item) {
    final data = buildMatchFlyerData(
      tourName: item.tourName,
      modality: item.modality,
      logoUrl: item.logoUrl,
      sponsorImageUrl: item.sponsorImageUrl,
      primaryColor: item.primaryColor,
      secondaryColor: item.secondaryColor,
      tertiaryColor: item.tertiaryColor,
      categoryName: item.categoryName,
      stageKey: item.stageKey,
      stageName: item.stageName,
      stageFormat: item.stageFormat,
      roundNumber: item.roundNumber,
      stageMaxRound: item.stageMaxRound,
      status: item.status,
      slot1ParticipationKey: item.slot1ParticipationKey,
      slot2ParticipationKey: item.slot2ParticipationKey,
      slot1Label: item.slot1Label,
      slot2Label: item.slot2Label,
      slot1SeedNumber: item.slot1SeedNumber,
      slot2SeedNumber: item.slot2SeedNumber,
      scheduledAt: item.scheduledAt,
      pitchName: item.pitchName,
    );
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => MatchFlyerView(
          data: data,
          tourKey: item.tourKey,
          matchKey: item.matchKey,
          hydrateFromTournamentDetail: true,
        ),
      ),
    );
  }

  Widget _buildResultsList(
    BuildContext context,
    MatchesViewModel vm,
    bool isOnline,
  ) {
    if (vm.payload.isEmpty) {
      return const SizedBox.shrink();
    }
    return ListView(
      key: const PageStorageKey<String>('matches-results-list'),
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
      children: <Widget>[
        if (vm.payload.awaitingMyConfirmation.isNotEmpty) ...<Widget>[
          _SectionHeader(
            title: 'Por confirmar',
            count: vm.payload.awaitingMyConfirmation.length,
          ),
          ...vm.payload.awaitingMyConfirmation.map(
            (item) => _ProposalCard(
              item: item,
              isOnline: isOnline,
              isBusy: vm.isMutating,
              canRespond: true,
              canEdit: false,
              canDelete: false,
              onConfirm: () => _confirm(context, vm, item),
              onDispute: () => _dispute(context, vm, item),
            ),
          ),
          const SizedBox(height: 12),
        ],
        if (vm.payload.submittedByMe.isNotEmpty) ...<Widget>[
          _SectionHeader(
            title: 'Enviados por mí',
            count: vm.payload.submittedByMe.length,
          ),
          ...vm.payload.submittedByMe.map(
            (item) => _ProposalCard(
              item: item,
              isOnline: isOnline,
              isBusy: vm.isMutating,
              canRespond: false,
              canEdit: true,
              canDelete: true,
              onEdit: () => _editProposal(context, vm, item),
              onDelete: () => _delete(context, vm, item),
            ),
          ),
          const SizedBox(height: 12),
        ],
        if (vm.payload.disputed.isNotEmpty) ...<Widget>[
          _SectionHeader(
            title: 'En disputa',
            count: vm.payload.disputed.length,
          ),
          ...vm.payload.disputed.map(
            (item) => _ProposalCard(
              item: item,
              isOnline: isOnline,
              isBusy: vm.isMutating,
              canRespond: false,
              canEdit: false,
              canDelete: false,
            ),
          ),
        ],
      ],
    );
  }

  Future<void> _reportUpcoming(
    BuildContext context,
    MatchesViewModel vm,
    UpcomingMatchItem item,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final sent = await showReportResultSheet(
      context,
      slot1Label: item.slot1Label,
      slot2Label: item.slot2Label,
      onSubmit: ({required status, winnerSlot, sets}) async {
        final ok = await vm.submitProposal(
          tourKey: item.tourKey,
          matchKey: item.matchKey,
          status: status,
          winnerSlot: winnerSlot,
          sets: sets,
        );
        return ok
            ? null
            : (vm.actionError ?? 'No se pudo enviar la propuesta.');
      },
    );
    if (sent && mounted) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text(
            'Resultado enviado. Queda pendiente de confirmación del rival.',
          ),
        ),
      );
    }
  }

  Future<void> _editProposal(
    BuildContext context,
    MatchesViewModel vm,
    PendingResultItem item,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final saved = await showReportResultSheet(
      context,
      slot1Label: item.slot1Label,
      slot2Label: item.slot2Label,
      editingProposal: item.proposal,
      onSubmit: ({required status, winnerSlot, sets}) async {
        final ok = await vm.updateProposal(
          tourKey: item.tourKey,
          matchKey: item.matchKey,
          status: status,
          winnerSlot: winnerSlot,
          sets: sets,
        );
        return ok
            ? null
            : (vm.actionError ?? 'No se pudo actualizar la propuesta.');
      },
    );
    if (saved && mounted) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text(
            'Propuesta actualizada. Espera la confirmación del rival.',
          ),
        ),
      );
    }
  }

  Future<void> _confirm(
    BuildContext context,
    MatchesViewModel vm,
    PendingResultItem item,
  ) async {
    HapticFeedback.mediumImpact();
    final messenger = ScaffoldMessenger.of(context);
    final ok = await vm.confirmProposal(item);
    if (ok && mounted) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Resultado confirmado.')),
      );
    }
  }

  Future<void> _delete(
    BuildContext context,
    MatchesViewModel vm,
    PendingResultItem item,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final ok = await vm.deleteProposal(item);
    if (ok && mounted) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Propuesta eliminada.')),
      );
    }
  }

  Future<void> _dispute(
    BuildContext context,
    MatchesViewModel vm,
    PendingResultItem item,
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
      final ok = await vm.disputeProposal(item, reason);
      if (ok && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Disputa registrada.')),
        );
      }
    }
  }
}

class _NextMatchHeroCard extends StatelessWidget {
  const _NextMatchHeroCard({
    required this.item,
    required this.isOnline,
    required this.isBusy,
    required this.onOpenTournament,
    this.onReport,
    this.onOpenFlyer,
  });

  final UpcomingMatchItem item;
  final bool isOnline;
  final bool isBusy;
  final VoidCallback onOpenTournament;
  final VoidCallback? onReport;
  final VoidCallback? onOpenFlyer;

  @override
  Widget build(BuildContext context) {
    final palette = TournamentTheme.fromHex(
      primaryColor: item.primaryColor,
      secondaryColor: item.secondaryColor,
    );
    final isInProgress = item.status == 'IN_PROGRESS';

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[
            palette.primary,
            Color.lerp(palette.primary, AppTheme.brandNavy, 0.35) ??
                AppTheme.brandNavy,
          ],
        ),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: palette.primary.withValues(alpha: 0.24),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onOpenTournament,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Icon(
                            isInProgress
                                ? Icons.play_circle_fill
                                : Icons.sports_tennis,
                            size: 13,
                            color: Colors.white,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            isInProgress
                                ? 'EN JUEGO AHORA'
                                : 'PRÓXIMO PARTIDO',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Spacer(),
                    TournamentLogoImage(
                      logoUrl: item.logoUrl,
                      size: 32,
                      borderRadius: 8,
                      borderColor: Colors.white.withValues(alpha: 0.5),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  '${item.tourName} · ${item.stageName} · R${item.roundNumber}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Colors.white.withValues(alpha: 0.85),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '${item.slot1Label} vs ${item.slot2Label}',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                    height: 1.2,
                  ),
                ),
                if (item.scheduledAt != null || item.pitchName != null) ...<Widget>[
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 14,
                    runSpacing: 6,
                    children: <Widget>[
                      if (item.scheduledAt != null)
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Icon(
                              Icons.schedule_outlined,
                              size: 15,
                              color: Colors.white.withValues(alpha: 0.9),
                            ),
                            const SizedBox(width: 5),
                            Text(
                              _formatSchedule(item.scheduledAt!),
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: Colors.white.withValues(alpha: 0.95),
                              ).tabular,
                            ),
                          ],
                        ),
                      if (item.pitchName != null)
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Icon(
                              Icons.location_on_outlined,
                              size: 15,
                              color: Colors.white.withValues(alpha: 0.9),
                            ),
                            const SizedBox(width: 4),
                            Text(
                              item.pitchName!,
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: Colors.white.withValues(alpha: 0.95),
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                ],
                const SizedBox(height: 14),
                Row(
                  children: <Widget>[
                    if (onReport != null)
                      Expanded(
                        child: OfflineGuard(
                          isOnline: isOnline,
                          offlineMessage: 'Sin conexión para reportar.',
                          child: ElevatedButton.icon(
                            onPressed: isBusy ? null : onReport,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.white,
                              foregroundColor: AppTheme.brandNavy,
                            ),
                            icon: const Icon(Icons.edit_note_rounded, size: 20),
                            label: const Text(
                              'Reportar resultado',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                      )
                    else
                      Expanded(
                        child: OutlinedButton(
                          onPressed: onOpenTournament,
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.white,
                            side: BorderSide(
                              color: Colors.white.withValues(alpha: 0.6),
                            ),
                          ),
                          child: const Text(
                            'Esperando rival · Ver torneo',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    if (onReport != null) ...<Widget>[
                      const SizedBox(width: 8),
                      OutlinedButton(
                        onPressed: onOpenTournament,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          side: BorderSide(
                            color: Colors.white.withValues(alpha: 0.55),
                          ),
                        ),
                        child: const Text('Torneo'),
                      ),
                    ],
                  ],
                ),
                if (onOpenFlyer != null) ...<Widget>[
                  const SizedBox(height: 6),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      onPressed: onOpenFlyer,
                      style: TextButton.styleFrom(
                        foregroundColor: Colors.white,
                      ),
                      icon: const Icon(Icons.image_outlined, size: 18),
                      label: const Text('Flyer 9:16'),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  static String _formatSchedule(String raw) {
    final dt = DateTime.tryParse(raw)?.toLocal();
    if (dt == null) return raw;
    final d = dt.day.toString().padLeft(2, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    return '$d/$m/${dt.year} · $hh:$mm';
  }
}

class _TournamentFilterBar extends StatelessWidget {
  const _TournamentFilterBar({
    required this.totalCount,
    required this.tournaments,
    required this.selectedTourKey,
    required this.onSelected,
  });

  final int totalCount;
  final List<UpcomingTournamentFilter> tournaments;
  final int? selectedTourKey;
  final ValueChanged<int?> onSelected;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      width: double.infinity,
      child: SingleChildScrollView(
        key: const PageStorageKey<String>('upcoming-tournament-filter-bar'),
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
        child: Row(
          children: <Widget>[
            ChoiceChip(
              key: const ValueKey<String>('upcoming-filter-all'),
              materialTapTargetSize: MaterialTapTargetSize.padded,
              label: Text('Todos ($totalCount)'),
              selected: selectedTourKey == null,
              onSelected: (_) => onSelected(null),
            ),
            ...tournaments.map((tour) {
              final palette = TournamentTheme.fromHex(
                primaryColor: tour.primaryColor,
              );
              final isSelected = selectedTourKey == tour.tourKey;
              return Padding(
                padding: const EdgeInsets.only(left: 8),
                child: ChoiceChip(
                  key: ValueKey<String>('upcoming-filter-${tour.tourKey}'),
                  materialTapTargetSize: MaterialTapTargetSize.padded,
                  avatar: Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: isSelected ? scheme.onPrimaryContainer : palette.primary,
                      shape: BoxShape.circle,
                    ),
                  ),
                  label: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 210),
                    child: Text(
                      '${tour.tourName} (${tour.matchCount})',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  selected: isSelected,
                  onSelected: (_) => onSelected(tour.tourKey),
                ),
              );
            }),
          ],
        ),
      ),
    );
  }
}

class _UpcomingMatchCard extends StatelessWidget {
  const _UpcomingMatchCard({
    required this.item,
    required this.isOnline,
    required this.isBusy,
    required this.onTap,
    this.onReport,
    this.onOpenFlyer,
  });

  final UpcomingMatchItem item;
  final bool isOnline;
  final bool isBusy;
  final VoidCallback onTap;
  final VoidCallback? onReport;
  final VoidCallback? onOpenFlyer;

  @override
  Widget build(BuildContext context) {
    final isDark = AppTheme.isDark(context);
    final palette = TournamentTheme.fromHex(
      primaryColor: item.primaryColor,
      secondaryColor: item.secondaryColor,
    );
    final isInProgress = item.status == 'IN_PROGRESS';
    final statusLabel = isInProgress ? 'En juego' : 'Por jugar';
    final statusBg = isInProgress
        ? (isDark ? AppTheme.darkSecondarySoft : AppTheme.brandSecondarySoft)
        : (isDark ? AppTheme.darkPrimarySoft : AppTheme.brandPrimarySoft);
    final statusFg = isInProgress
        ? (isDark ? AppTheme.darkSecondary : AppTheme.brandSecondary)
        : (isDark ? AppTheme.darkPrimary : AppTheme.brandPrimary);

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: Border(
              left: BorderSide(color: palette.primary, width: 6),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 14, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    TournamentLogoImage(
                      logoUrl: item.logoUrl,
                      size: 32,
                      borderRadius: 8,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            item.tourName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.headingColor(context),
                            ),
                          ),
                          Text(
                            '${item.stageName} · Ronda ${item.roundNumber}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11.5,
                              color: AppTheme.textMuted(context),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: statusBg,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        statusLabel,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: statusFg,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  '${item.slot1Label} vs ${item.slot2Label}',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.textPrimary(context),
                  ),
                ),
                if (item.scheduledAt != null ||
                    item.pitchName != null) ...<Widget>[
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 12,
                    runSpacing: 4,
                    children: <Widget>[
                      if (item.scheduledAt != null)
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Icon(
                              Icons.schedule_outlined,
                              size: 14,
                              color: AppTheme.textMuted(context),
                            ),
                            const SizedBox(width: 4),
                            Text(
                              _NextMatchHeroCard._formatSchedule(
                                item.scheduledAt!,
                              ),
                              style: TextStyle(
                                fontSize: 12,
                                color: AppTheme.textMuted(context),
                              ).tabular,
                            ),
                          ],
                        ),
                      if (item.pitchName != null)
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Icon(
                              Icons.sports_tennis_outlined,
                              size: 14,
                              color: AppTheme.textMuted(context),
                            ),
                            const SizedBox(width: 4),
                            Text(
                              item.pitchName!,
                              style: TextStyle(
                                fontSize: 12,
                                color: AppTheme.textMuted(context),
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                ],
                if (onReport != null || onOpenFlyer != null) ...<Widget>[
                  const SizedBox(height: 10),
                  Align(
                    alignment: Alignment.centerRight,
                    child: Wrap(
                      alignment: WrapAlignment.end,
                      spacing: 8,
                      runSpacing: 6,
                      children: <Widget>[
                        if (onOpenFlyer != null)
                          TextButton.icon(
                            onPressed: onOpenFlyer,
                            icon: const Icon(Icons.image_outlined, size: 18),
                            label: const Text('Flyer 9:16'),
                          ),
                        if (onReport != null)
                          OfflineGuard(
                            isOnline: isOnline,
                            child: OutlinedButton.icon(
                              onPressed: isBusy ? null : onReport,
                              icon: const Icon(
                                Icons.edit_note_rounded,
                                size: 18,
                              ),
                              label: const Text('Reportar'),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, required this.count});

  final String title;
  final int count;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        '$title ($count)',
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w700,
          color: AppTheme.textMuted(context),
        ),
      ),
    );
  }
}

class _ProposalCard extends StatelessWidget {
  const _ProposalCard({
    required this.item,
    required this.isOnline,
    required this.isBusy,
    required this.canRespond,
    required this.canEdit,
    required this.canDelete,
    this.onConfirm,
    this.onDispute,
    this.onEdit,
    this.onDelete,
  });

  final PendingResultItem item;
  final bool isOnline;
  final bool isBusy;
  final bool canRespond;
  final bool canEdit;
  final bool canDelete;
  final VoidCallback? onConfirm;
  final VoidCallback? onDispute;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final score =
        item.proposal.scoreFormatted ?? item.proposal.proposedStatus ?? '';

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              '${item.tourName} · ${item.stageName} · R${item.roundNumber}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                color: AppTheme.textMuted(context),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              '${item.slot1Label} vs ${item.slot2Label}',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: AppTheme.headingColor(context),
              ),
            ),
            if (score.isNotEmpty) ...<Widget>[
              const SizedBox(height: 6),
              Text(
                score,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: scheme.primary,
                ).tabular,
              ),
            ],
            if (item.proposal.disputeReason != null &&
                item.proposal.disputeReason!.trim().isNotEmpty) ...<Widget>[
              const SizedBox(height: 6),
              Text(
                'Disputa: ${item.proposal.disputeReason}',
                style: TextStyle(fontSize: 12.5, color: scheme.error),
              ),
            ],
            const SizedBox(height: 12),
            if (canRespond)
              OfflineGuard(
                isOnline: isOnline,
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: ElevatedButton(
                        onPressed: isBusy ? null : onConfirm,
                        child: const Text('Confirmar'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: isBusy ? null : onDispute,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: scheme.error,
                          side: BorderSide(color: scheme.error),
                        ),
                        child: const Text('Disputar'),
                      ),
                    ),
                  ],
                ),
              ),
            if (canEdit || canDelete)
              OfflineGuard(
                isOnline: isOnline,
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    if (canEdit)
                      OutlinedButton.icon(
                        onPressed: isBusy ? null : onEdit,
                        icon: const Icon(Icons.edit_outlined, size: 18),
                        label: const Text('Editar'),
                      ),
                    if (canDelete)
                      OutlinedButton.icon(
                        onPressed: isBusy ? null : onDelete,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: scheme.error,
                          side: BorderSide(
                            color: scheme.error.withValues(alpha: 0.6),
                          ),
                        ),
                        icon: const Icon(Icons.delete_outline, size: 18),
                        label: const Text('Retirar propuesta'),
                      ),
                  ],
                ),
              ),
            const SizedBox(height: 6),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: () {
                  final effectiveStatus =
                      item.proposal.proposedStatus ?? item.matchStatus;
                  final data = buildMatchFlyerData(
                    tourName: item.tourName,
                    modality: item.modality,
                    stageName: item.stageName,
                    roundNumber: item.roundNumber,
                    status: effectiveStatus,
                    isWalkover: effectiveStatus.toUpperCase() == 'WALKOVER',
                    isRetired: effectiveStatus.toUpperCase() == 'RETIRED',
                    slot1Label: item.slot1Label,
                    slot2Label: item.slot2Label,
                    slot1IsWinner: item.proposal.winnerSlot == 1,
                    slot2IsWinner: item.proposal.winnerSlot == 2,
                    sets: item.proposal.proposedSets,
                    fallbackScoreLabel: score,
                  );
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => MatchFlyerView(
                        data: data,
                        tourKey: item.tourKey,
                        matchKey: item.matchKey,
                        hydrateFromTournamentDetail: true,
                      ),
                    ),
                  );
                },
                icon: const Icon(Icons.image_outlined, size: 18),
                label: const Text('Flyer 9:16'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
