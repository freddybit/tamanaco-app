import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tamanaco_app/core/network/api_exception.dart';
import 'package:tamanaco_app/core/storage/local_cache_store.dart';
import 'package:tamanaco_app/core/widgets/async_state_view.dart';
import 'package:tamanaco_app/features/matches/data/repositories/matches_repository.dart';
import 'package:tamanaco_app/features/matches/data/services/matches_remote_service.dart';
import 'package:tamanaco_app/features/matches/domain/models/pending_results.dart';
import 'package:tamanaco_app/features/matches/presentation/view_models/matches_view_model.dart';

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
      cachedAt: DateTime(2026, 12, 30, 14, 0),
    );
  }
}

final class _FakeMatchesRemoteService extends MatchesRemoteService {
  _FakeMatchesRemoteService() : super(dio: Dio());

  PendingResultsPayload nextPayload = const PendingResultsPayload.empty();
  ApiException? nextError;
  bool confirmed = false;
  String? disputedReason;

  @override
  Future<PendingResultsPayload> getPendingResults() async {
    if (nextError != null) throw nextError!;
    return nextPayload;
  }

  @override
  Future<void> confirmProposal({
    required int tourKey,
    required int matchKey,
  }) async {
    if (nextError != null) throw nextError!;
    confirmed = true;
  }

  @override
  Future<void> disputeProposal({
    required int tourKey,
    required int matchKey,
    required String disputeReason,
  }) async {
    if (nextError != null) throw nextError!;
    disputedReason = disputeReason;
  }
}

const _sampleItem = PendingResultItem(
  tourKey: 10,
  tourName: 'Open Tamanaco',
  modality: 'SINGLES',
  stageName: 'Grupo A',
  roundNumber: 2,
  matchKey: 99,
  matchStatus: 'PENDIENTE',
  mySlot: 2,
  slot1Label: 'Carlos Pérez',
  slot2Label: 'Ana Gómez',
  proposal: MatchProposalSummary(
    proposalKey: 5,
    status: 'PENDING',
    proposerSlot: 1,
    scoreFormatted: '6-4, 7-5',
  ),
);

void main() {
  late _FakeCacheStore cacheStore;
  late _FakeMatchesRemoteService remote;
  late MatchesRepository repository;
  late MatchesViewModel viewModel;

  setUp(() {
    cacheStore = _FakeCacheStore();
    remote = _FakeMatchesRemoteService();
    repository = MatchesRepository(
      remoteService: remote,
      cacheStore: cacheStore,
    );
    viewModel = MatchesViewModel(repository: repository);
  });

  test('load populates actionable count and caches payload', () async {
    remote.nextPayload = const PendingResultsPayload(
      awaitingMyConfirmation: <PendingResultItem>[_sampleItem],
      submittedByMe: <PendingResultItem>[],
      disputed: <PendingResultItem>[],
      totalActionable: 1,
    );

    await viewModel.load();

    expect(viewModel.status, ViewStatus.success);
    expect(viewModel.totalActionable, 1);
    expect(viewModel.isFromCache, isFalse);
    expect(await cacheStore.readJson('portal_pending_results'), isNotNull);
  });

  test('confirmProposal and disputeProposal invoke remote and reload', () async {
    remote.nextPayload = const PendingResultsPayload.empty();

    final okConfirm = await viewModel.confirmProposal(_sampleItem);
    final okDispute = await viewModel.disputeProposal(_sampleItem, 'Marcador erróneo');

    expect(okConfirm, isTrue);
    expect(remote.confirmed, isTrue);
    expect(okDispute, isTrue);
    expect(remote.disputedReason, 'Marcador erróneo');
    expect(viewModel.status, ViewStatus.empty);
  });

  test('offline fallback returns cached pending results', () async {
    const cached = PendingResultsPayload(
      awaitingMyConfirmation: <PendingResultItem>[_sampleItem],
      submittedByMe: <PendingResultItem>[],
      disputed: <PendingResultItem>[],
      totalActionable: 1,
    );
    await cacheStore.writeJson('portal_pending_results', cached.toJson());
    remote.nextError = const ApiException(
      kind: ApiErrorKind.network,
      message: 'Sin conexión',
      statusCode: 0,
    );

    await viewModel.load();

    expect(viewModel.status, ViewStatus.success);
    expect(viewModel.isFromCache, isTrue);
    expect(viewModel.totalActionable, 1);
  });
}
