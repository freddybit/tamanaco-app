import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'core/network/connectivity_service.dart';
import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/theme_controller.dart';
import 'features/auth/presentation/view_models/auth_view_model.dart';
import 'features/finances/presentation/view_models/finances_view_model.dart';
import 'features/matches/presentation/view_models/matches_view_model.dart';
import 'features/notifications/domain/models/notification_models.dart';
import 'features/notifications/presentation/view_models/notifications_view_model.dart';
import 'features/notifications/presentation/widgets/notification_permission_dialog.dart';

class TamanacoApp extends StatefulWidget {
  const TamanacoApp({super.key, this.router});

  final GoRouter? router;

  @override
  State<TamanacoApp> createState() => _TamanacoAppState();
}

class _TamanacoAppState extends State<TamanacoApp>
    with WidgetsBindingObserver {
  GoRouter? _router;
  AuthViewModel? _authVm;
  NotificationsViewModel? _notificationsVm;
  NotificationPayload? _pendingPayload;
  bool _notificationsInitialized = false;
  bool _permissionDialogOpen = false;
  bool _permissionPromptScheduled = false;
  int _permissionPromptRetries = 0;
  DateTime? _lastResumeRefreshAt;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final authVm = context.read<AuthViewModel?>();
    if (_authVm != authVm) {
      _authVm?.removeListener(_onAuthChanged);
      _authVm = authVm;
      _authVm?.addListener(_onAuthChanged);
    }

    if (widget.router == null && _router == null) {
      _router = createAppRouter(authViewModel: authVm);
    }

    final notifVm = context.read<NotificationsViewModel?>();
    if (_notificationsVm != notifVm) {
      _notificationsVm?.removeListener(_onNotificationsChanged);
      _notificationsVm = notifVm;
      _notificationsVm?.addListener(_onNotificationsChanged);
    }

    if (notifVm != null && !_notificationsInitialized) {
      _notificationsInitialized = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        unawaited(_initializeNotifications());
      });
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _authVm?.removeListener(_onAuthChanged);
    _notificationsVm?.removeListener(_onNotificationsChanged);
    if (widget.router == null) {
      _router?.dispose();
    }
    super.dispose();
  }

  Future<void> _initializeNotifications() async {
    final notifVm = _notificationsVm;
    if (notifVm == null) return;
    await notifVm.initialize(onNavigate: _handleNotificationNavigation);
    if (!mounted) return;
    _scheduleInitialPermissionPromptIfNeeded();
  }

  void _onNotificationsChanged() {
    _scheduleInitialPermissionPromptIfNeeded();
  }

  void _onAuthChanged() {
    final pending = _pendingPayload;
    if (pending != null && (_authVm?.isAuthenticated ?? false)) {
      _pendingPayload = null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _handleNotificationNavigation(pending);
      });
    }
    _scheduleInitialPermissionPromptIfNeeded();
  }

  void _scheduleInitialPermissionPromptIfNeeded() {
    final notifVm = _notificationsVm;
    if (!mounted ||
        notifVm == null ||
        !notifVm.shouldShowInitialPermissionPrompt ||
        _permissionDialogOpen ||
        _permissionPromptScheduled) {
      return;
    }
    if (_authVm != null && _authVm!.status == AuthStatus.initializing) {
      return;
    }

    _permissionPromptScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _permissionPromptScheduled = false;
      if (!mounted) return;
      unawaited(_showInitialPermissionPrompt());
    });
  }

  Future<void> _showInitialPermissionPrompt() async {
    final notifVm = _notificationsVm;
    if (!mounted ||
        notifVm == null ||
        !notifVm.shouldShowInitialPermissionPrompt ||
        _permissionDialogOpen) {
      return;
    }
    if (_authVm != null && _authVm!.status == AuthStatus.initializing) {
      return;
    }

    final router = widget.router ?? _router;
    final navigatorKey = router?.routerDelegate.navigatorKey;
    final navigatorState = navigatorKey?.currentState;
    final dialogContext = navigatorKey?.currentContext;

    if (navigatorState == null ||
        !navigatorState.mounted ||
        navigatorState.overlay == null ||
        dialogContext == null ||
        !dialogContext.mounted) {
      if (_permissionPromptRetries < 5) {
        _permissionPromptRetries += 1;
        _scheduleInitialPermissionPromptIfNeeded();
      }
      return;
    }

    _permissionPromptRetries = 0;
    _permissionDialogOpen = true;
    bool? accepted;
    try {
      accepted = await showNotificationPermissionDialog(dialogContext);
    } finally {
      _permissionDialogOpen = false;
    }

    if (accepted == true) {
      final granted = await notifVm.acceptInitialPermissionPrompt();
      if (granted &&
          (_authVm?.isAuthenticated ?? false) &&
          !notifVm.isAuthenticated) {
        await notifVm.onUserAuthenticated();
      }
    } else if (accepted == false || mounted) {
      await notifVm.dismissInitialPermissionPrompt();
    }
  }

  void _handleNotificationNavigation(NotificationPayload payload) {
    final router = widget.router ?? _router;
    if (router == null) return;

    if (_authVm != null && !_authVm!.isAuthenticated) {
      _pendingPayload = payload;
      return;
    }

    if (payload.route == AppRoutes.pendingResults) {
      final matchesVm = context.read<MatchesViewModel?>();
      if (matchesVm != null) {
        matchesVm.selectTab(
          payload.matchesTab == 'results'
              ? MatchesTab.results
              : MatchesTab.toPlay,
        );
      }
      router.go(AppRoutes.pendingResults);
      return;
    }

    if (payload.route == AppRoutes.account) {
      final financesVm = context.read<FinancesViewModel?>();
      if (financesVm != null) {
        unawaited(financesVm.load());
      }
      router.go(AppRoutes.account);
      return;
    }

    router.push(payload.route);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    final authVm = _authVm;
    if (authVm == null || !authVm.isAuthenticated) return;

    final isOnline = context.read<ConnectivityService?>()?.isOnline ?? true;
    if (!isOnline) return;

    final now = DateTime.now();
    if (_lastResumeRefreshAt != null &&
        now.difference(_lastResumeRefreshAt!) < const Duration(seconds: 30)) {
      return;
    }
    _lastResumeRefreshAt = now;
    context.read<MatchesViewModel?>()?.load();
  }

  @override
  Widget build(BuildContext context) {
    final router = widget.router ?? _router!;
    final themeController = context.watch<ThemeController?>();
    return MaterialApp.router(
      title: 'Tamanaco',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: themeController?.themeMode ?? ThemeMode.light,
      routerConfig: router,
    );
  }
}
