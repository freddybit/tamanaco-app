import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Immutable wrapper returned by [LocalCacheStore] so views can clearly display
/// when data comes from cache and how old it is.
final class CacheEntry {
  const CacheEntry({
    required this.payload,
    required this.cachedAt,
  });

  final String payload;
  final DateTime cachedAt;
}

/// Decoupled local cache contract for offline-resilient reads on court.
/// Backed by [SharedPreferences] in Phase 1; can be swapped for Drift/SQLite
/// later without changing feature repositories.
abstract interface class LocalCacheStore {
  Future<void> writeJson(String key, Object jsonValue);
  Future<CacheEntry?> readJson(String key);
  Future<void> remove(String key);
  Future<void> clearAll();
}

final class SharedPrefsCacheStore implements LocalCacheStore {
  SharedPrefsCacheStore({this._prefs});

  static const String _prefix = 'tamanaco_cache_v1_';
  SharedPreferences? _prefs;

  Future<SharedPreferences> _instance() async {
    return _prefs ??= await SharedPreferences.getInstance();
  }

  @override
  Future<void> writeJson(String key, Object jsonValue) async {
    final prefs = await _instance();
    final envelope = jsonEncode(<String, Object>{
      'cachedAt': DateTime.now().toUtc().toIso8601String(),
      'payload': jsonEncode(jsonValue),
    });
    await prefs.setString('$_prefix$key', envelope);
  }

  @override
  Future<CacheEntry?> readJson(String key) async {
    final prefs = await _instance();
    final raw = prefs.getString('$_prefix$key');
    if (raw == null || raw.isEmpty) {
      return null;
    }

    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, Object?>) {
        return null;
      }
      final cachedAtRaw = decoded['cachedAt'];
      final payload = decoded['payload'];
      if (cachedAtRaw is! String || payload is! String) {
        return null;
      }
      final cachedAt = DateTime.tryParse(cachedAtRaw);
      if (cachedAt == null) {
        return null;
      }
      return CacheEntry(payload: payload, cachedAt: cachedAt.toLocal());
    } on FormatException {
      return null;
    }
  }

  @override
  Future<void> remove(String key) async {
    final prefs = await _instance();
    await prefs.remove('$_prefix$key');
  }

  @override
  Future<void> clearAll() async {
    final prefs = await _instance();
    final keys = prefs.getKeys().where((k) => k.startsWith(_prefix)).toList();
    for (final key in keys) {
      await prefs.remove(key);
    }
  }
}
