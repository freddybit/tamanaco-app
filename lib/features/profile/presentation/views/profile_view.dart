import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/network/connectivity_service.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/async_state_view.dart';
import '../../../../core/widgets/cache_banner.dart';
import '../../../auth/presentation/view_models/auth_view_model.dart';
import '../../../auth/presentation/views/account_security_sheets.dart';
import '../../domain/models/player_profile.dart';
import '../view_models/profile_view_model.dart';
import 'profile_sheets.dart';

class ProfileView extends StatefulWidget {
  const ProfileView({super.key});

  @override
  State<ProfileView> createState() => _ProfileViewState();
}

class _ProfileViewState extends State<ProfileView> {
  bool _requestedLoad = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_requestedLoad) {
      _requestedLoad = true;
      final profileVm = context.read<ProfileViewModel?>();
      final authVm = context.read<AuthViewModel?>();
      if (profileVm != null &&
          profileVm.profile == null &&
          (authVm?.isAuthenticated ?? false)) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            profileVm.load();
          }
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final authVm = context.watch<AuthViewModel?>();
    final profileVm = context.watch<ProfileViewModel?>();
    final connectivity = context.watch<ConnectivityService?>();
    final isOnline = connectivity?.isOnline ?? true;
    final user = authVm?.currentUser;
    final scheme = Theme.of(context).colorScheme;

    final isFromCache = (profileVm?.isFromCache ?? false) || (authVm?.isFromCache ?? false);
    final cachedAt = profileVm?.cachedAt ?? authVm?.cachedAt;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Mi Perfil'),
        actions: <Widget>[
          if (profileVm != null && isOnline)
            IconButton(
              tooltip: 'Actualizar',
              icon: const Icon(Icons.refresh),
              onPressed: profileVm.load,
            ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: <Widget>[
            CacheBanner(
              isFromCache: isFromCache,
              isOnline: isOnline,
              cachedAt: cachedAt,
              onRefresh: (isOnline && profileVm != null) ? profileVm.load : null,
            ),
            Expanded(
              child: profileVm == null
                  ? _buildBasicFallback(context, user?.displayName, user?.email, authVm)
                  : AsyncStateView(
                      status: profileVm.status,
                      errorMessage: profileVm.errorMessage,
                      onRetry: profileVm.load,
                      child: RefreshIndicator(
                        onRefresh: profileVm.load,
                        child: ListView(
                          padding: const EdgeInsets.all(16),
                          children: <Widget>[
                            _IdentityCard(
                              fullName: profileVm.profile?.fullName.isNotEmpty == true
                                  ? profileVm.profile!.fullName
                                  : (user?.displayName ?? 'Jugador'),
                              email: user?.email ?? '',
                              role: user?.primaryRole ?? 'PLAYER',
                              placeName: profileVm.profile?.placeName,
                              onEdit: profileVm.profile == null
                                  ? null
                                  : () {
                                      profileVm.clearMutationError();
                                      showEditProfileSheet(context, profileVm.profile!);
                                    },
                            ),
                            const SizedBox(height: 16),
                            if (profileVm.history != null) ...<Widget>[
                              _StatsCard(summary: profileVm.history!.summary),
                              const SizedBox(height: 16),
                              _MatchHistorySection(matches: profileVm.history!.matches),
                              const SizedBox(height: 16),
                            ],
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
                                    onTap: () {
                                      authVm?.clearError();
                                      showChangePasswordSheet(context);
                                    },
                                  ),
                                  const Divider(height: 1),
                                  ListTile(
                                    leading: Icon(
                                      Icons.person_off_outlined,
                                      color: scheme.error,
                                    ),
                                    title: Text(
                                      'Dar de baja mi perfil',
                                      style: TextStyle(color: scheme.error),
                                    ),
                                    trailing: const Icon(Icons.chevron_right),
                                    onTap: () {
                                      profileVm.clearMutationError();
                                      showDeactivateProfileSheet(
                                        context,
                                        onDeactivated: () async {
                                          await authVm?.logout();
                                        },
                                      );
                                    },
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 20),
                            if (authVm != null)
                              OutlinedButton.icon(
                                onPressed: () =>
                                    _confirmLogout(context, authVm, profileVm),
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
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBasicFallback(
    BuildContext context,
    String? displayName,
    String? email,
    AuthViewModel? authVm,
  ) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        _IdentityCard(
          fullName: displayName ?? 'Jugador',
          email: email ?? 'Sin sesión activa',
          role: authVm?.currentUser?.primaryRole ?? 'PLAYER',
        ),
      ],
    );
  }

  Future<void> _confirmLogout(
    BuildContext context,
    AuthViewModel authVm,
    ProfileViewModel profileVm,
  ) async {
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
      profileVm.clear();
      await authVm.logout();
    }
  }
}

class _IdentityCard extends StatelessWidget {
  const _IdentityCard({
    required this.fullName,
    required this.email,
    required this.role,
    this.placeName,
    this.onEdit,
  });

  final String fullName;
  final String email;
  final String role;
  final String? placeName;
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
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
                    fullName,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                  if (email.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 2),
                    Text(
                      email,
                      style: Theme.of(context)
                          .textTheme
                          .bodySmall
                          ?.copyWith(color: Colors.black54),
                    ),
                  ],
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: <Widget>[
                      Chip(
                        label: Text(role),
                        visualDensity: VisualDensity.compact,
                        side: BorderSide.none,
                        backgroundColor: scheme.primary.withValues(alpha: 0.08),
                      ),
                      if (placeName != null && placeName!.isNotEmpty)
                        Chip(
                          label: Text(placeName!),
                          visualDensity: VisualDensity.compact,
                          side: BorderSide.none,
                        ),
                    ],
                  ),
                ],
              ),
            ),
            if (onEdit != null)
              IconButton(
                tooltip: 'Editar perfil',
                icon: const Icon(Icons.edit_outlined),
                onPressed: onEdit,
              ),
          ],
        ),
      ),
    );
  }
}

class _StatsCard extends StatelessWidget {
  const _StatsCard({required this.summary});

  final PlayerMatchHistorySummary summary;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              'Estadísticas y rachas',
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 12),
            Row(
              children: <Widget>[
                _MetricTile(label: 'Jugados', value: '${summary.played}'),
                _MetricTile(label: 'Victorias', value: '${summary.won}'),
                _MetricTile(label: 'Derrotas', value: '${summary.lost}'),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: <Widget>[
                _MetricTile(
                  label: 'Racha actual',
                  value: '${summary.currentWinStreak}',
                  highlight: summary.currentWinStreak > 0,
                ),
                _MetricTile(
                  label: 'Mejor racha',
                  value: '${summary.bestWinStreak}',
                ),
                _MetricTile(label: 'Pendientes', value: '${summary.pending}'),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _MetricTile extends StatelessWidget {
  const _MetricTile({
    required this.label,
    required this.value,
    this.highlight = false,
  });

  final String label;
  final String value;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final valueStyle = Theme.of(context).textTheme.titleLarge?.copyWith(
          fontWeight: FontWeight.w700,
          color: highlight ? scheme.primary : null,
        );

    return Expanded(
      child: Column(
        children: <Widget>[
          Text(value, style: valueStyle?.tabular),
          const SizedBox(height: 2),
          Text(
            label,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Colors.black54,
                ),
          ),
        ],
      ),
    );
  }
}

class _MatchHistorySection extends StatelessWidget {
  const _MatchHistorySection({required this.matches});

  final List<PlayerMatchHistoryItem> matches;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          'Historial de partidos',
          style: Theme.of(context).textTheme.labelLarge?.copyWith(
                color: Colors.black54,
              ),
        ),
        const SizedBox(height: 8),
        if (matches.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(20),
              child: Center(
                child: Text('Aún no tienes partidos registrados en tu historial.'),
              ),
            ),
          )
        else
          ...matches.map((match) => _MatchHistoryCard(match: match)),
      ],
    );
  }
}

class _MatchHistoryCard extends StatelessWidget {
  const _MatchHistoryCard({required this.match});

  final PlayerMatchHistoryItem match;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final (badgeText, badgeColor) = switch (match.outcome) {
      'WIN' => ('Victoria', scheme.primary),
      'LOSS' => ('Derrota', scheme.error),
      'BYE' => ('BYE', Colors.blueGrey),
      _ => ('Pendiente', AppTheme.brandWarning),
    };

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    '${match.tourName} · ${match.stageName}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Colors.black54,
                        ),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: badgeColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    badgeText,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: badgeColor,
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'vs ${match.opponentLabel.isNotEmpty ? match.opponentLabel : 'Por definir'}',
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
            ),
            if (match.partner != null) ...<Widget>[
              const SizedBox(height: 2),
              Text(
                'Pareja: ${match.partner!.fullName}',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Colors.black54,
                    ),
              ),
            ],
            if (match.scoreFormatted.isNotEmpty) ...<Widget>[
              const SizedBox(height: 8),
              Text(
                match.scoreFormatted,
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700)
                    .tabular,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
