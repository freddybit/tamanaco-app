import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Wraps mutating controls (reporting/confirming results, editing profile) so
/// they are visibly disabled with a clear message when the device is offline.
class OfflineGuard extends StatelessWidget {
  const OfflineGuard({
    super.key,
    required this.isOnline,
    required this.child,
    this.offlineMessage =
        'Necesitas conexión a internet para realizar esta acción.',
  });

  final bool isOnline;
  final Widget child;
  final String offlineMessage;

  @override
  Widget build(BuildContext context) {
    if (isOnline) {
      return child;
    }

    final warningColor = AppTheme.isDark(context)
        ? AppTheme.darkWarning
        : const Color(0xFF7A4100);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Opacity(
          opacity: 0.45,
          child: AbsorbPointer(child: child),
        ),
        const SizedBox(height: 6),
        Row(
          children: <Widget>[
            Icon(Icons.cloud_off_outlined, size: 16, color: warningColor),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                offlineMessage,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: warningColor,
                    ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
