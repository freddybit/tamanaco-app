import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Clearly distinguishes cached/offline data from live server responses.
class CacheBanner extends StatelessWidget {
  const CacheBanner({
    super.key,
    required this.isFromCache,
    this.isOnline = true,
    this.cachedAt,
    this.onRefresh,
  });

  final bool isFromCache;
  final bool isOnline;
  final DateTime? cachedAt;
  final VoidCallback? onRefresh;

  @override
  Widget build(BuildContext context) {
    if (!isFromCache && isOnline) {
      return const SizedBox.shrink();
    }

    final scheme = Theme.of(context).colorScheme;
    final isDark = AppTheme.isDark(context);
    final bgColor = !isOnline
        ? (isDark ? AppTheme.darkWarningSoft : const Color(0xFFFFF3E0))
        : scheme.primaryContainer;
    final fgColor = !isOnline
        ? (isDark ? AppTheme.darkWarning : const Color(0xFF7A4100))
        : scheme.onPrimaryContainer;
    final icon = !isOnline ? Icons.wifi_off_rounded : Icons.history_rounded;

    final timestamp = cachedAt == null ? '' : ' · ${_formatTime(cachedAt!)}';
    final label = !isOnline
        ? 'Sin conexión — mostrando datos guardados$timestamp'
        : 'Mostrando copia en caché$timestamp';

    return Material(
      color: bgColor,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(
          children: <Widget>[
            Icon(icon, size: 18, color: fgColor),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                label,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: fgColor,
                      fontWeight: FontWeight.w500,
                    ),
              ),
            ),
            if (isOnline && onRefresh != null)
              TextButton(
                onPressed: onRefresh,
                style: TextButton.styleFrom(
                  foregroundColor: fgColor,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
                child: const Text('Actualizar'),
              ),
          ],
        ),
      ),
    );
  }

  static String _formatTime(DateTime dateTime) {
    final hh = dateTime.hour.toString().padLeft(2, '0');
    final mm = dateTime.minute.toString().padLeft(2, '0');
    return '$hh:$mm';
  }
}
