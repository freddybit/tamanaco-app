import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:tamanaco_app/core/storage/local_cache_store.dart';
import 'package:tamanaco_app/features/matches/data/repositories/matches_repository.dart';
import 'package:tamanaco_app/features/matches/data/services/matches_remote_service.dart';
import 'package:tamanaco_app/features/matches/domain/models/pending_results.dart';
import 'package:tamanaco_app/features/matches/presentation/view_models/matches_view_model.dart';
import 'package:tamanaco_app/features/matches/presentation/views/pending_results_view.dart';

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
      cachedAt: DateTime(2026, 12, 31, 10, 0),
    );
  }
}

final class _FakeMatchesRemoteService extends MatchesRemoteService {
  _FakeMatchesRemoteService() : super(dio: Dio());

  PendingResultsPayload nextPayload = const PendingResultsPayload.empty();
  List<Map<String, Object?>> nextMyTournaments = const <Map<String, Object?>>[];

  @override
  Future<PendingResultsPayload> getPendingResults() async => nextPayload;

  @override
  Future<List<Map<String, Object?>>> getMyTournamentsRaw() async =>
      nextMyTournaments;
}

List<Map<String, Object?>> _sampleTournaments() => <Map<String, Object?>>[
      <String, Object?>{
        'tourKey': 10,
        'tourName': 'Open Tamanaco',
        'modality': 'SINGLES',
        'primaryColor': '#1C47C6',
        'secondaryColor': '#15803D',
        'myParticipationKey': 7,
        'stages': <Object?>[
          <String, Object?>{
            'tournamentStageKey': 100,
            'stageName': 'Grupo A',
            'matches': <Object?>[
              <String, Object?>{
                'matchKey': 101,
                'roundNumber': 1,
                'status': 'PENDING',
                'isBye': false,
                'scheduledAt': '2026-12-31T18:00:00.000Z',
                'pitchName': 'Cancha 1',
                'slots': <Object?>[
                  <String, Object?>{'slotNumber': 1, 'participationKey': 7, 'label': 'Ana Gómez'},
                  <String, Object?>{'slotNumber': 2, 'participationKey': 8, 'label': 'Rival Uno'},
                ],
              },
              <String, Object?>{
                'matchKey': 102,
                'roundNumber': 2,
                'status': 'PENDING',
                'isBye': false,
                'scheduledAt': '2027-01-01T18:00:00.000Z',
                'pitchName': 'Cancha 2',
                'slots': <Object?>[
                  <String, Object?>{'slotNumber': 1, 'participationKey': 7, 'label': 'Ana Gómez'},
                  <String, Object?>{'slotNumber': 2, 'participationKey': 9, 'label': 'Rival Dos'},
                ],
              },
            ],
          },
        ],
      },
      <String, Object?>{
        'tourKey': 20,
        'tourName': 'Copa Navidad',
        'modality': 'SINGLES',
        'primaryColor': '#15803D',
        'secondaryColor': '#041162',
        'myParticipationKey': 30,
        'stages': <Object?>[
          <String, Object?>{
            'tournamentStageKey': 200,
            'stageName': 'Cuartos',
            'matches': <Object?>[
              <String, Object?>{
                'matchKey': 201,
                'roundNumber': 1,
                'status': 'IN_PROGRESS',
                'isBye': false,
                'scheduledAt': '2027-01-02T18:00:00.000Z',
                'pitchName': 'Cancha Central',
                'slots': <Object?>[
                  <String, Object?>{'slotNumber': 1, 'participationKey': 30, 'label': 'Ana Gómez'},
                  <String, Object?>{'slotNumber': 2, 'participationKey': 31, 'label': 'Rival Tres'},
                ],
              },
            ],
          },
        ],
      },
    ];

void main() {
  testWidgets(
    'PendingResultsView replaces ChoiceChips with drill-down filter modal at 360x800',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final remote = _FakeMatchesRemoteService()
        ..nextMyTournaments = _sampleTournaments();
      final vm = MatchesViewModel(
        repository: MatchesRepository(
          remoteService: remote,
          cacheStore: _FakeCacheStore(),
        ),
      );
      await vm.load();

      await tester.pumpWidget(
        ChangeNotifierProvider<MatchesViewModel>.value(
          value: vm,
          child: const MaterialApp(
            home: PendingResultsView(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Zero layout overflow or infinite height exceptions.
      expect(tester.takeException(), isNull);

      // No horizontal ChoiceChips; compact filter trigger button >= 44px height.
      expect(find.byType(ChoiceChip), findsNothing);
      final filterButton =
          find.byKey(const ValueKey<String>('upcoming-filter-button'));
      expect(filterButton, findsOneWidget);
      expect(find.descendant(of: filterButton, matching: find.byIcon(Icons.tune_rounded)), findsOneWidget);
      expect(find.text('Todos (3)'), findsOneWidget);
      expect(tester.getSize(filterButton).height, greaterThanOrEqualTo(44));

      // All 3 matches visible (scroll to verify below-the-fold card 3 renders cleanly).
      expect(find.text('Ana Gómez vs Rival Uno'), findsOneWidget);
      expect(find.text('Ana Gómez vs Rival Dos'), findsOneWidget);
      final listView = find.byKey(const PageStorageKey<String>('matches-upcoming-list'));
      await tester.scrollUntilVisible(
        find.text('Ana Gómez vs Rival Tres'),
        200,
        scrollable: find.descendant(of: listView, matching: find.byType(Scrollable)),
      );
      expect(find.text('Ana Gómez vs Rival Tres'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Open drill-down filter modal -> root level shows Torneo / Todos.
      await tester.tap(filterButton);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final tourCategory =
          find.byKey(const ValueKey<String>('filter-category-tournament'));
      expect(tourCategory, findsOneWidget);
      expect(
        find.descendant(of: tourCategory, matching: find.text('Torneo')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: tourCategory, matching: find.text('Todos')),
        findsOneWidget,
      );

      // Drill into Torneo -> verify back button, counters, select Copa Navidad, and Aplicar.
      await tester.tap(tourCategory);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('filter-sheet-back')),
        findsOneWidget,
      );
      final copaOption =
          find.byKey(const ValueKey<String>('filter-option-tournament-20'));
      final openOption =
          find.byKey(const ValueKey<String>('filter-option-tournament-10'));
      expect(
        find.descendant(of: copaOption, matching: find.text('Copa Navidad')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: openOption, matching: find.text('Open Tamanaco')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: copaOption, matching: find.text('1')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: openOption, matching: find.text('2')),
        findsOneWidget,
      );

      await tester.tap(
        find.byKey(const ValueKey<String>('filter-option-tournament-20')),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey<String>('filter-sheet-apply')),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(vm.selectedTourKey, 20);
      expect(vm.activeFilterCount, 1);
      expect(find.text('Copa Navidad (1)'), findsOneWidget);
      expect(find.text('Ana Gómez vs Rival Tres'), findsOneWidget);
      expect(find.text('Ana Gómez vs Rival Uno'), findsNothing);
      expect(find.text('Ana Gómez vs Rival Dos'), findsNothing);

      // Reopen modal -> Limpiar -> Aplicar restores all 3 matches.
      await tester.tap(filterButton);
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey<String>('filter-sheet-clear')),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey<String>('filter-sheet-apply')),
      );
      await tester.pumpAndSettle();

      expect(vm.selectedTourKey, isNull);
      expect(find.text('Todos (3)'), findsOneWidget);
      expect(find.text('Ana Gómez vs Rival Uno'), findsOneWidget);
      expect(find.text('Ana Gómez vs Rival Dos'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Ana Gómez vs Rival Tres'),
        200,
        scrollable: find.descendant(of: listView, matching: find.byType(Scrollable)),
      );
      expect(find.text('Ana Gómez vs Rival Tres'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Filter to Copa Navidad, then reload without Copa Navidad -> auto-resets to Todos.
      await tester.tap(filterButton);
      await tester.pumpAndSettle();
      await tester.tap(tourCategory);
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey<String>('filter-option-tournament-20')),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey<String>('filter-sheet-apply')),
      );
      await tester.pumpAndSettle();

      remote.nextMyTournaments = <Map<String, Object?>>[
        _sampleTournaments().first,
      ];
      await vm.load();
      await tester.pumpAndSettle();

      expect(vm.selectedTourKey, isNull);
      expect(find.text('Todos (2)'), findsOneWidget);
      expect(find.text('Ana Gómez vs Rival Uno'), findsOneWidget);
      expect(find.text('Ana Gómez vs Rival Dos'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
