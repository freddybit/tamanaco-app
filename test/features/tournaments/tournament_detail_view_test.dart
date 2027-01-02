import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:tamanaco_app/core/network/api_exception.dart';
import 'package:tamanaco_app/core/storage/local_cache_store.dart';
import 'package:tamanaco_app/core/widgets/cache_banner.dart';
import 'package:tamanaco_app/features/matches/domain/models/pending_results.dart';
import 'package:tamanaco_app/features/tournaments/data/repositories/tournaments_repository.dart';
import 'package:tamanaco_app/features/tournaments/data/services/tournaments_remote_service.dart';
import 'package:tamanaco_app/features/tournaments/domain/models/portal_tournament.dart';
import 'package:tamanaco_app/features/tournaments/presentation/view_models/tournaments_view_model.dart';
import 'package:tamanaco_app/features/tournaments/presentation/views/tournament_detail_view.dart';

final class _FakeCacheStore implements LocalCacheStore {
  final Map<String, CacheEntry> _data = <String, CacheEntry>{};

  void seed(String key, Object jsonValue, {DateTime? cachedAt}) {
    _data[key] = CacheEntry(
      payload: jsonEncode(jsonValue),
      cachedAt: cachedAt ?? DateTime(2027, 1, 2, 10, 0),
    );
  }

  @override
  Future<void> clearAll() async => _data.clear();

  @override
  Future<CacheEntry?> readJson(String key) async => _data[key];

  @override
  Future<void> remove(String key) async => _data.remove(key);

  @override
  Future<void> writeJson(String key, Object jsonValue) async {
    seed(key, jsonValue);
  }
}

final class _FakeTournamentsRemoteService extends TournamentsRemoteService {
  _FakeTournamentsRemoteService({this.nextDetail, this.nextError})
      : super(dio: Dio());

  final PortalTournamentDetail? nextDetail;
  final ApiException? nextError;

  @override
  Future<PortalTournamentDetail> getTournamentDetail(int tourKey) async {
    if (nextError != null) throw nextError!;
    return nextDetail!;
  }
}

Map<String, Object?> _sampleDetailJson() => <String, Object?>{
      'tournament': <String, Object?>{
        'tourKey': 7,
        'tourName': 'Open Tamanaco',
        'status': 'IN_PROGRESS',
        'modality': 'SINGLES',
        'primaryColor': '#1C47C6',
        'secondaryColor': '#15803D',
        'tertiaryColor': '#F59E0B',
        'participantsCount': 2,
        'isEnrolled': true,
        'myParticipationKey': 1,
      },
      'isEnrolled': true,
      'myParticipationKey': 1,
      'participations': <Map<String, Object?>>[
        <String, Object?>{'partKey': 1, 'label': 'Carlos Pérez Mendoza'},
        <String, Object?>{'partKey': 2, 'label': 'Luis Alberto Paz'},
      ],
      'stages': <Map<String, Object?>>[
        <String, Object?>{
          'stageKey': 10,
          'stageName': 'Grupo A',
          'format': 'ROUND_ROBIN',
          'parentStageKey': 1,
          'matches': <Map<String, Object?>>[
            <String, Object?>{
              'matchKey': 101,
              'roundNumber': 1,
              'status': 'COMPLETED',
              'sideALabel': 'Carlos Pérez Mendoza',
              'sideBLabel': 'Luis Alberto Paz',
              'stageName': 'Grupo A',
              'scoreLabel': '6-2, 6-4',
              'slot1ParticipationKey': 1,
              'slot2ParticipationKey': 2,
              'winnerParticipationKey': 1,
              'sets': <Map<String, Object?>>[
                <String, Object?>{
                  'setNumber': 1,
                  'gamesPlayerOne': 6,
                  'gamesPlayerTwo': 2,
                },
                <String, Object?>{
                  'setNumber': 2,
                  'gamesPlayerOne': 6,
                  'gamesPlayerTwo': 4,
                },
              ],
            },
          ],
        },
        <String, Object?>{
          'stageKey': 20,
          'stageName': 'Semifinales',
          'format': 'ELIMINATION',
          'matches': <Map<String, Object?>>[
            <String, Object?>{
              'matchKey': 201,
              'roundNumber': 1,
              'status': 'PENDING',
              'sideALabel': 'Carlos Pérez Mendoza',
              'sideBLabel': 'Luis Alberto Paz',
              'stageName': 'Semifinales',
              'slot1ParticipationKey': 1,
              'slot2ParticipationKey': 2,
            },
          ],
        },
      ],
      'standingsByStage': <Map<String, Object?>>[
        <String, Object?>{
          'stageKey': 1,
          'stageName': 'Fase de Grupos',
          'appliedTiebreakers': <String>['POINTS', 'SETS_DIFF'],
          'groups': <Map<String, Object?>>[
            <String, Object?>{
              'groupStageKey': 10,
              'groupName': 'Grupo A',
              'rows': <Map<String, Object?>>[
                <String, Object?>{
                  'participationKey': 1,
                  'position': 1,
                  'label': 'Carlos Pérez Mendoza',
                  'played': 1,
                  'won': 1,
                  'lost': 0,
                  'points': 3,
                  'setsWon': 2,
                  'setsLost': 0,
                  'setsDiff': 2,
                  'gamesWon': 12,
                  'gamesLost': 6,
                  'gamesDiff': 6,
                  'winPct': 100,
                  'qualified': true,
                },
                <String, Object?>{
                  'participationKey': 2,
                  'position': 2,
                  'label': 'Luis Alberto Paz',
                  'played': 1,
                  'won': 0,
                  'lost': 1,
                  'points': 1,
                  'setsWon': 0,
                  'setsLost': 2,
                  'setsDiff': -2,
                  'gamesWon': 6,
                  'gamesLost': 12,
                  'gamesDiff': -6,
                  'winPct': 0,
                },
              ],
            },
          ],
        },
      ],
      'globalStandings': <Map<String, Object?>>[
        <String, Object?>{
          'participationKey': 1,
          'position': 1,
          'label': 'Carlos Pérez Mendoza',
          'played': 1,
          'won': 1,
          'lost': 0,
          'points': 3,
          'gamesDiff': 6,
          'qualified': true,
        },
      ],
      'myMatches': <Map<String, Object?>>[
        <String, Object?>{
          'matchKey': 99,
          'roundNumber': 1,
          'status': 'PENDING',
          'sideALabel': 'Carlos Pérez Mendoza',
          'sideBLabel': 'Luis Alberto Paz',
          'stageName': 'Grupo A',
        },
      ],
    };

PortalTournamentDetail _sampleDetail() => const PortalTournamentDetail(
      tournament: PortalTournamentSummary(
        tourKey: 7,
        tourName: 'Open Tamanaco',
        status: 'IN_PROGRESS',
        modality: 'SINGLES',
        primaryColor: '#1C47C6',
        secondaryColor: '#15803D',
        tertiaryColor: '#F59E0B',
        participantsCount: 2,
        isEnrolled: true,
        myParticipationKey: 1,
      ),
      isEnrolled: true,
      myParticipationKey: 1,
      participations: <PortalParticipant>[
        PortalParticipant(partKey: 1, label: 'Carlos Pérez Mendoza'),
        PortalParticipant(partKey: 2, label: 'Luis Alberto Paz'),
      ],
      stages: <PortalStageSummary>[
        PortalStageSummary(
          stageKey: 10,
          stageName: 'Grupo A',
          format: 'ROUND_ROBIN',
          parentStageKey: 1,
          matches: <PortalStageMatch>[
            PortalStageMatch(
              matchKey: 101,
              roundNumber: 1,
              status: 'COMPLETED',
              sideALabel: 'Carlos Pérez Mendoza',
              sideBLabel: 'Luis Alberto Paz',
              stageName: 'Grupo A',
              scoreLabel: '6-2, 6-4',
              slot1ParticipationKey: 1,
              slot2ParticipationKey: 2,
              winnerParticipationKey: 1,
              sets: <SetScoreInput>[
                SetScoreInput(
                  setNumber: 1,
                  gamesPlayerOne: 6,
                  gamesPlayerTwo: 2,
                ),
                SetScoreInput(
                  setNumber: 2,
                  gamesPlayerOne: 6,
                  gamesPlayerTwo: 4,
                ),
              ],
            ),
          ],
        ),
        PortalStageSummary(
          stageKey: 20,
          stageName: 'Semifinales',
          format: 'ELIMINATION',
          matches: <PortalStageMatch>[
            PortalStageMatch(
              matchKey: 201,
              roundNumber: 1,
              status: 'PENDING',
              sideALabel: 'Carlos Pérez Mendoza',
              sideBLabel: 'Luis Alberto Paz',
              stageName: 'Semifinales',
              slot1ParticipationKey: 1,
              slot2ParticipationKey: 2,
            ),
          ],
        ),
      ],
      standingsByStage: <PortalStageStandings>[
        PortalStageStandings(
          stageKey: 1,
          stageName: 'Fase de Grupos',
          appliedTiebreakers: <String>['POINTS', 'SETS_DIFF'],
          groups: <PortalGroupStandings>[
            PortalGroupStandings(
              groupStageKey: 10,
              groupName: 'Grupo A',
              rows: <PortalStandingRow>[
                PortalStandingRow(
                  participationKey: 1,
                  position: 1,
                  label: 'Carlos Pérez Mendoza',
                  played: 1,
                  won: 1,
                  lost: 0,
                  points: 3,
                  setsWon: 2,
                  setsLost: 0,
                  setsDiff: 2,
                  gamesWon: 12,
                  gamesLost: 6,
                  gamesDiff: 6,
                  winPct: 100,
                  qualified: true,
                ),
                PortalStandingRow(
                  participationKey: 2,
                  position: 2,
                  label: 'Luis Alberto Paz',
                  played: 1,
                  won: 0,
                  lost: 1,
                  points: 1,
                  setsWon: 0,
                  setsLost: 2,
                  setsDiff: -2,
                  gamesWon: 6,
                  gamesLost: 12,
                  gamesDiff: -6,
                  winPct: 0,
                ),
              ],
            ),
          ],
        ),
      ],
      globalStandings: <PortalStandingRow>[
        PortalStandingRow(
          participationKey: 1,
          position: 1,
          label: 'Carlos Pérez Mendoza',
          played: 1,
          won: 1,
          lost: 0,
          points: 3,
          gamesDiff: 6,
          qualified: true,
        ),
      ],
      myMatches: <PortalStageMatch>[
        PortalStageMatch(
          matchKey: 99,
          roundNumber: 1,
          status: 'PENDING',
          sideALabel: 'Carlos Pérez Mendoza',
          sideBLabel: 'Luis Alberto Paz',
          stageName: 'Grupo A',
        ),
      ],
      rawJson: <String, Object?>{},
    );

void main() {
  testWidgets(
      'TournamentDetailView orders tabs Mis partidos -> Grupos -> Tabla -> Llaves -> Inscritos, enforces >=44px targets, dynamic palette, and no overflow at 360px',
      (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final vm = TournamentsViewModel(
      repository: TournamentsRepository(
        remoteService: _FakeTournamentsRemoteService(
          nextDetail: _sampleDetail(),
        ),
        cacheStore: _FakeCacheStore(),
      ),
    );

    await tester.pumpWidget(
      ChangeNotifierProvider<TournamentsViewModel>.value(
        value: vm,
        child: const MaterialApp(
          home: TournamentDetailView(tourKey: 7),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final tabFinder = find.byType(Tab);
    final tabs = tester.widgetList<Tab>(tabFinder).toList();
    expect(
      tabs.map((t) => t.text).toList(),
      const <String>['Mis partidos', 'Grupos', 'Tabla', 'Llaves', 'Inscritos'],
    );

    for (var i = 0; i < tabs.length; i++) {
      final box = tester.renderObject<RenderBox>(tabFinder.at(i));
      expect(box.size.width, greaterThanOrEqualTo(44.0));
      expect(box.size.height, greaterThanOrEqualTo(44.0));
    }

    final appBar = tester.widget<SliverAppBar>(find.byType(SliverAppBar));
    expect(appBar.backgroundColor, const Color(0xFF1C47C6));

    // Mis partidos (initial tab)
    expect(
      find.text('Carlos Pérez Mendoza vs Luis Alberto Paz'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);

    // Grupos
    final gruposTab = find.widgetWithText(Tab, 'Grupos');
    await tester.ensureVisible(gruposTab);
    await tester.pumpAndSettle();
    await tester.tap(gruposTab);
    await tester.pumpAndSettle();
    expect(find.text('Fase de Grupos'), findsOneWidget);
    expect(find.text('Grupo A'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Tabla
    final tablaTab = find.widgetWithText(Tab, 'Tabla');
    await tester.ensureVisible(tablaTab);
    await tester.pumpAndSettle();
    await tester.tap(tablaTab);
    await tester.pumpAndSettle();
    expect(find.text('Pts'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Llaves
    final llavesTab = find.widgetWithText(Tab, 'Llaves');
    await tester.ensureVisible(llavesTab);
    await tester.pumpAndSettle();
    await tester.tap(llavesTab);
    await tester.pumpAndSettle();
    expect(find.text('Semifinales'), findsWidgets);
    expect(tester.takeException(), isNull);

    // Inscritos
    final inscritosTab = find.widgetWithText(Tab, 'Inscritos');
    await tester.ensureVisible(inscritosTab);
    await tester.pumpAndSettle();
    await tester.tap(inscritosTab);
    await tester.pumpAndSettle();
    expect(find.text('Carlos Pérez Mendoza'), findsWidgets);
    expect(find.text('Luis Alberto Paz'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('TournamentDetailView shows CacheBanner when served from cache',
      (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final cache = _FakeCacheStore();
    cache.seed('portal_tournament_7', _sampleDetailJson());

    final vm = TournamentsViewModel(
      repository: TournamentsRepository(
        remoteService: _FakeTournamentsRemoteService(
          nextError: const ApiException(
            kind: ApiErrorKind.network,
            statusCode: 0,
            message: 'Sin conexión a internet.',
          ),
        ),
        cacheStore: cache,
      ),
    );

    await tester.pumpWidget(
      ChangeNotifierProvider<TournamentsViewModel>.value(
        value: vm,
        child: const MaterialApp(
          home: TournamentDetailView(tourKey: 7),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(CacheBanner), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
