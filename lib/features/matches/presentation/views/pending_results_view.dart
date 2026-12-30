import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../../core/network/connectivity_service.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/tournament_theme.dart';
import '../../../../core/widgets/app_network_image.dart';
import '../../../../core/widgets/async_state_view.dart';
import '../../../../core/widgets/cache_banner.dart';
import '../../../../core/widgets/offline_guard.dart';
import '../../../../core/widgets/stage_placeholder_view.dart';
import '../../../../core/widgets/tamanaco_app_bar.dart';
import '../../../auth/presentation/view_models/auth_view_model.dart';
import '../../domain/models/pending_results.dart';
import '../view_models/matches_view_model.dart';
import 'match_flyer_view.dart';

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
                    vm.selectTab(selected.first);
                  },
                ),
              ),
            ),
            if (vm.actionError != null)
              Container(
                width: double.infinity,
                color: AppTheme.brandDangerSoft,
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Text(
                  vm.actionError!,
                  style: const TextStyle(color: AppTheme.brandDanger),
                ),
              ),
            Expanded(
              child: AsyncStateView(
                status: vm.status,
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
                child: RefreshIndicator(
                  onRefresh: vm.load,
                  child: isToPlayTab
                      ? _buildUpcomingList(context, vm)
                      : _buildResultsList(context, vm, isOnline),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildUpcomingList(BuildContext context, MatchesViewModel vm) {
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
      itemCount: vm.upcomingMatches.length,
      itemBuilder: (context, index) {
        final item = vm.upcomingMatches[index];
        return _UpcomingMatchCard(
          item: item,
          onTap: () => context.push('/portal/tournaments/${item.tourKey}'),
        );
      },
    );
  }

  Widget _buildResultsList(
    BuildContext context,
    MatchesViewModel vm,
    bool isOnline,
  ) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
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
              canDelete: true,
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
              canDelete: false,
            ),
          ),
        ],
      ],
    );
  }

  Future<void> _confirm(
    BuildContext context,
    MatchesViewModel vm,
    PendingResultItem item,
  ) async {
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

class _UpcomingMatchCard extends StatelessWidget {
  const _UpcomingMatchCard({required this.item, required this.onTap});

  final UpcomingMatchItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = TournamentTheme.fromHex(
      primaryColor: item.primaryColor,
      secondaryColor: item.secondaryColor,
    );
    final isInProgress = item.status == 'IN_PROGRESS';
    final statusLabel = isInProgress ? 'En juego' : 'Por jugar';
    final statusBg =
        isInProgress ? AppTheme.brandSecondarySoft : AppTheme.brandPrimarySoft;
    final statusFg =
        isInProgress ? AppTheme.brandSecondary : AppTheme.brandPrimary;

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
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppTheme.brandNavy,
                                ),
                              ),
                              Text(
                                '${item.stageName} · Ronda ${item.roundNumber}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  color: AppTheme.brandTextMuted,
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
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.brandTextMain,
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
                                const Icon(
                                  Icons.schedule_outlined,
                                  size: 14,
                                  color: AppTheme.brandTextMuted,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  _formatSchedule(item.scheduledAt!),
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppTheme.brandTextMuted,
                                  ).tabular,
                                ),
                              ],
                            ),
                          if (item.pitchName != null)
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                const Icon(
                                  Icons.sports_tennis_outlined,
                                  size: 14,
                                  color: AppTheme.brandTextMuted,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  item.pitchName!,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppTheme.brandTextMuted,
                                  ),
                                ),
                              ],
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const Padding(
              padding: EdgeInsets.only(right: 8),
              child: Icon(Icons.chevron_right, color: AppTheme.brandTextMuted),
            ),
          ],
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
        style: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w700,
          color: AppTheme.brandTextMuted,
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
    required this.canDelete,
    this.onConfirm,
    this.onDispute,
    this.onDelete,
  });

  final PendingResultItem item;
  final bool isOnline;
  final bool isBusy;
  final bool canRespond;
  final bool canDelete;
  final VoidCallback? onConfirm;
  final VoidCallback? onDispute;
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
              style: const TextStyle(
                fontSize: 12,
                color: AppTheme.brandTextMuted,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              '${item.slot1Label} vs ${item.slot2Label}',
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: AppTheme.brandNavy,
              ),
            ),
            if (score.isNotEmpty) ...<Widget>[
              const SizedBox(height: 6),
              Text(
                score,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.brandPrimary,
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
            if (canDelete)
              OfflineGuard(
                isOnline: isOnline,
                child: OutlinedButton.icon(
                  onPressed: isBusy ? null : onDelete,
                  icon: const Icon(Icons.delete_outline, size: 18),
                  label: const Text('Retirar propuesta'),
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
