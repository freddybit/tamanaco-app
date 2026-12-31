import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../../../../core/theme/app_theme.dart';
import '../../domain/models/notification_models.dart';

/// Abstraction over the native notification plugin so ViewModels remain
/// decoupled from platform channels and cleanly testable with a fake gateway.
abstract class NotificationGateway {
  Future<void> initialize({
    required void Function(String? payload) onNotificationTap,
  });

  Future<String?> getLaunchPayload();

  Future<bool> requestPermissions();

  Future<bool?> areNotificationsEnabled();

  Future<void> showNow({
    required int id,
    required String title,
    required String body,
    required NotificationChannelSpec channel,
    String? payload,
  });

  Future<void> scheduleAt({
    required int id,
    required String title,
    required String body,
    required DateTime scheduledLocal,
    required NotificationChannelSpec channel,
    String? payload,
  });

  Future<void> cancel(int id);

  Future<void> cancelAll();
}

/// Real implementation backed by `flutter_local_notifications` v23 and `timezone`.
class FlutterLocalNotificationGateway implements NotificationGateway {
  FlutterLocalNotificationGateway({FlutterLocalNotificationsPlugin? plugin})
      : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;
  bool _timezonesInitialized = false;
  bool _initialized = false;

  void _ensureTimezones() {
    if (_timezonesInitialized) return;
    try {
      tzdata.initializeTimeZones();
      final offset = DateTime.now().timeZoneOffset;
      if (offset == const Duration(hours: -4) &&
          tz.timeZoneDatabase.locations.containsKey('America/Caracas')) {
        tz.setLocalLocation(tz.getLocation('America/Caracas'));
      } else {
        final nowMs = DateTime.now().millisecondsSinceEpoch;
        tz.Location? matched;
        for (final loc in tz.timeZoneDatabase.locations.values) {
          if (loc.timeZone(nowMs).offset == offset.inMilliseconds) {
            matched = loc;
            break;
          }
        }
        tz.setLocalLocation(matched ?? tz.UTC);
      }
    } catch (_) {
      // Fallback safely if timezone lookup fails on an exotic target.
      tz.setLocalLocation(tz.UTC);
    }
    _timezonesInitialized = true;
  }

  @override
  Future<void> initialize({
    required void Function(String? payload) onNotificationTap,
  }) async {
    if (_initialized) return;
    _ensureTimezones();
    try {
      const settings = InitializationSettings(
        android: AndroidInitializationSettings('@drawable/ic_stat_tamanaco'),
        iOS: DarwinInitializationSettings(
          // Request politely from Preferences or first opt-in, not on splash.
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      );

      await _plugin.initialize(
        settings: settings,
        onDidReceiveNotificationResponse: (response) {
          onNotificationTap(response.payload);
        },
      );

      final android = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      if (android != null) {
        for (final spec in NotificationChannels.all) {
          await android.createNotificationChannel(
            AndroidNotificationChannel(
              spec.id,
              spec.name,
              description: spec.description,
              importance:
                  spec.highPriority ? Importance.high : Importance.defaultImportance,
            ),
          );
        }
      }
      _initialized = true;
    } on MissingPluginException {
      // Ignored on unsupported platforms / headless test runs.
    } catch (e) {
      debugPrint('NotificationGateway initialize error: $e');
    }
  }

  @override
  Future<String?> getLaunchPayload() async {
    try {
      final details = await _plugin.getNotificationAppLaunchDetails();
      if (details?.didNotificationLaunchApp ?? false) {
        return details?.notificationResponse?.payload;
      }
      return null;
    } on MissingPluginException {
      return null;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<bool> requestPermissions() async {
    try {
      final android = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      if (android != null) {
        return await android.requestNotificationsPermission() ?? false;
      }

      final ios = _plugin.resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin>();
      if (ios != null) {
        return await ios.requestPermissions(
              alert: true,
              badge: true,
              sound: true,
            ) ??
            false;
      }
      return true;
    } on MissingPluginException {
      return false;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool?> areNotificationsEnabled() async {
    try {
      final android = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      if (android != null) {
        return await android.areNotificationsEnabled();
      }

      final ios = _plugin.resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin>();
      if (ios != null) {
        final opts = await ios.checkPermissions();
        return opts?.isEnabled;
      }
      return null;
    } on MissingPluginException {
      return null;
    } catch (_) {
      return null;
    }
  }

  NotificationDetails _detailsFor(NotificationChannelSpec spec) {
    return NotificationDetails(
      android: AndroidNotificationDetails(
        spec.id,
        spec.name,
        channelDescription: spec.description,
        importance:
            spec.highPriority ? Importance.high : Importance.defaultImportance,
        priority: spec.highPriority ? Priority.high : Priority.defaultPriority,
        icon: '@drawable/ic_stat_tamanaco',
        largeIcon: const DrawableResourceAndroidBitmap('tamanaco_notif_logo'),
        color: AppTheme.brandPrimary,
      ),
      iOS: const DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
      ),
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
    try {
      await _plugin.show(
        id: id,
        title: title,
        body: body,
        notificationDetails: _detailsFor(channel),
        payload: payload,
      );
    } on MissingPluginException {
      // Ignore in unsupported environments.
    } catch (e) {
      debugPrint('NotificationGateway showNow error: $e');
    }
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
    _ensureTimezones();
    try {
      final target = tz.TZDateTime.from(scheduledLocal, tz.local);
      if (target.isBefore(tz.TZDateTime.now(tz.local))) {
        return;
      }
      await _plugin.zonedSchedule(
        id: id,
        title: title,
        body: body,
        scheduledDate: target,
        notificationDetails: _detailsFor(channel),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        payload: payload,
      );
    } on MissingPluginException {
      // Ignore in unsupported environments.
    } catch (e) {
      debugPrint('NotificationGateway scheduleAt error: $e');
    }
  }

  @override
  Future<void> cancel(int id) async {
    try {
      await _plugin.cancel(id: id);
    } on MissingPluginException {
      // Ignore in unsupported environments.
    } catch (e) {
      debugPrint('NotificationGateway cancel error: $e');
    }
  }

  @override
  Future<void> cancelAll() async {
    try {
      await _plugin.cancelAll();
    } on MissingPluginException {
      // Ignore in unsupported environments.
    } catch (e) {
      debugPrint('NotificationGateway cancelAll error: $e');
    }
  }
}
