import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tamanaco_app/core/router/app_router.dart';
import 'package:tamanaco_app/features/finances/domain/models/player_account.dart';
import 'package:tamanaco_app/features/matches/domain/models/pending_results.dart';
import 'package:tamanaco_app/features/notifications/data/repositories/notifications_repository.dart';
import 'package:tamanaco_app/features/notifications/data/services/local_notification_service.dart';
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
  bool permissionsResult = true;
  bool? enabledResult = true;
  String? launchPayload;
  void Function(String? payload)? tapHandler;

  @override
  Future<bool?> areNotificationsEnabled() async => enabledResult;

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
    tapHandler = onNotificationTap;
  }

  @override
  Future<bool> requestPermissions() async => permissionsResult;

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
    payments: const <AccountPaymentItem>[],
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
    expect(viewModel.scheduledRemindersCount, 2);

    await viewModel.handleLogout();

    expect(gateway.cancelledAllCount, 1);
    expect(viewModel.scheduledRemindersCount, 0);
    expect(await repository.hasMatchesBaseline(), isFalse);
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
}
