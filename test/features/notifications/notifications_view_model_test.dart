import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tamanaco_app/core/router/app_router.dart';
import 'package:tamanaco_app/features/finances/domain/models/player_account.dart';
import 'package:tamanaco_app/features/matches/domain/models/pending_results.dart';
import 'package:tamanaco_app/features/notifications/data/repositories/notifications_repository.dart';
import 'package:tamanaco_app/features/notifications/data/services/local_notification_service.dart';
import 'package:tamanaco_app/features/notifications/data/services/push_notification_service.dart';
import 'package:tamanaco_app/features/notifications/domain/models/notification_models.dart';
import 'package:tamanaco_app/features/notifications/presentation/view_models/notifications_view_model.dart';
import 'package:tamanaco_app/features/tournaments/domain/models/portal_tournament.dart';

final class _RecordedNotification {
  const _RecordedNotification({
    required this.id,
    required this.title,
    required this.body,
    required this.channelId,
    this.scheduledLocal,
    this.payload,
  });

  final int id;
  final String title;
  final String body;
  final String channelId;
  final DateTime? scheduledLocal;
  final String? payload;
}

final class _FakeNotificationGateway implements NotificationGateway {
  final List<_RecordedNotification> shown = <_RecordedNotification>[];
  final Map<int, _RecordedNotification> scheduled =
      <int, _RecordedNotification>{};
  final List<int> cancelled = <int>[];
  int cancelledAllCount = 0;
  int initializeCalls = 0;
  int requestPermissionsCalls = 0;
  bool permissionsResult = true;
  bool? enabledResult = true;
  bool throwOnInitialize = false;
  bool throwOnAreEnabled = false;
  bool throwOnRequestPermissions = false;
  String? launchPayload;
  void Function(String? payload)? tapHandler;

  @override
  Future<bool?> areNotificationsEnabled() async {
    if (throwOnAreEnabled) {
      throw MissingPluginException('areNotificationsEnabled unavailable');
    }
    return enabledResult;
  }

  @override
  Future<void> cancel(int id) async {
    cancelled.add(id);
    scheduled.remove(id);
  }

  @override
  Future<void> cancelAll() async {
    cancelledAllCount += 1;
    scheduled.clear();
  }

  @override
  Future<String?> getLaunchPayload() async => launchPayload;

  @override
  Future<void> initialize({
    required void Function(String? payload) onNotificationTap,
  }) async {
    initializeCalls += 1;
    if (throwOnInitialize) {
      throw MissingPluginException('initialize unavailable');
    }
    tapHandler = onNotificationTap;
  }

  @override
  Future<bool> requestPermissions() async {
    requestPermissionsCalls += 1;
    if (throwOnRequestPermissions) {
      throw MissingPluginException('requestPermissions unavailable');
    }
    return permissionsResult;
  }

  @override
  Future<void> scheduleAt({
    required int id,
    required String title,
    required String body,
    required DateTime scheduledLocal,
    required NotificationChannelSpec channel,
    String? payload,
  }) async {
    scheduled[id] = _RecordedNotification(
      id: id,
      title: title,
      body: body,
      channelId: channel.id,
      scheduledLocal: scheduledLocal,
      payload: payload,
    );
  }

  @override
  Future<void> showNow({
    required int id,
    required String title,
    required String body,
    required NotificationChannelSpec channel,
    String? payload,
  }) async {
    shown.add(
      _RecordedNotification(
        id: id,
        title: title,
        body: body,
        channelId: channel.id,
        payload: payload,
      ),
    );
  }
}

final class _FakePushRemoteClient implements PushDeviceRemoteClient {
  final List<({String token, String platform, String? deviceName})> registered =
      <({String token, String platform, String? deviceName})>[];
  final List<String> unregistered = <String>[];

  @override
  Future<void> registerDevice({
    required String token,
    required String platform,
    String? deviceName,
  }) async {
    registered.add((token: token, platform: platform, deviceName: deviceName));
  }

  @override
  Future<void> unregisterDevice(String token) async {
    unregistered.add(token);
  }
}

final class _FakePushMessagingClient implements PushMessagingClient {
  bool firebaseReady = true;
  bool permissionResult = true;
  bool throwOnInitialize = false;
  bool throwOnRequestPermission = false;
  int initializeCalls = 0;
  int requestPermissionCalls = 0;
  String? token = 'fcm-test-token';

  final StreamController<String> _tokenRefresh =
      StreamController<String>.broadcast();
  final StreamController<RemoteMessage> _onMessage =
      StreamController<RemoteMessage>.broadcast();
  final StreamController<RemoteMessage> _onOpenedApp =
      StreamController<RemoteMessage>.broadcast();

  @override
  Future<bool> initializeFirebase() async {
    initializeCalls += 1;
    if (throwOnInitialize) {
      throw MissingPluginException('firebase initialize unavailable');
    }
    return firebaseReady;
  }

  @override
  Future<bool> requestPermission() async {
    requestPermissionCalls += 1;
    if (throwOnRequestPermission) {
      throw MissingPluginException('firebase requestPermission unavailable');
    }
    return permissionResult;
  }

  @override
  Future<void> configureForegroundPresentation() async {}

  @override
  Future<String?> getToken() async => token;

  @override
  Future<void> deleteToken() async {
    token = null;
  }

  @override
  Stream<String> get onTokenRefresh => _tokenRefresh.stream;

  @override
  Stream<RemoteMessage> get onMessage => _onMessage.stream;

  @override
  Stream<RemoteMessage> get onMessageOpenedApp => _onOpenedApp.stream;

  @override
  Future<RemoteMessage?> getInitialMessage() async => null;

  Future<void> close() async {
    await _tokenRefresh.close();
    await _onMessage.close();
    await _onOpenedApp.close();
  }
}

UpcomingMatchItem _match({
  required int matchKey,
  required String? scheduledAt,
  String? pitchName = 'Cancha 3',
}) {
  return UpcomingMatchItem(
    tourKey: 10,
    tourName: 'Open Tamanaco',
    modality: 'SINGLES',
    stageName: 'Grupo A',
    roundNumber: 1,
    matchKey: matchKey,
    status: 'PENDING',
    mySlot: 1,
    slot1Label: 'Yo',
    slot2Label: 'Luis Paz',
    scheduledAt: scheduledAt,
    pitchName: pitchName,
    hasBothSlots: true,
  );
}

PendingResultItem _proposal({
  required int proposalKey,
  required int matchKey,
  String status = 'PENDING_CONFIRMATION',
  String? score = '6-4, 6-2',
}) {
  return PendingResultItem(
    tourKey: 10,
    tourName: 'Open Tamanaco',
    modality: 'SINGLES',
    stageName: 'Grupo A',
    roundNumber: 1,
    matchKey: matchKey,
    matchStatus: 'PENDING',
    mySlot: 2,
    slot1Label: 'Carlos',
    slot2Label: 'Yo',
    proposal: MatchProposalSummary(
      proposalKey: proposalKey,
      status: status,
      proposerSlot: 1,
      scoreFormatted: score,
    ),
  );
}

PlayerSelfAccount _account({
  required bool delinquent,
  required List<AccountChargeItem> pendingCharges,
  List<AccountPaymentItem> payments = const <AccountPaymentItem>[],
}) {
  return PlayerSelfAccount(
    account: const AccountSummary(
      accountKey: 1,
      accountNumber: '10042',
      statusAccount: 'ACTIVE',
      balance: -20,
      creditLimit: 50,
      availableCredit: 30,
      currency: 'USD',
    ),
    delinquencyStatus: delinquent ? 'Moroso' : 'Al día',
    totalPending: pendingCharges.fold(0, (s, c) => s + c.balanceRemaining),
    charges: pendingCharges,
    pendingCharges: pendingCharges,
    completedCharges: const <AccountChargeItem>[],
    payments: payments,
    movements: const <AccountMovementItem>[],
  );
}

void main() {
  late _FakeNotificationGateway gateway;
  late NotificationsRepository repository;
  late NotificationsViewModel viewModel;

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefs = await SharedPreferences.getInstance();
    gateway = _FakeNotificationGateway();
    repository = NotificationsRepository(prefs: prefs);
    viewModel = NotificationsViewModel(
      gateway: gateway,
      repository: repository,
    );
    await viewModel.initialize(onNavigate: (_) {});
  });

  test('preferences default to enabled 60m and persist across reloads',
      () async {
    expect(viewModel.preferences.matchReminders, isTrue);
    expect(viewModel.preferences.matchReminder24h, isTrue);
    expect(viewModel.preferences.matchReminderMinutesBefore, 60);

    await viewModel.updatePreferences(
      viewModel.preferences.copyWith(
        matchReminderMinutesBefore: 120,
        accountAlerts: false,
      ),
    );

    final reloadedRepo = NotificationsRepository();
    final reloaded = await reloadedRepo.loadPreferences();
    expect(reloaded.matchReminderMinutesBefore, 120);
    expect(reloaded.accountAlerts, isFalse);
  });

  test('syncMatchesAndResults schedules 24h + lead reminders and cancels stale',
      () async {
    final now = DateTime(2026, 12, 30, 12, 0);
    final futureMatch = now.add(const Duration(hours: 30)).toIso8601String();
    final pastMatch = now.subtract(const Duration(hours: 2)).toIso8601String();

    await viewModel.syncMatchesAndResults(
      pendingResults: const PendingResultsPayload.empty(),
      upcomingMatches: <UpcomingMatchItem>[
        _match(matchKey: 5, scheduledAt: futureMatch),
        _match(matchKey: 6, scheduledAt: pastMatch),
        _match(matchKey: 7, scheduledAt: null),
      ],
      now: now,
    );

    expect(gateway.scheduled.containsKey(NotificationIds.match24h(5)), isTrue);
    expect(
      gateway.scheduled.containsKey(NotificationIds.matchPreCourt(5)),
      isTrue,
    );
    expect(gateway.scheduled.containsKey(NotificationIds.match24h(6)), isFalse);
    expect(gateway.scheduled.containsKey(NotificationIds.match24h(7)), isFalse);
    expect(viewModel.scheduledRemindersCount, 2);

    // Baseline sync should NOT fire instant spam alerts.
    expect(gateway.shown, isEmpty);

    // Removing match 5 cancels its previously scheduled alarms.
    await viewModel.syncMatchesAndResults(
      pendingResults: const PendingResultsPayload.empty(),
      upcomingMatches: const <UpcomingMatchItem>[],
      now: now,
    );
    expect(gateway.cancelled, contains(NotificationIds.match24h(5)));
    expect(gateway.cancelled, contains(NotificationIds.matchPreCourt(5)));
    expect(viewModel.scheduledRemindersCount, 0);
  });

  test('syncMatchesAndResults notifies only NEW proposals, disputes, and matches',
      () async {
    final now = DateTime(2026, 12, 30, 12, 0);

    // First sync creates baseline silently.
    await viewModel.syncMatchesAndResults(
      pendingResults: PendingResultsPayload(
        awaitingMyConfirmation: <PendingResultItem>[
          _proposal(proposalKey: 1, matchKey: 10),
        ],
        submittedByMe: const <PendingResultItem>[],
        disputed: const <PendingResultItem>[],
        totalActionable: 1,
      ),
      upcomingMatches: <UpcomingMatchItem>[
        _match(matchKey: 11, scheduledAt: null),
      ],
      now: now,
    );
    expect(gateway.shown, isEmpty);

    // Second sync adds one awaiting proposal, one dispute, and one new match.
    await viewModel.syncMatchesAndResults(
      pendingResults: PendingResultsPayload(
        awaitingMyConfirmation: <PendingResultItem>[
          _proposal(proposalKey: 1, matchKey: 10),
          _proposal(proposalKey: 2, matchKey: 12),
        ],
        submittedByMe: const <PendingResultItem>[],
        disputed: <PendingResultItem>[
          _proposal(proposalKey: 3, matchKey: 13, status: 'DISPUTED'),
        ],
        totalActionable: 2,
      ),
      upcomingMatches: <UpcomingMatchItem>[
        _match(matchKey: 11, scheduledAt: null),
        _match(matchKey: 14, scheduledAt: null),
      ],
      now: now,
    );

    expect(gateway.shown.length, 3);
    final ids = gateway.shown.map((e) => e.id).toSet();
    expect(ids, contains(NotificationIds.awaitingProposal(2)));
    expect(ids, contains(NotificationIds.disputedProposal(3)));
    expect(ids, contains(NotificationIds.newUpcomingMatch(14)));
    final payload = NotificationPayload.tryParse(
      gateway.shown.first.payload,
    );
    expect(payload?.route, AppRoutes.pendingResults);
    expect(payload?.matchesTab, 'results');
  });

  test('syncMyTournaments schedules 09:00 reminder and cancels removed tour',
      () async {
    final now = DateTime(2026, 12, 30, 8, 0);
    final tour = const PortalTournamentSummary(
      tourKey: 42,
      tourName: 'Copa Navidad',
      status: 'OPEN',
      modality: 'SINGLES',
      startDate: '2027-01-05',
      participantsCount: 8,
      isEnrolled: true,
    );

    await viewModel.syncMyTournaments(<PortalTournamentSummary>[tour], now: now);
    expect(
      gateway.scheduled.containsKey(NotificationIds.tournamentStart(42)),
      isTrue,
    );
    final scheduled = gateway.scheduled[NotificationIds.tournamentStart(42)]!;
    expect(scheduled.scheduledLocal?.hour, 9);
    expect(scheduled.scheduledLocal?.minute, 0);
    expect(viewModel.scheduledRemindersCount, 1);

    await viewModel.syncMyTournaments(const <PortalTournamentSummary>[], now: now);
    expect(gateway.cancelled, contains(NotificationIds.tournamentStart(42)));
    expect(viewModel.scheduledRemindersCount, 0);
  });

  test('syncAccount suppresses baseline and alerts on new charge + delinquency flip',
      () async {
    const charge1 = AccountChargeItem(
      chargeKey: 1,
      description: 'Inscripción A',
      chargeStatus: 'PENDING',
      chargeAmount: 20,
      balanceRemaining: 20,
    );
    const charge2 = AccountChargeItem(
      chargeKey: 2,
      description: 'Inscripción B',
      chargeStatus: 'PENDING',
      chargeAmount: 30,
      balanceRemaining: 30,
    );

    await viewModel.syncAccount(
      _account(delinquent: false, pendingCharges: <AccountChargeItem>[charge1]),
    );
    expect(gateway.shown, isEmpty);

    await viewModel.syncAccount(
      _account(
        delinquent: true,
        pendingCharges: <AccountChargeItem>[charge1, charge2],
      ),
    );
    expect(gateway.shown.length, 2);
    expect(
      gateway.shown.map((e) => e.id),
      containsAll(<int>[
        NotificationIds.newPendingCharge(2),
        NotificationIds.delinquencyAlert,
      ]),
    );
    final delinquencyAlert = gateway.shown.firstWhere(
      (e) => e.id == NotificationIds.delinquencyAlert,
    );
    expect(delinquencyAlert.body.toLowerCase(), isNot(contains('crédito')));

    // Repeating same delinquent state must NOT alert again.
    gateway.shown.clear();
    await viewModel.syncAccount(
      _account(
        delinquent: true,
        pendingCharges: <AccountChargeItem>[charge1, charge2],
      ),
    );
    expect(gateway.shown, isEmpty);
  });

  test('syncAccount suppresses payment baseline and alerts on new payment when accountAlerts is true',
      () async {
    const payment1 = AccountPaymentItem(
      paymentKey: 10,
      paymentAmount: 40,
      paymentDate: '2026-12-20T00:00:00.000Z',
      paymentMethodName: 'Pago Móvil',
    );
    const payment2 = AccountPaymentItem(
      paymentKey: 11,
      paymentAmount: 50,
      paymentDate: '2026-12-28T00:00:00.000Z',
      paymentMethodName: 'Zelle',
    );
    const payment3NoMethod = AccountPaymentItem(
      paymentKey: 12,
      paymentAmount: 25,
      paymentDate: '2026-12-29T00:00:00.000Z',
    );

    // First sync creates baseline silently (no retroactive payment alert).
    await viewModel.syncAccount(
      _account(
        delinquent: false,
        pendingCharges: const <AccountChargeItem>[],
        payments: const <AccountPaymentItem>[payment1],
      ),
    );
    expect(gateway.shown, isEmpty);

    // Second sync adds a payment with method and one without method.
    await viewModel.syncAccount(
      _account(
        delinquent: false,
        pendingCharges: const <AccountChargeItem>[],
        payments: const <AccountPaymentItem>[
          payment1,
          payment2,
          payment3NoMethod,
        ],
      ),
    );
    expect(gateway.shown.length, 2);

    final shownWithMethod = gateway.shown.firstWhere(
      (e) => e.id == NotificationIds.newPaymentRegistered(11),
    );
    expect(shownWithMethod.title, 'Pago registrado');
    expect(
      shownWithMethod.body,
      'Se registró un pago de USD 50.00 (Zelle) en tu cuenta.',
    );
    expect(shownWithMethod.channelId, NotificationChannels.account.id);
    expect(
      NotificationPayload.tryParse(shownWithMethod.payload)?.route,
      AppRoutes.account,
    );

    final shownWithoutMethod = gateway.shown.firstWhere(
      (e) => e.id == NotificationIds.newPaymentRegistered(12),
    );
    expect(
      shownWithoutMethod.body,
      'Se registró un pago de USD 25.00 en tu cuenta.',
    );

    // Simulating a narrower period filter (payment1 hidden) and then restoring
    // all history must NOT re-alert previously seen payments.
    gateway.shown.clear();
    await viewModel.syncAccount(
      _account(
        delinquent: false,
        pendingCharges: const <AccountChargeItem>[],
        payments: const <AccountPaymentItem>[payment2],
      ),
    );
    await viewModel.syncAccount(
      _account(
        delinquent: false,
        pendingCharges: const <AccountChargeItem>[],
        payments: const <AccountPaymentItem>[
          payment1,
          payment2,
          payment3NoMethod,
        ],
      ),
    );
    expect(gateway.shown, isEmpty);
  });

  test('syncAccount suppresses retroactive payments when upgrading from existing finances baseline',
      () async {
    await repository.setFinancesBaselineInitialized();
    const oldPayment = AccountPaymentItem(
      paymentKey: 5,
      paymentAmount: 30,
      paymentDate: '2026-12-01T00:00:00.000Z',
      paymentMethodName: 'Zelle',
    );
    const newPayment = AccountPaymentItem(
      paymentKey: 6,
      paymentAmount: 20,
      paymentDate: '2026-12-30T00:00:00.000Z',
      paymentMethodName: 'Efectivo USD',
    );

    await viewModel.syncAccount(
      _account(
        delinquent: false,
        pendingCharges: const <AccountChargeItem>[],
        payments: const <AccountPaymentItem>[oldPayment],
      ),
    );
    expect(gateway.shown, isEmpty);

    await viewModel.syncAccount(
      _account(
        delinquent: false,
        pendingCharges: const <AccountChargeItem>[],
        payments: const <AccountPaymentItem>[oldPayment, newPayment],
      ),
    );
    expect(gateway.shown.length, 1);
    expect(gateway.shown.first.id, NotificationIds.newPaymentRegistered(6));
  });

  test('syncAccount stays silent for new payments when accountAlerts is false',
      () async {
    await viewModel.updatePreferences(
      viewModel.preferences.copyWith(accountAlerts: false),
    );
    const payment1 = AccountPaymentItem(
      paymentKey: 21,
      paymentAmount: 10,
      paymentDate: '2026-12-01T00:00:00.000Z',
    );
    const payment2 = AccountPaymentItem(
      paymentKey: 22,
      paymentAmount: 60,
      paymentDate: '2026-12-30T00:00:00.000Z',
      paymentMethodName: 'Zelle',
    );

    await viewModel.syncAccount(
      _account(
        delinquent: false,
        pendingCharges: const <AccountChargeItem>[],
        payments: const <AccountPaymentItem>[payment1],
      ),
    );
    await viewModel.syncAccount(
      _account(
        delinquent: false,
        pendingCharges: const <AccountChargeItem>[],
        payments: const <AccountPaymentItem>[payment1, payment2],
      ),
    );
    expect(gateway.shown, isEmpty);
  });

  test('handleLogout cancels all alarms and resets baselines but keeps prefs',
      () async {
    await viewModel.updatePreferences(
      viewModel.preferences.copyWith(matchReminderMinutesBefore: 30),
    );
    final future = DateTime.now().add(const Duration(hours: 30)).toIso8601String();
    await viewModel.syncMatchesAndResults(
      pendingResults: const PendingResultsPayload.empty(),
      upcomingMatches: <UpcomingMatchItem>[
        _match(matchKey: 9, scheduledAt: future),
      ],
    );
    await viewModel.syncAccount(
      _account(
        delinquent: false,
        pendingCharges: const <AccountChargeItem>[],
        payments: const <AccountPaymentItem>[
          AccountPaymentItem(
            paymentKey: 55,
            paymentAmount: 45,
            paymentDate: '2026-12-30T00:00:00.000Z',
          ),
        ],
      ),
    );
    expect(viewModel.scheduledRemindersCount, 2);
    expect(await repository.hasPaymentsBaseline(), isTrue);
    expect(await repository.loadSeenPaymentKeys(), <int>{55});

    await viewModel.handleLogout();

    expect(gateway.cancelledAllCount, 1);
    expect(viewModel.scheduledRemindersCount, 0);
    expect(await repository.hasMatchesBaseline(), isFalse);
    expect(await repository.hasPaymentsBaseline(), isFalse);
    expect(await repository.loadSeenPaymentKeys(), isEmpty);
    expect(
      (await repository.loadPreferences()).matchReminderMinutesBefore,
      30,
    );
  });

  test('initialize forwards launch notification payload to navigator callback',
      () async {
    final received = <NotificationPayload>[];
    final localGateway = _FakeNotificationGateway()
      ..launchPayload = const NotificationPayload(
        route: AppRoutes.account,
      ).toJsonString();
    final vm = NotificationsViewModel(
      gateway: localGateway,
      repository: repository,
    );

    await vm.initialize(onNavigate: received.add);

    expect(received.length, 1);
    expect(received.first.route, AppRoutes.account);
  });

  group('first-launch permission prompt', () {
    test('enables prompt when flag is false and permission is false or null',
        () async {
      for (final enabled in <bool?>[false, null]) {
        SharedPreferences.setMockInitialValues(<String, Object>{});
        final prefs = await SharedPreferences.getInstance();
        final repo = NotificationsRepository(prefs: prefs);
        final local = _FakeNotificationGateway()..enabledResult = enabled;
        final remote = _FakePushRemoteClient();
        final messaging = _FakePushMessagingClient();
        addTearDown(messaging.close);
        final push = PushNotificationService(
          remoteClient: remote,
          localGateway: local,
          repository: repo,
          messagingClient: messaging,
          platformOverride: 'ANDROID',
        );
        final vm = NotificationsViewModel(
          gateway: local,
          repository: repo,
          pushService: push,
        );
        addTearDown(vm.dispose);

        await vm.initialize(onNavigate: (_) {});

        expect(local.initializeCalls, 1);
        expect(messaging.initializeCalls, 1);
        expect(vm.shouldShowInitialPermissionPrompt, isTrue);
        expect(local.requestPermissionsCalls, 0);
        expect(messaging.requestPermissionCalls, 0);
        expect(await repo.hasRequestedInitialPermission(), isFalse);
      }
    });

    test(
        'acceptInitialPermissionPrompt persists flag, requests local + push, updates permissionGranted, hides prompt, and registers FCM token when authenticated',
        () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final prefs = await SharedPreferences.getInstance();
      final repo = NotificationsRepository(prefs: prefs);
      final local = _FakeNotificationGateway()
        ..enabledResult = false
        ..permissionsResult = true;
      final remote = _FakePushRemoteClient();
      final messaging = _FakePushMessagingClient()..permissionResult = true;
      addTearDown(messaging.close);
      final push = PushNotificationService(
        remoteClient: remote,
        localGateway: local,
        repository: repo,
        messagingClient: messaging,
        platformOverride: 'IOS',
      );
      final vm = NotificationsViewModel(
        gateway: local,
        repository: repo,
        pushService: push,
      );
      addTearDown(vm.dispose);

      await vm.initialize(onNavigate: (_) {});
      await vm.onUserAuthenticated();
      expect(vm.shouldShowInitialPermissionPrompt, isTrue);
      remote.registered.clear();

      final granted = await vm.acceptInitialPermissionPrompt();

      expect(granted, isTrue);
      expect(await repo.hasRequestedInitialPermission(), isTrue);
      expect(local.requestPermissionsCalls, 1);
      expect(messaging.requestPermissionCalls, 1);
      expect(vm.permissionGranted, isTrue);
      expect(vm.shouldShowInitialPermissionPrompt, isFalse);
      expect(remote.registered.length, 1);
      expect(remote.registered.first.token, 'fcm-test-token');
      expect(remote.registered.first.platform, 'IOS');
    });

    test(
        'acceptInitialPermissionPrompt allows FCM registration when user authenticates afterwards',
        () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final prefs = await SharedPreferences.getInstance();
      final repo = NotificationsRepository(prefs: prefs);
      final local = _FakeNotificationGateway()
        ..enabledResult = false
        ..permissionsResult = true;
      final remote = _FakePushRemoteClient();
      final messaging = _FakePushMessagingClient()..permissionResult = true;
      addTearDown(messaging.close);
      final push = PushNotificationService(
        remoteClient: remote,
        localGateway: local,
        repository: repo,
        messagingClient: messaging,
        platformOverride: 'ANDROID',
      );
      final vm = NotificationsViewModel(
        gateway: local,
        repository: repo,
        pushService: push,
      );
      addTearDown(vm.dispose);

      await vm.initialize(onNavigate: (_) {});
      final granted = await vm.acceptInitialPermissionPrompt();
      expect(granted, isTrue);
      expect(remote.registered, isEmpty);

      await vm.onUserAuthenticated();
      expect(remote.registered.length, 1);
      expect(remote.registered.first.token, 'fcm-test-token');
    });

    test(
        'dismissInitialPermissionPrompt persists flag without calling requestPermissions and hides prompt',
        () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final prefs = await SharedPreferences.getInstance();
      final repo = NotificationsRepository(prefs: prefs);
      final local = _FakeNotificationGateway()..enabledResult = false;
      final messaging = _FakePushMessagingClient();
      addTearDown(messaging.close);
      final push = PushNotificationService(
        remoteClient: _FakePushRemoteClient(),
        localGateway: local,
        repository: repo,
        messagingClient: messaging,
      );
      final vm = NotificationsViewModel(
        gateway: local,
        repository: repo,
        pushService: push,
      );
      addTearDown(vm.dispose);

      await vm.initialize(onNavigate: (_) {});
      expect(vm.shouldShowInitialPermissionPrompt, isTrue);

      await vm.dismissInitialPermissionPrompt();

      expect(await repo.hasRequestedInitialPermission(), isTrue);
      expect(local.requestPermissionsCalls, 0);
      expect(messaging.requestPermissionCalls, 0);
      expect(vm.shouldShowInitialPermissionPrompt, isFalse);
    });

    test('subsequent launch with flag true keeps prompt hidden', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'tamanaco_notif_initial_permission_requested': true,
      });
      final prefs = await SharedPreferences.getInstance();
      final repo = NotificationsRepository(prefs: prefs);
      final local = _FakeNotificationGateway()..enabledResult = false;
      final messaging = _FakePushMessagingClient();
      addTearDown(messaging.close);
      final push = PushNotificationService(
        remoteClient: _FakePushRemoteClient(),
        localGateway: local,
        repository: repo,
        messagingClient: messaging,
      );
      final vm = NotificationsViewModel(
        gateway: local,
        repository: repo,
        pushService: push,
      );
      addTearDown(vm.dispose);

      await vm.initialize(onNavigate: (_) {});

      expect(vm.shouldShowInitialPermissionPrompt, isFalse);
      expect(local.requestPermissionsCalls, 0);
      expect(messaging.requestPermissionCalls, 0);
    });

    test('already granted permission marks flag without showing prompt',
        () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final prefs = await SharedPreferences.getInstance();
      final repo = NotificationsRepository(prefs: prefs);
      final local = _FakeNotificationGateway()..enabledResult = true;
      final messaging = _FakePushMessagingClient();
      addTearDown(messaging.close);
      final push = PushNotificationService(
        remoteClient: _FakePushRemoteClient(),
        localGateway: local,
        repository: repo,
        messagingClient: messaging,
      );
      final vm = NotificationsViewModel(
        gateway: local,
        repository: repo,
        pushService: push,
      );
      addTearDown(vm.dispose);

      await vm.initialize(onNavigate: (_) {});

      expect(await repo.hasRequestedInitialPermission(), isTrue);
      expect(vm.permissionGranted, isTrue);
      expect(vm.shouldShowInitialPermissionPrompt, isFalse);
      expect(local.requestPermissionsCalls, 0);
      expect(messaging.requestPermissionCalls, 0);
    });

    test('handleLogout preserves initial permission requested flag', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final prefs = await SharedPreferences.getInstance();
      final repo = NotificationsRepository(prefs: prefs);
      final local = _FakeNotificationGateway()..enabledResult = false;
      final vm = NotificationsViewModel(
        gateway: local,
        repository: repo,
      );
      addTearDown(vm.dispose);

      await vm.initialize(onNavigate: (_) {});
      await vm.dismissInitialPermissionPrompt();
      expect(await repo.hasRequestedInitialPermission(), isTrue);

      await vm.handleLogout();

      expect(await repo.hasRequestedInitialPermission(), isTrue);
      expect(local.cancelledAllCount, 1);
    });

    test('degrades safely when plugins throw MissingPluginException', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final prefs = await SharedPreferences.getInstance();
      final repo = NotificationsRepository(prefs: prefs);
      final local = _FakeNotificationGateway()
        ..throwOnInitialize = true
        ..throwOnAreEnabled = true
        ..throwOnRequestPermissions = true;
      final messaging = _FakePushMessagingClient()
        ..throwOnInitialize = true
        ..throwOnRequestPermission = true;
      addTearDown(messaging.close);
      final push = PushNotificationService(
        remoteClient: _FakePushRemoteClient(),
        localGateway: local,
        repository: repo,
        messagingClient: messaging,
      );
      final vm = NotificationsViewModel(
        gateway: local,
        repository: repo,
        pushService: push,
      );
      addTearDown(vm.dispose);

      await vm.initialize(onNavigate: (_) {});

      expect(vm.isInitialized, isTrue);
      expect(vm.permissionGranted, isNull);
      expect(vm.shouldShowInitialPermissionPrompt, isTrue);

      final granted = await vm.acceptInitialPermissionPrompt();
      expect(granted, isFalse);
      expect(vm.permissionGranted, isFalse);
      expect(vm.shouldShowInitialPermissionPrompt, isFalse);
      expect(await repo.hasRequestedInitialPermission(), isTrue);
    });
  });
}
