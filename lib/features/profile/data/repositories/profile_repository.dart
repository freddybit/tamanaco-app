import 'dart:convert';
import 'dart:typed_data';

import '../../../../core/network/api_exception.dart';
import '../../../../core/storage/local_cache_store.dart';
import '../../domain/models/player_profile.dart';
import '../dtos/profile_dtos.dart';
import '../services/profile_photo_picker_service.dart';
import '../services/profile_remote_service.dart';

final class ProfileSnapshot {
  const ProfileSnapshot({
    required this.profile,
    required this.history,
    this.places = const <PlayerPlaceOption>[],
    this.clubs = const <PlayerClubOption>[],
    required this.isFromCache,
    this.cachedAt,
  });

  final PlayerProfile profile;
  final PlayerMatchHistory history;
  final List<PlayerPlaceOption> places;
  final List<PlayerClubOption> clubs;
  final bool isFromCache;
  final DateTime? cachedAt;
}

/// Repository for self-service player profile, match history, and catalogs with offline cache.
final class ProfileRepository {
  ProfileRepository({
    required this._remoteService,
    required this._cacheStore,
  });

  static const String _profileCacheKey = 'profile_me';
  static const String _historyCacheKey = 'profile_my_matches';
  static const String _placesCacheKey = 'catalog_places';
  static const String _clubsCacheKey = 'catalog_clubs';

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

      final places = await _fetchPlacesSafe();
      final clubs = await _fetchClubsSafe();

      return ProfileSnapshot(
        profile: profile,
        history: history,
        places: places,
        clubs: clubs,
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

  Future<List<PlayerPlaceOption>> _fetchPlacesSafe() async {
    try {
      final places = await _remoteService.getPlaces();
      await _cacheStore.writeJson(
        _placesCacheKey,
        places.map((p) => p.toJson()).toList(growable: false),
      );
      return places;
    } catch (_) {
      return _readCachedPlaces();
    }
  }

  Future<List<PlayerClubOption>> _fetchClubsSafe() async {
    try {
      final clubs = await _remoteService.getClubs();
      await _cacheStore.writeJson(
        _clubsCacheKey,
        clubs.map((c) => c.toJson()).toList(growable: false),
      );
      return clubs;
    } catch (_) {
      return _readCachedClubs();
    }
  }

  Future<UploadedPlayerPhoto> uploadPlayerPhoto({
    required Uint8List bytes,
    void Function(double progress)? onProgress,
  }) async {
    final presign = await _remoteService.presignPlayerPhotoUpload(
      fileSize: bytes.length,
    );
    await _remoteService.uploadBytesToPresignedUrl(
      uploadUrl: presign.uploadUrl,
      bytes: bytes,
      contentType: presign.contentType,
      onProgress: onProgress,
    );
    return UploadedPlayerPhoto(
      objectKey: presign.objectKey,
      publicUrl: presign.publicUrl,
    );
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
        places: await _readCachedPlaces(),
        clubs: await _readCachedClubs(),
        isFromCache: true,
        cachedAt: profileEntry.cachedAt,
      );
    } on FormatException {
      return null;
    }
  }

  Future<List<PlayerPlaceOption>> _readCachedPlaces() async {
    final entry = await _cacheStore.readJson(_placesCacheKey);
    if (entry == null) return const <PlayerPlaceOption>[];
    try {
      final decoded = jsonDecode(entry.payload);
      if (decoded is! List<Object?>) return const <PlayerPlaceOption>[];
      return decoded
          .whereType<Map<String, Object?>>()
          .map(PlayerPlaceOption.fromJson)
          .toList(growable: false);
    } on FormatException {
      return const <PlayerPlaceOption>[];
    }
  }

  Future<List<PlayerClubOption>> _readCachedClubs() async {
    final entry = await _cacheStore.readJson(_clubsCacheKey);
    if (entry == null) return const <PlayerClubOption>[];
    try {
      final decoded = jsonDecode(entry.payload);
      if (decoded is! List<Object?>) return const <PlayerClubOption>[];
      return decoded
          .whereType<Map<String, Object?>>()
          .map(PlayerClubOption.fromJson)
          .toList(growable: false);
    } on FormatException {
      return const <PlayerClubOption>[];
    }
  }
}
