import 'dart:convert';

import '../../../../core/network/api_exception.dart';
import '../../../../core/storage/local_cache_store.dart';
import '../../domain/models/player_account.dart';
import '../services/finances_remote_service.dart';

final class AccountSnapshot {
  const AccountSnapshot({
    required this.account,
    required this.isFromCache,
    this.cachedAt,
  });

  final PlayerSelfAccount account;
  final bool isFromCache;
  final DateTime? cachedAt;
}

/// Read-only repository for player account statement with offline cache.
final class FinancesRepository {
  FinancesRepository({
    required this._remoteService,
    required this._cacheStore,
  });

  static const String _cacheKey = 'finances_my_account';

  final FinancesRemoteService _remoteService;
  final LocalCacheStore _cacheStore;

  Future<AccountSnapshot> fetchMyAccount({
    String? fromDate,
    String? toDate,
  }) async {
    final isFullHistory =
        (fromDate == null || fromDate.isEmpty) &&
        (toDate == null || toDate.isEmpty);
    try {
      final account = await _remoteService.getMyAccount(
        fromDate: fromDate,
        toDate: toDate,
      );
      if (isFullHistory) {
        await _cacheStore.writeJson(_cacheKey, account.toJson());
      }
      return AccountSnapshot(account: account, isFromCache: false);
    } on ApiException catch (e) {
      if (e.isTransient) {
        final entry = await _cacheStore.readJson(_cacheKey);
        if (entry != null) {
          try {
            final decoded = jsonDecode(entry.payload);
            if (decoded is Map<String, Object?>) {
              return AccountSnapshot(
                account: PlayerSelfAccount.fromJson(decoded),
                isFromCache: true,
                cachedAt: entry.cachedAt,
              );
            }
          } on FormatException {
            // Fall through to rethrow.
          }
        }
      }
      rethrow;
    }
  }

  Future<void> clearCache() => _cacheStore.remove(_cacheKey);
}
