import 'dart:convert';

import '../../../../core/network/api_exception.dart';
import '../../../../core/storage/local_cache_store.dart';
import '../../../profile/domain/models/player_profile.dart';
import '../../domain/models/directory_player.dart';
import '../services/directory_remote_service.dart';

final class DirectoryListResult {
  const DirectoryListResult({
    required this.players,
    required this.isFromCache,
    this.cachedAt,
  });

  final List<DirectoryPlayer> players;
  final bool isFromCache;
  final DateTime? cachedAt;
}

final class DirectoryDetailResult {
  const DirectoryDetailResult({
    required this.player,
    required this.history,
  });

  final DirectoryPlayer player;
  final PlayerMatchHistory history;
}

/// Repository for public sports directory with offline cache fallback for list reads.
final class DirectoryRepository {
  DirectoryRepository({
    required this._remoteService,
    required this._cacheStore,
  });

  static const String _cacheKey = 'directory_players_all';

  final DirectoryRemoteService _remoteService;
  final LocalCacheStore _cacheStore;

  Future<DirectoryListResult> fetchPlayers({
    String? search,
    String? sex,
  }) async {
    final isFiltered =
        (search != null && search.trim().isNotEmpty) || (sex == 'M' || sex == 'F');

    try {
      final players = await _remoteService.listDirectory(
        search: search,
        sex: sex,
      );
      if (!isFiltered) {
        await _cacheStore.writeJson(
          _cacheKey,
          players.map((p) => p.toJson()).toList(growable: false),
        );
      }
      return DirectoryListResult(players: players, isFromCache: false);
    } on ApiException catch (e) {
      if (e.isTransient) {
        final cached = await _readCachedPlayers(search: search, sex: sex);
        if (cached != null) {
          return cached;
        }
      }
      rethrow;
    }
  }

  Future<DirectoryDetailResult> fetchPlayerDetail(int profileKey) async {
    final results = await Future.wait<Object>(<Future<Object>>[
      _remoteService.getDirectoryProfile(profileKey),
      _remoteService.getDirectoryMatches(profileKey),
    ]);
    return DirectoryDetailResult(
      player: results[0] as DirectoryPlayer,
      history: results[1] as PlayerMatchHistory,
    );
  }

  Future<DirectoryListResult?> _readCachedPlayers({
    String? search,
    String? sex,
  }) async {
    final entry = await _cacheStore.readJson(_cacheKey);
    if (entry == null) {
      return null;
    }
    try {
      final decoded = jsonDecode(entry.payload);
      if (decoded is! List<Object?>) {
        return null;
      }
      var players = decoded
          .whereType<Map<String, Object?>>()
          .map(DirectoryPlayer.fromJson)
          .toList(growable: false);

      final q = search?.trim().toLowerCase() ?? '';
      if (q.isNotEmpty) {
        players = players
            .where((p) => p.fullName.toLowerCase().contains(q))
            .toList(growable: false);
      }
      if (sex == 'M' || sex == 'F') {
        players = players
            .where((p) => p.sex.toUpperCase().startsWith(sex!))
            .toList(growable: false);
      }

      return DirectoryListResult(
        players: players,
        isFromCache: true,
        cachedAt: entry.cachedAt,
      );
    } on FormatException {
      return null;
    }
  }
}
