import 'dart:convert';

import '../../../../core/network/api_exception.dart';
import '../../../../core/storage/local_cache_store.dart';
import '../../../../core/storage/secure_token_store.dart';
import '../../domain/models/auth_user.dart';
import '../dtos/auth_dtos.dart';
import '../services/auth_remote_service.dart';

/// Result returned when restoring an existing JWT session on app startup.
final class RestoredSession {
  const RestoredSession({
    required this.user,
    required this.isFromCache,
    this.cachedAt,
  });

  final AuthUser user;
  final bool isFromCache;
  final DateTime? cachedAt;
}

/// Single source of truth for authentication state and encrypted token storage.
final class AuthRepository {
  AuthRepository({
    required this._remoteService,
    required this._tokenStore,
    required this._cacheStore,
  });

  static const String _cachedUserKey = 'auth_current_user';

  final AuthRemoteService _remoteService;
  final TokenStore _tokenStore;
  final LocalCacheStore _cacheStore;

  Future<AuthUser> login({
    required String identifier,
    required String password,
  }) async {
    final result = await _remoteService.login(
      LoginRequestDto(identifier: identifier, password: password),
    );
    await _tokenStore.writeToken(result.accessToken);
    await _cacheStore.writeJson(_cachedUserKey, result.user.toJson());
    return result.user;
  }

  /// Restores the saved JWT session:
  /// - No token -> returns `null`.
  /// - `401` -> clears token & cache and returns `null`.
  /// - Transient error (`0` / `5xx`) -> keeps token intact and falls back to
  ///   cached [AuthUser] if available (otherwise rethrows).
  Future<RestoredSession?> restoreSession() async {
    final token = await _tokenStore.readToken();
    if (token == null || token.isEmpty) {
      return null;
    }

    try {
      final user = await _remoteService.getMe();
      await _cacheStore.writeJson(_cachedUserKey, user.toJson());
      return RestoredSession(user: user, isFromCache: false);
    } on ApiException catch (e) {
      if (e.kind == ApiErrorKind.unauthorized) {
        await clearSession();
        return null;
      }
      if (e.isTransient) {
        final cached = await _readCachedUser();
        if (cached != null) {
          return cached;
        }
      }
      rethrow;
    }
  }

  Future<AuthUser> updateMyEmail({
    required String currentPassword,
    required String newEmail,
  }) async {
    final result = await _remoteService.updateMyEmail(
      UpdateMyEmailRequestDto(
        currentPassword: currentPassword,
        newEmail: newEmail,
      ),
    );
    await _tokenStore.writeToken(result.accessToken);
    await _cacheStore.writeJson(_cachedUserKey, result.user.toJson());
    return result.user;
  }

  Future<void> updateMyPassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    await _remoteService.updateMyPassword(
      UpdateMyPasswordRequestDto(
        currentPassword: currentPassword,
        newPassword: newPassword,
      ),
    );
  }

  Future<void> clearSession() async {
    await _tokenStore.clearToken();
    await _cacheStore.remove(_cachedUserKey);
  }

  Future<RestoredSession?> _readCachedUser() async {
    final entry = await _cacheStore.readJson(_cachedUserKey);
    if (entry == null) {
      return null;
    }
    try {
      final decoded = jsonDecode(entry.payload);
      if (decoded is! Map<String, Object?>) {
        return null;
      }
      return RestoredSession(
        user: AuthUser.fromJson(decoded),
        isFromCache: true,
        cachedAt: entry.cachedAt,
      );
    } on FormatException {
      return null;
    }
  }
}
