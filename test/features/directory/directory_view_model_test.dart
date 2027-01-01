import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tamanaco_app/core/network/api_exception.dart';
import 'package:tamanaco_app/core/storage/local_cache_store.dart';
import 'package:tamanaco_app/core/widgets/async_state_view.dart';
import 'package:tamanaco_app/features/directory/data/repositories/directory_repository.dart';
import 'package:tamanaco_app/features/directory/data/services/directory_remote_service.dart';
import 'package:tamanaco_app/features/directory/domain/models/directory_player.dart';
import 'package:tamanaco_app/features/directory/presentation/view_models/directory_view_model.dart';
import 'package:tamanaco_app/features/profile/domain/models/player_profile.dart';

final class _FakeCacheStore implements LocalCacheStore {
  final Map<String, CacheEntry> _data = <String, CacheEntry>{};

  @override
  Future<void> clearAll() async => _data.clear();

  @override
  Future<CacheEntry?> readJson(String key) async => _data[key];

  @override
  Future<void> remove(String key) async => _data.remove(key);

  @override
  Future<void> writeJson(String key, Object jsonValue) async {
    _data[key] = CacheEntry(
      payload: jsonEncode(jsonValue),
      cachedAt: DateTime(2026, 12, 30, 11, 0),
    );
  }
}

final class _FakeDirectoryRemoteService extends DirectoryRemoteService {
  _FakeDirectoryRemoteService() : super(dio: Dio());

  List<DirectoryPlayer> nextPlayers = const <DirectoryPlayer>[];
  List<DirectoryClub> nextClubs = const <DirectoryClub>[
    DirectoryClub(clubKey: 1, clubName: 'Tamanaco'),
    DirectoryClub(clubKey: 2, clubName: 'Lagunita'),
  ];
  int? lastClubKey;
  ApiException? nextError;

  @override
  Future<List<DirectoryPlayer>> listDirectory({
    String? search,
    String? sex,
    int? clubKey,
  }) async {
    lastClubKey = clubKey;
    if (nextError != null) throw nextError!;
    return nextPlayers;
  }

  @override
  Future<List<DirectoryClub>> getClubs() async {
    if (nextError != null) throw nextError!;
    return nextClubs;
  }
}

const _samplePlayers = <DirectoryPlayer>[
  DirectoryPlayer(
    profileKey: 1,
    fullName: 'Carlos Pérez',
    sex: 'M',
    clubs: <DirectoryClub>[DirectoryClub(clubKey: 1, clubName: 'Tamanaco')],
    tennisCategories: <DirectoryCategory>[
      DirectoryCategory(catKey: 2, categoryName: '3ra', rankingPosition: 4),
    ],
    stats: PlayerStats(
      matchesPlayed: 8,
      matchesWon: 6,
      matchesLost: 2,
      winStreak: 2,
      bestWinStreak: 4,
    ),
  ),
  DirectoryPlayer(
    profileKey: 2,
    fullName: 'María López',
    sex: 'F',
    clubs: <DirectoryClub>[DirectoryClub(clubKey: 2, clubName: 'Lagunita')],
    tennisCategories: <DirectoryCategory>[],
  ),
];

void main() {
  late _FakeCacheStore cacheStore;
  late _FakeDirectoryRemoteService remote;
  late DirectoryRepository repository;
  late DirectoryViewModel viewModel;

  setUp(() {
    cacheStore = _FakeCacheStore();
    remote = _FakeDirectoryRemoteService();
    repository = DirectoryRepository(
      remoteService: remote,
      cacheStore: cacheStore,
    );
    viewModel = DirectoryViewModel(repository: repository);
  });

  test('DirectoryPlayer model omits sensitive document fields', () {
    final json = _samplePlayers.first.toJson();
    expect(json.containsKey('identityDocument'), isFalse);
    expect(json.containsKey('phones'), isFalse);
    expect(json.containsKey('emails'), isFalse);
  });

  test('load populates directory list, clubs, and caches full result', () async {
    remote.nextPlayers = _samplePlayers;

    await viewModel.load();

    expect(viewModel.status, ViewStatus.success);
    expect(viewModel.players.length, 2);
    expect(viewModel.clubs.length, 2);
    expect(viewModel.isFromCache, isFalse);
    expect(await cacheStore.readJson('directory_players_all'), isNotNull);
    expect(await cacheStore.readJson('directory_clubs_all'), isNotNull);
  });

  test('applyFilters sends clubKey to remote, tracks activeFilterCount, and clears cleanly', () async {
    remote.nextPlayers = <DirectoryPlayer>[_samplePlayers.last];
    expect(viewModel.activeFilterCount, 0);

    await viewModel.applyFilters(clubFilter: 2, updateClub: true);

    expect(remote.lastClubKey, 2);
    expect(viewModel.clubFilter, 2);
    expect(viewModel.activeFilterCount, 1);
    expect(viewModel.hasActiveFilters, isTrue);

    await viewModel.applyFilters(sexFilter: 'F', updateSex: true);
    expect(viewModel.sexFilter, 'F');
    expect(viewModel.clubFilter, 2);
    expect(viewModel.activeFilterCount, 2);

    await viewModel.clearFilters();
    expect(remote.lastClubKey, isNull);
    expect(viewModel.sexFilter, isNull);
    expect(viewModel.activeFilterCount, 0);
    expect(viewModel.hasActiveFilters, isFalse);
  });

  test('load sets empty state when API returns empty list', () async {
    remote.nextPlayers = const <DirectoryPlayer>[];

    await viewModel.load();

    expect(viewModel.status, ViewStatus.empty);
    expect(viewModel.players, isEmpty);
  });

  test('offline fallback filters cached players by search, sex, and clubKey', () async {
    await cacheStore.writeJson(
      'directory_players_all',
      _samplePlayers.map((p) => p.toJson()).toList(growable: false),
    );
    remote.nextError = const ApiException(
      kind: ApiErrorKind.network,
      message: 'Sin conexión',
      statusCode: 0,
    );

    await viewModel.applyFilters(
      search: 'maría',
      sexFilter: 'F',
      clubFilter: 2,
      updateSex: true,
      updateClub: true,
    );

    expect(viewModel.status, ViewStatus.success);
    expect(viewModel.isFromCache, isTrue);
    expect(viewModel.players.length, 1);
    expect(viewModel.players.first.fullName, 'María López');

    await viewModel.applyFilters(clubFilter: 1, updateClub: true);
    expect(viewModel.status, ViewStatus.empty);
  });
}
