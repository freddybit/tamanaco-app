import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/models/notification_models.dart';

/// Persists notification preferences, scheduled alarm IDs (for clean
/// cancellation), and anti-spam delta baselines in `SharedPreferences`.
class NotificationsRepository {
  NotificationsRepository({this._prefs});

  static const String _prefsKey = 'tamanaco_notification_prefs';
  static const String _scheduledMatchIdsKey =
      'tamanaco_notif_scheduled_match_ids';
  static const String _scheduledTourIdsKey =
      'tamanaco_notif_scheduled_tour_ids';

  static const String _baselineMatchesKey = 'tamanaco_notif_baseline_matches';
  static const String _seenAwaitingKey = 'tamanaco_notif_seen_awaiting';
  static const String _seenDisputedKey = 'tamanaco_notif_seen_disputed';
  static const String _seenUpcomingKey = 'tamanaco_notif_seen_upcoming';

  static const String _baselineFinancesKey = 'tamanaco_notif_baseline_finances';
  static const String _seenChargesKey = 'tamanaco_notif_seen_charges';
  static const String _baselinePaymentsKey = 'tamanaco_notif_baseline_payments';
  static const String _seenPaymentsKey = 'tamanaco_notif_seen_payments';
  static const String _lastDelinquentKey = 'tamanaco_notif_last_delinquent';
  static const String _lastPushTokenKey = 'tamanaco_notif_last_push_token';
  static const String _initialPermissionRequestedKey =
      'tamanaco_notif_initial_permission_requested';

  SharedPreferences? _prefs;

  Future<SharedPreferences> _getPrefs() async {
    return _prefs ??= await SharedPreferences.getInstance();
  }

  Future<NotificationPreferences> loadPreferences() async {
    final prefs = await _getPrefs();
    final raw = prefs.getString(_prefsKey);
    if (raw == null || raw.isEmpty) {
      return const NotificationPreferences();
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, Object?>) {
        return NotificationPreferences.fromJson(decoded);
      }
    } on FormatException {
      // Return defaults if stored JSON is corrupted.
    }
    return const NotificationPreferences();
  }

  Future<void> savePreferences(NotificationPreferences value) async {
    final prefs = await _getPrefs();
    await prefs.setString(_prefsKey, jsonEncode(value.toJson()));
  }

  Future<Set<int>> loadScheduledMatchIds() => _readIntSet(_scheduledMatchIdsKey);

  Future<void> saveScheduledMatchIds(Set<int> ids) =>
      _writeIntSet(_scheduledMatchIdsKey, ids);

  Future<Set<int>> loadScheduledTournamentIds() =>
      _readIntSet(_scheduledTourIdsKey);

  Future<void> saveScheduledTournamentIds(Set<int> ids) =>
      _writeIntSet(_scheduledTourIdsKey, ids);

  Future<bool> hasMatchesBaseline() async {
    final prefs = await _getPrefs();
    return prefs.getBool(_baselineMatchesKey) ?? false;
  }

  Future<void> setMatchesBaselineInitialized() async {
    final prefs = await _getPrefs();
    await prefs.setBool(_baselineMatchesKey, true);
  }

  Future<Set<int>> loadSeenAwaitingProposalKeys() =>
      _readIntSet(_seenAwaitingKey);

  Future<void> saveSeenAwaitingProposalKeys(Set<int> keys) =>
      _writeIntSet(_seenAwaitingKey, keys);

  Future<Set<int>> loadSeenDisputedProposalKeys() =>
      _readIntSet(_seenDisputedKey);

  Future<void> saveSeenDisputedProposalKeys(Set<int> keys) =>
      _writeIntSet(_seenDisputedKey, keys);

  Future<Set<int>> loadSeenUpcomingMatchKeys() =>
      _readIntSet(_seenUpcomingKey);

  Future<void> saveSeenUpcomingMatchKeys(Set<int> keys) =>
      _writeIntSet(_seenUpcomingKey, keys);

  Future<bool> hasFinancesBaseline() async {
    final prefs = await _getPrefs();
    return prefs.getBool(_baselineFinancesKey) ?? false;
  }

  Future<void> setFinancesBaselineInitialized() async {
    final prefs = await _getPrefs();
    await prefs.setBool(_baselineFinancesKey, true);
  }

  Future<Set<int>> loadSeenPendingChargeKeys() => _readIntSet(_seenChargesKey);

  Future<void> saveSeenPendingChargeKeys(Set<int> keys) =>
      _writeIntSet(_seenChargesKey, keys);

  Future<bool> hasPaymentsBaseline() async {
    final prefs = await _getPrefs();
    return prefs.getBool(_baselinePaymentsKey) ?? false;
  }

  Future<void> setPaymentsBaselineInitialized() async {
    final prefs = await _getPrefs();
    await prefs.setBool(_baselinePaymentsKey, true);
  }

  Future<Set<int>> loadSeenPaymentKeys() => _readIntSet(_seenPaymentsKey);

  Future<void> saveSeenPaymentKeys(Set<int> keys) =>
      _writeIntSet(_seenPaymentsKey, keys);

  Future<bool> loadLastDelinquent() async {
    final prefs = await _getPrefs();
    return prefs.getBool(_lastDelinquentKey) ?? false;
  }

  Future<void> saveLastDelinquent(bool value) async {
    final prefs = await _getPrefs();
    await prefs.setBool(_lastDelinquentKey, value);
  }

  Future<String?> loadLastPushToken() async {
    final prefs = await _getPrefs();
    final value = prefs.getString(_lastPushTokenKey);
    if (value == null || value.trim().isEmpty) return null;
    return value;
  }

  Future<void> saveLastPushToken(String token) async {
    final prefs = await _getPrefs();
    await prefs.setString(_lastPushTokenKey, token);
  }

  Future<void> clearLastPushToken() async {
    final prefs = await _getPrefs();
    await prefs.remove(_lastPushTokenKey);
  }

  Future<bool> hasRequestedInitialPermission() async {
    final prefs = await _getPrefs();
    return prefs.getBool(_initialPermissionRequestedKey) ?? false;
  }

  Future<void> setInitialPermissionRequested() async {
    final prefs = await _getPrefs();
    await prefs.setBool(_initialPermissionRequestedKey, true);
  }

  /// Clears user-scoped scheduled IDs and seen delta baselines on logout
  /// while preserving the device's [NotificationPreferences] and the
  /// device-level initial permission prompt flag.
  Future<void> clearSessionBaselines() async {
    final prefs = await _getPrefs();
    await prefs.remove(_scheduledMatchIdsKey);
    await prefs.remove(_scheduledTourIdsKey);
    await prefs.remove(_baselineMatchesKey);
    await prefs.remove(_seenAwaitingKey);
    await prefs.remove(_seenDisputedKey);
    await prefs.remove(_seenUpcomingKey);
    await prefs.remove(_baselineFinancesKey);
    await prefs.remove(_seenChargesKey);
    await prefs.remove(_baselinePaymentsKey);
    await prefs.remove(_seenPaymentsKey);
    await prefs.remove(_lastDelinquentKey);
    await prefs.remove(_lastPushTokenKey);
  }

  Future<Set<int>> _readIntSet(String key) async {
    final prefs = await _getPrefs();
    final list = prefs.getStringList(key);
    if (list == null) return <int>{};
    return list.map(int.tryParse).whereType<int>().toSet();
  }

  Future<void> _writeIntSet(String key, Set<int> values) async {
    final prefs = await _getPrefs();
    await prefs.setStringList(
      key,
      values.map((e) => e.toString()).toList(growable: false),
    );
  }
}
