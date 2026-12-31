import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tamanaco_app/core/network/api_exception.dart';
import 'package:tamanaco_app/core/storage/local_cache_store.dart';
import 'package:tamanaco_app/core/widgets/async_state_view.dart';
import 'package:tamanaco_app/features/profile/data/dtos/profile_dtos.dart';
import 'package:tamanaco_app/features/profile/data/repositories/profile_repository.dart';
import 'package:tamanaco_app/features/profile/data/services/profile_photo_picker_service.dart';
import 'package:tamanaco_app/features/profile/data/services/profile_remote_service.dart';
import 'package:tamanaco_app/features/profile/domain/models/place_hierarchy.dart';
import 'package:tamanaco_app/features/profile/domain/models/player_profile.dart';
import 'package:tamanaco_app/features/profile/presentation/view_models/profile_view_model.dart';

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
      cachedAt: DateTime(2026, 12, 30, 10, 0),
    );
  }
}

final class _RecordingAdapter implements HttpClientAdapter {
  _RecordingAdapter(this._handler);

  final Future<ResponseBody> Function(
    RequestOptions options,
    Uint8List bodyBytes,
  ) _handler;
  RequestOptions? lastOptions;
  Uint8List? lastBody;

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final chunks = <int>[];
    if (requestStream != null) {
      await for (final chunk in requestStream) {
        chunks.addAll(chunk);
      }
    }
    final bytes = Uint8List.fromList(chunks);
    lastOptions = options;
    lastBody = bytes;
    return _handler(options, bytes);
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
  PlayerMatchHistory? nextHistory;
  List<PlayerPlaceOption> nextPlaces = const <PlayerPlaceOption>[];
  List<PlayerClubOption> nextClubs = const <PlayerClubOption>[];
  PresignUploadResponseDto? nextPresign;
  ApiException? nextError;
  UpdateMyProfileRequestDto? lastUpdateDto;
  DeactivateMyProfileRequestDto? lastDeactivateDto;
  int? lastPresignFileSize;
  Uint8List? lastUploadedBytes;

  @override
  Future<PlayerProfile> getMyProfile() async {
    if (nextError != null) throw nextError!;
    return nextProfile!;
  }

  @override
  Future<PlayerMatchHistory> getMyMatchHistory() async {
    if (nextError != null) throw nextError!;
    return nextHistory!;
  }

  @override
  Future<List<PlayerPlaceOption>> getPlaces() async => nextPlaces;

  @override
  Future<List<PlayerClubOption>> getClubs() async => nextClubs;

  @override
  Future<PresignUploadResponseDto> presignPlayerPhotoUpload({
    required int fileSize,
  }) async {
    lastPresignFileSize = fileSize;
    if (nextError != null) throw nextError!;
    return nextPresign ??
        const PresignUploadResponseDto(
          mediaKey: 1,
          objectKey: 'players/uploaded-1.webp',
          uploadUrl: 'https://storage.example.com/put-signed',
          publicUrl: 'https://cdn.example.com/players/uploaded-1.webp',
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
    lastUploadedBytes = bytes;
    if (nextError != null) throw nextError!;
    onProgress?.call(0.5);
    onProgress?.call(1.0);
  }

  @override
  Future<PlayerProfile> updateMyProfile(UpdateMyProfileRequestDto request) async {
    lastUpdateDto = request;
    if (nextError != null) throw nextError!;
    return nextProfile!;
  }

  @override
  Future<void> deactivateMyProfile(DeactivateMyProfileRequestDto request) async {
    lastDeactivateDto = request;
    if (nextError != null) throw nextError!;
  }
}

PlayerProfile _sampleProfile({
  String firstName = 'Ana',
  String? photoOne,
  String? photoOneUrl,
  String? photoTwo,
  String? photoTwoUrl,
}) =>
    PlayerProfile(
      profileKey: 7,
      firstName: firstName,
      firstLastname: 'Gómez',
      sex: 'Femenino',
      photoOne: photoOne,
      photoOneUrl: photoOneUrl,
      photoTwo: photoTwo,
      photoTwoUrl: photoTwoUrl,
      placeKey: 3,
      placeName: 'Caracas',
      identityDocument:
          const PlayerIdentityDocument(type: 'V', docNumber: '12345678'),
      phones: const <PlayerPhone>[
        PlayerPhone(
          areaCode: '+58',
          operatorCode: '412',
          phoneNumber: '5551234',
        ),
      ],
      isActive: true,
      stats: const PlayerStats(
        matchesPlayed: 10,
        matchesWon: 7,
        matchesLost: 3,
        winStreak: 3,
        bestWinStreak: 5,
      ),
    );

PlayerMatchHistory _sampleHistory() => const PlayerMatchHistory(
      profileKey: 7,
      summary: PlayerMatchHistorySummary(
        total: 10,
        played: 10,
        won: 7,
        lost: 3,
        pending: 0,
        byes: 0,
        currentWinStreak: 3,
        bestWinStreak: 5,
      ),
      matches: <PlayerMatchHistoryItem>[
        PlayerMatchHistoryItem(
          matchKey: 101,
          tourKey: 3,
          tourName: 'Copa Navidad',
          modality: 'SINGLES',
          stageKey: 12,
          stageName: 'Grupo A',
          status: 'FINALIZADO',
          outcome: 'WIN',
          isBye: false,
          isWalkover: false,
          isRetired: false,
          opponents: <PlayerMatchHistoryPerson>[
            PlayerMatchHistoryPerson(profileKey: 9, fullName: 'Luis Díaz', isActive: true),
          ],
          opponentLabel: 'Luis Díaz',
          scoreFormatted: '6-3, 6-4',
          setsFor: 2,
          setsAgainst: 0,
          gamesFor: 12,
          gamesAgainst: 7,
        ),
      ],
    );

void main() {
  late _FakeCacheStore cacheStore;
  late _FakeProfileRemoteService remote;
  late _FakePhotoPicker photoPicker;
  late ProfileRepository repository;
  late ProfileViewModel viewModel;

  setUp(() {
    cacheStore = _FakeCacheStore();
    remote = _FakeProfileRemoteService();
    photoPicker = _FakePhotoPicker();
    repository = ProfileRepository(
      remoteService: remote,
      cacheStore: cacheStore,
    );
    viewModel = ProfileViewModel(
      repository: repository,
      photoPicker: photoPicker,
    );
  });

  test('UpdateMyProfileRequestDto serializes extended fields without privileged keys', () {
    const dto = UpdateMyProfileRequestDto(
      firstName: 'Ana',
      firstLastname: 'Gómez',
      sex: 'Femenino',
      birthday: '1995-05-10',
      placeKey: 3,
      includePlaceKey: true,
      identityDocument: PlayerIdentityDocument(type: 'V', docNumber: '12345678'),
      phones: <PlayerPhone>[
        PlayerPhone(
          areaCode: '+58',
          operatorCode: '412',
          phoneNumber: '5551234',
        ),
      ],
      clubsKeys: <int>[1, 2],
    );
    final json = dto.toJson();
    expect(json['place_placeKey'], 3);
    expect(json['birthday'], '1995-05-10');
    expect(json['identityDocuments'], <String, Object?>{
      'type': 'V',
      'docNumber': '12345678',
    });
    expect(json['phones'], hasLength(1));
    expect(json['clubsKeys'], <int>[1, 2]);
    expect(json.containsKey('photoOne'), isFalse);
    expect(json.containsKey('photoTwo'), isFalse);
    expect(json.containsKey('playerKey'), isFalse);
    expect(json.containsKey('profileKey'), isFalse);
    expect(json.containsKey('roles'), isFalse);
    expect(json.containsKey('ranking'), isFalse);
    expect(json.containsKey('emails'), isFalse);
    expect(json.containsKey('tennisCategoriesKeys'), isFalse);
    expect(json.containsKey('isActive'), isFalse);
  });

  test('UpdateMyProfileRequestDto handles photoOne/photoTwo omitted, objectKey, and explicit null', () {
    const untouched = UpdateMyProfileRequestDto(
      firstName: 'Ana',
      firstLastname: 'Gómez',
      sex: 'Femenino',
      photoOne: 'players/existing.webp',
      includePhotoOne: false,
      photoTwo: null,
      includePhotoTwo: false,
    );
    expect(untouched.toJson().containsKey('photoOne'), isFalse);
    expect(untouched.toJson().containsKey('photoTwo'), isFalse);

    const replacedAndDeleted = UpdateMyProfileRequestDto(
      firstName: 'Ana',
      firstLastname: 'Gómez',
      sex: 'Femenino',
      photoOne: 'players/new-uuid.webp',
      includePhotoOne: true,
      photoTwo: null,
      includePhotoTwo: true,
    );
    final json = replacedAndDeleted.toJson();
    expect(json.containsKey('photoOne'), isTrue);
    expect(json['photoOne'], 'players/new-uuid.webp');
    expect(json.containsKey('photoTwo'), isTrue);
    expect(json['photoTwo'], isNull);
    expect(json.containsKey('playerKey'), isFalse);
    expect(json.containsKey('profileKey'), isFalse);
  });

  test('ProfileRemoteService presigns with auth Dio and uploads PUT without Authorization header', () async {
    final authDio = Dio(BaseOptions(baseUrl: 'https://api.example.com'));
    authDio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          options.headers['Authorization'] = 'Bearer fake-jwt-token';
          handler.next(options);
        },
      ),
    );
    final authAdapter = _RecordingAdapter((options, body) async {
      return ResponseBody.fromString(
        jsonEncode(<String, Object?>{
          'mediaKey': 42,
          'objectKey': 'players/abc.webp',
          'uploadUrl': 'https://storage.example.com/presigned-put',
          'publicUrl': 'https://cdn.example.com/players/abc.webp',
          'contentType': 'image/webp',
          'expiresIn': 300,
        }),
        200,
        headers: <String, List<String>>{
          Headers.contentTypeHeader: <String>[Headers.jsonContentType],
        },
      );
    });
    authDio.httpClientAdapter = authAdapter;

    final rawDio = Dio();
    final rawAdapter = _RecordingAdapter((options, body) async {
      return ResponseBody.fromString('', 200);
    });
    rawDio.httpClientAdapter = rawAdapter;

    final service = ProfileRemoteService(dio: authDio, rawUploadDio: rawDio);
    final webpBytes = Uint8List.fromList(<int>[0x52, 0x49, 0x46, 0x46, 0, 0, 0, 0, 0x57, 0x45, 0x42, 0x50]);

    final presign = await service.presignPlayerPhotoUpload(
      fileSize: webpBytes.length,
    );
    expect(presign.objectKey, 'players/abc.webp');
    expect(authAdapter.lastOptions?.path, '/storage/presign-upload');
    expect(authAdapter.lastOptions?.headers['Authorization'], 'Bearer fake-jwt-token');
    expect(
      jsonDecode(utf8.decode(authAdapter.lastBody!)),
      <String, Object?>{
        'purpose': 'player-photo',
        'contentType': 'image/webp',
        'fileSize': webpBytes.length,
      },
    );

    await service.uploadBytesToPresignedUrl(
      uploadUrl: presign.uploadUrl,
      bytes: webpBytes,
      contentType: presign.contentType,
    );
    expect(rawAdapter.lastOptions?.method, 'PUT');
    expect(rawAdapter.lastOptions?.uri.toString(), 'https://storage.example.com/presigned-put');
    expect(rawAdapter.lastOptions?.contentType, 'image/webp');
    expect(rawAdapter.lastOptions?.headers.containsKey('Authorization'), isFalse);
    expect(rawAdapter.lastBody, webpBytes);
  });

  test('pickAndUploadPhoto compresses, uploads, and updateProfile refreshes cache', () async {
    final fakeBytes = Uint8List.fromList(<int>[1, 2, 3, 4]);
    photoPicker.nextPhoto = CompressedPhotoData(bytes: fakeBytes);

    final stages = <PhotoUploadStage>[];
    final uploaded = await viewModel.pickAndUploadPhoto(
      source: ProfilePhotoSource.gallery,
      onStateChanged: (stage, _, _) => stages.add(stage),
    );

    expect(uploaded?.objectKey, 'players/uploaded-1.webp');
    expect(remote.lastPresignFileSize, 4);
    expect(remote.lastUploadedBytes, fakeBytes);
    expect(stages.first, PhotoUploadStage.compressing);
    expect(stages.contains(PhotoUploadStage.uploading), isTrue);
    expect(stages.last, PhotoUploadStage.done);

    remote.nextProfile = _sampleProfile(
      photoOne: 'players/uploaded-1.webp',
      photoOneUrl: 'https://cdn.example.com/players/uploaded-1.webp',
    );
    final ok = await viewModel.updateProfile(
      const UpdateMyProfileRequestDto(
        firstName: 'Ana',
        firstLastname: 'Gómez',
        sex: 'Femenino',
        photoOne: 'players/uploaded-1.webp',
        includePhotoOne: true,
      ),
    );
    expect(ok, isTrue);
    expect(viewModel.profile?.photoOneUrl, 'https://cdn.example.com/players/uploaded-1.webp');
    final cached = await cacheStore.readJson('profile_me');
    expect(cached?.payload, contains('players/uploaded-1.webp'));
  });

  test('PlaceHierarchy filters/sorts states and municipalities and resolves cascade', () {
    const places = <PlayerPlaceOption>[
      PlayerPlaceOption(placeKey: 1, name: 'Venezuela', type: 'País', parentPlaceKey: null),
      PlayerPlaceOption(placeKey: 17, name: 'Miranda', type: 'Estado', parentPlaceKey: 1),
      PlayerPlaceOption(placeKey: 2, name: 'Distrito Capital', type: 'Estado', parentPlaceKey: 1),
      PlayerPlaceOption(placeKey: 3, name: 'Ávila', type: 'Estado', parentPlaceKey: 1),
      PlayerPlaceOption(placeKey: 201, name: 'Sucre', type: 'Municipio', parentPlaceKey: 17),
      PlayerPlaceOption(placeKey: 202, name: 'Baruta', type: 'Municipio', parentPlaceKey: 17),
      PlayerPlaceOption(placeKey: 203, name: 'Chacao', type: 'Municipio', parentPlaceKey: 17),
      PlayerPlaceOption(placeKey: 27, name: 'Libertador', type: 'Municipio', parentPlaceKey: 2),
    ];

    final hierarchy = PlaceHierarchy(places);

    // Only Estado entries, accent-aware alphabetical order.
    expect(
      hierarchy.states.map((s) => s.name).toList(),
      const <String>['Ávila', 'Distrito Capital', 'Miranda'],
    );

    // Municipalities filtered by parentPlaceKey and sorted.
    expect(
      hierarchy.municipalitiesForState(17).map((m) => m.name).toList(),
      const <String>['Baruta', 'Chacao', 'Sucre'],
    );
    expect(hierarchy.municipalitiesForState(null), isEmpty);

    // Preselection from Municipality resolves parent state + municipality.
    final fromMunicipality = hierarchy.resolveInitialSelection(202);
    expect(fromMunicipality.stateKey, 17);
    expect(fromMunicipality.municipalityKey, 202);

    // Preselection from legacy Estado selects state and null municipality.
    final fromState = hierarchy.resolveInitialSelection(2);
    expect(fromState.stateKey, 2);
    expect(fromState.municipalityKey, isNull);

    // Country or unknown key yields empty selection.
    expect(hierarchy.resolveInitialSelection(1), const PlaceCascadeSelection());
    expect(hierarchy.resolveInitialSelection(999), const PlaceCascadeSelection());

    // Changing state clears municipality that doesn't belong to the new state.
    final switched = hierarchy.onStateChanged(2, currentMunicipalityKey: 202);
    expect(switched.stateKey, 2);
    expect(switched.municipalityKey, isNull);

    // Re-selecting same state preserves valid municipality.
    final preserved = hierarchy.onStateChanged(17, currentMunicipalityKey: 202);
    expect(preserved.stateKey, 17);
    expect(preserved.municipalityKey, 202);

    // Save fallback rules.
    expect(PlaceHierarchy.resolvePlaceKeyForSave(stateKey: 17, municipalityKey: 202), 202);
    expect(PlaceHierarchy.resolvePlaceKeyForSave(stateKey: 17, municipalityKey: null), 17);
    expect(PlaceHierarchy.resolvePlaceKeyForSave(stateKey: null, municipalityKey: null), isNull);
  });

  test('load fetches live profile + history + catalogs and populates cache', () async {
    remote.nextProfile = _sampleProfile();
    remote.nextHistory = _sampleHistory();
    remote.nextPlaces = const <PlayerPlaceOption>[
      PlayerPlaceOption(placeKey: 3, name: 'Caracas', type: 'Ciudad'),
    ];
    remote.nextClubs = const <PlayerClubOption>[
      PlayerClubOption(clubKey: 1, clubName: 'Tamanaco'),
    ];

    await viewModel.load();

    expect(viewModel.status, ViewStatus.success);
    expect(viewModel.isFromCache, isFalse);
    expect(viewModel.profile?.fullName, 'Ana Gómez');
    expect(viewModel.places.length, 1);
    expect(viewModel.clubs.length, 1);
    expect(viewModel.history?.summary.currentWinStreak, 3);
    expect(await cacheStore.readJson('profile_me'), isNotNull);
    expect(await cacheStore.readJson('profile_my_matches'), isNotNull);
  });

  test('load falls back to cached snapshot on transient network error', () async {
    await cacheStore.writeJson('profile_me', _sampleProfile().toJson());
    await cacheStore.writeJson('profile_my_matches', _sampleHistory().toJson());
    remote.nextError = const ApiException(
      kind: ApiErrorKind.network,
      message: 'Sin conexión',
      statusCode: 0,
    );

    await viewModel.load();

    expect(viewModel.status, ViewStatus.success);
    expect(viewModel.isFromCache, isTrue);
    expect(viewModel.profile?.fullName, 'Ana Gómez');
    expect(viewModel.history?.matches.length, 1);
  });

  test('updateProfile updates state and cache cleanly', () async {
    remote.nextProfile = _sampleProfile(firstName: 'Andrea');

    final ok = await viewModel.updateProfile(
      const UpdateMyProfileRequestDto(
        firstName: 'Andrea',
        firstLastname: 'Gómez',
        sex: 'Femenino',
      ),
    );

    expect(ok, isTrue);
    expect(viewModel.profile?.firstName, 'Andrea');
    expect(remote.lastUpdateDto?.firstName, 'Andrea');
  });

  test('deactivateProfile sends currentPassword and clears cache', () async {
    await cacheStore.writeJson('profile_me', _sampleProfile().toJson());
    final ok = await viewModel.deactivateProfile('my-password');

    expect(ok, isTrue);
    expect(remote.lastDeactivateDto?.currentPassword, 'my-password');
    expect(await cacheStore.readJson('profile_me'), isNull);
    expect(viewModel.profile, isNull);
  });

  test('PlayerProfile.ageAt calculates completed years correctly', () {
    const withBirthday = PlayerProfile(
      profileKey: 1,
      firstName: 'Carlos',
      firstLastname: 'Pérez',
      birthday: '1995-05-15T00:00:00.000Z',
      sex: 'Masculino',
      isActive: true,
    );
    expect(withBirthday.ageAt(DateTime(2026, 5, 14)), 30);
    expect(withBirthday.ageAt(DateTime(2026, 5, 15)), 31);
    expect(withBirthday.ageAt(DateTime(2026, 12, 30)), 31);

    const withoutBirthday = PlayerProfile(
      profileKey: 2,
      firstName: 'Ana',
      firstLastname: 'López',
      sex: 'Femenino',
      isActive: true,
    );
    expect(withoutBirthday.ageAt(DateTime(2026, 12, 30)), isNull);
  });
}
