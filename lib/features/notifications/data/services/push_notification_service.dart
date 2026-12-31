import 'dart:async';

import 'package:dio/dio.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../domain/models/notification_models.dart';
import '../repositories/notifications_repository.dart';
import 'local_notification_service.dart';

/// Background isolate handler required by `firebase_messaging`.
/// Must remain a top-level function annotated with `@pragma('vm:entry-point')`.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  try {
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp();
    }
  } catch (e) {
    debugPrint('FCM background init skipped: $e');
  }
}

/// REST contract for registering and unregistering the device push token
/// against `POST /notifications/devices` and `DELETE /notifications/devices/:token`.
abstract class PushDeviceRemoteClient {
  Future<void> registerDevice({
    required String token,
    required String platform,
    String? deviceName,
  });

  Future<void> unregisterDevice(String token);
}

class DioPushDeviceRemoteClient implements PushDeviceRemoteClient {
  DioPushDeviceRemoteClient({required this._dio});

  final Dio _dio;

  @override
  Future<void> registerDevice({
    required String token,
    required String platform,
    String? deviceName,
  }) async {
    await _dio.post<void>(
      '/notifications/devices',
      data: <String, Object?>{
        'token': token,
        'platform': platform,
        if (deviceName != null && deviceName.trim().isNotEmpty)
          'deviceName': deviceName.trim(),
      },
    );
  }

  @override
  Future<void> unregisterDevice(String token) async {
    final encoded = Uri.encodeComponent(token);
    await _dio.delete<void>('/notifications/devices/$encoded');
  }
}

/// Abstraction over Firebase Core / Messaging so unit tests and environments
/// without native Firebase config files run without crashes.
abstract class PushMessagingClient {
  Future<bool> initializeFirebase();
  Future<bool> requestPermission();
  Future<void> configureForegroundPresentation();
  Future<String?> getToken();
  Future<void> deleteToken();
  Stream<String> get onTokenRefresh;
  Stream<RemoteMessage> get onMessage;
  Stream<RemoteMessage> get onMessageOpenedApp;
  Future<RemoteMessage?> getInitialMessage();
}

class FirebasePushMessagingClient implements PushMessagingClient {
  FirebasePushMessagingClient();

  bool _ready = false;

  FirebaseMessaging? get _messaging =>
      _ready ? FirebaseMessaging.instance : null;

  @override
  Future<bool> initializeFirebase() async {
    if (_ready) return true;
    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp();
      }
      FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
      _ready = true;
      return true;
    } catch (e) {
      debugPrint(
        'Firebase push deshabilitado (falta config nativa o no soportado): $e',
      );
      _ready = false;
      return false;
    }
  }

  @override
  Future<bool> requestPermission() async {
    final messaging = _messaging;
    if (messaging == null) return false;
    try {
      final settings = await messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );
      return settings.authorizationStatus == AuthorizationStatus.authorized ||
          settings.authorizationStatus == AuthorizationStatus.provisional;
    } catch (e) {
      debugPrint('FCM requestPermission error: $e');
      return false;
    }
  }

  @override
  Future<void> configureForegroundPresentation() async {
    final messaging = _messaging;
    if (messaging == null) return;
    try {
      await messaging.setForegroundNotificationPresentationOptions(
        alert: false,
        badge: true,
        sound: false,
      );
    } catch (e) {
      debugPrint('FCM setForegroundNotificationPresentationOptions error: $e');
    }
  }

  @override
  Future<String?> getToken() async {
    final messaging = _messaging;
    if (messaging == null) return null;
    try {
      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
        // Ensure APNs registration has started on iOS before requesting FCM token.
        await messaging.getAPNSToken();
      }
      return await messaging.getToken();
    } catch (e) {
      debugPrint('FCM getToken error: $e');
      return null;
    }
  }

  @override
  Future<void> deleteToken() async {
    final messaging = _messaging;
    if (messaging == null) return;
    try {
      await messaging.deleteToken();
    } catch (e) {
      debugPrint('FCM deleteToken error: $e');
    }
  }

  @override
  Stream<String> get onTokenRefresh {
    final messaging = _messaging;
    if (messaging == null) return const Stream<String>.empty();
    try {
      return messaging.onTokenRefresh;
    } catch (_) {
      return const Stream<String>.empty();
    }
  }

  @override
  Stream<RemoteMessage> get onMessage =>
      _ready ? FirebaseMessaging.onMessage : const Stream<RemoteMessage>.empty();

  @override
  Stream<RemoteMessage> get onMessageOpenedApp => _ready
      ? FirebaseMessaging.onMessageOpenedApp
      : const Stream<RemoteMessage>.empty();

  @override
  Future<RemoteMessage?> getInitialMessage() async {
    final messaging = _messaging;
    if (messaging == null) return null;
    try {
      return await messaging.getInitialMessage();
    } catch (e) {
      debugPrint('FCM getInitialMessage error: $e');
      return null;
    }
  }
}

/// Coordinates FCM initialization, token registration/rotation, foreground
/// rendering via [NotificationGateway], deep-link taps, and logout cleanup.
class PushNotificationService {
  PushNotificationService({
    required this._remoteClient,
    required this._localGateway,
    required this._repository,
    PushMessagingClient? messagingClient,
    this._preferencesReader,
    this._platformOverride,
  }) : _messagingClient = messagingClient ?? FirebasePushMessagingClient();

  final PushDeviceRemoteClient _remoteClient;
  final NotificationGateway _localGateway;
  final NotificationsRepository _repository;
  final PushMessagingClient _messagingClient;
  final NotificationPreferences Function()? _preferencesReader;
  final String? _platformOverride;

  bool _initialized = false;
  bool _firebaseReady = false;
  bool _isAuthenticated = false;
  String? _currentToken;

  StreamSubscription<String>? _tokenRefreshSub;
  StreamSubscription<RemoteMessage>? _onMessageSub;
  StreamSubscription<RemoteMessage>? _onOpenedAppSub;

  bool get isFirebaseReady => _firebaseReady;
  String? get currentToken => _currentToken;

  static NotificationPayload? parsePayload(RemoteMessage message) =>
      parsePayloadFromData(message.data);

  static NotificationPayload? parsePayloadFromData(Map<String, dynamic> data) =>
      NotificationPayload.fromRemoteData(data);

  String _resolvePlatform() {
    if (_platformOverride != null && _platformOverride.isNotEmpty) {
      return _platformOverride.toUpperCase();
    }
    if (kIsWeb) return 'WEB';
    return switch (defaultTargetPlatform) {
      TargetPlatform.iOS => 'IOS',
      TargetPlatform.android => 'ANDROID',
      _ => 'WEB',
    };
  }

  Future<void> initialize({
    required void Function(NotificationPayload payload) onNavigate,
  }) async {
    if (_initialized) return;
    _initialized = true;

    try {
      _firebaseReady = await _messagingClient.initializeFirebase();
    } on MissingPluginException {
      _firebaseReady = false;
      return;
    } catch (e) {
      debugPrint('FCM initializeFirebase error: $e');
      _firebaseReady = false;
      return;
    }
    if (!_firebaseReady) return;

    try {
      await _messagingClient.configureForegroundPresentation();
    } on MissingPluginException {
      // Ignored on platforms without native Firebase Messaging plugins.
    } catch (e) {
      debugPrint('FCM configureForegroundPresentation error: $e');
    }

    _onMessageSub = _messagingClient.onMessage.listen(
      _handleForegroundMessage,
      onError: (Object e) => debugPrint('FCM onMessage error: $e'),
    );

    _onOpenedAppSub = _messagingClient.onMessageOpenedApp.listen(
      (message) {
        final payload = parsePayload(message);
        if (payload != null) {
          onNavigate(payload);
        }
      },
      onError: (Object e) => debugPrint('FCM onMessageOpenedApp error: $e'),
    );

    _tokenRefreshSub = _messagingClient.onTokenRefresh.listen(
      (nextToken) {
        unawaited(_handleTokenRefresh(nextToken));
      },
      onError: (Object e) => debugPrint('FCM onTokenRefresh error: $e'),
    );

    RemoteMessage? initialMessage;
    try {
      initialMessage = await _messagingClient.getInitialMessage();
    } on MissingPluginException {
      initialMessage = null;
    } catch (e) {
      debugPrint('FCM getInitialMessage error: $e');
      initialMessage = null;
    }
    if (initialMessage != null) {
      final payload = parsePayload(initialMessage);
      if (payload != null) {
        onNavigate(payload);
      }
    }

    if (_isAuthenticated) {
      await _syncCurrentToken();
    }
  }

  Future<bool> requestPermissions() async {
    if (!_firebaseReady) return false;
    try {
      return await _messagingClient.requestPermission();
    } on MissingPluginException {
      return false;
    } catch (e) {
      debugPrint('FCM requestPermission error: $e');
      return false;
    }
  }

  Future<void> onUserAuthenticated() async {
    _isAuthenticated = true;
    if (!_firebaseReady) return;
    await _syncCurrentToken();
  }

  Future<void> handleLogout() async {
    _isAuthenticated = false;
    String? tokenToUnregister =
        _currentToken ?? await _repository.loadLastPushToken();
    if ((tokenToUnregister == null || tokenToUnregister.isEmpty) &&
        _firebaseReady) {
      tokenToUnregister = await _messagingClient.getToken();
    }

    if (tokenToUnregister != null && tokenToUnregister.trim().isNotEmpty) {
      try {
        await _remoteClient.unregisterDevice(tokenToUnregister.trim());
      } catch (e) {
        debugPrint('FCM unregisterDevice error: $e');
      }
    }

    if (_firebaseReady) {
      try {
        await _messagingClient.deleteToken();
      } catch (e) {
        debugPrint('FCM deleteToken error: $e');
      }
    }

    _currentToken = null;
    await _repository.clearLastPushToken();
  }

  Future<void> _handleTokenRefresh(String nextToken) async {
    final trimmed = nextToken.trim();
    if (trimmed.isEmpty) return;
    _currentToken = trimmed;
    await _repository.saveLastPushToken(trimmed);
    if (_isAuthenticated) {
      await _registerTokenSafely(trimmed);
    }
  }

  Future<void> _syncCurrentToken() async {
    final token = await _messagingClient.getToken();
    if (token == null || token.trim().isEmpty) return;
    final trimmed = token.trim();
    _currentToken = trimmed;
    await _repository.saveLastPushToken(trimmed);
    await _registerTokenSafely(trimmed);
  }

  Future<void> _registerTokenSafely(String token) async {
    try {
      await _remoteClient.registerDevice(
        token: token,
        platform: _resolvePlatform(),
      );
    } catch (e) {
      debugPrint('FCM registerDevice error: $e');
    }
  }

  bool _isChannelEnabled(NotificationChannelSpec channel) {
    final prefs = _preferencesReader?.call();
    if (prefs == null) return true;
    if (channel.id == NotificationChannels.matchResults.id) {
      return prefs.matchResults;
    }
    if (channel.id == NotificationChannels.matchReminders.id) {
      return prefs.matchReminders;
    }
    if (channel.id == NotificationChannels.account.id) {
      return prefs.accountAlerts;
    }
    if (channel.id == NotificationChannels.tournaments.id) {
      return prefs.tournamentStart;
    }
    return true;
  }

  Future<void> _handleForegroundMessage(RemoteMessage message) async {
    final data = message.data;
    final rawChannelId = data['channelId']?.toString() ??
        message.notification?.android?.channelId;
    final channel = NotificationChannels.byId(rawChannelId);
    if (!_isChannelEnabled(channel)) return;

    final title = message.notification?.title ??
        data['title']?.toString() ??
        'Tamanaco Tennis';
    final body = message.notification?.body ?? data['body']?.toString() ?? '';
    if (body.trim().isEmpty && message.notification == null) return;

    final payload = parsePayload(message);
    await _localGateway.showNow(
      id: NotificationIds.fromRemoteMessage(message.messageId, data),
      title: title,
      body: body,
      channel: channel,
      payload: payload?.toJsonString(),
    );
  }

  Future<void> dispose() async {
    await _tokenRefreshSub?.cancel();
    await _onMessageSub?.cancel();
    await _onOpenedAppSub?.cancel();
    _tokenRefreshSub = null;
    _onMessageSub = null;
    _onOpenedAppSub = null;
  }
}
