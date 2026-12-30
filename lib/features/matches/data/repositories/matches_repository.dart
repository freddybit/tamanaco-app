import 'dart:convert';

import '../../../../core/network/api_exception.dart';
import '../../../../core/storage/local_cache_store.dart';
import '../../domain/models/pending_results.dart';
import '../services/matches_remote_service.dart';

final class PendingResultsResult {
  const PendingResultsResult({
    required this.payload,
    required this.isFromCache,
    this.cachedAt,
  });

  final PendingResultsPayload payload;
  final bool isFromCache;
  final DateTime? cachedAt;
}

final class UpcomingMatchesResult {
  const UpcomingMatchesResult({
    required this.matches,
    required this.isFromCache,
    this.cachedAt,
  });

  final List<UpcomingMatchItem> matches;
  final bool isFromCache;
  final DateTime? cachedAt;
}

/// Repository for player pending results, unplayed upcoming matches, and
/// proposal mutations with offline cache.
final class MatchesRepository {
  MatchesRepository({
    required this._remoteService,
    required this._cacheStore,
  });

  static const String _cacheKey = 'portal_pending_results';
  static const String _upcomingCacheKey = 'portal_upcoming_matches';

  final MatchesRemoteService _remoteService;
  final LocalCacheStore _cacheStore;

  Future<PendingResultsResult> fetchPendingResults() async {
    try {
      final payload = await _remoteService.getPendingResults();
      await _cacheStore.writeJson(_cacheKey, payload.toJson());
      return PendingResultsResult(payload: payload, isFromCache: false);
    } on ApiException catch (e) {
      if (e.isTransient) {
        final entry = await _cacheStore.readJson(_cacheKey);
        if (entry != null) {
          try {
            final decoded = jsonDecode(entry.payload);
            if (decoded is Map<String, Object?>) {
              return PendingResultsResult(
                payload: PendingResultsPayload.fromJson(decoded),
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

  Future<UpcomingMatchesResult> fetchUpcomingMatches({
    Set<int> excludeMatchKeys = const <int>{},
  }) async {
    try {
      final tours = await _remoteService.getMyTournamentsRaw();
      final allPending = UpcomingMatchItem.extractFromMyTournaments(tours);
      await _cacheStore.writeJson(
        _upcomingCacheKey,
        allPending.map((m) => m.toJson()).toList(growable: false),
      );
      final filtered = excludeMatchKeys.isEmpty
          ? allPending
          : allPending
              .where((m) => !excludeMatchKeys.contains(m.matchKey))
              .toList(growable: false);
      return UpcomingMatchesResult(matches: filtered, isFromCache: false);
    } on ApiException catch (e) {
      if (e.isTransient) {
        final entry = await _cacheStore.readJson(_upcomingCacheKey);
        if (entry != null) {
          try {
            final decoded = jsonDecode(entry.payload);
            if (decoded is List<Object?>) {
              final allPending = decoded
                  .whereType<Map<String, Object?>>()
                  .map(UpcomingMatchItem.fromJson)
                  .toList(growable: false);
              final filtered = excludeMatchKeys.isEmpty
                  ? allPending
                  : allPending
                      .where((m) => !excludeMatchKeys.contains(m.matchKey))
                      .toList(growable: false);
              return UpcomingMatchesResult(
                matches: filtered,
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

  Future<void> confirmProposal({
    required int tourKey,
    required int matchKey,
  }) =>
      _remoteService.confirmProposal(tourKey: tourKey, matchKey: matchKey);

  Future<void> disputeProposal({
    required int tourKey,
    required int matchKey,
    required String disputeReason,
  }) =>
      _remoteService.disputeProposal(
        tourKey: tourKey,
        matchKey: matchKey,
        disputeReason: disputeReason,
      );

  Future<void> deleteProposal({
    required int tourKey,
    required int matchKey,
  }) =>
      _remoteService.deleteProposal(tourKey: tourKey, matchKey: matchKey);

  Future<void> submitProposal({
    required int tourKey,
    required int matchKey,
    required String status,
    int? winnerSlot,
    List<SetScoreInput>? sets,
  }) =>
      _remoteService.submitProposal(
        tourKey: tourKey,
        matchKey: matchKey,
        status: status,
        winnerSlot: winnerSlot,
        sets: sets,
      );

  Future<void> updateProposal({
    required int tourKey,
    required int matchKey,
    required String status,
    int? winnerSlot,
    List<SetScoreInput>? sets,
  }) =>
      _remoteService.updateProposal(
        tourKey: tourKey,
        matchKey: matchKey,
        status: status,
        winnerSlot: winnerSlot,
        sets: sets,
      );

  Future<void> clearCache() async {
    await _cacheStore.remove(_cacheKey);
    await _cacheStore.remove(_upcomingCacheKey);
  }
}
