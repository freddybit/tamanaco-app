import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../../../core/router/app_router.dart';
import '../../../finances/domain/models/player_account.dart';
import '../../../matches/domain/models/pending_results.dart';
import '../../../tournaments/domain/models/portal_tournament.dart';
import '../../data/repositories/notifications_repository.dart';
import '../../data/services/local_notification_service.dart';
import '../../data/services/push_notification_service.dart';
import '../../domain/models/notification_models.dart';

/// MVVM ViewModel coordinating local match/tournament reminders, FCM push
/// registration/routing, anti-spam sync delta alerts, permission state, user
/// preferences, and deep-link routing.
class NotificationsViewModel extends ChangeNotifier {
  NotificationsViewModel({
    required this._gateway,
    required this._repository,
    this._pushService,
  });

  final NotificationGateway _gateway;
  final NotificationsRepository _repository;
  final PushNotificationService? _pushService;

  NotificationPreferences _preferences = const NotificationPreferences();
  bool? _permissionGranted;
  bool _isInitialized = false;
  bool _isInitializing = false;
  bool _shouldShowInitialPermissionPrompt = false;
  bool _isAuthenticated = false;
  bool _isTesting = false;
  int _scheduledMatchCount = 0;
  int _scheduledTourCount = 0;

  PendingResultsPayload? _lastPendingResults;
  List<UpcomingMatchItem> _lastUpcomingMatches = const <UpcomingMatchItem>[];
  List<PortalTournamentSummary> _lastMyTournaments =
      const <PortalTournamentSummary>[];

  NotificationPreferences get preferences => _preferences;
  bool? get permissionGranted => _permissionGranted;
  bool get isInitialized => _isInitialized;
  bool get shouldShowInitialPermissionPrompt =>
      _shouldShowInitialPermissionPrompt;
  bool get isAuthenticated => _isAuthenticated;
  bool get isTesting => _isTesting;
  int get scheduledRemindersCount => _scheduledMatchCount + _scheduledTourCount;

  Future<void> initialize({
    required void Function(NotificationPayload payload) onNavigate,
  }) async {
    if (_isInitialized || _isInitializing) return;
    _isInitializing = true;
    try {
      try {
        _preferences = await _repository.loadPreferences();
        final matchIds = await _repository.loadScheduledMatchIds();
        final tourIds = await _repository.loadScheduledTournamentIds();
        _scheduledMatchCount = matchIds.length;
        _scheduledTourCount = tourIds.length;
      } on MissingPluginException {
        // Ignored in headless environments without storage plugins.
      } catch (e) {
        debugPrint('NotificationsRepository load error: $e');
      }

      try {
        await _gateway.initialize(
          onNotificationTap: (rawPayload) {
            final parsed = NotificationPayload.tryParse(rawPayload);
            if (parsed != null) {
              onNavigate(parsed);
            }
          },
        );
      } on MissingPluginException {
        // Ignored on unsupported platforms / headless test runs.
      } catch (e) {
        debugPrint('NotificationGateway initialize error: $e');
      }

      try {
        await _pushService?.initialize(onNavigate: onNavigate);
      } on MissingPluginException {
        // Ignored on unsupported platforms / headless test runs.
      } catch (e) {
        debugPrint('PushNotificationService initialize error: $e');
      }

      try {
        _permissionGranted = await _gateway.areNotificationsEnabled();
      } on MissingPluginException {
        _permissionGranted = null;
      } catch (e) {
        debugPrint('NotificationGateway areNotificationsEnabled error: $e');
        _permissionGranted = null;
      }

      bool alreadyRequested = true;
      try {
        alreadyRequested = await _repository.hasRequestedInitialPermission();
      } on MissingPluginException {
        alreadyRequested = true;
      } catch (e) {
        debugPrint(
          'NotificationsRepository hasRequestedInitialPermission error: $e',
        );
        alreadyRequested = true;
      }

      if (_permissionGranted == true) {
        if (!alreadyRequested) {
          await _markInitialPermissionRequested();
        }
        _shouldShowInitialPermissionPrompt = false;
      } else {
        _shouldShowInitialPermissionPrompt = !alreadyRequested;
      }

      _isInitialized = true;
      notifyListeners();

      String? launchRaw;
      try {
        launchRaw = await _gateway.getLaunchPayload();
      } on MissingPluginException {
        launchRaw = null;
      } catch (e) {
        debugPrint('NotificationGateway getLaunchPayload error: $e');
        launchRaw = null;
      }
      final launchPayload = NotificationPayload.tryParse(launchRaw);
      if (launchPayload != null) {
        onNavigate(launchPayload);
      }
    } finally {
      _isInitializing = false;
    }
  }

  Future<void> _markInitialPermissionRequested() async {
    try {
      await _repository.setInitialPermissionRequested();
    } on MissingPluginException {
      // Ignored in headless environments without storage plugins.
    } catch (e) {
      debugPrint(
        'NotificationsRepository setInitialPermissionRequested error: $e',
      );
    }
  }

  /// Marks the initial permission prompt as handled and hides it without
  /// triggering native OS permission dialogs.
  Future<void> dismissInitialPermissionPrompt() async {
    await _markInitialPermissionRequested();
    if (_shouldShowInitialPermissionPrompt) {
      _shouldShowInitialPermissionPrompt = false;
      notifyListeners();
    }
  }

  /// Marks the initial permission prompt as handled, hides it, and triggers
  /// native local + push permission prompts.
  Future<bool> acceptInitialPermissionPrompt() async {
    await _markInitialPermissionRequested();
    if (_shouldShowInitialPermissionPrompt) {
      _shouldShowInitialPermissionPrompt = false;
      notifyListeners();
    }
    return requestPermissions();
  }

  Future<bool> requestPermissions() async {
    bool localGranted = false;
    try {
      localGranted = await _gateway.requestPermissions();
    } on MissingPluginException {
      localGranted = false;
    } catch (e) {
      debugPrint('NotificationGateway requestPermissions error: $e');
      localGranted = false;
    }

    bool pushGranted = false;
    try {
      pushGranted = await _pushService?.requestPermissions() ?? false;
    } on MissingPluginException {
      pushGranted = false;
    } catch (e) {
      debugPrint('PushNotificationService requestPermissions error: $e');
      pushGranted = false;
    }

    final granted = localGranted || pushGranted;
    final promptChanged = _shouldShowInitialPermissionPrompt;
    if (_permissionGranted != granted || promptChanged) {
      _permissionGranted = granted;
      _shouldShowInitialPermissionPrompt = false;
      notifyListeners();
    }

    if (granted && _isAuthenticated) {
      try {
        await _pushService?.onUserAuthenticated();
      } on MissingPluginException {
        // Ignored on unsupported platforms / headless test runs.
      } catch (e) {
        debugPrint('PushNotificationService onUserAuthenticated error: $e');
      }
    }
    return granted;
  }

  Future<void> onUserAuthenticated() async {
    _isAuthenticated = true;
    await _pushService?.onUserAuthenticated();
  }

  Future<void> prepareLogout() async {
    _isAuthenticated = false;
    await _pushService?.handleLogout();
  }

  Future<void> updatePreferences(
    NotificationPreferences next, {
    List<UpcomingMatchItem>? upcomingMatches,
    List<PortalTournamentSummary>? myTournaments,
  }) async {
    final wasAnyEnabled = _preferences.anyEnabled;
    _preferences = next;
    await _repository.savePreferences(next);
    notifyListeners();

    if (next.anyEnabled && (!wasAnyEnabled || _permissionGranted != true)) {
      await requestPermissions();
    }

    final matchesToReconcile = upcomingMatches ?? _lastUpcomingMatches;
    final toursToReconcile = myTournaments ?? _lastMyTournaments;
    await _reconcileMatchReminders(matchesToReconcile);
    await syncMyTournaments(toursToReconcile);
  }

  /// Schedules/cancels upcoming match reminders and fires instant delta alerts
  /// only for newly detected proposals, disputes, or newly assigned matches.
  Future<void> syncMatchesAndResults({
    required PendingResultsPayload pendingResults,
    required List<UpcomingMatchItem> upcomingMatches,
    DateTime? now,
  }) async {
    _lastPendingResults = pendingResults;
    _lastUpcomingMatches = upcomingMatches;

    await _reconcileMatchReminders(upcomingMatches, now: now);

    final hasBaseline = await _repository.hasMatchesBaseline();
    final currentAwaitingKeys = pendingResults.awaitingMyConfirmation
        .map((e) => e.proposal.proposalKey)
        .where((k) => k > 0)
        .toSet();
    final currentDisputedKeys = pendingResults.disputed
        .map((e) => e.proposal.proposalKey)
        .where((k) => k > 0)
        .toSet();
    final currentUpcomingKeys = upcomingMatches
        .map((e) => e.matchKey)
        .where((k) => k > 0)
        .toSet();

    if (!hasBaseline) {
      await _repository.saveSeenAwaitingProposalKeys(currentAwaitingKeys);
      await _repository.saveSeenDisputedProposalKeys(currentDisputedKeys);
      await _repository.saveSeenUpcomingMatchKeys(currentUpcomingKeys);
      await _repository.setMatchesBaselineInitialized();
      return;
    }

    final seenAwaiting = await _repository.loadSeenAwaitingProposalKeys();
    final seenDisputed = await _repository.loadSeenDisputedProposalKeys();
    final seenUpcoming = await _repository.loadSeenUpcomingMatchKeys();

    if (_preferences.matchResults) {
      for (final item in pendingResults.awaitingMyConfirmation) {
        final key = item.proposal.proposalKey;
        if (key > 0 && !seenAwaiting.contains(key)) {
          final score = item.proposal.scoreFormatted;
          await _gateway.showNow(
            id: NotificationIds.awaitingProposal(key),
            title: 'Resultado por confirmar',
            body: score != null && score.isNotEmpty
                ? '${item.slot1Label} vs ${item.slot2Label} ($score) · ${item.tourName}'
                : '${item.slot1Label} vs ${item.slot2Label} · ${item.tourName}',
            channel: NotificationChannels.matchResults,
            payload: const NotificationPayload(
              route: AppRoutes.pendingResults,
              matchesTab: 'results',
            ).toJsonString(),
          );
        }
      }

      for (final item in pendingResults.disputed) {
        final key = item.proposal.proposalKey;
        if (key > 0 && !seenDisputed.contains(key)) {
          await _gateway.showNow(
            id: NotificationIds.disputedProposal(key),
            title: 'Resultado en disputa',
            body:
                '${item.slot1Label} vs ${item.slot2Label} · ${item.tourName}',
            channel: NotificationChannels.matchResults,
            payload: const NotificationPayload(
              route: AppRoutes.pendingResults,
              matchesTab: 'results',
            ).toJsonString(),
          );
        }
      }
    }

    if (_preferences.matchReminders) {
      for (final match in upcomingMatches) {
        if (match.matchKey > 0 && !seenUpcoming.contains(match.matchKey)) {
          final court =
              match.pitchName != null ? ' · ${match.pitchName}' : '';
          await _gateway.showNow(
            id: NotificationIds.newUpcomingMatch(match.matchKey),
            title: 'Nuevo partido asignado',
            body:
                '${match.slot1Label} vs ${match.slot2Label}$court · ${match.tourName}',
            channel: NotificationChannels.matchReminders,
            payload: NotificationPayload(
              route: '${AppRoutes.tournaments}/${match.tourKey}',
              tourKey: match.tourKey,
              matchKey: match.matchKey,
            ).toJsonString(),
          );
        }
      }
    }

    await _repository.saveSeenAwaitingProposalKeys(currentAwaitingKeys);
    await _repository.saveSeenDisputedProposalKeys(currentDisputedKeys);
    await _repository.saveSeenUpcomingMatchKeys(currentUpcomingKeys);
  }

  /// Schedules a 09:00 local reminder on the start date of enrolled tournaments.
  Future<void> syncMyTournaments(
    List<PortalTournamentSummary> myTournaments, {
    DateTime? now,
  }) async {
    _lastMyTournaments = myTournaments;
    final refNow = (now ?? DateTime.now()).add(const Duration(minutes: 1));
    final previousIds = await _repository.loadScheduledTournamentIds();
    final desiredIds = <int>{};

    if (_preferences.tournamentStart) {
      for (final tour in myTournaments) {
        if (!tour.isEnrolled || tour.startDate == null) continue;
        final parsed = DateTime.tryParse(tour.startDate!)?.toLocal();
        if (parsed == null) continue;
        final morning = DateTime(parsed.year, parsed.month, parsed.day, 9, 0);
        if (!morning.isAfter(refNow)) continue;

        final id = NotificationIds.tournamentStart(tour.tourKey);
        desiredIds.add(id);
        await _gateway.scheduleAt(
          id: id,
          title: 'Hoy inicia ${tour.tourName}',
          body: 'Revisa tus partidos y horarios en la app.',
          scheduledLocal: morning,
          channel: NotificationChannels.tournaments,
          payload: NotificationPayload(
            route: '${AppRoutes.tournaments}/${tour.tourKey}',
            tourKey: tour.tourKey,
          ).toJsonString(),
        );
      }
    }

    for (final staleId in previousIds.difference(desiredIds)) {
      await _gateway.cancel(staleId);
    }

    await _repository.saveScheduledTournamentIds(desiredIds);
    if (_scheduledTourCount != desiredIds.length) {
      _scheduledTourCount = desiredIds.length;
      notifyListeners();
    }
  }

  /// Emits one-time local alerts when a new pending charge or registered
  /// payment appears, or when the account transitions into delinquent status
  /// (`isDelinquent == true`).
  Future<void> syncAccount(PlayerSelfAccount account) async {
    final hasBaseline = await _repository.hasFinancesBaseline();
    final hasPaymentsBaseline = await _repository.hasPaymentsBaseline();
    final currentChargeKeys = <int>{
      for (final c in account.pendingCharges)
        if (c.chargeKey > 0) c.chargeKey,
      for (final c in account.charges)
        if (c.isPending && c.chargeKey > 0) c.chargeKey,
    };
    final paymentsByKey = <int, AccountPaymentItem>{
      for (final p in account.payments)
        if (p.paymentKey > 0) p.paymentKey: p,
    };
    final currentPaymentKeys = paymentsByKey.keys.toSet();

    if (!hasBaseline) {
      await _repository.saveSeenPendingChargeKeys(currentChargeKeys);
      await _repository.saveSeenPaymentKeys(currentPaymentKeys);
      await _repository.saveLastDelinquent(account.isDelinquent);
      await _repository.setFinancesBaselineInitialized();
      await _repository.setPaymentsBaselineInitialized();
      return;
    }

    final seenCharges = await _repository.loadSeenPendingChargeKeys();
    final wasDelinquent = await _repository.loadLastDelinquent();

    if (_preferences.accountAlerts) {
      final allPending = <int, AccountChargeItem>{
        for (final c in account.charges)
          if (c.isPending && c.chargeKey > 0) c.chargeKey: c,
        for (final c in account.pendingCharges)
          if (c.chargeKey > 0) c.chargeKey: c,
      };
      for (final entry in allPending.entries) {
        if (!seenCharges.contains(entry.key)) {
          final charge = entry.value;
          await _gateway.showNow(
            id: NotificationIds.newPendingCharge(charge.chargeKey),
            title: 'Nuevo cargo registrado',
            body:
                '${charge.description} · ${account.account.currency} ${charge.chargeAmount.toStringAsFixed(2)}',
            channel: NotificationChannels.account,
            payload: const NotificationPayload(route: AppRoutes.account)
                .toJsonString(),
          );
        }
      }

      if (account.isDelinquent && !wasDelinquent) {
        await _gateway.showNow(
          id: NotificationIds.delinquencyAlert,
          title: 'Aviso de estado de cuenta',
          body: 'Tu cuenta presenta cargos pendientes por regularizar.',
          channel: NotificationChannels.account,
          payload: const NotificationPayload(route: AppRoutes.account)
              .toJsonString(),
        );
      }
    }

    await _repository.saveSeenPendingChargeKeys(currentChargeKeys);
    await _repository.saveLastDelinquent(account.isDelinquent);

    if (!hasPaymentsBaseline) {
      await _repository.saveSeenPaymentKeys(currentPaymentKeys);
      await _repository.setPaymentsBaselineInitialized();
      return;
    }

    final seenPayments = await _repository.loadSeenPaymentKeys();
    if (_preferences.accountAlerts) {
      final currency = account.account.currency.trim().isNotEmpty
          ? account.account.currency.trim()
          : 'USD';
      for (final entry in paymentsByKey.entries) {
        if (!seenPayments.contains(entry.key)) {
          final payment = entry.value;
          final method = payment.paymentMethodName?.trim();
          final methodPart =
              (method != null && method.isNotEmpty) ? ' ($method)' : '';
          await _gateway.showNow(
            id: NotificationIds.newPaymentRegistered(payment.paymentKey),
            title: 'Pago registrado',
            body:
                'Se registró un pago de $currency ${payment.paymentAmount.toStringAsFixed(2)}$methodPart en tu cuenta.',
            channel: NotificationChannels.account,
            payload: const NotificationPayload(route: AppRoutes.account)
                .toJsonString(),
          );
        }
      }
    }
    await _repository.saveSeenPaymentKeys(
      seenPayments.union(currentPaymentKeys),
    );
  }

  Future<bool> sendTestNotification() async {
    _isTesting = true;
    notifyListeners();
    try {
      final granted = _permissionGranted == true
          ? true
          : await requestPermissions();
      if (!granted) return false;

      await _gateway.showNow(
        id: NotificationIds.testNotification,
        title: 'Tamanaco Tennis',
        body: 'Las notificaciones locales están activas en este dispositivo.',
        channel: NotificationChannels.matchReminders,
        payload: const NotificationPayload(
          route: AppRoutes.pendingResults,
          matchesTab: 'toPlay',
        ).toJsonString(),
      );
      return true;
    } finally {
      _isTesting = false;
      notifyListeners();
    }
  }

  Future<void> handleLogout() async {
    _isAuthenticated = false;
    await _pushService?.handleLogout();
    await _gateway.cancelAll();
    await _repository.clearSessionBaselines();
    _lastPendingResults = null;
    _lastUpcomingMatches = const <UpcomingMatchItem>[];
    _lastMyTournaments = const <PortalTournamentSummary>[];
    if (_scheduledMatchCount != 0 || _scheduledTourCount != 0) {
      _scheduledMatchCount = 0;
      _scheduledTourCount = 0;
      notifyListeners();
    }
  }

  Future<void> _reconcileMatchReminders(
    List<UpcomingMatchItem> upcomingMatches, {
    DateTime? now,
  }) async {
    final refNow = (now ?? DateTime.now()).add(const Duration(minutes: 1));
    final previousIds = await _repository.loadScheduledMatchIds();
    final desiredIds = <int>{};

    if (_preferences.matchReminders) {
      for (final match in upcomingMatches) {
        final rawDate = match.scheduledAt;
        if (rawDate == null || rawDate.trim().isEmpty) continue;
        final matchTime = DateTime.tryParse(rawDate)?.toLocal();
        if (matchTime == null) continue;

        final hh = matchTime.hour.toString().padLeft(2, '0');
        final mm = matchTime.minute.toString().padLeft(2, '0');
        final timeText = '$hh:$mm';
        final courtText =
            match.pitchName != null ? ' en ${match.pitchName}' : '';
        final opponent = match.mySlot == 1 ? match.slot2Label : match.slot1Label;
        final payload = NotificationPayload(
          route: AppRoutes.pendingResults,
          matchesTab: 'toPlay',
          tourKey: match.tourKey,
          matchKey: match.matchKey,
        ).toJsonString();

        if (_preferences.matchReminder24h) {
          final reminder24 = matchTime.subtract(const Duration(hours: 24));
          if (reminder24.isAfter(refNow)) {
            final id = NotificationIds.match24h(match.matchKey);
            desiredIds.add(id);
            await _gateway.scheduleAt(
              id: id,
              title: 'Partido mañana · $timeText',
              body: 'Juegas vs $opponent$courtText (${match.tourName}).',
              scheduledLocal: reminder24,
              channel: NotificationChannels.matchReminders,
              payload: payload,
            );
          }
        }

        final lead = Duration(minutes: _preferences.matchReminderMinutesBefore);
        final preCourt = matchTime.subtract(lead);
        if (preCourt.isAfter(refNow)) {
          final leadLabel = _preferences.matchReminderMinutesBefore == 60
              ? '1 hora'
              : _preferences.matchReminderMinutesBefore == 120
                  ? '2 horas'
                  : '${_preferences.matchReminderMinutesBefore} min';
          final id = NotificationIds.matchPreCourt(match.matchKey);
          desiredIds.add(id);
          await _gateway.scheduleAt(
            id: id,
            title: 'Tu partido es en $leadLabel',
            body: 'vs $opponent$courtText a las $timeText.',
            scheduledLocal: preCourt,
            channel: NotificationChannels.matchReminders,
            payload: payload,
          );
        }
      }
    }

    for (final staleId in previousIds.difference(desiredIds)) {
      await _gateway.cancel(staleId);
    }

    await _repository.saveScheduledMatchIds(desiredIds);
    if (_scheduledMatchCount != desiredIds.length) {
      _scheduledMatchCount = desiredIds.length;
      notifyListeners();
    }
  }

  /// Exposes last synced payload for diagnostics/testing.
  PendingResultsPayload? get lastPendingResults => _lastPendingResults;

  @override
  void dispose() {
    _pushService?.dispose();
    super.dispose();
  }
}
