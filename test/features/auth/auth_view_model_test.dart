import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tamanaco_app/core/network/api_exception.dart';
import 'package:tamanaco_app/core/storage/local_cache_store.dart';
import 'package:tamanaco_app/core/storage/secure_token_store.dart';
import 'package:tamanaco_app/features/auth/data/dtos/auth_dtos.dart';
import 'package:tamanaco_app/features/auth/data/repositories/auth_repository.dart';
import 'package:tamanaco_app/features/auth/data/services/auth_remote_service.dart';
import 'package:tamanaco_app/features/auth/domain/models/auth_user.dart';
import 'package:tamanaco_app/features/auth/presentation/view_models/auth_view_model.dart';

final class _FakeTokenStore implements TokenStore {
  String? token;

  @override
  Future<void> clearToken() async => token = null;

  @override
  Future<String?> readToken() async => token;

  @override
  Future<void> writeToken(String value) async => token = value;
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
      cachedAt: DateTime(2026, 12, 30, 8, 30),
    );
  }
}

final class _FakeAuthRemoteService extends AuthRemoteService {
  _FakeAuthRemoteService() : super(dio: Dio());

  LoginResponseDto? nextLoginResponse;
  AuthUser? nextMe;
  ApiException? nextError;
  LoginResponseDto? nextUpdateEmailResponse;

  @override
  Future<LoginResponseDto> login(LoginRequestDto request) async {
    if (nextError != null) throw nextError!;
    return nextLoginResponse!;
  }

  @override
  Future<AuthUser> getMe() async {
    if (nextError != null) throw nextError!;
    return nextMe!;
  }

  @override
  Future<LoginResponseDto> updateMyEmail(UpdateMyEmailRequestDto request) async {
    if (nextError != null) throw nextError!;
    return nextUpdateEmailResponse!;
  }

  @override
  Future<void> updateMyPassword(UpdateMyPasswordRequestDto request) async {
    if (nextError != null) throw nextError!;
  }
}

AuthUser _sampleUser({String email = 'player@tamanaco.test'}) => AuthUser(
      profileKey: 10,
      email: email,
      playerKey: 42,
      displayName: 'Carlos Pérez',
      roles: const <String>['PLAYER'],
      permissions: const <String>['matches:report_self'],
      player: const AuthPlayerSummary(
        profileKey: 10,
        firstName: 'Carlos',
        firstLastname: 'Pérez',
      ),
    );

void main() {
  late _FakeTokenStore tokenStore;
  late _FakeCacheStore cacheStore;
  late _FakeAuthRemoteService remote;
  late AuthRepository repository;
  late AuthViewModel viewModel;

  setUp(() {
    tokenStore = _FakeTokenStore();
    cacheStore = _FakeCacheStore();
    remote = _FakeAuthRemoteService();
    repository = AuthRepository(
      remoteService: remote,
      tokenStore: tokenStore,
      cacheStore: cacheStore,
    );
    viewModel = AuthViewModel(repository: repository);
  });

  test('login stores JWT securely, caches user, and marks authenticated', () async {
    final user = _sampleUser();
    remote.nextLoginResponse = LoginResponseDto(
      accessToken: 'jwt-123',
      expiresIn: '1h',
      user: user,
    );

    final ok = await viewModel.login(
      identifier: 'player@tamanaco.test',
      password: 'secret',
    );

    expect(ok, isTrue);
    expect(viewModel.status, AuthStatus.authenticated);
    expect(viewModel.currentUser?.displayName, 'Carlos Pérez');
    expect(tokenStore.token, 'jwt-123');
    expect(await cacheStore.readJson('auth_current_user'), isNotNull);
  });

  test('restoreSession clears token on 401 and sets unauthenticated', () async {
    tokenStore.token = 'expired-jwt';
    remote.nextError = const ApiException(
      kind: ApiErrorKind.unauthorized,
      message: 'Token expirado',
      statusCode: 401,
    );

    await viewModel.restoreSession();

    expect(tokenStore.token, isNull);
    expect(viewModel.status, AuthStatus.unauthenticated);
  });

  test('restoreSession keeps token and uses cache on transient network error', () async {
    tokenStore.token = 'valid-jwt';
    await cacheStore.writeJson('auth_current_user', _sampleUser().toJson());
    remote.nextError = const ApiException(
      kind: ApiErrorKind.network,
      message: 'Sin conexión',
      statusCode: 0,
    );

    await viewModel.restoreSession();

    expect(tokenStore.token, 'valid-jwt');
    expect(viewModel.status, AuthStatus.authenticated);
    expect(viewModel.isFromCache, isTrue);
    expect(viewModel.currentUser?.playerKey, 42);
  });

  test('updateEmail rotates JWT token and updates currentUser', () async {
    final updated = _sampleUser(email: 'nuevo@tamanaco.test');
    remote.nextUpdateEmailResponse = LoginResponseDto(
      accessToken: 'jwt-rotated',
      expiresIn: '1h',
      user: updated,
    );

    final ok = await viewModel.updateEmail(
      currentPassword: 'secret',
      newEmail: 'nuevo@tamanaco.test',
    );

    expect(ok, isTrue);
    expect(tokenStore.token, 'jwt-rotated');
    expect(viewModel.currentUser?.email, 'nuevo@tamanaco.test');
  });

  test('logout clears token and resets state to unauthenticated', () async {
    tokenStore.token = 'jwt-123';
    await viewModel.logout();

    expect(tokenStore.token, isNull);
    expect(viewModel.status, AuthStatus.unauthenticated);
    expect(viewModel.currentUser, isNull);
  });

  test('logout runs onBeforeLogout while JWT is still available in TokenStore', () async {
    String? tokenSeenDuringHook;
    final vmWithHook = AuthViewModel(
      repository: AuthRepository(
        remoteService: remote,
        tokenStore: tokenStore,
        cacheStore: cacheStore,
      ),
      onBeforeLogout: () async {
        tokenSeenDuringHook = await tokenStore.readToken();
      },
    );
    tokenStore.token = 'jwt-active-during-hook';

    await vmWithHook.logout();

    expect(tokenSeenDuringHook, 'jwt-active-during-hook');
    expect(tokenStore.token, isNull);
    expect(vmWithHook.status, AuthStatus.unauthenticated);
  });
}
