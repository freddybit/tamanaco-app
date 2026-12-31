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
import '../../domain/models/pending_results.dart';
import '../view_models/matches_view_model.dart';
import 'match_flyer_view.dart';
import 'report_result_sheet.dart';

class PendingResultsView extends StatefulWidget {
  const PendingResultsView({super.key});

  @override
  State<PendingResultsView> createState() => _PendingResultsViewState();
}

class _PendingResultsViewState extends State<PendingResultsView> {
  bool _requestedLoad = false;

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

    final isToPlayTab = vm.activeTab == MatchesTab.toPlay;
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
                child: SegmentedButton<MatchesTab>(
                  segments: <ButtonSegment<MatchesTab>>[
                    ButtonSegment<MatchesTab>(
                      value: MatchesTab.toPlay,
                      label: Text('Por jugar (${vm.toPlayCount})'),
                      icon: const Icon(Icons.sports_tennis_outlined),
                    ),
                    ButtonSegment<MatchesTab>(
                      value: MatchesTab.results,
                      label: Text('Resultados ($resultsCount)'),
                      icon: const Icon(Icons.check_circle_outline),
                    ),
                  ],
                  selected: <MatchesTab>{vm.activeTab},
                  onSelectionChanged: (selected) {
                    HapticFeedback.selectionClick();
                    vm.selectTab(selected.first);
                  },
                ),
              ),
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
              child: AsyncStateView(
                status: vm.status,
                skeletonPreset: SkeletonPreset.cards,
                errorMessage: vm.errorMessage,
                emptyTitle: isToPlayTab
                    ? 'Sin partidos por jugar'
                    : 'Todo al día',
                emptySubtitle: isToPlayTab
                    ? 'Cuando te asignen próximos partidos en un torneo aparecerán aquí.'
                    : 'No tienes resultados pendientes por confirmar ni en disputa.',
                emptyIcon: isToPlayTab
                    ? Icons.sports_tennis_outlined
                    : Icons.check_circle_outline,
                onRetry: vm.load,
                child: vm.status != ViewStatus.success
                    ? const SizedBox.shrink()
                    : RefreshIndicator(
                        onRefresh: vm.load,
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 220),
                          child: isToPlayTab
                              ? _buildUpcomingList(context, vm, isOnline)
                              : _buildResultsList(context, vm, isOnline),
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildUpcomingList(
    BuildContext context,
    MatchesViewModel vm,
    bool isOnline,
  ) {
    final matches = vm.upcomingMatches;
    if (matches.isEmpty) {
      return const SizedBox.shrink();
    }
    final heroMatch = matches.first;
    final remaining = matches.skip(1).toList(growable: false);

    return ListView(
      key: const ValueKey<String>('matches-upcoming-list'),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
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
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildResultsList(
    BuildContext context,
    MatchesViewModel vm,
    bool isOnline,
  ) {
    return ListView(
      key: const ValueKey<String>('matches-results-list'),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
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
  });

  final UpcomingMatchItem item;
  final bool isOnline;
  final bool isBusy;
  final VoidCallback onOpenTournament;
  final VoidCallback? onReport;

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
                            label: const Text('Reportar resultado'),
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
                          child: const Text('Esperando rival · Ver torneo'),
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

class _UpcomingMatchCard extends StatelessWidget {
  const _UpcomingMatchCard({
    required this.item,
    required this.isOnline,
    required this.isBusy,
    required this.onTap,
    this.onReport,
  });

  final UpcomingMatchItem item;
  final bool isOnline;
  final bool isBusy;
  final VoidCallback onTap;
  final VoidCallback? onReport;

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
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Container(width: 6, color: palette.primary),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(14),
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
                    if (onReport != null) ...<Widget>[
                      const SizedBox(height: 10),
                      OfflineGuard(
                        isOnline: isOnline,
                        child: Align(
                          alignment: Alignment.centerRight,
                          child: OutlinedButton.icon(
                            onPressed: isBusy ? null : onReport,
                            icon: const Icon(Icons.edit_note_rounded, size: 18),
                            label: const Text('Reportar'),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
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
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => MatchFlyerView(
                        tourName: item.tourName,
                        stageName: item.stageName,
                        modality: item.modality,
                        sideALabel: item.slot1Label,
                        sideBLabel: item.slot2Label,
                        scoreLabel: score,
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
