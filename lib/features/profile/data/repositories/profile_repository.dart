import 'dart:convert';

import '../../../../core/network/api_exception.dart';
import '../../../../core/storage/local_cache_store.dart';
import '../../domain/models/player_profile.dart';
import '../dtos/profile_dtos.dart';
import '../services/profile_remote_service.dart';

final class ProfileSnapshot {
  const ProfileSnapshot({
    required this.profile,
    required this.history,
    required this.isFromCache,
    this.cachedAt,
  });

  final PlayerProfile profile;
  final PlayerMatchHistory history;
  final bool isFromCache;
  final DateTime? cachedAt;
}

/// Repository for self-service player profile and match history with offline cache.
final class ProfileRepository {
  ProfileRepository({
    required this._remoteService,
    required this._cacheStore,
  });

  static const String _profileCacheKey = 'profile_me';
  static const String _historyCacheKey = 'profile_my_matches';

  final ProfileRemoteService _remoteService;
  final LocalCacheStore _cacheStore;

  Future<ProfileSnapshot> fetchMyProfileSnapshot() async {
    try {
      final results = await Future.wait<Object>(<Future<Object>>[
        _remoteService.getMyProfile(),
        _remoteService.getMyMatchHistory(),
      ]);
      final profile = results[0] as PlayerProfile;
      final history = results[1] as PlayerMatchHistory;

      await _cacheStore.writeJson(_profileCacheKey, profile.toJson());
      await _cacheStore.writeJson(_historyCacheKey, history.toJson());

      return ProfileSnapshot(
        profile: profile,
        history: history,
        isFromCache: false,
      );
    } on ApiException catch (e) {
      if (e.isTransient) {
        final cached = await _readCachedSnapshot();
        if (cached != null) {
          return cached;
        }
      }
      rethrow;
    }
  }

  Future<PlayerProfile> updateMyProfile(UpdateMyProfileRequestDto request) async {
    final updated = await _remoteService.updateMyProfile(request);
    await _cacheStore.writeJson(_profileCacheKey, updated.toJson());
    return updated;
  }

  Future<void> deactivateMyProfile(String currentPassword) async {
    await _remoteService.deactivateMyProfile(
      DeactivateMyProfileRequestDto(currentPassword: currentPassword),
    );
    await clearCache();
  }

  Future<void> clearCache() async {
    await _cacheStore.remove(_profileCacheKey);
    await _cacheStore.remove(_historyCacheKey);
  }

  Future<ProfileSnapshot?> _readCachedSnapshot() async {
    final profileEntry = await _cacheStore.readJson(_profileCacheKey);
    final historyEntry = await _cacheStore.readJson(_historyCacheKey);
    if (profileEntry == null || historyEntry == null) {
      return null;
    }
    try {
      final profileJson = jsonDecode(profileEntry.payload);
      final historyJson = jsonDecode(historyEntry.payload);
      if (profileJson is! Map<String, Object?> || historyJson is! Map<String, Object?>) {
        return null;
      }
      return ProfileSnapshot(
        profile: PlayerProfile.fromJson(profileJson),
        history: PlayerMatchHistory.fromJson(historyJson),
        isFromCache: true,
        cachedAt: profileEntry.cachedAt,
      );
    } on FormatException {
      return null;
    }
  }
}
