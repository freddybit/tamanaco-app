import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:tamanaco_app/core/storage/local_cache_store.dart';
import 'package:tamanaco_app/core/theme/app_theme.dart';
import 'package:tamanaco_app/features/finances/data/repositories/finances_repository.dart';
import 'package:tamanaco_app/features/finances/data/services/finances_remote_service.dart';
import 'package:tamanaco_app/features/finances/domain/models/player_account.dart';
import 'package:tamanaco_app/features/finances/presentation/view_models/finances_view_model.dart';
import 'package:tamanaco_app/features/finances/presentation/views/account_view.dart';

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

final class _FakeFinancesRemoteService extends FinancesRemoteService {
  _FakeFinancesRemoteService(this._account) : super(dio: Dio());

  final PlayerSelfAccount _account;

  @override
  Future<PlayerSelfAccount> getMyAccount({
    String? fromDate,
    String? toDate,
  }) async {
    return _account;
  }
}

const _accountWithMovements = PlayerSelfAccount(
  account: AccountSummary(
    accountKey: 1,
    accountNumber: '10042',
    statusAccount: 'ACTIVE',
    balance: 25,
    creditLimit: 50,
    availableCredit: 75,
    currency: 'USD',
  ),
  delinquencyStatus: 'Al día',
  totalPending: 0,
  pendingCharges: <AccountChargeItem>[],
  completedCharges: <AccountChargeItem>[],
  payments: <AccountPaymentItem>[],
  movements: <AccountMovementItem>[
    AccountMovementItem(
      date: '2026-12-20T00:00:00.000Z',
      type: 'PAYMENT',
      reference: 'PAY-10',
      description: 'Pago Zelle',
      originLabel: 'Zelle',
      debitUsd: 0,
      creditUsd: 50,
      runningBalance: 50,
      status: 'CONFIRMED',
    ),
    AccountMovementItem(
      date: '2026-12-21T00:00:00.000Z',
      type: 'CHARGE',
      reference: 'CHG-20',
      description: 'Inscripción Open Tamanaco',
      originLabel: 'Torneo',
      debitUsd: 25,
      creditUsd: 0,
      runningBalance: 25,
      status: 'PAID',
    ),
    AccountMovementItem(
      date: '2026-12-22T00:00:00.000Z',
      type: 'CHARGE_CANCELLED',
      reference: 'CHG-21',
      description: 'Cargo anulado',
      originLabel: 'Ajuste',
      debitUsd: 0,
      creditUsd: 0,
      runningBalance: 25,
      status: 'CANCELLED',
    ),
  ],
);

void main() {
  for (final dark in <bool>[false, true]) {
    testWidgets(
      'AccountView swaps payment/charge arrows while keeping original colors (${dark ? 'dark' : 'light'}) at 360x800',
      (tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final vm = FinancesViewModel(
          repository: FinancesRepository(
            remoteService: _FakeFinancesRemoteService(_accountWithMovements),
            cacheStore: _FakeCacheStore(),
          ),
        );
        await vm.load();

        await tester.pumpWidget(
          ChangeNotifierProvider<FinancesViewModel>.value(
            value: vm,
            child: MaterialApp(
              theme: dark ? AppTheme.dark() : AppTheme.light(),
              home: const AccountView(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);

        final paymentColor =
            dark ? AppTheme.darkSecondary : AppTheme.brandSecondary;
        final chargeColor = dark ? AppTheme.darkDanger : AppTheme.brandDanger;
        final cancelledColor =
            dark ? AppTheme.darkTextMuted : AppTheme.brandTextMuted;

        final paymentIcon = tester.widget<Icon>(
          find.byIcon(Icons.arrow_upward_rounded),
        );
        expect(paymentIcon.color, paymentColor);
        expect(find.text(r'+$50.00'), findsOneWidget);

        final chargeIcon = tester.widget<Icon>(
          find.byIcon(Icons.arrow_downward_rounded),
        );
        expect(chargeIcon.color, chargeColor);
        expect(find.text(r'-$25.00'), findsOneWidget);

        final cancelledIcon = tester.widget<Icon>(
          find.byIcon(Icons.block_rounded),
        );
        expect(cancelledIcon.color, cancelledColor);
        expect(find.text('Anulado'), findsOneWidget);

        expect(tester.takeException(), isNull);
      },
    );
  }
}
