import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../../core/network/connectivity_service.dart';
import '../../../../core/router/app_router.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/theme_controller.dart';
import '../../../../core/widgets/app_network_image.dart';
import '../../../../core/widgets/async_state_view.dart';
import '../../../../core/widgets/cache_banner.dart';
import '../../../../core/widgets/shimmer_skeleton.dart';
import '../../../../core/widgets/tamanaco_app_bar.dart';
import '../../../auth/presentation/view_models/auth_view_model.dart';
import '../../../auth/presentation/views/account_security_sheets.dart';
import '../../../finances/presentation/view_models/finances_view_model.dart';
import '../../../matches/presentation/view_models/matches_view_model.dart';
import '../../../notifications/presentation/view_models/notifications_view_model.dart';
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
    final notificationsVm = context.watch<NotificationsViewModel?>();
    final themeController = context.watch<ThemeController?>();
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
                      themeController,
                      notificationsVm,
                    )
                  : AsyncStateView(
                      status: profileVm.status,
                      skeletonPreset: SkeletonPreset.profile,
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
                            if (themeController != null) ...<Widget>[
                              _AppearanceCard(controller: themeController),
                              const SizedBox(height: 16),
                            ],
                            if (notificationsVm != null) ...<Widget>[
                              _NotificationsCard(
                                notificationsVm: notificationsVm,
                                onTap: () =>
                                    context.push(AppRoutes.notifications),
                              ),
                              const SizedBox(height: 16),
                            ],
                            Text(
                              'Seguridad de la cuenta',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.textMuted(context),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Card(
                              child: Column(
                                children: <Widget>[
                                  ListTile(
                                    leading: Icon(
                                      Icons.email_outlined,
                                      color: scheme.primary,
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
                                    leading: Icon(
                                      Icons.lock_reset_outlined,
                                      color: scheme.primary,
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
    ThemeController? themeController,
    NotificationsViewModel? notificationsVm,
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
        if (themeController != null) ...<Widget>[
          const SizedBox(height: 16),
          _AppearanceCard(controller: themeController),
        ],
        if (notificationsVm != null) ...<Widget>[
          const SizedBox(height: 16),
          _NotificationsCard(
            notificationsVm: notificationsVm,
            onTap: () => context.push(AppRoutes.notifications),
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

class _AppearanceCard extends StatelessWidget {
  const _AppearanceCard({required this.controller});

  final ThemeController controller;

  @override
  Widget build(BuildContext context) {
    final selected = controller.themeMode;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Icon(
                  Icons.palette_outlined,
                  size: 19,
                  color: Theme.of(context).colorScheme.primary,
                ),
                const SizedBox(width: 8),
                Text(
                  'Apariencia',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.headingColor(context),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: <Widget>[
                Expanded(
                  child: _ThemeOptionTile(
                    icon: Icons.light_mode_outlined,
                    label: 'Claro',
                    selected: selected == ThemeMode.light,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      controller.setThemeMode(ThemeMode.light);
                    },
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _ThemeOptionTile(
                    icon: Icons.dark_mode_outlined,
                    label: 'Oscuro',
                    selected: selected == ThemeMode.dark,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      controller.setThemeMode(ThemeMode.dark);
                    },
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _ThemeOptionTile(
                    icon: Icons.brightness_auto_outlined,
                    label: 'Sistema',
                    selected: selected == ThemeMode.system,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      controller.setThemeMode(ThemeMode.system);
                    },
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ThemeOptionTile extends StatelessWidget {
  const _ThemeOptionTile({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final bgColor =
        selected ? scheme.primaryContainer : AppTheme.subtleSurface(context);
    final fgColor = selected ? scheme.primary : AppTheme.textMuted(context);
    final borderColor =
        selected ? scheme.primary : AppTheme.borderColor(context);

    return Material(
      color: bgColor,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 58),
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: borderColor,
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Icon(icon, size: 20, color: fgColor),
              const SizedBox(height: 4),
              Text(
                label,
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                  color: fgColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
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
    final scheme = Theme.of(context).colorScheme;
    final photoUrl = p?.photoOneUrl;
    final secondaryPhotoProvider = resolveRemoteImageProvider(p?.photoTwoUrl);
    final canZoom = resolveRemoteImageUrl(photoUrl) != null;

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
      if (p?.age != null)
        _InfoChip(
          icon: Icons.cake_outlined,
          label: '${p!.age} años',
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
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: <Color>[scheme.primary, scheme.secondary],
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
                    GestureDetector(
                      onTap: canZoom
                          ? () => showPhotoLightbox(
                                context,
                                imageUrl: photoUrl!,
                                title: fullName,
                              )
                          : null,
                      child: PlayerAvatar(
                        name: fullName,
                        photoUrl: photoUrl,
                        radius: 36,
                        ringColor: scheme.primary,
                      ),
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
                            style: TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w800,
                              color: AppTheme.headingColor(context),
                              height: 1.2,
                            ),
                          ),
                          if (email.isNotEmpty) ...<Widget>[
                            const SizedBox(height: 4),
                            Text(
                              email,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13,
                                color: AppTheme.textMuted(context),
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
                    if (secondaryPhotoProvider != null) ...<Widget>[
                      const SizedBox(width: 8),
                      Semantics(
                        button: true,
                        label: 'Ver segunda foto de perfil',
                        child: GestureDetector(
                          key: const ValueKey<String>('profile-secondary-photo'),
                          onTap: () => showPhotoLightbox(
                            context,
                            imageUrl: p!.photoTwoUrl!,
                            title: fullName,
                          ),
                          child: Container(
                            width: 52,
                            height: 52,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: AppTheme.borderColor(context),
                              ),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: Image(
                              image: secondaryPhotoProvider,
                              width: 52,
                              height: 52,
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) => const Icon(
                                Icons.photo_outlined,
                                size: 22,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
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
                              avatar: Icon(
                                Icons.apartment_outlined,
                                size: 15,
                                color: scheme.primary,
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
    final isDark = AppTheme.isDark(context);
    final bg = isGreen
        ? (isDark ? AppTheme.darkSecondarySoft : AppTheme.brandSecondarySoft)
        : (isDark ? AppTheme.darkPrimarySoft : AppTheme.brandPrimarySoft);
    final fg = isGreen
        ? (isDark ? AppTheme.darkSecondary : AppTheme.brandSecondary)
        : (isDark ? AppTheme.darkPrimary : AppTheme.brandPrimary);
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
        Icon(icon, size: 15, color: AppTheme.textMuted(context)),
        const SizedBox(width: 4),
        Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            color: AppTheme.textPrimary(context),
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
    final isDark = AppTheme.isDark(context);
    final scheme = Theme.of(context).colorScheme;

    Widget content;
    if (status == ViewStatus.loading && acc == null) {
      content = Row(
        children: <Widget>[
          const SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
          const SizedBox(width: 12),
          Text(
            'Cargando resumen financiero...',
            style: TextStyle(color: AppTheme.textMuted(context)),
          ),
        ],
      );
    } else if (status == ViewStatus.error && acc == null) {
      content = Row(
        children: <Widget>[
          Icon(Icons.error_outline, color: scheme.error),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              financesVm.errorMessage ?? 'No se pudo cargar tu cuenta.',
              style: TextStyle(
                fontSize: 12.5,
                color: AppTheme.textMuted(context),
              ),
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
      final badgeColor = isDelinquent
          ? (isDark ? AppTheme.darkDanger : AppTheme.brandDanger)
          : (isDark ? AppTheme.darkSecondary : AppTheme.brandSecondary);
      final badgeBg = isDelinquent
          ? (isDark ? AppTheme.darkDangerSoft : AppTheme.brandDangerSoft)
          : (isDark ? AppTheme.darkSecondarySoft : AppTheme.brandSecondarySoft);
      final currency = acc.account.currency;

      content = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(
                Icons.account_balance_wallet_outlined,
                color: scheme.primary,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Mi Estado de Cuenta',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                    color: AppTheme.headingColor(context),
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
              Icon(Icons.chevron_right, color: AppTheme.textMuted(context)),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'Saldo actual',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: AppTheme.textMuted(context),
                      ),
                    ),
                    Text(
                      _formatMoney(acc.account.balance, currency),
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: acc.account.balance < 0
                            ? (isDark
                                ? AppTheme.darkDanger
                                : AppTheme.brandDanger)
                            : (isDark
                                ? AppTheme.darkSecondary
                                : AppTheme.brandSecondary),
                      ).tabular,
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'Total pendiente',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: AppTheme.textMuted(context),
                      ),
                    ),
                    Text(
                      _formatMoney(acc.totalPending, currency),
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.headingColor(context),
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
            style: TextStyle(
              fontSize: 11.5,
              color: AppTheme.textMuted(context),
            ),
          ),
        ],
      );
    } else {
      content = Text(
        'Toca para consultar tu estado de cuenta.',
        style: TextStyle(color: AppTheme.textMuted(context)),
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
    final isDark = AppTheme.isDark(context);
    final scheme = Theme.of(context).colorScheme;
    final winRate = summary.played > 0
        ? (summary.won / summary.played).clamp(0.0, 1.0)
        : 0.0;
    final winRatePct = winRate * 100;
    final winColor = isDark ? AppTheme.darkSecondary : AppTheme.brandSecondary;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    'Estadísticas y rachas',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.headingColor(context),
                    ),
                  ),
                ),
                Text(
                  '${winRatePct.toStringAsFixed(0)}% victorias',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: winColor,
                  ).tabular,
                ),
              ],
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                value: winRate,
                minHeight: 8,
                backgroundColor: winColor.withValues(alpha: 0.14),
                valueColor: AlwaysStoppedAnimation<Color>(winColor),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: <Widget>[
                _MetricTile(label: 'Jugados', value: '${summary.played}'),
                _MetricTile(
                  label: 'Victorias',
                  value: '${summary.won}',
                  color: winColor,
                ),
                _MetricTile(
                  label: 'Derrotas',
                  value: '${summary.lost}',
                  color: isDark ? AppTheme.darkDanger : AppTheme.brandDanger,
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
                      ? winColor
                      : AppTheme.headingColor(context),
                ),
                _MetricTile(
                  label: 'Mejor racha',
                  value: '${summary.bestWinStreak}',
                  color: scheme.primary,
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
              color: color ?? AppTheme.headingColor(context),
            ).tabular,
          ),
          const SizedBox(height: 2),
          Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12,
              color: AppTheme.textMuted(context),
            ),
          ),
        ],
      ),
    );
  }
}

class _MatchHistorySection extends StatefulWidget {
  const _MatchHistorySection({required this.matches});

  final List<PlayerMatchHistoryItem> matches;

  @override
  State<_MatchHistorySection> createState() => _MatchHistorySectionState();
}

class _MatchHistorySectionState extends State<_MatchHistorySection> {
  static const int _initialLimit = 5;
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final matches = widget.matches;
    final hasMore = matches.length > _initialLimit;
    final visible = _expanded || !hasMore
        ? matches
        : matches.take(_initialLimit).toList(growable: false);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                'Historial de partidos (${matches.length})',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.textMuted(context),
                ),
              ),
            ),
            if (hasMore)
              TextButton(
                onPressed: () {
                  HapticFeedback.selectionClick();
                  setState(() => _expanded = !_expanded);
                },
                child: Text(
                  _expanded ? 'Ver menos' : 'Ver todo (${matches.length})',
                ),
              ),
          ],
        ),
        const SizedBox(height: 4),
        if (matches.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Center(
                child: Text(
                  'Aún no tienes partidos registrados en tu historial.',
                  style: TextStyle(color: AppTheme.textMuted(context)),
                ),
              ),
            ),
          )
        else
          Card(
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: List<Widget>.generate(visible.length, (index) {
                final m = visible[index];
                return Column(
                  children: <Widget>[
                    _CompactScoreboardRow(match: m),
                    if (index < visible.length - 1) const Divider(height: 1),
                  ],
                );
              }),
            ),
          ),
      ],
    );
  }
}

class _CompactScoreboardRow extends StatelessWidget {
  const _CompactScoreboardRow({required this.match});

  final PlayerMatchHistoryItem match;

  @override
  Widget build(BuildContext context) {
    final isDark = AppTheme.isDark(context);
    final (shortBadge, badgeColor) = switch (match.outcome) {
      'WIN' => ('G', isDark ? AppTheme.darkSecondary : AppTheme.brandSecondary),
      'LOSS' => ('P', isDark ? AppTheme.darkDanger : AppTheme.brandDanger),
      'BYE' => ('B', AppTheme.textMuted(context)),
      _ => ('·', isDark ? AppTheme.darkWarning : AppTheme.brandWarning),
    };

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      child: Row(
        children: <Widget>[
          Container(
            width: 30,
            height: 30,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: badgeColor.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              shortBadge,
              style: TextStyle(
                color: badgeColor,
                fontWeight: FontWeight.w800,
                fontSize: 13,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'vs ${match.opponentLabel.isNotEmpty ? match.opponentLabel : 'Por definir'}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13.5,
                    color: AppTheme.headingColor(context),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  <String>[
                    match.tourName,
                    match.stageName,
                    if (match.partner != null) 'c/ ${match.partner!.fullName}',
                  ].join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    color: AppTheme.textMuted(context),
                  ),
                ),
              ],
            ),
          ),
          if (match.scoreFormatted.isNotEmpty) ...<Widget>[
            const SizedBox(width: 10),
            Text(
              match.scoreFormatted,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: AppTheme.textPrimary(context),
              ).tabular,
            ),
          ],
        ],
      ),
    );
  }
}

class _NotificationsCard extends StatelessWidget {
  const _NotificationsCard({
    required this.notificationsVm,
    required this.onTap,
  });

  final NotificationsViewModel notificationsVm;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final prefs = notificationsVm.preferences;
    final count = notificationsVm.scheduledRemindersCount;
    final subtitle = !prefs.anyEnabled
        ? 'Desactivadas'
        : count == 0
            ? 'Activas · Sin recordatorios próximos'
            : count == 1
                ? 'Activas · 1 recordatorio programado'
                : 'Activas · $count recordatorios programados';

    return Card(
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        leading: Icon(
          prefs.anyEnabled
              ? Icons.notifications_active_outlined
              : Icons.notifications_off_outlined,
          color: prefs.anyEnabled ? scheme.primary : AppTheme.textMuted(context),
        ),
        title: Text(
          'Notificaciones',
          style: TextStyle(
            fontWeight: FontWeight.w800,
            color: AppTheme.headingColor(context),
          ),
        ),
        subtitle: Text(
          subtitle,
          style: TextStyle(
            fontSize: 12.5,
            color: AppTheme.textMuted(context),
          ).tabular,
        ),
        trailing: const Icon(Icons.chevron_right),
        onTap: onTap,
      ),
    );
  }
}

