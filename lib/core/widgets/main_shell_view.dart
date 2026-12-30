import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// Main bottom-navigation shell mirroring the desktop/web player portal
/// (`front-tamanaco` player-sidebar.html) so every player section is 1 tap away.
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
      bottomNavigationBar: SafeArea(
        top: false,
        child: NavigationBar(
          selectedIndex: navigationShell.currentIndex,
          onDestinationSelected: (index) {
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
              selectedIcon: _PendingBadge(count: pendingResultsCount, selected: true),
              label: 'Pendientes',
            ),
            const NavigationDestination(
              icon: Icon(Icons.groups_outlined),
              selectedIcon: Icon(Icons.groups),
              label: 'Directorio',
            ),
            const NavigationDestination(
              icon: Icon(Icons.account_balance_wallet_outlined),
              selectedIcon: Icon(Icons.account_balance_wallet),
              label: 'Cuenta',
            ),
            const NavigationDestination(
              icon: Icon(Icons.person_outline),
              selectedIcon: Icon(Icons.person),
              label: 'Perfil',
            ),
          ],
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
      selected ? Icons.check_circle : Icons.check_circle_outline,
    );
    if (count <= 0) {
      return icon;
    }
    return Badge(
      label: Text(count > 99 ? '99+' : '$count'),
      child: icon,
    );
  }
}
