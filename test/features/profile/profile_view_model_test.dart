import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tamanaco_app/core/network/api_exception.dart';
import 'package:tamanaco_app/core/storage/local_cache_store.dart';
import 'package:tamanaco_app/core/widgets/async_state_view.dart';
import 'package:tamanaco_app/features/profile/data/dtos/profile_dtos.dart';
import 'package:tamanaco_app/features/profile/data/repositories/profile_repository.dart';
import 'package:tamanaco_app/features/profile/data/services/profile_remote_service.dart';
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

final class _FakeProfileRemoteService extends ProfileRemoteService {
  _FakeProfileRemoteService() : super(dio: Dio());

  PlayerProfile? nextProfile;
  PlayerMatchHistory? nextHistory;
  List<PlayerPlaceOption> nextPlaces = const <PlayerPlaceOption>[];
  List<PlayerClubOption> nextClubs = const <PlayerClubOption>[];
  ApiException? nextError;
  UpdateMyProfileRequestDto? lastUpdateDto;
  DeactivateMyProfileRequestDto? lastDeactivateDto;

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

PlayerProfile _sampleProfile({String firstName = 'Ana'}) => PlayerProfile(
      profileKey: 7,
      firstName: firstName,
      firstLastname: 'Gómez',
      sex: 'Femenino',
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
  late ProfileRepository repository;
  late ProfileViewModel viewModel;

  setUp(() {
    cacheStore = _FakeCacheStore();
    remote = _FakeProfileRemoteService();
    repository = ProfileRepository(
      remoteService: remote,
      cacheStore: cacheStore,
    );
    viewModel = ProfileViewModel(repository: repository);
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
    expect(json.containsKey('playerKey'), isFalse);
    expect(json.containsKey('profileKey'), isFalse);
    expect(json.containsKey('roles'), isFalse);
    expect(json.containsKey('ranking'), isFalse);
    expect(json.containsKey('emails'), isFalse);
    expect(json.containsKey('tennisCategoriesKeys'), isFalse);
    expect(json.containsKey('isActive'), isFalse);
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
