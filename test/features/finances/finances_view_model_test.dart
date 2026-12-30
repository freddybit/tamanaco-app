import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tamanaco_app/core/network/api_exception.dart';
import 'package:tamanaco_app/core/storage/local_cache_store.dart';
import 'package:tamanaco_app/core/widgets/async_state_view.dart';
import 'package:tamanaco_app/features/finances/data/repositories/finances_repository.dart';
import 'package:tamanaco_app/features/finances/data/services/finances_remote_service.dart';
import 'package:tamanaco_app/features/finances/domain/models/player_account.dart';
import 'package:tamanaco_app/features/finances/presentation/view_models/finances_view_model.dart';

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
      cachedAt: DateTime(2026, 12, 30, 14, 15),
    );
  }
}

final class _FakeFinancesRemoteService extends FinancesRemoteService {
  _FakeFinancesRemoteService() : super(dio: Dio());

  PlayerSelfAccount? nextAccount;
  ApiException? nextError;

  @override
  Future<PlayerSelfAccount> getMyAccount() async {
    if (nextError != null) throw nextError!;
    return nextAccount!;
  }
}

const _sampleAccount = PlayerSelfAccount(
  account: AccountSummary(
    accountKey: 1,
    accountNumber: 'CTA-0001',
    statusAccount: 'ACTIVE',
    balance: -25.0,
    currency: 'USD',
  ),
  delinquencyStatus: 'PENDING',
  totalPending: 25.0,
  pendingCharges: <AccountChargeItem>[
    AccountChargeItem(
      description: 'Inscripción Open Tamanaco',
      chargeStatus: 'PENDING',
      chargeAmount: 25.0,
      balanceRemaining: 25.0,
    ),
  ],
  completedCharges: <AccountChargeItem>[],
  payments: <AccountPaymentItem>[],
);

void main() {
  late _FakeCacheStore cacheStore;
  late _FakeFinancesRemoteService remote;
  late FinancesRepository repository;
  late FinancesViewModel viewModel;

  setUp(() {
    cacheStore = _FakeCacheStore();
    remote = _FakeFinancesRemoteService();
    repository = FinancesRepository(
      remoteService: remote,
      cacheStore: cacheStore,
    );
    viewModel = FinancesViewModel(repository: repository);
  });

  test('load fetches account and caches snapshot', () async {
    remote.nextAccount = _sampleAccount;

    await viewModel.load();

    expect(viewModel.status, ViewStatus.success);
    expect(viewModel.account?.totalPending, 25.0);
    expect(viewModel.isFromCache, isFalse);
    expect(await cacheStore.readJson('finances_my_account'), isNotNull);
  });

  test('offline fallback returns cached account statement on transient error', () async {
    await cacheStore.writeJson('finances_my_account', _sampleAccount.toJson());
    remote.nextError = const ApiException(
      kind: ApiErrorKind.network,
      message: 'Sin conexión',
      statusCode: 0,
    );

    await viewModel.load();

    expect(viewModel.status, ViewStatus.success);
    expect(viewModel.isFromCache, isTrue);
    expect(viewModel.account?.account.accountNumber, 'CTA-0001');
  });
}
