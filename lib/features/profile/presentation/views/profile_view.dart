import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/network/connectivity_service.dart';
import '../../../../core/widgets/cache_banner.dart';
import '../../../auth/presentation/view_models/auth_view_model.dart';
import '../../../auth/presentation/views/account_security_sheets.dart';

class ProfileView extends StatelessWidget {
  const ProfileView({super.key});

  @override
  Widget build(BuildContext context) {
    final authVm = context.watch<AuthViewModel?>();
    final connectivity = context.watch<ConnectivityService?>();
    final user = authVm?.currentUser;
    final isOnline = connectivity?.isOnline ?? true;
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Mi Perfil')),
      body: SafeArea(
        child: Column(
          children: <Widget>[
            if (authVm != null)
              CacheBanner(
                isFromCache: authVm.isFromCache,
                isOnline: isOnline,
                cachedAt: authVm.cachedAt,
                onRefresh: isOnline ? authVm.restoreSession : null,
              ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: <Widget>[
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        children: <Widget>[
                          CircleAvatar(
                            radius: 26,
                            backgroundColor: scheme.primary.withValues(alpha: 0.14),
                            child: Icon(Icons.person, color: scheme.primary, size: 28),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  user?.displayName.isNotEmpty == true
                                      ? user!.displayName
                                      : 'Jugador',
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleMedium
                                      ?.copyWith(fontWeight: FontWeight.w700),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  user?.email ?? 'Sin sesión activa',
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodySmall
                                      ?.copyWith(color: Colors.black54),
                                ),
                                if (user != null) ...<Widget>[
                                  const SizedBox(height: 6),
                                  Chip(
                                    label: Text(user.primaryRole),
                                    visualDensity: VisualDensity.compact,
                                    side: BorderSide.none,
                                    backgroundColor:
                                        scheme.primary.withValues(alpha: 0.08),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Seguridad de la cuenta',
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          color: Colors.black54,
                        ),
                  ),
                  const SizedBox(height: 8),
                  Card(
                    child: Column(
                      children: <Widget>[
                        ListTile(
                          leading: const Icon(Icons.email_outlined),
                          title: const Text('Cambiar correo'),
                          trailing: const Icon(Icons.chevron_right),
                          enabled: authVm != null,
                          onTap: () {
                            authVm?.clearError();
                            showChangeEmailSheet(context);
                          },
                        ),
                        const Divider(height: 1),
                        ListTile(
                          leading: const Icon(Icons.lock_reset_outlined),
                          title: const Text('Cambiar contraseña'),
                          trailing: const Icon(Icons.chevron_right),
                          enabled: authVm != null,
                          onTap: () {
                            authVm?.clearError();
                            showChangePasswordSheet(context);
                          },
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Card(
                    child: ListTile(
                      leading: const Icon(Icons.badge_outlined),
                      title: const Text('Ficha deportiva, historial y rachas'),
                      subtitle: const Text('Próximo: Etapa 2 — Perfil'),
                    ),
                  ),
                  const SizedBox(height: 24),
                  if (authVm != null)
                    OutlinedButton.icon(
                      onPressed: () => _confirmLogout(context, authVm),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: scheme.error,
                        side: BorderSide(color: scheme.error),
                      ),
                      icon: const Icon(Icons.logout),
                      label: const Text('Cerrar sesión'),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmLogout(BuildContext context, AuthViewModel authVm) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Cerrar sesión'),
        content: const Text('¿Seguro que deseas salir de tu cuenta?'),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Salir'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await authVm.logout();
    }
  }
}
