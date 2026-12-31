import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tamanaco_app/app.dart';
import 'package:tamanaco_app/core/theme/app_theme.dart';
import 'package:tamanaco_app/core/theme/theme_controller.dart';
import 'package:tamanaco_app/features/notifications/data/repositories/notifications_repository.dart';
import 'package:tamanaco_app/features/notifications/data/services/local_notification_service.dart';
import 'package:tamanaco_app/features/notifications/data/services/push_notification_service.dart';
import 'package:tamanaco_app/features/notifications/domain/models/notification_models.dart';
import 'package:tamanaco_app/features/notifications/presentation/view_models/notifications_view_model.dart';

final class _FakeNotificationGateway implements NotificationGateway {
  bool? enabledResult = false;
  bool permissionsResult = true;
  int requestPermissionsCalls = 0;

  @override
  Future<bool?> areNotificationsEnabled() async => enabledResult;

  @override
  Future<void> cancel(int id) async {}

  @override
  Future<void> cancelAll() async {}

  @override
  Future<String?> getLaunchPayload() async => null;

  @override
  Future<void> initialize({
    required void Function(String? payload) onNotificationTap,
  }) async {}

  @override
  Future<bool> requestPermissions() async {
    requestPermissionsCalls += 1;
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
  }) async {}

  @override
  Future<void> showNow({
    required int id,
    required String title,
    required String body,
    required NotificationChannelSpec channel,
    String? payload,
  }) async {}
}

final class _FakePushRemoteClient implements PushDeviceRemoteClient {
  final List<String> registeredTokens = <String>[];

  @override
  Future<void> registerDevice({
    required String token,
    required String platform,
    String? deviceName,
  }) async {
    registeredTokens.add(token);
  }

  @override
  Future<void> unregisterDevice(String token) async {}
}

final class _FakePushMessagingClient implements PushMessagingClient {
  bool permissionResult = true;
  int requestPermissionCalls = 0;

  final StreamController<String> _tokenRefresh =
      StreamController<String>.broadcast();
  final StreamController<RemoteMessage> _onMessage =
      StreamController<RemoteMessage>.broadcast();
  final StreamController<RemoteMessage> _onOpenedApp =
      StreamController<RemoteMessage>.broadcast();

  @override
  Future<bool> initializeFirebase() async => true;

  @override
  Future<bool> requestPermission() async {
    requestPermissionCalls += 1;
    return permissionResult;
  }

  @override
  Future<void> configureForegroundPresentation() async {}

  @override
  Future<String?> getToken() async => 'fcm-widget-token';

  @override
  Future<void> deleteToken() async {}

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

void _configureSmallPhone(WidgetTester tester) {
  tester.view.physicalSize = const Size(360, 800);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

void main() {
  const expectedTitle = 'Activar notificaciones';
  const expectedBody =
      'Recibe avisos de nuevos partidos asignados, cambios de horario, resultados por confirmar y torneos.';

  Future<
      ({
        NotificationsViewModel vm,
        NotificationsRepository repo,
        _FakeNotificationGateway gateway,
        _FakePushMessagingClient messaging,
        PushNotificationService pushService,
      })> buildHarness({
    bool? enabledResult = false,
    bool permissionsResult = true,
    bool pushPermissionResult = true,
    Map<String, Object> initialPrefs = const <String, Object>{},
  }) async {
    SharedPreferences.setMockInitialValues(initialPrefs);
    final prefs = await SharedPreferences.getInstance();
    final repo = NotificationsRepository(prefs: prefs);
    final gateway = _FakeNotificationGateway()
      ..enabledResult = enabledResult
      ..permissionsResult = permissionsResult;
    final messaging = _FakePushMessagingClient()
      ..permissionResult = pushPermissionResult;
    final pushService = PushNotificationService(
      remoteClient: _FakePushRemoteClient(),
      localGateway: gateway,
      repository: repo,
      messagingClient: messaging,
      platformOverride: 'ANDROID',
    );
    final vm = NotificationsViewModel(
      gateway: gateway,
      repository: repo,
      pushService: pushService,
    );
    addTearDown(() async {
      vm.dispose();
      await messaging.close();
    });
    return (
      vm: vm,
      repo: repo,
      gateway: gateway,
      messaging: messaging,
      pushService: pushService,
    );
  }

  for (final themeMode in <ThemeMode>[ThemeMode.light, ThemeMode.dark]) {
    testWidgets(
      'first launch shows pre-dialog without overflow and >=44px tap targets in $themeMode',
      (tester) async {
        _configureSmallPhone(tester);
        final harness = await buildHarness(
          initialPrefs: <String, Object>{
            ThemeController.storageKey:
                themeMode == ThemeMode.dark ? 'dark' : 'light',
          },
        );
        final themeController = ThemeController();
        await themeController.load();

        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider<ThemeController>.value(
                value: themeController,
              ),
              ChangeNotifierProvider<NotificationsViewModel>.value(
                value: harness.vm,
              ),
            ],
            child: const TamanacoApp(),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text(expectedTitle), findsOneWidget);
        expect(find.text(expectedBody), findsOneWidget);
        expect(find.text('Ahora no'), findsOneWidget);
        expect(find.text('Activar'), findsOneWidget);
        expect(harness.gateway.requestPermissionsCalls, 0);
        expect(harness.messaging.requestPermissionCalls, 0);

        final declineSize = tester.getSize(
          find.widgetWithText(OutlinedButton, 'Ahora no'),
        );
        final acceptSize = tester.getSize(
          find.widgetWithText(ElevatedButton, 'Activar'),
        );
        expect(declineSize.width, greaterThanOrEqualTo(AppTheme.minTapTarget));
        expect(declineSize.height, greaterThanOrEqualTo(AppTheme.minTapTarget));
        expect(acceptSize.width, greaterThanOrEqualTo(AppTheme.minTapTarget));
        expect(acceptSize.height, greaterThanOrEqualTo(AppTheme.minTapTarget));
        expect(tester.takeException(), isNull);

        await tester.tap(find.text('Activar'));
        await tester.pumpAndSettle();

        expect(find.text(expectedTitle), findsNothing);
        expect(await harness.repo.hasRequestedInitialPermission(), isTrue);
        expect(harness.gateway.requestPermissionsCalls, 1);
        expect(harness.messaging.requestPermissionCalls, 1);
        expect(harness.vm.permissionGranted, isTrue);
        expect(harness.vm.shouldShowInitialPermissionPrompt, isFalse);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('tapping Ahora no persists flag without requesting OS permissions',
      (tester) async {
    _configureSmallPhone(tester);
    final harness = await buildHarness();

    await tester.pumpWidget(
      ChangeNotifierProvider<NotificationsViewModel>.value(
        value: harness.vm,
        child: const TamanacoApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text(expectedTitle), findsOneWidget);

    await tester.tap(find.text('Ahora no'));
    await tester.pumpAndSettle();

    expect(find.text(expectedTitle), findsNothing);
    expect(await harness.repo.hasRequestedInitialPermission(), isTrue);
    expect(harness.gateway.requestPermissionsCalls, 0);
    expect(harness.messaging.requestPermissionCalls, 0);
    expect(harness.vm.shouldShowInitialPermissionPrompt, isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('dismissing barrier persists flag without requesting permissions',
      (tester) async {
    _configureSmallPhone(tester);
    final harness = await buildHarness();

    await tester.pumpWidget(
      ChangeNotifierProvider<NotificationsViewModel>.value(
        value: harness.vm,
        child: const TamanacoApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text(expectedTitle), findsOneWidget);

    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();

    expect(find.text(expectedTitle), findsNothing);
    expect(await harness.repo.hasRequestedInitialPermission(), isTrue);
    expect(harness.gateway.requestPermissionsCalls, 0);
    expect(harness.messaging.requestPermissionCalls, 0);
    expect(harness.vm.shouldShowInitialPermissionPrompt, isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('does not show pre-dialog when flag was already requested',
      (tester) async {
    _configureSmallPhone(tester);
    final harness = await buildHarness(
      enabledResult: false,
      initialPrefs: <String, Object>{
        'tamanaco_notif_initial_permission_requested': true,
      },
    );

    await tester.pumpWidget(
      ChangeNotifierProvider<NotificationsViewModel>.value(
        value: harness.vm,
        child: const TamanacoApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text(expectedTitle), findsNothing);
    expect(harness.gateway.requestPermissionsCalls, 0);
    expect(harness.messaging.requestPermissionCalls, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('does not show pre-dialog when permission is already granted',
      (tester) async {
    _configureSmallPhone(tester);
    final harness = await buildHarness(enabledResult: true);

    await tester.pumpWidget(
      ChangeNotifierProvider<NotificationsViewModel>.value(
        value: harness.vm,
        child: const TamanacoApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text(expectedTitle), findsNothing);
    expect(await harness.repo.hasRequestedInitialPermission(), isTrue);
    expect(harness.gateway.requestPermissionsCalls, 0);
    expect(harness.messaging.requestPermissionCalls, 0);
    expect(tester.takeException(), isNull);
  });
}
