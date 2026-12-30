import 'package:flutter/material.dart';

/// Standard view states required for every network-backed screen.
enum ViewStatus { loading, success, empty, error }

/// Reusable state container for `loading`, `empty`, and `error` (with retry).
class AsyncStateView extends StatelessWidget {
  const AsyncStateView({
    super.key,
    required this.status,
    required this.child,
    this.errorMessage,
    this.emptyTitle = 'Sin datos para mostrar',
    this.emptySubtitle,
    this.emptyIcon = Icons.inbox_outlined,
    this.onRetry,
  });

  final ViewStatus status;
  final Widget child;
  final String? errorMessage;
  final String emptyTitle;
  final String? emptySubtitle;
  final IconData emptyIcon;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return switch (status) {
      ViewStatus.loading => const Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: CircularProgressIndicator(),
          ),
        ),
      ViewStatus.empty => _FeedbackState(
          icon: emptyIcon,
          title: emptyTitle,
          subtitle: emptySubtitle,
          onRetry: onRetry,
          retryLabel: 'Actualizar',
        ),
      ViewStatus.error => _FeedbackState(
          icon: Icons.error_outline,
          iconColor: Theme.of(context).colorScheme.error,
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
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final Color? iconColor;
  final VoidCallback? onRetry;
  final String retryLabel;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(icon, size: 48, color: iconColor ?? Colors.black45),
            const SizedBox(height: 12),
            Text(
              title,
              textAlign: TextAlign.center,
              style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
            ),
            if (subtitle != null && subtitle!.trim().isNotEmpty) ...<Widget>[
              const SizedBox(height: 6),
              Text(
                subtitle!,
                textAlign: TextAlign.center,
                style: textTheme.bodyMedium?.copyWith(color: Colors.black54),
              ),
            ],
            if (onRetry != null) ...<Widget>[
              const SizedBox(height: 16),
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
