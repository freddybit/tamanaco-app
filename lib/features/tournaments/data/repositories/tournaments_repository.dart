import 'dart:convert';

import '../../../../core/network/api_exception.dart';
import '../../../../core/storage/local_cache_store.dart';
import '../../domain/models/portal_tournament.dart';
import '../services/tournaments_remote_service.dart';

final class TournamentListResult {
  const TournamentListResult({
    required this.tournaments,
    required this.isFromCache,
    this.cachedAt,
  });

  final List<PortalTournamentSummary> tournaments;
  final bool isFromCache;
  final DateTime? cachedAt;
}

final class TournamentDetailResult {
  const TournamentDetailResult({
    required this.detail,
    required this.isFromCache,
    this.cachedAt,
  });

  final PortalTournamentDetail detail;
  final bool isFromCache;
  final DateTime? cachedAt;
}

final class ParticipantStatsResult {
  const ParticipantStatsResult({
    required this.stats,
    required this.isFromCache,
    this.cachedAt,
  });

  final ParticipantTournamentStats stats;
  final bool isFromCache;
  final DateTime? cachedAt;
}

/// Repository for portal tournaments and participant stats with offline caching.
final class TournamentsRepository {
  TournamentsRepository({
    required this._remoteService,
    required this._cacheStore,
  });

  static const String _myCacheKey = 'portal_tournaments_my';
  static const String _exploreCacheKey = 'portal_tournaments_explore';

  final TournamentsRemoteService _remoteService;
  final LocalCacheStore _cacheStore;

  Future<TournamentListResult> fetchMyTournaments() => _fetchList(
        cacheKey: _myCacheKey,
        fetcher: _remoteService.getMyTournaments,
      );

  Future<TournamentListResult> fetchExploreTournaments() => _fetchList(
        cacheKey: _exploreCacheKey,
        fetcher: _remoteService.getExploreTournaments,
      );

  Future<TournamentDetailResult> fetchTournamentDetail(int tourKey) async {
    final cacheKey = 'portal_tournament_$tourKey';
    try {
      final detail = await _remoteService.getTournamentDetail(tourKey);
      await _cacheStore.writeJson(cacheKey, detail.rawJson);
      return TournamentDetailResult(detail: detail, isFromCache: false);
    } on ApiException catch (e) {
      if (e.isTransient) {
        final entry = await _cacheStore.readJson(cacheKey);
        if (entry != null) {
          final decoded = _safeDecodeMap(entry.payload);
          if (decoded != null) {
            return TournamentDetailResult(
              detail: PortalTournamentDetail.fromJson(decoded),
              isFromCache: true,
              cachedAt: entry.cachedAt,
            );
          }
        }
      }
      rethrow;
    }
  }

  Future<ParticipantStatsResult> fetchParticipantStats(
    int tourKey,
    int parKey,
  ) async {
    final cacheKey = 'portal_tour_${tourKey}_par_${parKey}_stats';
    try {
      final stats = await _remoteService.getParticipantStats(tourKey, parKey);
      await _cacheStore.writeJson(cacheKey, stats.rawJson);
      return ParticipantStatsResult(stats: stats, isFromCache: false);
    } on ApiException catch (e) {
      if (e.isTransient) {
        final entry = await _cacheStore.readJson(cacheKey);
        if (entry != null) {
          final decoded = _safeDecodeMap(entry.payload);
          if (decoded != null) {
            return ParticipantStatsResult(
              stats: ParticipantTournamentStats.fromJson(decoded),
              isFromCache: true,
              cachedAt: entry.cachedAt,
            );
          }
        }
      }
      rethrow;
    }
  }

  Future<TournamentListResult> _fetchList({
    required String cacheKey,
    required Future<List<PortalTournamentSummary>> Function() fetcher,
  }) async {
    try {
      final list = await fetcher();
      await _cacheStore.writeJson(
        cacheKey,
        list.map((t) => t.toJson()).toList(growable: false),
      );
      return TournamentListResult(tournaments: list, isFromCache: false);
    } on ApiException catch (e) {
      if (e.isTransient) {
        final entry = await _cacheStore.readJson(cacheKey);
        if (entry != null) {
          try {
            final decoded = jsonDecode(entry.payload);
            if (decoded is List<Object?>) {
              return TournamentListResult(
                tournaments: decoded
                    .whereType<Map<String, Object?>>()
                    .map(PortalTournamentSummary.fromJson)
                    .toList(growable: false),
                isFromCache: true,
                cachedAt: entry.cachedAt,
              );
            }
          } on FormatException {
            // Fall through and rethrow original network exception.
          }
        }
      }
      rethrow;
    }
  }

  static Map<String, Object?>? _safeDecodeMap(String payload) {
    try {
      final decoded = jsonDecode(payload);
      return decoded is Map<String, Object?> ? decoded : null;
    } on FormatException {
      return null;
    }
  }
}
