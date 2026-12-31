import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:tamanaco_app/core/network/api_exception.dart';
import 'package:tamanaco_app/core/network/connectivity_service.dart';
import 'package:tamanaco_app/core/storage/local_cache_store.dart';
import 'package:tamanaco_app/features/profile/data/dtos/profile_dtos.dart';
import 'package:tamanaco_app/features/profile/data/repositories/profile_repository.dart';
import 'package:tamanaco_app/features/profile/data/services/profile_photo_picker_service.dart';
import 'package:tamanaco_app/features/profile/data/services/profile_remote_service.dart';
import 'package:tamanaco_app/features/profile/domain/models/player_profile.dart';
import 'package:tamanaco_app/features/profile/presentation/view_models/profile_view_model.dart';
import 'package:tamanaco_app/features/profile/presentation/views/profile_sheets.dart';
import 'package:tamanaco_app/features/profile/presentation/views/profile_view.dart';

// 1x1 transparent PNG bytes so Image.memory decodes cleanly in widget tests.
final Uint8List _kTinyPng = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
);

final class _FakeConnectivity implements Connectivity {
  _FakeConnectivity({required this.online});

  final bool online;
  final _controller = StreamController<List<ConnectivityResult>>.broadcast();

  @override
  Future<List<ConnectivityResult>> checkConnectivity() async => online
      ? <ConnectivityResult>[ConnectivityResult.wifi]
      : <ConnectivityResult>[ConnectivityResult.none];

  @override
  Stream<List<ConnectivityResult>> get onConnectivityChanged =>
      _controller.stream;
}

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

final class _FakePhotoPicker implements ProfilePhotoPicker {
  CompressedPhotoData? nextPhoto;
  ApiException? nextError;

  @override
  Future<CompressedPhotoData?> pickAndCompress(ProfilePhotoSource source) async {
    if (nextError != null) throw nextError!;
    return nextPhoto;
  }
}

final class _FakeProfileRemoteService extends ProfileRemoteService {
  _FakeProfileRemoteService() : super(dio: Dio());

  PlayerProfile? nextProfile;
  PlayerProfile? nextUpdatedProfile;
  PlayerMatchHistory? nextHistory;
  List<PlayerPlaceOption> nextPlaces = const <PlayerPlaceOption>[];
  List<PlayerClubOption> nextClubs = const <PlayerClubOption>[];
  ApiException? uploadError;
  UpdateMyProfileRequestDto? lastUpdateDto;

  @override
  Future<PlayerProfile> getMyProfile() async => nextProfile!;

  @override
  Future<PlayerMatchHistory> getMyMatchHistory() async => nextHistory!;

  @override
  Future<List<PlayerPlaceOption>> getPlaces() async => nextPlaces;

  @override
  Future<List<PlayerClubOption>> getClubs() async => nextClubs;

  @override
  Future<PresignUploadResponseDto> presignPlayerPhotoUpload({
    required int fileSize,
  }) async {
    if (uploadError != null) throw uploadError!;
    return const PresignUploadResponseDto(
      mediaKey: 11,
      objectKey: 'players/new-photo.webp',
      uploadUrl: 'https://storage.example.com/signed',
      publicUrl: 'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
      contentType: 'image/webp',
      expiresIn: 300,
    );
  }

  @override
  Future<void> uploadBytesToPresignedUrl({
    required String uploadUrl,
    required Uint8List bytes,
    String contentType = 'image/webp',
    void Function(double progress)? onProgress,
  }) async {
    if (uploadError != null) throw uploadError!;
    onProgress?.call(1.0);
  }

  @override
  Future<PlayerProfile> updateMyProfile(UpdateMyProfileRequestDto request) async {
    lastUpdateDto = request;
    return nextUpdatedProfile ?? nextProfile!;
  }
}

const _placesCatalog = <PlayerPlaceOption>[
  PlayerPlaceOption(placeKey: 1, name: 'Venezuela', type: 'País'),
  PlayerPlaceOption(placeKey: 2, name: 'Distrito Capital', type: 'Estado', parentPlaceKey: 1),
  PlayerPlaceOption(placeKey: 17, name: 'Miranda', type: 'Estado', parentPlaceKey: 1),
  PlayerPlaceOption(placeKey: 27, name: 'Libertador', type: 'Municipio', parentPlaceKey: 2),
  PlayerPlaceOption(placeKey: 201, name: 'Baruta', type: 'Municipio', parentPlaceKey: 17),
  PlayerPlaceOption(placeKey: 202, name: 'Chacao', type: 'Municipio', parentPlaceKey: 17),
];

PlayerProfile _sampleProfile({
  int? placeKey = 201,
  String? placeName = 'Baruta, Miranda',
  String? photoOne,
  String? photoOneUrl,
  String? photoTwo,
  String? photoTwoUrl,
}) =>
    PlayerProfile(
      profileKey: 7,
      firstName: 'Ana',
      firstLastname: 'Gómez',
      sex: 'Femenino',
      placeKey: placeKey,
      placeName: placeName,
      photoOne: photoOne,
      photoOneUrl: photoOneUrl,
      photoTwo: photoTwo,
      photoTwoUrl: photoTwoUrl,
      isActive: true,
    );

PlayerMatchHistory _sampleHistory() => const PlayerMatchHistory(
      profileKey: 7,
      summary: PlayerMatchHistorySummary(
        total: 0,
        played: 0,
        won: 0,
        lost: 0,
        pending: 0,
        byes: 0,
        currentWinStreak: 0,
        bestWinStreak: 0,
      ),
      matches: <PlayerMatchHistoryItem>[],
    );

Future<void> _openSheet(
  WidgetTester tester, {
  required ProfileViewModel vm,
  required ConnectivityService connectivity,
  required PlayerProfile profile,
  List<PlayerPlaceOption> places = const <PlayerPlaceOption>[],
}) async {
  tester.view.physicalSize = const Size(360, 800);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<ProfileViewModel>.value(value: vm),
        ChangeNotifierProvider<ConnectivityService>.value(value: connectivity),
      ],
      child: MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => Center(
              child: ElevatedButton(
                onPressed: () => showEditProfileSheet(
                  context,
                  profile,
                  places: places,
                ),
                child: const Text('Abrir'),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Abrir'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'EditProfileSheet cascades Estado -> Municipio, clears municipality on state change, and saves place_placeKey',
    (tester) async {
      final remote = _FakeProfileRemoteService()
        ..nextProfile = _sampleProfile()
        ..nextHistory = _sampleHistory()
        ..nextPlaces = _placesCatalog;
      final vm = ProfileViewModel(
        repository: ProfileRepository(
          remoteService: remote,
          cacheStore: _FakeCacheStore(),
        ),
        photoPicker: _FakePhotoPicker(),
      );
      await vm.load();
      final connectivity = ConnectivityService(
        connectivity: _FakeConnectivity(online: true),
      );
      addTearDown(connectivity.dispose);

      await _openSheet(
        tester,
        vm: vm,
        connectivity: connectivity,
        profile: vm.profile!,
        places: _placesCatalog,
      );

      expect(tester.takeException(), isNull);

      final stateDropdown = find.byKey(const ValueKey<String>('profile-state-dropdown'));
      await tester.ensureVisible(stateDropdown);
      await tester.pumpAndSettle();

      // Preselected Miranda (17) -> Baruta (201).
      expect(find.text('Miranda'), findsWidgets);
      expect(find.text('Baruta'), findsWidgets);

      // Change Estado to Distrito Capital (2) -> municipality clears without crash.
      await tester.tap(stateDropdown);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Distrito Capital').last);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      // Open Municipio dropdown and verify only Libertador is listed under Distrito Capital.
      final municipalityDropdown = find.byKey(
        const ValueKey<String>('profile-municipality-dropdown-2'),
      );
      await tester.ensureVisible(municipalityDropdown);
      await tester.tap(municipalityDropdown);
      await tester.pumpAndSettle();
      expect(find.text('Baruta'), findsNothing);
      await tester.tap(find.text('Libertador').last);
      await tester.pumpAndSettle();

      // Save changes and confirm place_placeKey == 27 and untouched photos omitted.
      final saveBtn = find.text('Guardar cambios');
      await tester.ensureVisible(saveBtn);
      await tester.tap(saveBtn);
      await tester.pumpAndSettle();

      expect(remote.lastUpdateDto?.includePlaceKey, isTrue);
      expect(remote.lastUpdateDto?.placeKey, 27);
      expect(remote.lastUpdateDto?.includePhotoOne, isFalse);
      expect(remote.lastUpdateDto?.includePhotoTwo, isFalse);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'EditProfileSheet handles empty places fallback offline and disables photo actions with OfflineGuard',
    (tester) async {
      final remote = _FakeProfileRemoteService()
        ..nextProfile = _sampleProfile(
          photoOne: 'players/existing.webp',
          photoOneUrl: null,
        )
        ..nextHistory = _sampleHistory()
        ..nextPlaces = const <PlayerPlaceOption>[];
      final vm = ProfileViewModel(
        repository: ProfileRepository(
          remoteService: remote,
          cacheStore: _FakeCacheStore(),
        ),
        photoPicker: _FakePhotoPicker(),
      );
      await vm.load();
      final connectivity = ConnectivityService(
        connectivity: _FakeConnectivity(online: false),
      );
      addTearDown(connectivity.dispose);

      await _openSheet(
        tester,
        vm: vm,
        connectivity: connectivity,
        profile: vm.profile!,
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(
        find.text('Necesitas conexión a internet para cambiar o eliminar fotos.'),
        findsOneWidget,
      );
      final pick1 = tester.widget<OutlinedButton>(
        find.byKey(const ValueKey<String>('profile-photo-pick-1')),
      );
      expect(pick1.onPressed, isNull);

      final fallbackText = find.text('Baruta, Miranda');
      await tester.ensureVisible(fallbackText);
      expect(fallbackText, findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'EditProfileSheet adds Foto 1, reverts on upload error, and removes Foto 2 as explicit null',
    (tester) async {
      final tinyDataUrl = 'data:image/png;base64,${base64Encode(_kTinyPng)}';
      final picker = _FakePhotoPicker();
      final remote = _FakeProfileRemoteService()
        ..nextProfile = _sampleProfile(
          photoTwo: 'players/two.webp',
          photoTwoUrl: tinyDataUrl,
        )
        ..nextHistory = _sampleHistory()
        ..nextPlaces = _placesCatalog;
      final vm = ProfileViewModel(
        repository: ProfileRepository(
          remoteService: remote,
          cacheStore: _FakeCacheStore(),
        ),
        photoPicker: picker,
      );
      await vm.load();
      final connectivity = ConnectivityService(
        connectivity: _FakeConnectivity(online: true),
      );
      addTearDown(connectivity.dispose);

      await _openSheet(
        tester,
        vm: vm,
        connectivity: connectivity,
        profile: vm.profile!,
        places: _placesCatalog,
      );
      expect(tester.takeException(), isNull);

      // Verify tap targets >= 44px for photo buttons.
      expect(
        tester.getSize(find.byKey(const ValueKey<String>('profile-photo-pick-1'))).height,
        greaterThanOrEqualTo(44),
      );
      expect(
        tester.getSize(find.byKey(const ValueKey<String>('profile-photo-remove-2'))).height,
        greaterThanOrEqualTo(44),
      );

      // 1) Upload failure on Foto 1 shows error and keeps slot clean/reverted.
      picker.nextPhoto = CompressedPhotoData(bytes: _kTinyPng);
      remote.uploadError = const ApiException(
        kind: ApiErrorKind.network,
        message: 'Fallo de subida',
        statusCode: 0,
      );
      await tester.tap(find.byKey(const ValueKey<String>('profile-photo-pick-1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('photo-source-gallery')));
      await tester.pumpAndSettle();

      expect(find.text('Fallo de subida'), findsOneWidget);
      expect(find.byKey(const ValueKey<String>('profile-photo-remove-1')), findsNothing);

      // 2) Successful upload on Foto 1 marks dirty and shows success status.
      remote.uploadError = null;
      await tester.tap(find.byKey(const ValueKey<String>('profile-photo-pick-1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('photo-source-gallery')));
      await tester.pumpAndSettle();

      expect(find.text('Foto lista para guardar'), findsOneWidget);

      // 3) Remove Foto 2 -> sends explicit null.
      await tester.tap(find.byKey(const ValueKey<String>('profile-photo-remove-2')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey<String>('profile-photo-remove-2')), findsNothing);

      final saveBtn = find.text('Guardar cambios');
      await tester.ensureVisible(saveBtn);
      await tester.tap(saveBtn);
      await tester.pumpAndSettle();

      expect(remote.lastUpdateDto?.includePhotoOne, isTrue);
      expect(remote.lastUpdateDto?.photoOne, 'players/new-photo.webp');
      expect(remote.lastUpdateDto?.includePhotoTwo, isTrue);
      expect(remote.lastUpdateDto?.photoTwo, isNull);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'ProfileView opens EditProfileSheet, uploads Foto 2, and displays secondary photo immediately after save at 360x800',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final tinyDataUrl = 'data:image/png;base64,${base64Encode(_kTinyPng)}';
      final picker = _FakePhotoPicker()
        ..nextPhoto = CompressedPhotoData(bytes: _kTinyPng);
      final remote = _FakeProfileRemoteService()
        ..nextProfile = _sampleProfile()
        ..nextUpdatedProfile = _sampleProfile(
          photoTwo: 'players/new-photo.webp',
          photoTwoUrl: tinyDataUrl,
        )
        ..nextHistory = _sampleHistory()
        ..nextPlaces = _placesCatalog;
      final vm = ProfileViewModel(
        repository: ProfileRepository(
          remoteService: remote,
          cacheStore: _FakeCacheStore(),
        ),
        photoPicker: picker,
      );
      await vm.load();
      final connectivity = ConnectivityService(
        connectivity: _FakeConnectivity(online: true),
      );
      addTearDown(connectivity.dispose);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<ProfileViewModel>.value(value: vm),
            ChangeNotifierProvider<ConnectivityService>.value(value: connectivity),
          ],
          child: const MaterialApp(
            home: ProfileView(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byKey(const ValueKey<String>('profile-secondary-photo')), findsNothing);

      final editBtn = find.text('Editar perfil deportivo');
      await tester.ensureVisible(editBtn);
      await tester.tap(editBtn);
      await tester.pumpAndSettle();

      final pick2 = find.byKey(const ValueKey<String>('profile-photo-pick-2'));
      await tester.ensureVisible(pick2);
      await tester.tap(pick2);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('photo-source-gallery')));
      await tester.pumpAndSettle();

      expect(find.text('Foto lista para guardar'), findsOneWidget);

      final saveBtn = find.text('Guardar cambios');
      await tester.ensureVisible(saveBtn);
      await tester.tap(saveBtn);
      await tester.pumpAndSettle();

      expect(remote.lastUpdateDto?.includePhotoTwo, isTrue);
      expect(remote.lastUpdateDto?.photoTwo, 'players/new-photo.webp');
      expect(vm.profile?.photoTwoUrl, tinyDataUrl);
      expect(find.byKey(const ValueKey<String>('profile-secondary-photo'), skipOffstage: false), findsOneWidget);
      await tester.drag(find.byType(ListView).first, const Offset(0, 600));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('profile-secondary-photo')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );
}
