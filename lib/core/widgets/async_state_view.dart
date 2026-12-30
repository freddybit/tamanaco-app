import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'shimmer_skeleton.dart';

/// Standard view states required for every network-backed screen.
enum ViewStatus { loading, success, empty, error }

/// Reusable state container for `loading` (shimmer skeletons), `empty`
/// (with optional actionable CTA), and `error` (with retry).
class AsyncStateView extends StatelessWidget {
  const AsyncStateView({
    super.key,
    required this.status,
    required this.child,
    this.skeletonPreset = SkeletonPreset.cards,
    this.errorMessage,
    this.emptyTitle = 'Sin datos para mostrar',
    this.emptySubtitle,
    this.emptyIcon = Icons.inbox_outlined,
    this.emptyActionLabel,
    this.emptyActionIcon,
    this.onEmptyAction,
    this.onRetry,
  });

  final ViewStatus status;
  final Widget child;
  final SkeletonPreset skeletonPreset;
  final String? errorMessage;
  final String emptyTitle;
  final String? emptySubtitle;
  final IconData emptyIcon;
  final String? emptyActionLabel;
  final IconData? emptyActionIcon;
  final VoidCallback? onEmptyAction;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return switch (status) {
      ViewStatus.loading => ShimmerSkeleton(preset: skeletonPreset),
      ViewStatus.empty => _FeedbackState(
          icon: emptyIcon,
          iconColor: scheme.primary,
          title: emptyTitle,
          subtitle: emptySubtitle,
          onRetry: onRetry,
          retryLabel: 'Actualizar',
          primaryActionLabel: emptyActionLabel,
          primaryActionIcon: emptyActionIcon,
          onPrimaryAction: onEmptyAction,
        ),
      ViewStatus.error => _FeedbackState(
          icon: Icons.error_outline,
          iconColor: scheme.error,
          title: 'No se pudo cargar la información',
          subtitle: errorMessage ?? 'Intenta nuevamente en unos segundos.',
          onRetry: onRetry,
          retryLabel: 'Reintentar',
        ),
      ViewStatus.success => child,
    };
  }
}

class _FeedbackState extends StatelessWidget {
  const _FeedbackState({
    required this.icon,
    required this.title,
    this.subtitle,
    this.iconColor,
    this.onRetry,
    required this.retryLabel,
    this.primaryActionLabel,
    this.primaryActionIcon,
    this.onPrimaryAction,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final Color? iconColor;
  final VoidCallback? onRetry;
  final String retryLabel;
  final String? primaryActionLabel;
  final IconData? primaryActionIcon;
  final VoidCallback? onPrimaryAction;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final accent = iconColor ?? AppTheme.textMuted(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Container(
              width: 68,
              height: 68,
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 34, color: accent),
            ),
            const SizedBox(height: 14),
            Text(
              title,
              textAlign: TextAlign.center,
              style: textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
                color: AppTheme.textPrimary(context),
              ),
            ),
            if (subtitle != null && subtitle!.trim().isNotEmpty) ...<Widget>[
              const SizedBox(height: 6),
              Text(
                subtitle!,
                textAlign: TextAlign.center,
                style: textTheme.bodyMedium?.copyWith(
                  color: AppTheme.textMuted(context),
                ),
              ),
            ],
            if (primaryActionLabel != null && onPrimaryAction != null) ...<Widget>[
              const SizedBox(height: 18),
              ElevatedButton.icon(
                onPressed: onPrimaryAction,
                icon: Icon(primaryActionIcon ?? Icons.arrow_forward, size: 18),
                label: Text(primaryActionLabel!),
              ),
            ],
            if (onRetry != null) ...<Widget>[
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh, size: 18),
                label: Text(retryLabel),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
