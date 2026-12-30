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
  Object? nextError;

  String? lastFromDate;
  String? lastToDate;

  @override
  Future<PlayerSelfAccount> getMyAccount({
    String? fromDate,
    String? toDate,
  }) async {
    lastFromDate = fromDate;
    lastToDate = toDate;
    if (nextError != null) throw nextError!;
    return nextAccount!;
  }
}

const _sampleAccount = PlayerSelfAccount(
  account: AccountSummary(
    accountKey: 1,
    accountNumber: '10042',
    statusAccount: 'ACTIVE',
    balance: -25.0,
    creditLimit: 50.0,
    availableCredit: 25.0,
    currency: 'USD',
  ),
  delinquencyStatus: 'Al día',
  totalPending: 25.0,
  charges: <AccountChargeItem>[
    AccountChargeItem(
      chargeKey: 10,
      description: 'Inscripción Open Tamanaco',
      originLabel: 'Torneo Singles',
      chargeStatus: 'PENDING',
      chargeAmount: 25.0,
      paidAmount: 0,
      balanceRemaining: 25.0,
    ),
  ],
  pendingCharges: <AccountChargeItem>[
    AccountChargeItem(
      chargeKey: 10,
      description: 'Inscripción Open Tamanaco',
      originLabel: 'Torneo Singles',
      chargeStatus: 'PENDING',
      chargeAmount: 25.0,
      paidAmount: 0,
      balanceRemaining: 25.0,
    ),
  ],
  completedCharges: <AccountChargeItem>[],
  payments: <AccountPaymentItem>[],
  movements: <AccountMovementItem>[
    AccountMovementItem(
      date: '2026-12-01T00:00:00.000Z',
      type: 'CHARGE',
      reference: 'CHG-10',
      description: 'Inscripción Open Tamanaco',
      originLabel: 'Torneo Singles',
      debitUsd: 25.0,
      creditUsd: 0,
      runningBalance: -25.0,
      status: 'PENDING',
    ),
  ],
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

  test('parses integer accountNumber from /finances/my-account/statement cleanly', () {
    final parsed = PlayerSelfAccount.fromJson(<String, Object?>{
      'account': <String, Object?>{
        'accountKey': 1,
        'accountNumber': 10042, // integer as returned by NestJS API
        'statusAccount': 'ACTIVE',
        'balance': -25,
        'creditLimit': 50,
        'availableCredit': 25,
        'currency': 'USD',
      },
      'delinquencyStatus': 'Moroso',
      'totalPending': 25,
      'charges': <Object?>[
        <String, Object?>{
          'chargeKey': 10,
          'description': 'Inscripción Copa',
          'originLabel': 'Torneo Singles',
          'chargeStatus': 'PENDING',
          'chargeAmount': 25,
          'paidAmount': 0,
          'balanceRemaining': 25,
          'chargeDate': '2026-12-01T00:00:00.000Z',
        },
      ],
      'payments': <Object?>[],
      'movements': <Object?>[
        <String, Object?>{
          'date': '2026-12-01T00:00:00.000Z',
          'type': 'CHARGE',
          'reference': 'CHG-10',
          'description': 'Inscripción Copa',
          'originLabel': 'Torneo Singles',
          'debitUsd': 25,
          'creditUsd': 0,
          'runningBalance': -25,
          'status': 'PENDING',
        },
      ],
    });

    expect(parsed.account.accountNumber, '10042');
    expect(parsed.isDelinquent, isTrue);
    expect(parsed.pendingCharges.length, 1);
    expect(parsed.movements.length, 1);
    expect(parsed.account.availableCredit, 25);
  });

  test('load fetches account and caches snapshot', () async {
    remote.nextAccount = _sampleAccount;

    await viewModel.load();

    expect(viewModel.status, ViewStatus.success);
    expect(viewModel.account?.totalPending, 25.0);
    expect(viewModel.isFromCache, isFalse);
    expect(await cacheStore.readJson('finances_my_account'), isNotNull);
  });

  test('selectPeriod sends ISO date bounds without overwriting all-history cache', () async {
    final range = FinancesViewModel.computeRange(
      StatementPeriodPreset.last30Days,
      DateTime(2026, 12, 30),
    );
    expect(range.fromDate, '2026-12-01');
    expect(range.toDate, '2026-12-30');

    final monthRange = FinancesViewModel.computeRange(
      StatementPeriodPreset.thisMonth,
      DateTime(2026, 12, 15),
    );
    expect(monthRange.fromDate, '2026-12-01');
    expect(monthRange.toDate, '2026-12-15');

    final yearRange = FinancesViewModel.computeRange(
      StatementPeriodPreset.thisYear,
      DateTime(2026, 12, 15),
    );
    expect(yearRange.fromDate, '2026-01-01');
    expect(yearRange.toDate, '2026-12-15');

    remote.nextAccount = _sampleAccount;
    await viewModel.selectPeriod(StatementPeriodPreset.thisMonth);

    expect(viewModel.selectedPeriod, StatementPeriodPreset.thisMonth);
    expect(remote.lastFromDate, isNotNull);
    expect(remote.lastToDate, isNotNull);
    expect(await cacheStore.readJson('finances_my_account'), isNull);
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
    expect(viewModel.account?.account.accountNumber, '10042');
  });

  test('unexpected exception transitions to error instead of infinite loading', () async {
    remote.nextError = StateError('boom');

    await viewModel.load();

    expect(viewModel.status, ViewStatus.error);
    expect(viewModel.errorMessage, isNotNull);
  });
}
