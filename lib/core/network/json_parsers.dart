/// Null-safe defensive JSON parsing helpers so API contract quirks (like
/// numeric IDs returned as `int` or `String`, or omitted optional fields) never
/// crash parsing with uncaught `TypeError`s.
library;

int jsonInt(Object? value, [int fallback = 0]) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) {
    final trimmed = value.trim();
    return int.tryParse(trimmed) ?? double.tryParse(trimmed)?.toInt() ?? fallback;
  }
  return fallback;
}

int? jsonNullableInt(Object? value) {
  if (value == null) return null;
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) return null;
    return int.tryParse(trimmed) ?? double.tryParse(trimmed)?.toInt();
  }
  return null;
}

double jsonDouble(Object? value, [double fallback = 0]) {
  if (value is double) return value;
  if (value is num) return value.toDouble();
  if (value is String) {
    return double.tryParse(value.trim()) ?? fallback;
  }
  return fallback;
}

String jsonString(Object? value, [String fallback = '']) {
  if (value == null) return fallback;
  if (value is String) return value;
  if (value is num || value is bool) return value.toString();
  return fallback;
}

String? jsonNullableString(Object? value) {
  if (value == null) return null;
  final text = jsonString(value).trim();
  return text.isEmpty ? null : text;
}

bool jsonBool(Object? value, [bool fallback = false]) {
  if (value is bool) return value;
  if (value is num) return value != 0;
  if (value is String) {
    final lower = value.trim().toLowerCase();
    if (lower == 'true' || lower == '1') return true;
    if (lower == 'false' || lower == '0') return false;
  }
  return fallback;
}

Map<String, Object?>? jsonMap(Object? value) {
  if (value is Map<String, Object?>) return value;
  if (value is Map) {
    return value.map<String, Object?>(
      (key, val) => MapEntry<String, Object?>(key.toString(), val),
    );
  }
  return null;
}

List<Map<String, Object?>> jsonMapList(Object? value) {
  if (value is! List) return const <Map<String, Object?>>[];
  final result = <Map<String, Object?>>[];
  for (final item in value) {
    final map = jsonMap(item);
    if (map != null) {
      result.add(map);
    }
  }
  return result;
}

/// Formats a list of backend `MatchSetScore` / `SetScoreInputDto` maps into a
/// compact score string such as `6-4, 7-6(5)` or `[10-8]` for super tiebreaks.
String formatSetScoreList(Object? rawSets) {
  final sets = jsonMapList(rawSets);
  if (sets.isEmpty) return '';

  sets.sort(
    (a, b) => jsonInt(a['setNumber']).compareTo(jsonInt(b['setNumber'])),
  );

  final parts = <String>[];
  for (final s in sets) {
    final g1 = jsonInt(s['gamesPlayerOne'] ?? s['slot1Games']);
    final g2 = jsonInt(s['gamesPlayerTwo'] ?? s['slot2Games']);
    final isSuperTb = jsonBool(s['superTieBreak']);
    final isTb = jsonBool(s['tieBreak']);
    final t1 = jsonNullableInt(s['tiePlayerOne']);
    final t2 = jsonNullableInt(s['tiePlayerTwo']);

    if (isSuperTb) {
      parts.add('[$g1-$g2]');
    } else if (isTb && t1 != null && t2 != null) {
      final loserPts = t1 < t2 ? t1 : t2;
      parts.add('$g1-$g2($loserPts)');
    } else {
      parts.add('$g1-$g2');
    }
  }
  return parts.join(', ');
}
