import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/network/connectivity_service.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/async_state_view.dart';
import '../../../../core/widgets/cache_banner.dart';
import '../../../../core/widgets/offline_guard.dart';
import '../../../../core/widgets/stage_placeholder_view.dart';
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
        title: 'Resultados pendientes',
        subtitle:
            'Autorregistro, doble confirmación, disputas y flyers 9:16 propios.',
        icon: Icons.check_circle_outline,
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Resultados pendientes'),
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
            if (vm.actionError != null)
              Container(
                width: double.infinity,
                color: Theme.of(context).colorScheme.errorContainer,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Text(
                  vm.actionError!,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onErrorContainer,
                  ),
                ),
              ),
            Expanded(
              child: AsyncStateView(
                status: vm.status,
                errorMessage: vm.errorMessage,
                emptyTitle: 'Todo al día',
                emptySubtitle:
                    'No tienes resultados pendientes por confirmar ni en disputa.',
                emptyIcon: Icons.check_circle_outline,
                onRetry: vm.load,
                child: RefreshIndicator(
                  onRefresh: vm.load,
                  child: ListView(
                    padding: const EdgeInsets.all(16),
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
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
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
            border: OutlineInputBorder(),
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
        style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: Colors.black54,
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
    final score = item.proposal.scoreFormatted ?? item.proposal.proposedStatus ?? '';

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
              style: Theme.of(context)
                  .textTheme
                  .bodySmall
                  ?.copyWith(color: Colors.black54),
            ),
            const SizedBox(height: 6),
            Text(
              '${item.slot1Label} vs ${item.slot2Label}',
              style: Theme.of(context)
                  .textTheme
                  .titleSmall
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            if (score.isNotEmpty) ...<Widget>[
              const SizedBox(height: 6),
              Text(
                score,
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700)
                    .tabular,
              ),
            ],
            if (item.proposal.disputeReason != null &&
                item.proposal.disputeReason!.trim().isNotEmpty) ...<Widget>[
              const SizedBox(height: 6),
              Text(
                'Disputa: ${item.proposal.disputeReason}',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: scheme.error,
                    ),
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
