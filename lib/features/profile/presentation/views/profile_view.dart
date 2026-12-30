import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../../core/network/connectivity_service.dart';
import '../../../../core/router/app_router.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/app_network_image.dart';
import '../../../../core/widgets/async_state_view.dart';
import '../../../../core/widgets/cache_banner.dart';
import '../../../../core/widgets/tamanaco_app_bar.dart';
import '../../../auth/presentation/view_models/auth_view_model.dart';
import '../../../auth/presentation/views/account_security_sheets.dart';
import '../../../finances/presentation/view_models/finances_view_model.dart';
import '../../../matches/presentation/view_models/matches_view_model.dart';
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
      final financesVm = context.read<FinancesViewModel?>();
      final authVm = context.read<AuthViewModel?>();
      final isAuthed = authVm?.isAuthenticated ?? false;
      if (isAuthed) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          if (profileVm != null && profileVm.profile == null) {
            profileVm.load();
          }
          if (financesVm != null && financesVm.account == null) {
            financesVm.load();
          }
        });
      }
    }
  }

  Future<void> _refreshAll(
    ProfileViewModel? profileVm,
    FinancesViewModel? financesVm,
  ) async {
    await Future.wait<void>(<Future<void>>[
      if (profileVm != null) profileVm.load(),
      if (financesVm != null) financesVm.load(),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final authVm = context.watch<AuthViewModel?>();
    final profileVm = context.watch<ProfileViewModel?>();
    final financesVm = context.watch<FinancesViewModel?>();
    final matchesVm = context.watch<MatchesViewModel?>();
    final connectivity = context.watch<ConnectivityService?>();
    final isOnline = connectivity?.isOnline ?? true;
    final user = authVm?.currentUser;
    final scheme = Theme.of(context).colorScheme;

    final isFromCache =
        (profileVm?.isFromCache ?? false) || (authVm?.isFromCache ?? false);
    final cachedAt = profileVm?.cachedAt ?? authVm?.cachedAt;

    return Scaffold(
      appBar: TamanacoAppBar(
        title: 'Mi Perfil',
        actions: <Widget>[
          if (profileVm != null && isOnline)
            IconButton(
              tooltip: 'Actualizar',
              icon: const Icon(Icons.refresh),
              onPressed: () => _refreshAll(profileVm, financesVm),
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
              onRefresh: (isOnline && profileVm != null)
                  ? () => _refreshAll(profileVm, financesVm)
                  : null,
            ),
            Expanded(
              child: profileVm == null
                  ? _buildBasicFallback(
                      context,
                      user?.displayName,
                      user?.email,
                      authVm,
                      financesVm,
                    )
                  : AsyncStateView(
                      status: profileVm.status,
                      errorMessage: profileVm.errorMessage,
                      onRetry: () => _refreshAll(profileVm, financesVm),
                      child: RefreshIndicator(
                        onRefresh: () => _refreshAll(profileVm, financesVm),
                        child: ListView(
                          padding: const EdgeInsets.all(16),
                          children: <Widget>[
                            _IdentityCard(
                              profile: profileVm.profile,
                              fullName:
                                  profileVm.profile?.fullName.isNotEmpty == true
                                      ? profileVm.profile!.fullName
                                      : (user?.displayName ?? 'Jugador'),
                              email: user?.email ?? '',
                              role: user?.primaryRole ?? 'PLAYER',
                            ),
                            if (profileVm.profile != null) ...<Widget>[
                              const SizedBox(height: 10),
                              SizedBox(
                                width: double.infinity,
                                child: OutlinedButton.icon(
                                  onPressed: () {
                                    profileVm.clearMutationError();
                                    showEditProfileSheet(
                                      context,
                                      profileVm.profile!,
                                      places: profileVm.places,
                                      clubs: profileVm.clubs,
                                    );
                                  },
                                  icon: const Icon(Icons.edit_outlined, size: 18),
                                  label: const Text('Editar perfil deportivo'),
                                ),
                              ),
                            ],
                            const SizedBox(height: 16),
                            if (financesVm != null) ...<Widget>[
                              _AccountSummaryCard(
                                financesVm: financesVm,
                                onTap: () => context.push(AppRoutes.account),
                              ),
                              const SizedBox(height: 16),
                            ],
                            if (profileVm.history != null) ...<Widget>[
                              _StatsCard(summary: profileVm.history!.summary),
                              const SizedBox(height: 16),
                              _MatchHistorySection(
                                matches: profileVm.history!.matches,
                              ),
                              const SizedBox(height: 16),
                            ],
                            const Text(
                              'Seguridad de la cuenta',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.brandTextMuted,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Card(
                              child: Column(
                                children: <Widget>[
                                  ListTile(
                                    leading: const Icon(
                                      Icons.email_outlined,
                                      color: AppTheme.brandPrimary,
                                    ),
                                    title: const Text('Cambiar correo'),
                                    trailing: const Icon(Icons.chevron_right),
                                    onTap: () {
                                      authVm?.clearError();
                                      showChangeEmailSheet(context);
                                    },
                                  ),
                                  const Divider(height: 1),
                                  ListTile(
                                    leading: const Icon(
                                      Icons.lock_reset_outlined,
                                      color: AppTheme.brandPrimary,
                                    ),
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
                                          financesVm?.clear();
                                          matchesVm?.clear();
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
                                onPressed: () => _confirmLogout(
                                  context,
                                  authVm,
                                  profileVm,
                                  financesVm,
                                  matchesVm,
                                ),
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
    FinancesViewModel? financesVm,
  ) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        _IdentityCard(
          fullName: displayName ?? 'Jugador',
          email: email ?? 'Sin sesión activa',
          role: authVm?.currentUser?.primaryRole ?? 'PLAYER',
        ),
        if (financesVm != null) ...<Widget>[
          const SizedBox(height: 16),
          _AccountSummaryCard(
            financesVm: financesVm,
            onTap: () => context.push(AppRoutes.account),
          ),
        ],
      ],
    );
  }

  Future<void> _confirmLogout(
    BuildContext context,
    AuthViewModel authVm,
    ProfileViewModel profileVm,
    FinancesViewModel? financesVm,
    MatchesViewModel? matchesVm,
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
      financesVm?.clear();
      matchesVm?.clear();
      await authVm.logout();
    }
  }
}

class _IdentityCard extends StatelessWidget {
  const _IdentityCard({
    this.profile,
    required this.fullName,
    required this.email,
    required this.role,
  });

  final PlayerProfile? profile;
  final String fullName;
  final String email;
  final String role;

  @override
  Widget build(BuildContext context) {
    final p = profile;
    final detailRows = <Widget>[
      if (p?.identityDocument != null)
        _InfoChip(
          icon: Icons.badge_outlined,
          label: p!.identityDocument!.formatted,
        ),
      if (p?.placeName != null && p!.placeName!.isNotEmpty)
        _InfoChip(
          icon: Icons.location_on_outlined,
          label: p.placeName!,
        ),
      if (p?.formattedBirthday != null)
        _InfoChip(
          icon: Icons.cake_outlined,
          label: p!.formattedBirthday!,
        ),
      if (p != null && p.phones.isNotEmpty)
        _InfoChip(
          icon: Icons.phone_outlined,
          label: p.phones.first.formatted,
        ),
    ];

    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Container(
            height: 6,
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: <Color>[AppTheme.brandPrimary, AppTheme.brandSecondary],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              children: <Widget>[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: <Widget>[
                    PlayerAvatar(
                      name: fullName,
                      photoUrl: p?.photoOneUrl,
                      radius: 36,
                      ringColor: AppTheme.brandPrimary,
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            fullName,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w800,
                              color: AppTheme.brandNavy,
                              height: 1.2,
                            ),
                          ),
                          if (email.isNotEmpty) ...<Widget>[
                            const SizedBox(height: 4),
                            Text(
                              email,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 13,
                                color: AppTheme.brandTextMuted,
                              ),
                            ),
                          ],
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            children: <Widget>[
                              _RoleBadge(label: role),
                              if (p != null)
                                ...p.categories.map(
                                  (c) => _RoleBadge(
                                    label: c.categoryName,
                                    isGreen: true,
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (detailRows.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 14),
                  const Divider(height: 1),
                  const SizedBox(height: 12),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Wrap(
                      spacing: 12,
                      runSpacing: 8,
                      children: detailRows,
                    ),
                  ),
                ],
                if (p != null && p.clubs.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 10),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: p.clubs
                          .map(
                            (club) => Chip(
                              avatar: const Icon(
                                Icons.apartment_outlined,
                                size: 15,
                                color: AppTheme.brandPrimary,
                              ),
                              label: Text(club.clubName),
                              visualDensity: VisualDensity.compact,
                            ),
                          )
                          .toList(growable: false),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RoleBadge extends StatelessWidget {
  const _RoleBadge({required this.label, this.isGreen = false});

  final String label;
  final bool isGreen;

  @override
  Widget build(BuildContext context) {
    final bg = isGreen ? AppTheme.brandSecondarySoft : AppTheme.brandPrimarySoft;
    final fg = isGreen ? AppTheme.brandSecondary : AppTheme.brandPrimary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: fg,
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _InfoChip extends StatelessWidget {
  const _InfoChip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Icon(icon, size: 15, color: AppTheme.brandTextMuted),
        const SizedBox(width: 4),
        Text(
          label,
          style: const TextStyle(
            fontSize: 12.5,
            color: AppTheme.brandTextMain,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}

class _AccountSummaryCard extends StatelessWidget {
  const _AccountSummaryCard({
    required this.financesVm,
    required this.onTap,
  });

  final FinancesViewModel financesVm;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final acc = financesVm.account;
    final status = financesVm.status;

    Widget content;
    if (status == ViewStatus.loading && acc == null) {
      content = const Row(
        children: <Widget>[
          SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
          SizedBox(width: 12),
          Text(
            'Cargando resumen financiero...',
            style: TextStyle(color: AppTheme.brandTextMuted),
          ),
        ],
      );
    } else if (status == ViewStatus.error && acc == null) {
      content = Row(
        children: <Widget>[
          const Icon(Icons.error_outline, color: AppTheme.brandDanger),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              financesVm.errorMessage ?? 'No se pudo cargar tu cuenta.',
              style: const TextStyle(fontSize: 12.5, color: AppTheme.brandTextMuted),
            ),
          ),
          TextButton(
            onPressed: financesVm.load,
            child: const Text('Reintentar'),
          ),
        ],
      );
    } else if (acc != null) {
      final isDelinquent = acc.isDelinquent;
      final badgeColor =
          isDelinquent ? AppTheme.brandDanger : AppTheme.brandSecondary;
      final badgeBg =
          isDelinquent ? AppTheme.brandDangerSoft : AppTheme.brandSecondarySoft;
      final currency = acc.account.currency;

      content = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Icon(
                Icons.account_balance_wallet_outlined,
                color: AppTheme.brandPrimary,
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Mi Estado de Cuenta',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                    color: AppTheme.brandNavy,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: badgeBg,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  acc.delinquencyStatus.isNotEmpty
                      ? acc.delinquencyStatus
                      : 'Al día',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: badgeColor,
                  ),
                ),
              ),
              const SizedBox(width: 4),
              const Icon(Icons.chevron_right, color: AppTheme.brandTextMuted),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const Text(
                      'Saldo actual',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: AppTheme.brandTextMuted,
                      ),
                    ),
                    Text(
                      _formatMoney(acc.account.balance, currency),
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: acc.account.balance < 0
                            ? AppTheme.brandDanger
                            : AppTheme.brandSecondary,
                      ).tabular,
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const Text(
                      'Total pendiente',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: AppTheme.brandTextMuted,
                      ),
                    ),
                    Text(
                      _formatMoney(acc.totalPending, currency),
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.brandNavy,
                      ).tabular,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Cuenta #${acc.account.accountNumber} · Toca para ver detalle (solo lectura)',
            style: const TextStyle(
              fontSize: 11.5,
              color: AppTheme.brandTextMuted,
            ),
          ),
        ],
      );
    } else {
      content = const Text(
        'Toca para consultar tu estado de cuenta.',
        style: TextStyle(color: AppTheme.brandTextMuted),
      );
    }

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: content,
        ),
      ),
    );
  }

  static String _formatMoney(double amount, String currency) {
    final symbol = currency.toUpperCase() == 'USD' ? r'$' : '$currency ';
    return '$symbol${amount.toStringAsFixed(2)}';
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
            const Text(
              'Estadísticas y rachas',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: AppTheme.brandNavy,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: <Widget>[
                _MetricTile(label: 'Jugados', value: '${summary.played}'),
                _MetricTile(
                  label: 'Victorias',
                  value: '${summary.won}',
                  color: AppTheme.brandSecondary,
                ),
                _MetricTile(
                  label: 'Derrotas',
                  value: '${summary.lost}',
                  color: AppTheme.brandDanger,
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: <Widget>[
                _MetricTile(
                  label: 'Racha actual',
                  value: '${summary.currentWinStreak}',
                  color: summary.currentWinStreak > 0
                      ? AppTheme.brandSecondary
                      : AppTheme.brandNavy,
                ),
                _MetricTile(
                  label: 'Mejor racha',
                  value: '${summary.bestWinStreak}',
                  color: AppTheme.brandPrimary,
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
    this.color,
  });

  final String label;
  final String value;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: <Widget>[
          Text(
            value,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: color ?? AppTheme.brandNavy,
            ).tabular,
          ),
          const SizedBox(height: 2),
          Text(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 12,
              color: AppTheme.brandTextMuted,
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
        const Text(
          'Historial de partidos',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: AppTheme.brandTextMuted,
          ),
        ),
        const SizedBox(height: 8),
        if (matches.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(20),
              child: Center(
                child: Text(
                  'Aún no tienes partidos registrados en tu historial.',
                  style: TextStyle(color: AppTheme.brandTextMuted),
                ),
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
    final (badgeText, badgeColor) = switch (match.outcome) {
      'WIN' => ('Victoria', AppTheme.brandSecondary),
      'LOSS' => ('Derrota', AppTheme.brandDanger),
      'BYE' => ('BYE', AppTheme.brandTextMuted),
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
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppTheme.brandTextMuted,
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
                    style: TextStyle(
                      color: badgeColor,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'vs ${match.opponentLabel.isNotEmpty ? match.opponentLabel : 'Por definir'}',
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                color: AppTheme.brandNavy,
              ),
            ),
            if (match.partner != null) ...<Widget>[
              const SizedBox(height: 2),
              Text(
                'Pareja: ${match.partner!.fullName}',
                style: const TextStyle(
                  fontSize: 12,
                  color: AppTheme.brandTextMuted,
                ),
              ),
            ],
            if (match.scoreFormatted.isNotEmpty) ...<Widget>[
              const SizedBox(height: 8),
              Text(
                match.scoreFormatted,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.brandTextMain,
                ).tabular,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
