import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:tamanaco_app/core/storage/local_cache_store.dart';
import 'package:tamanaco_app/features/directory/data/repositories/directory_repository.dart';
import 'package:tamanaco_app/features/directory/data/services/directory_remote_service.dart';
import 'package:tamanaco_app/features/directory/domain/models/directory_player.dart';
import 'package:tamanaco_app/features/directory/presentation/view_models/directory_view_model.dart';
import 'package:tamanaco_app/features/directory/presentation/views/directory_view.dart';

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

final class _FakeDirectoryRemoteService extends DirectoryRemoteService {
  _FakeDirectoryRemoteService({required this.allPlayers, required this.clubs})
      : super(dio: Dio());

  final List<DirectoryPlayer> allPlayers;
  final List<DirectoryClub> clubs;

  @override
  Future<List<DirectoryPlayer>> listDirectory({
    String? search,
    String? sex,
    int? clubKey,
  }) async {
    final query = (search ?? '').trim().toLowerCase();
    return allPlayers.where((player) {
      if (query.isNotEmpty && !player.fullName.toLowerCase().contains(query)) {
        return false;
      }
      if (sex != null && player.sex != sex) {
        return false;
      }
      if (clubKey != null && !player.clubs.any((c) => c.clubKey == clubKey)) {
        return false;
      }
      return true;
    }).toList(growable: false);
  }

  @override
  Future<List<DirectoryClub>> getClubs() async => clubs;
}

const _samplePlayers = <DirectoryPlayer>[
  DirectoryPlayer(
    profileKey: 1,
    fullName: 'Carlos Pérez',
    sex: 'M',
    clubs: <DirectoryClub>[DirectoryClub(clubKey: 1, clubName: 'Tamanaco')],
    tennisCategories: <DirectoryCategory>[],
  ),
  DirectoryPlayer(
    profileKey: 2,
    fullName: 'María López',
    sex: 'F',
    clubs: <DirectoryClub>[DirectoryClub(clubKey: 2, clubName: 'Lagunita')],
    tennisCategories: <DirectoryCategory>[],
  ),
];

const _manyClubs = <DirectoryClub>[
  DirectoryClub(clubKey: 1, clubName: 'Tamanaco'),
  DirectoryClub(clubKey: 2, clubName: 'Lagunita'),
  DirectoryClub(clubKey: 3, clubName: 'Valle Arriba'),
  DirectoryClub(clubKey: 4, clubName: 'Caracas Country'),
  DirectoryClub(clubKey: 5, clubName: 'Altamira Tennis'),
  DirectoryClub(clubKey: 6, clubName: 'Izcaragua'),
];

void main() {
  testWidgets(
    'DirectoryView replaces ChoiceChips with drill-down modal supporting Sex and Club filters at 360x800',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final vm = DirectoryViewModel(
        repository: DirectoryRepository(
          remoteService: _FakeDirectoryRemoteService(
            allPlayers: _samplePlayers,
            clubs: const <DirectoryClub>[
              DirectoryClub(clubKey: 1, clubName: 'Tamanaco'),
              DirectoryClub(clubKey: 2, clubName: 'Lagunita'),
            ],
          ),
          cacheStore: _FakeCacheStore(),
        ),
      );
      await vm.load();

      await tester.pumpWidget(
        ChangeNotifierProvider<DirectoryViewModel>.value(
          value: vm,
          child: const MaterialApp(
            home: DirectoryView(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byType(ChoiceChip), findsNothing);

      final filterButton =
          find.byKey(const ValueKey<String>('directory-filter-button'));
      expect(filterButton, findsOneWidget);
      expect(
        find.descendant(
          of: filterButton,
          matching: find.byIcon(Icons.tune_rounded),
        ),
        findsOneWidget,
      );
      expect(tester.getSize(filterButton).height, greaterThanOrEqualTo(44));
      expect(find.text('Carlos Pérez'), findsOneWidget);
      expect(find.text('María López'), findsOneWidget);

      // Open modal -> root level shows Sexo and Club.
      await tester.tap(filterButton);
      await tester.pumpAndSettle();
      final sexCategory =
          find.byKey(const ValueKey<String>('filter-category-sex'));
      final clubCategory =
          find.byKey(const ValueKey<String>('filter-category-club'));
      expect(
        find.descendant(of: sexCategory, matching: find.text('Sexo')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: sexCategory, matching: find.text('Todos')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: clubCategory, matching: find.text('Club')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: clubCategory,
          matching: find.text('Todos los clubes'),
        ),
        findsOneWidget,
      );

      // Drill into Sexo -> pick Femenino -> go Back.
      await tester.tap(sexCategory);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('filter-option-sex-F')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('filter-sheet-back')));
      await tester.pumpAndSettle();

      expect(
        find.descendant(of: sexCategory, matching: find.text('Femenino')),
        findsOneWidget,
      );

      // Drill into Club -> pick Lagunita -> Aplicar.
      await tester.tap(clubCategory);
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey<String>('filter-option-club-2')),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey<String>('filter-sheet-apply')),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(vm.sexFilter, 'F');
      expect(vm.clubFilter, 2);
      expect(vm.activeFilterCount, 2);
      expect(find.text('Femenino · Lagunita'), findsOneWidget);
      expect(find.text('María López'), findsOneWidget);
      expect(find.text('Carlos Pérez'), findsNothing);

      // Reopen modal -> Limpiar -> Aplicar restores all players.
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

      expect(vm.sexFilter, isNull);
      expect(vm.clubFilter, isNull);
      expect(vm.activeFilterCount, 0);
      expect(find.text('Carlos Pérez'), findsOneWidget);
      expect(find.text('María López'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'DirectoryView drill-down Club category shows internal quick search when >= 6 clubs at 360x800',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final vm = DirectoryViewModel(
        repository: DirectoryRepository(
          remoteService: _FakeDirectoryRemoteService(
            allPlayers: _samplePlayers,
            clubs: _manyClubs,
          ),
          cacheStore: _FakeCacheStore(),
        ),
      );
      await vm.load();

      await tester.pumpWidget(
        ChangeNotifierProvider<DirectoryViewModel>.value(
          value: vm,
          child: const MaterialApp(
            home: DirectoryView(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(
        find.byKey(const ValueKey<String>('directory-filter-button')),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey<String>('filter-category-club')),
      );
      await tester.pumpAndSettle();

      final searchField =
          find.byKey(const ValueKey<String>('filter-search-club'));
      expect(searchField, findsOneWidget);
      await tester.enterText(searchField, 'lagun');
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(
        find.byKey(const ValueKey<String>('filter-option-club-2')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('filter-option-club-3')),
        findsNothing,
      );

      await tester.tap(
        find.byKey(const ValueKey<String>('filter-option-club-2')),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey<String>('filter-sheet-apply')),
      );
      await tester.pumpAndSettle();

      expect(vm.clubFilter, 2);
      expect(find.text('María López'), findsOneWidget);
      expect(find.text('Carlos Pérez'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}
