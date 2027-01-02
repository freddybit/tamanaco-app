import 'dart:async';

import 'package:dio/dio.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tamanaco_app/core/router/app_router.dart';
import 'package:tamanaco_app/features/notifications/data/repositories/notifications_repository.dart';
import 'package:tamanaco_app/features/notifications/data/services/local_notification_service.dart';
import 'package:tamanaco_app/features/notifications/data/services/push_notification_service.dart';
import 'package:tamanaco_app/features/notifications/domain/models/notification_models.dart';
import 'package:tamanaco_app/features/notifications/presentation/view_models/notifications_view_model.dart';

final class _FakePushRemoteClient implements PushDeviceRemoteClient {
  final List<({String token, String platform, String? deviceName})> registered =
      <({String token, String platform, String? deviceName})>[];
  final List<String> unregistered = <String>[];
  bool shouldThrow = false;

  @override
  Future<void> registerDevice({
    required String token,
    required String platform,
    String? deviceName,
  }) async {
    if (shouldThrow) throw Exception('network error');
    registered.add((token: token, platform: platform, deviceName: deviceName));
  }

  @override
  Future<void> unregisterDevice(String token) async {
    if (shouldThrow) throw Exception('network error');
    unregistered.add(token);
  }
}

final class _FakePushMessagingClient implements PushMessagingClient {
  bool firebaseReady = true;
  bool permissionGranted = true;
  bool foregroundConfigured = false;
  String? token = 'fcm-initial-token';
  RemoteMessage? initialMessage;
  int deleteTokenCalls = 0;

  final StreamController<String> tokenRefreshController =
      StreamController<String>.broadcast();
  final StreamController<RemoteMessage> onMessageController =
      StreamController<RemoteMessage>.broadcast();
  final StreamController<RemoteMessage> onOpenedAppController =
      StreamController<RemoteMessage>.broadcast();

  @override
  Future<bool> initializeFirebase() async => firebaseReady;

  @override
  Future<bool> requestPermission() async => permissionGranted;

  @override
  Future<void> configureForegroundPresentation() async {
    foregroundConfigured = true;
  }

  @override
  Future<String?> getToken() async => token;

  @override
  Future<void> deleteToken() async {
    deleteTokenCalls += 1;
    token = null;
  }

  @override
  Stream<String> get onTokenRefresh => tokenRefreshController.stream;

  @override
  Stream<RemoteMessage> get onMessage => onMessageController.stream;

  @override
  Stream<RemoteMessage> get onMessageOpenedApp => onOpenedAppController.stream;

  @override
  Future<RemoteMessage?> getInitialMessage() async => initialMessage;

  Future<void> close() async {
    await tokenRefreshController.close();
    await onMessageController.close();
    await onOpenedAppController.close();
  }
}

final class _ShownEntry {
  _ShownEntry({
    required this.id,
    required this.title,
    required this.body,
    required this.channel,
    this.payload,
  });

  final int id;
  final String title;
  final String body;
  final NotificationChannelSpec channel;
  final String? payload;
}

final class _FakeLocalGateway implements NotificationGateway {
  final List<_ShownEntry> shown = <_ShownEntry>[];
  int cancelledAllCount = 0;

  @override
  Future<void> initialize({
    required void Function(String? payload) onNotificationTap,
  }) async {}

  @override
  Future<String?> getLaunchPayload() async => null;

  @override
  Future<bool> requestPermissions() async => true;

  @override
  Future<bool?> areNotificationsEnabled() async => true;

  @override
  Future<void> showNow({
    required int id,
    required String title,
    required String body,
    required NotificationChannelSpec channel,
    String? payload,
  }) async {
    shown.add(
      _ShownEntry(
        id: id,
        title: title,
        body: body,
        channel: channel,
        payload: payload,
      ),
    );
  }

  @override
  Future<void> scheduleAt({
    required int id,
    required String title,
    required String body,
    required DateTime scheduledLocal,
    required NotificationChannelSpec channel,
    String? payload,
  }) async {}

  @override
  Future<void> cancel(int id) async {}

  @override
  Future<void> cancelAll() async {
    cancelledAllCount += 1;
  }
}

final class _RecordingAdapter implements HttpClientAdapter {
  RequestOptions? lastRequest;

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    lastRequest = options;
    return ResponseBody.fromString('{}', 200, headers: <String, List<String>>{
      Headers.contentTypeHeader: <String>['application/json'],
    });
  }
}

void main() {
  late NotificationsRepository repository;
  late _FakePushRemoteClient remoteClient;
  late _FakePushMessagingClient messagingClient;
  late _FakeLocalGateway localGateway;
  late PushNotificationService service;
  late List<NotificationPayload> navigated;

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    repository = NotificationsRepository();
    remoteClient = _FakePushRemoteClient();
    messagingClient = _FakePushMessagingClient();
    localGateway = _FakeLocalGateway();
    navigated = <NotificationPayload>[];
    service = PushNotificationService(
      remoteClient: remoteClient,
      localGateway: localGateway,
      repository: repository,
      messagingClient: messagingClient,
      platformOverride: 'ANDROID',
    );
  });

  tearDown(() async {
    await service.dispose();
    await messagingClient.close();
  });

  test('initialize fails gracefully when Firebase native config is missing',
      () async {
    messagingClient.firebaseReady = false;

    await service.initialize(onNavigate: navigated.add);
    await service.onUserAuthenticated();
    final granted = await service.requestPermissions();

    expect(service.isFirebaseReady, isFalse);
    expect(granted, isFalse);
    expect(remoteClient.registered, isEmpty);
    expect(navigated, isEmpty);
  });

  test('registers token only when authenticated and rotates on onTokenRefresh',
      () async {
    await service.initialize(onNavigate: navigated.add);
    expect(messagingClient.foregroundConfigured, isTrue);

    // Token refresh while signed out must NOT call backend.
    messagingClient.tokenRefreshController.add('fcm-anon-token');
    await Future<void>.delayed(Duration.zero);
    expect(remoteClient.registered, isEmpty);
    expect(await repository.loadLastPushToken(), 'fcm-anon-token');

    // Login registers current token from messaging client.
    await service.onUserAuthenticated();
    expect(remoteClient.registered.length, 1);
    expect(remoteClient.registered.first.token, 'fcm-initial-token');
    expect(remoteClient.registered.first.platform, 'ANDROID');

    // Subsequent refresh while signed in calls POST /notifications/devices.
    messagingClient.tokenRefreshController.add('fcm-rotated-token');
    await Future<void>.delayed(Duration.zero);
    expect(remoteClient.registered.length, 2);
    expect(remoteClient.registered.last.token, 'fcm-rotated-token');
    expect(await repository.loadLastPushToken(), 'fcm-rotated-token');
  });

  test('displays foreground messages via NotificationGateway with matching channel and payload',
      () async {
    await service.initialize(onNavigate: navigated.add);

    messagingClient.onMessageController.add(
      const RemoteMessage(
        messageId: 'msg-42',
        notification: RemoteNotification(
          title: 'Resultado por confirmar',
          body: 'Ana reportó 6-4, 6-2 · Open Tamanaco',
        ),
        data: <String, dynamic>{
          'channelId': 'tamanaco_match_results',
          'route': '/portal/pending-results',
          'matchesTab': 'results',
          'tourKey': '7',
          'matchKey': '42',
        },
      ),
    );
    await Future<void>.delayed(Duration.zero);

    expect(localGateway.shown.length, 1);
    final shown = localGateway.shown.first;
    expect(shown.id, inInclusiveRange(700000, 899999));
    expect(shown.channel.id, NotificationChannels.matchResults.id);
    expect(shown.title, 'Resultado por confirmar');
    final parsed = NotificationPayload.tryParse(shown.payload);
    expect(parsed?.route, AppRoutes.pendingResults);
    expect(parsed?.matchesTab, 'results');
    expect(parsed?.tourKey, 7);
    expect(parsed?.matchKey, 42);
  });

  test('forwards taps from getInitialMessage and onMessageOpenedApp to onNavigate',
      () async {
    messagingClient.initialMessage = const RemoteMessage(
      messageId: 'init-1',
      data: <String, dynamic>{
        'type': 'match_result_official',
        'tourKey': '15',
        'matchKey': '88',
      },
    );

    await service.initialize(onNavigate: navigated.add);
    expect(navigated.length, 1);
    expect(navigated.first.route, '/portal/tournaments/15');
    expect(navigated.first.tourKey, 15);
    expect(navigated.first.matchKey, 88);

    messagingClient.onOpenedAppController.add(
      const RemoteMessage(
        messageId: 'tap-2',
        data: <String, dynamic>{
          'route': '/portal/profile/account',
          'type': 'charge_registered',
        },
      ),
    );
    await Future<void>.delayed(Duration.zero);

    expect(navigated.length, 2);
    expect(navigated.last.route, AppRoutes.account);
  });

  test('parsePayloadFromData maps all domain events and ignores invalid payloads',
      () {
    expect(
      PushNotificationService.parsePayloadFromData(<String, dynamic>{
        'type': 'match_proposal_created',
        'tourKey': '9',
        'matchKey': '21',
      })?.matchesTab,
      'results',
    );
    expect(
      PushNotificationService.parsePayloadFromData(<String, dynamic>{
        'type': 'match_assigned',
        'tourKey': 9,
      })?.matchesTab,
      'toPlay',
    );
    expect(
      PushNotificationService.parsePayloadFromData(<String, dynamic>{
        'type': 'account_pending_regularization',
      })?.route,
      AppRoutes.account,
    );
    expect(
      PushNotificationService.parsePayloadFromData(<String, dynamic>{
        'type': 'payment_registered',
        'paymentKey': '101',
      })?.route,
      AppRoutes.account,
    );
    expect(
      NotificationPayload.fromRemoteData(<String, dynamic>{
        'type': 'payment_registered',
        'paymentKey': '101',
      })?.route,
      AppRoutes.account,
    );
    final payId1 = NotificationIds.fromRemoteMessage(null, <String, dynamic>{
      'type': 'payment_registered',
      'paymentKey': '101',
    });
    final payId2 = NotificationIds.fromRemoteMessage(null, <String, dynamic>{
      'type': 'payment_registered',
      'paymentKey': '102',
    });
    expect(payId1, inInclusiveRange(700000, 899999));
    expect(payId2, inInclusiveRange(700000, 899999));
    expect(payId1, isNot(equals(payId2)));
    expect(
      PushNotificationService.parsePayloadFromData(<String, dynamic>{
        'foo': 'bar',
      }),
      isNull,
    );
  });

  test('NotificationsViewModel.handleLogout unregisters token, deletes FCM token, and clears local alarms',
      () async {
    final vm = NotificationsViewModel(
      gateway: localGateway,
      repository: repository,
      pushService: service,
    );
    await vm.initialize(onNavigate: navigated.add);
    await vm.onUserAuthenticated();
    expect(service.currentToken, 'fcm-initial-token');

    await vm.handleLogout();

    expect(remoteClient.unregistered, <String>['fcm-initial-token']);
    expect(messagingClient.deleteTokenCalls, 1);
    expect(service.currentToken, isNull);
    expect(await repository.loadLastPushToken(), isNull);
    expect(localGateway.cancelledAllCount, 1);
  });

  test('DioPushDeviceRemoteClient posts device payload and URL-encodes delete token',
      () async {
    final adapter = _RecordingAdapter();
    final dio = Dio(BaseOptions(baseUrl: 'https://api.example.test'))
      ..httpClientAdapter = adapter;
    final client = DioPushDeviceRemoteClient(dio: dio);

    await client.registerDevice(
      token: 'abc:def/ghi',
      platform: 'IOS',
      deviceName: 'iPhone',
    );
    expect(adapter.lastRequest?.method, 'POST');
    expect(adapter.lastRequest?.path, '/notifications/devices');
    expect(adapter.lastRequest?.data, <String, Object?>{
      'token': 'abc:def/ghi',
      'platform': 'IOS',
      'deviceName': 'iPhone',
    });

    await client.unregisterDevice('abc:def/ghi');
    expect(adapter.lastRequest?.method, 'DELETE');
    expect(
      adapter.lastRequest?.path,
      '/notifications/devices/abc%3Adef%2Fghi',
    );
  });

  test('account channel is configured with highPriority for Android', () {
    expect(NotificationChannels.account.id, 'tamanaco_account');
    expect(NotificationChannels.account.highPriority, isTrue);
  });

  test('foreground charge_registered and account_pending_regularization resolve account channel and respect accountAlerts',
      () async {
    var prefs = const NotificationPreferences(
      matchReminders: false,
      accountAlerts: true,
    );
    final scopedService = PushNotificationService(
      remoteClient: remoteClient,
      localGateway: localGateway,
      repository: repository,
      messagingClient: messagingClient,
      preferencesReader: () => prefs,
      platformOverride: 'IOS',
    );
    addTearDown(scopedService.dispose);

    await scopedService.initialize(onNavigate: navigated.add);

    // Charge push WITHOUT channelId in data (e.g., iOS payload) must still
    // resolve to tamanaco_account and NOT be muted by matchReminders: false.
    messagingClient.onMessageController.add(
      const RemoteMessage(
        messageId: 'charge-msg-1',
        notification: RemoteNotification(
          title: 'Nuevo cargo registrado',
          body: 'Inscripción · Open Tamanaco · USD 50.00',
        ),
        data: <String, dynamic>{
          'type': 'charge_registered',
          'route': '/portal/profile/account',
          'chargeKey': '301',
        },
      ),
    );
    // Charge push WITH explicit channelId in data.
    messagingClient.onMessageController.add(
      const RemoteMessage(
        messageId: 'charge-msg-2',
        notification: RemoteNotification(
          title: 'Aviso de estado de cuenta',
          body: 'Tu cuenta presenta cargos pendientes por regularizar.',
        ),
        data: <String, dynamic>{
          'type': 'account_pending_regularization',
          'route': '/portal/profile/account',
          'channelId': 'tamanaco_account',
        },
      ),
    );
    await Future<void>.delayed(Duration.zero);

    expect(localGateway.shown.length, 2);
    expect(localGateway.shown[0].channel.id, NotificationChannels.account.id);
    expect(
      NotificationPayload.tryParse(localGateway.shown[0].payload)?.route,
      AppRoutes.account,
    );
    expect(localGateway.shown[1].channel.id, NotificationChannels.account.id);
    expect(
      NotificationPayload.tryParse(localGateway.shown[1].payload)?.route,
      AppRoutes.account,
    );

    // When accountAlerts is disabled, account push notifications are suppressed.
    prefs = const NotificationPreferences(
      matchReminders: true,
      accountAlerts: false,
    );
    messagingClient.onMessageController.add(
      const RemoteMessage(
        messageId: 'charge-msg-3',
        notification: RemoteNotification(
          title: 'Nuevo cargo registrado',
          body: 'Inscripción · Copa · USD 40.00',
        ),
        data: <String, dynamic>{
          'type': 'charge_registered',
          'chargeKey': '302',
        },
      ),
    );
    await Future<void>.delayed(Duration.zero);

    expect(localGateway.shown.length, 2);
  });

  test('charge_registered and account_pending_regularization taps navigate to AppRoutes.account and generate distinct IDs',
      () async {
    messagingClient.initialMessage = const RemoteMessage(
      messageId: 'init-charge-1',
      data: <String, dynamic>{
        'type': 'charge_registered',
        'chargeKey': '501',
      },
    );

    await service.initialize(onNavigate: navigated.add);
    expect(navigated.length, 1);
    expect(navigated.first.route, AppRoutes.account);

    messagingClient.onOpenedAppController.add(
      const RemoteMessage(
        messageId: 'open-reg-1',
        data: <String, dynamic>{
          'type': 'account_pending_regularization',
        },
      ),
    );
    await Future<void>.delayed(Duration.zero);

    expect(navigated.length, 2);
    expect(navigated.last.route, AppRoutes.account);

    final id1 = NotificationIds.fromRemoteMessage(null, <String, dynamic>{
      'type': 'charge_registered',
      'chargeKey': '501',
    });
    final id2 = NotificationIds.fromRemoteMessage(null, <String, dynamic>{
      'type': 'charge_registered',
      'chargeKey': '502',
    });
    expect(id1, inInclusiveRange(700000, 899999));
    expect(id2, inInclusiveRange(700000, 899999));
    expect(id1, isNot(equals(id2)));
  });
}
