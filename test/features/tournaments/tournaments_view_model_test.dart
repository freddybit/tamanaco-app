import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tamanaco_app/core/network/api_exception.dart';
import 'package:tamanaco_app/core/storage/local_cache_store.dart';
import 'package:tamanaco_app/core/widgets/async_state_view.dart';
import 'package:tamanaco_app/features/tournaments/data/repositories/tournaments_repository.dart';
import 'package:tamanaco_app/features/tournaments/data/services/tournaments_remote_service.dart';
import 'package:tamanaco_app/features/tournaments/domain/models/portal_tournament.dart';
import 'package:tamanaco_app/features/tournaments/presentation/view_models/tournaments_view_model.dart';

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
      cachedAt: DateTime(2026, 12, 30, 12, 0),
    );
  }
}

final class _FakeTournamentsRemoteService extends TournamentsRemoteService {
  _FakeTournamentsRemoteService() : super(dio: Dio());

  List<PortalTournamentSummary> nextMy = const <PortalTournamentSummary>[];
  List<PortalTournamentSummary> nextExplore = const <PortalTournamentSummary>[];
  PortalTournamentDetail? nextDetail;
  ApiException? nextError;

  @override
  Future<List<PortalTournamentSummary>> getMyTournaments() async {
    if (nextError != null) throw nextError!;
    return nextMy;
  }

  @override
  Future<List<PortalTournamentSummary>> getExploreTournaments() async {
    if (nextError != null) throw nextError!;
    return nextExplore;
  }

  @override
  Future<PortalTournamentDetail> getTournamentDetail(int tourKey) async {
    if (nextError != null) throw nextError!;
    return nextDetail!;
  }
}

const _sampleSummary = PortalTournamentSummary(
  tourKey: 10,
  tourName: 'Open Tamanaco',
  status: 'EN CURSO',
  modality: 'SINGLES',
  primaryColor: '#1B5E3A',
  secondaryColor: '#C8A951',
  categoryName: '3ra',
  participantsCount: 16,
  isEnrolled: true,
);

void main() {
  late _FakeCacheStore cacheStore;
  late _FakeTournamentsRemoteService remote;
  late TournamentsRepository repository;
  late TournamentsViewModel viewModel;

  setUp(() {
    cacheStore = _FakeCacheStore();
    remote = _FakeTournamentsRemoteService();
    repository = TournamentsRepository(
      remoteService: remote,
      cacheStore: cacheStore,
    );
    viewModel = TournamentsViewModel(repository: repository);
  });

  test('load fetches my tournaments and caches list', () async {
    remote.nextMy = const <PortalTournamentSummary>[_sampleSummary];

    await viewModel.load();

    expect(viewModel.status, ViewStatus.success);
    expect(viewModel.currentList.length, 1);
    expect(viewModel.currentList.first.tourName, 'Open Tamanaco');
    expect(await cacheStore.readJson('portal_tournaments_my'), isNotNull);
  });

  test('selectTab switches to explore and shows empty when none available', () async {
    remote.nextExplore = const <PortalTournamentSummary>[];

    await viewModel.selectTab(TournamentsTab.explore);

    expect(viewModel.activeTab, TournamentsTab.explore);
    expect(viewModel.status, ViewStatus.empty);
  });

  test('offline fallback returns cached tournament detail on transient error', () async {
    final detailJson = <String, Object?>{
      'tournament': _sampleSummary.toJson(),
      'isEnrolled': true,
      'participations': <Object?>[
        <String, Object?>{'partKey': 1, 'label': 'Carlos Pérez'},
      ],
      'graph': <String, Object?>{'stages': <Object?>[]},
      'globalStandings': <Object?>[],
      'myMatches': <Object?>[],
    };
    await cacheStore.writeJson('portal_tournament_10', detailJson);
    remote.nextError = const ApiException(
      kind: ApiErrorKind.network,
      message: 'Sin conexión',
      statusCode: 0,
    );

    final result = await repository.fetchTournamentDetail(10);

    expect(result.isFromCache, isTrue);
    expect(result.detail.tournament.tourName, 'Open Tamanaco');
    expect(result.detail.participations.length, 1);
  });
}
