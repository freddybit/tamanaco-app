import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../theme/app_theme.dart';

/// Main 4-tab bottom navigation shell:
/// 1. Torneos  2. Partidos (with actionable badge)  3. Directorio  4. Perfil
/// (Account statement is accessible directly from Perfil.)
class MainShellView extends StatelessWidget {
  const MainShellView({
    super.key,
    required this.navigationShell,
    this.pendingResultsCount = 0,
  });

  final StatefulNavigationShell navigationShell;
  final int pendingResultsCount;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: navigationShell,
      bottomNavigationBar: DecoratedBox(
        decoration: BoxDecoration(
          color: AppTheme.cardColor(context),
          border: Border(
            top: BorderSide(color: AppTheme.borderColor(context)),
          ),
        ),
        child: SafeArea(
          top: false,
          child: NavigationBar(
            selectedIndex: navigationShell.currentIndex,
            onDestinationSelected: (index) {
              HapticFeedback.selectionClick();
              navigationShell.goBranch(
                index,
                initialLocation: index == navigationShell.currentIndex,
              );
            },
            destinations: <NavigationDestination>[
              const NavigationDestination(
                icon: Icon(Icons.emoji_events_outlined),
                selectedIcon: Icon(Icons.emoji_events),
                label: 'Torneos',
              ),
              NavigationDestination(
                icon: _PendingBadge(count: pendingResultsCount, selected: false),
                selectedIcon:
                    _PendingBadge(count: pendingResultsCount, selected: true),
                label: 'Partidos',
              ),
              const NavigationDestination(
                icon: Icon(Icons.groups_outlined),
                selectedIcon: Icon(Icons.groups),
                label: 'Directorio',
              ),
              const NavigationDestination(
                icon: Icon(Icons.person_outline),
                selectedIcon: Icon(Icons.person),
                label: 'Perfil',
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PendingBadge extends StatelessWidget {
  const _PendingBadge({required this.count, required this.selected});

  final int count;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final icon = Icon(
      selected ? Icons.sports_tennis : Icons.sports_tennis_outlined,
    );
    if (count <= 0) {
      return icon;
    }
    return Badge(
      backgroundColor: AppTheme.isDark(context)
          ? AppTheme.darkDanger
          : AppTheme.brandDanger,
      label: Text(count > 99 ? '99+' : '$count'),
      child: icon,
    );
  }
}
