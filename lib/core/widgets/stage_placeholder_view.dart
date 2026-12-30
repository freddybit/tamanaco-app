import 'package:flutter/material.dart';

/// Shared MVVM placeholder view used during Etapa 0 until each feature's
/// ViewModel and API integration are implemented in subsequent stages.
class StagePlaceholderView extends StatelessWidget {
  const StagePlaceholderView({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    this.stageLabel,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final String? stageLabel;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    color: scheme.primary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Icon(icon, size: 32, color: scheme.primary),
                ),
                const SizedBox(height: 16),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                Text(
                  subtitle,
                  textAlign: TextAlign.center,
                  style: textTheme.bodyMedium?.copyWith(color: Colors.black54),
                ),
                if (stageLabel != null) ...<Widget>[
                  const SizedBox(height: 16),
                  Chip(
                    label: Text(stageLabel!),
                    backgroundColor: scheme.primary.withValues(alpha: 0.08),
                    side: BorderSide.none,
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
