import 'dart:convert';

import '../../../../core/network/json_parsers.dart';

/// Metadata for an Android notification channel (ignored on iOS where alerts
/// are grouped by the app bundle).
final class NotificationChannelSpec {
  const NotificationChannelSpec({
    required this.id,
    required this.name,
    required this.description,
    this.highPriority = true,
  });

  final String id;
  final String name;
  final String description;
  final bool highPriority;
}

/// Separate channels allow players on Android to mute/customize each category
/// individually in system settings.
final class NotificationChannels {
  const NotificationChannels._();

  static const NotificationChannelSpec matchReminders = NotificationChannelSpec(
    id: 'tamanaco_match_reminders',
    name: 'Recordatorios de partidos',
    description: 'Avisos antes de tus próximos partidos y nuevos cruces.',
  );

  static const NotificationChannelSpec matchResults = NotificationChannelSpec(
    id: 'tamanaco_match_results',
    name: 'Resultados y disputas',
    description: 'Propuestas pendientes por confirmar y resultados disputados.',
  );

  static const NotificationChannelSpec tournaments = NotificationChannelSpec(
    id: 'tamanaco_tournaments',
    name: 'Torneos',
    description: 'Inicio de los torneos en los que estás inscrito.',
    highPriority: false,
  );

  static const NotificationChannelSpec account = NotificationChannelSpec(
    id: 'tamanaco_account',
    name: 'Estado de cuenta',
    description:
        'Nuevos cargos pendientes, pagos registrados y alertas de solvencia.',
    highPriority: true,
  );

  static const List<NotificationChannelSpec> all = <NotificationChannelSpec>[
    matchReminders,
    matchResults,
    tournaments,
    account,
  ];

  static NotificationChannelSpec byId(String? id) {
    if (id == null || id.trim().isEmpty) return matchReminders;
    for (final spec in all) {
      if (spec.id == id.trim()) return spec;
    }
    return matchReminders;
  }

  static NotificationChannelSpec resolveForRemoteData(
    Map<String, dynamic> data, {
    String? androidChannelId,
  }) {
    final dataChannelId = data['channelId']?.toString().trim();
    if (dataChannelId != null && dataChannelId.isNotEmpty) {
      for (final spec in all) {
        if (spec.id == dataChannelId) return spec;
      }
    }

    final trimmedAndroidId = androidChannelId?.trim();
    if (trimmedAndroidId != null && trimmedAndroidId.isNotEmpty) {
      for (final spec in all) {
        if (spec.id == trimmedAndroidId) return spec;
      }
    }

    final type = data['type']?.toString().trim();
    if (type == 'charge_registered' ||
        type == 'payment_registered' ||
        type == 'account_pending_regularization') {
      return account;
    }
    if (type == 'match_disputed' ||
        (type != null &&
            (type.startsWith('match_proposal') ||
                type.startsWith('match_result')))) {
      return matchResults;
    }
    if (type != null && type.startsWith('tournament_')) {
      return tournaments;
    }
    return matchReminders;
  }
}

/// User-controlled notification settings persisted locally on the device.
final class NotificationPreferences {
  const NotificationPreferences({
    this.matchReminders = true,
    this.matchReminder24h = true,
    this.matchReminderMinutesBefore = 60,
    this.matchResults = true,
    this.tournamentStart = true,
    this.accountAlerts = true,
  });

  static const List<int> allowedLeadMinutes = <int>[30, 60, 120];

  final bool matchReminders;
  final bool matchReminder24h;
  final int matchReminderMinutesBefore;
  final bool matchResults;
  final bool tournamentStart;
  final bool accountAlerts;

  bool get anyEnabled =>
      matchReminders || matchResults || tournamentStart || accountAlerts;

  NotificationPreferences copyWith({
    bool? matchReminders,
    bool? matchReminder24h,
    int? matchReminderMinutesBefore,
    bool? matchResults,
    bool? tournamentStart,
    bool? accountAlerts,
  }) {
    final rawLead =
        matchReminderMinutesBefore ?? this.matchReminderMinutesBefore;
    return NotificationPreferences(
      matchReminders: matchReminders ?? this.matchReminders,
      matchReminder24h: matchReminder24h ?? this.matchReminder24h,
      matchReminderMinutesBefore:
          allowedLeadMinutes.contains(rawLead) ? rawLead : 60,
      matchResults: matchResults ?? this.matchResults,
      tournamentStart: tournamentStart ?? this.tournamentStart,
      accountAlerts: accountAlerts ?? this.accountAlerts,
    );
  }

  factory NotificationPreferences.fromJson(Map<String, Object?> json) {
    final rawLead = jsonInt(json['matchReminderMinutesBefore'], 60);
    return NotificationPreferences(
      matchReminders: json['matchReminders'] is bool
          ? json['matchReminders'] as bool
          : true,
      matchReminder24h: json['matchReminder24h'] is bool
          ? json['matchReminder24h'] as bool
          : true,
      matchReminderMinutesBefore:
          allowedLeadMinutes.contains(rawLead) ? rawLead : 60,
      matchResults:
          json['matchResults'] is bool ? json['matchResults'] as bool : true,
      tournamentStart: json['tournamentStart'] is bool
          ? json['tournamentStart'] as bool
          : true,
      accountAlerts:
          json['accountAlerts'] is bool ? json['accountAlerts'] as bool : true,
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'matchReminders': matchReminders,
        'matchReminder24h': matchReminder24h,
        'matchReminderMinutesBefore': matchReminderMinutesBefore,
        'matchResults': matchResults,
        'tournamentStart': tournamentStart,
        'accountAlerts': accountAlerts,
      };
}

/// Typed deep-link payload serialized inside every local/push notification so
/// taps navigate directly to the corresponding screen (and tab).
final class NotificationPayload {
  const NotificationPayload({
    required this.route,
    this.matchesTab,
    this.tourKey,
    this.matchKey,
  });

  final String route;
  final String? matchesTab;
  final int? tourKey;
  final int? matchKey;

  String toJsonString() => jsonEncode(<String, Object?>{
        'route': route,
        if (matchesTab != null) 'matchesTab': matchesTab,
        if (tourKey != null) 'tourKey': tourKey,
        if (matchKey != null) 'matchKey': matchKey,
      });

  static NotificationPayload? tryParse(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, Object?>) return null;
      final route = jsonString(decoded['route']);
      if (route.isEmpty) return null;
      return NotificationPayload(
        route: route,
        matchesTab: jsonNullableString(decoded['matchesTab']),
        tourKey: jsonNullableInt(decoded['tourKey']),
        matchKey: jsonNullableInt(decoded['matchKey']),
      );
    } on FormatException {
      return null;
    }
  }

  static NotificationPayload? fromRemoteData(Map<String, dynamic> data) {
    final tourKey = jsonNullableInt(data['tourKey']);
    final matchKey = jsonNullableInt(data['matchKey']);
    final rawTab = jsonNullableString(data['matchesTab']);
    final rawRoute = jsonNullableString(data['route']);
    final type = jsonNullableString(data['type']);

    if (rawRoute != null && rawRoute.isNotEmpty) {
      return NotificationPayload(
        route: rawRoute,
        matchesTab: rawTab,
        tourKey: tourKey,
        matchKey: matchKey,
      );
    }

    if (type == null || type.isEmpty) return null;
    if (type == 'match_result_official' && tourKey != null && tourKey > 0) {
      return NotificationPayload(
        route: '/portal/tournaments/$tourKey',
        tourKey: tourKey,
        matchKey: matchKey,
      );
    }
    if (type == 'charge_registered' ||
        type == 'payment_registered' ||
        type == 'account_pending_regularization') {
      return const NotificationPayload(route: '/portal/profile/account');
    }
    if (type.startsWith('match_')) {
      return NotificationPayload(
        route: '/portal/pending-results',
        matchesTab: rawTab ??
            ((type == 'match_assigned' || type == 'match_schedule_changed')
                ? 'toPlay'
                : 'results'),
        tourKey: tourKey,
        matchKey: matchKey,
      );
    }
    return null;
  }
}

/// Deterministic notification IDs prevent duplicate alarms when rescheduling.
final class NotificationIds {
  const NotificationIds._();

  static int match24h(int matchKey) => 100000 + (matchKey * 10) + 1;
  static int matchPreCourt(int matchKey) => 100000 + (matchKey * 10) + 2;
  static int tournamentStart(int tourKey) => 200000 + tourKey;
  static int awaitingProposal(int proposalKey) => 300000 + proposalKey;
  static int disputedProposal(int proposalKey) => 400000 + proposalKey;
  static int newUpcomingMatch(int matchKey) => 500000 + matchKey;
  static int newPendingCharge(int chargeKey) => 600000 + chargeKey;
  static int newPaymentRegistered(int paymentKey) => 650000 + paymentKey;
  static const int delinquencyAlert = 699999;

  /// Maps an FCM message into the `700000..899999` range so foreground push
  /// alerts never collide with scheduled local alarms (`100000..699999`).
  static int fromRemoteMessage(String? messageId, Map<String, dynamic> data) {
    final seed = (messageId != null && messageId.trim().isNotEmpty)
        ? messageId.trim()
        : '${data['type'] ?? ''}|${data['tourKey'] ?? ''}|${data['matchKey'] ?? ''}|${data['chargeKey'] ?? ''}|${data['paymentKey'] ?? ''}';
    var hash = 0;
    for (final code in seed.codeUnits) {
      hash = ((hash * 31) + code) & 0x7fffffff;
    }
    return 700000 + (hash % 200000);
  }

  static const int testNotification = 999001;
}
