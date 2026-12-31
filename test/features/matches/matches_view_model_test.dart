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
  List<Map<String, Object?>> nextMyTournaments = const <Map<String, Object?>>[];
  ApiException? nextError;
  bool confirmed = false;
  bool updated = false;
  String? disputedReason;

  @override
  Future<PendingResultsPayload> getPendingResults() async {
    if (nextError != null) throw nextError!;
    return nextPayload;
  }

  @override
  Future<List<Map<String, Object?>>> getMyTournamentsRaw() async {
    if (nextError != null) throw nextError!;
    return nextMyTournaments;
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
  Future<void> updateProposal({
    required int tourKey,
    required int matchKey,
    required String status,
    int? winnerSlot,
    List<SetScoreInput>? sets,
  }) async {
    if (nextError != null) throw nextError!;
    updated = true;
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

  test('MatchProposalSummary formats proposedSets and round-trips for editing', () {
    final proposal = MatchProposalSummary.fromJson(<String, Object?>{
      'proposalKey': 12,
      'status': 'PENDING',
      'proposerSlot': 1,
      'proposedStatus': 'COMPLETED',
      'proposedWinnerSlot': 1,
      'proposedSets': <Object?>[
        <String, Object?>{
          'setNumber': 1,
          'gamesPlayerOne': 7,
          'gamesPlayerTwo': 6,
          'tieBreak': true,
          'tiePlayerOne': 7,
          'tiePlayerTwo': 5,
        },
        <String, Object?>{
          'setNumber': 2,
          'gamesPlayerOne': 6,
          'gamesPlayerTwo': 3,
        },
      ],
    });
    expect(proposal.scoreFormatted, '7-6(5), 6-3');
    expect(proposal.winnerSlot, 1);
    expect(proposal.proposedSets.length, 2);

    final roundTripped = MatchProposalSummary.fromJson(proposal.toJson());
    expect(roundTripped.proposedSets.length, 2);
    expect(roundTripped.proposedSets.first.tieBreak, isTrue);
    expect(roundTripped.proposedSets.first.tiePlayerTwo, 5);

    const setInput = SetScoreInput(
      setNumber: 1,
      gamesPlayerOne: 6,
      gamesPlayerTwo: 4,
    );
    expect(setInput.toJson(), <String, Object?>{
      'setNumber': 1,
      'gamesPlayerOne': 6,
      'gamesPlayerTwo': 4,
    });
  });

  test('updateProposal invokes PATCH remote method and reloads', () async {
    remote.nextPayload = const PendingResultsPayload.empty();
    final ok = await viewModel.updateProposal(
      tourKey: 10,
      matchKey: 99,
      status: 'COMPLETED',
      sets: const <SetScoreInput>[
        SetScoreInput(setNumber: 1, gamesPlayerOne: 6, gamesPlayerTwo: 2),
      ],
    );

    expect(ok, isTrue);
    expect(remote.updated, isTrue);
  });

  test('load extracts pending-to-play matches excluding active proposals and BYEs', () async {
    remote.nextPayload = const PendingResultsPayload(
      awaitingMyConfirmation: <PendingResultItem>[_sampleItem],
      submittedByMe: <PendingResultItem>[],
      disputed: <PendingResultItem>[],
      totalActionable: 1,
    );
    remote.nextMyTournaments = <Map<String, Object?>>[
      <String, Object?>{
        'tourKey': 10,
        'tourName': 'Open Tamanaco',
        'modality': 'SINGLES',
        'primaryColor': '#1C47C6',
        'secondaryColor': '#15803D',
        'myParticipationKey': 7,
        'stages': <Object?>[
          <String, Object?>{
            'stageName': 'Grupo A',
            'matches': <Object?>[
              // Match 99 has active proposal -> excluded from "Por jugar"
              <String, Object?>{
                'matchKey': 99,
                'roundNumber': 2,
                'status': 'PENDING',
                'isBye': false,
                'slots': <Object?>[
                  <String, Object?>{'slotNumber': 1, 'participationKey': 8, 'label': 'Rival'},
                  <String, Object?>{'slotNumber': 2, 'participationKey': 7, 'label': 'Yo'},
                ],
              },
              // Match 100 is unplayed & mine -> included
              <String, Object?>{
                'matchKey': 100,
                'roundNumber': 3,
                'status': 'PENDING',
                'isBye': false,
                'pitchName': 'Cancha 2',
                'slots': <Object?>[
                  <String, Object?>{'slotNumber': 1, 'participationKey': 7, 'label': 'Yo'},
                  <String, Object?>{'slotNumber': 2, 'participationKey': 9, 'label': 'Luis Paz'},
                ],
              },
              // Match 101 is BYE -> excluded
              <String, Object?>{
                'matchKey': 101,
                'roundNumber': 1,
                'status': 'PENDING',
                'isBye': true,
                'slots': <Object?>[
                  <String, Object?>{'slotNumber': 1, 'participationKey': 7, 'label': 'Yo'},
                ],
              },
              // Match 102 is COMPLETED -> excluded
              <String, Object?>{
                'matchKey': 102,
                'roundNumber': 1,
                'status': 'COMPLETED',
                'isBye': false,
                'slots': <Object?>[
                  <String, Object?>{'slotNumber': 1, 'participationKey': 7, 'label': 'Yo'},
                  <String, Object?>{'slotNumber': 2, 'participationKey': 10, 'label': 'Otro'},
                ],
              },
            ],
          },
        ],
      },
    ];

    await viewModel.load();

    expect(viewModel.totalActionable, 1);
    expect(viewModel.toPlayCount, 1);
    expect(viewModel.upcomingMatches.first.matchKey, 100);
    expect(viewModel.upcomingMatches.first.pitchName, 'Cancha 2');
    expect(viewModel.status, ViewStatus.success);
    expect(await cacheStore.readJson('portal_pending_results'), isNotNull);
    expect(await cacheStore.readJson('portal_upcoming_matches'), isNotNull);

    viewModel.selectTab(MatchesTab.results);
    expect(viewModel.status, ViewStatus.success);
  });

  test('statusForTab returns independent status when one tab is empty', () async {
    remote.nextPayload = const PendingResultsPayload(
      awaitingMyConfirmation: <PendingResultItem>[_sampleItem],
      submittedByMe: <PendingResultItem>[],
      disputed: <PendingResultItem>[],
      totalActionable: 1,
    );
    remote.nextMyTournaments = const <Map<String, Object?>>[];

    await viewModel.load();

    expect(viewModel.statusForTab(MatchesTab.toPlay), ViewStatus.empty);
    expect(viewModel.statusForTab(MatchesTab.results), ViewStatus.success);
    expect(viewModel.status, ViewStatus.empty);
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

  test('offline fallback returns cached pending results and upcoming matches', () async {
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

    viewModel.selectTab(MatchesTab.results);
    expect(viewModel.status, ViewStatus.success);
    expect(viewModel.isFromCache, isTrue);
    expect(viewModel.totalActionable, 1);
  });
}
