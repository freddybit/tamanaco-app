import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/network/connectivity_service.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/async_state_view.dart';
import '../../../../core/widgets/cache_banner.dart';
import '../../../../core/widgets/stage_placeholder_view.dart';
import '../../../auth/presentation/view_models/auth_view_model.dart';
import '../view_models/finances_view_model.dart';

/// Strictly read-only player account statement view.
/// No payment registration, charge creation, or PDF export actions exist here.
class AccountView extends StatefulWidget {
  const AccountView({super.key});

  @override
  State<AccountView> createState() => _AccountViewState();
}

class _AccountViewState extends State<AccountView> {
  bool _requestedLoad = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_requestedLoad) {
      _requestedLoad = true;
      final vm = context.read<FinancesViewModel?>();
      final authVm = context.read<AuthViewModel?>();
      if (vm != null && vm.account == null && (authVm?.isAuthenticated ?? false)) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) vm.load();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<FinancesViewModel?>();
    final isOnline = context.watch<ConnectivityService?>()?.isOnline ?? true;

    if (vm == null) {
      return const StagePlaceholderView(
        title: 'Mi Estado de Cuenta',
        subtitle:
            'Consulta estrictamente de solo lectura (sin pagos, cargos ni PDF).',
        icon: Icons.account_balance_wallet_outlined,
      );
    }

    final acc = vm.account;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Mi Estado de Cuenta'),
        actions: <Widget>[
          if (isOnline)
            IconButton(
              tooltip: 'Actualizar',
              icon: const Icon(Icons.refresh),
              onPressed: vm.load,
            ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: <Widget>[
            CacheBanner(
              isFromCache: vm.isFromCache,
              isOnline: isOnline,
              cachedAt: vm.cachedAt,
              onRefresh: isOnline ? vm.load : null,
            ),
            Expanded(
              child: AsyncStateView(
                status: vm.status,
                errorMessage: vm.errorMessage,
                onRetry: vm.load,
                child: acc == null
                    ? const SizedBox.shrink()
                    : RefreshIndicator(
                        onRefresh: vm.load,
                        child: ListView(
                          padding: const EdgeInsets.all(16),
                          children: <Widget>[
                            Card(
                              child: Padding(
                                padding: const EdgeInsets.all(16),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Text(
                                      'Cuenta ${acc.account.accountNumber}',
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall
                                          ?.copyWith(color: Colors.black54),
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      'Pendiente: ${_money(acc.totalPending, acc.account.currency)}',
                                      style: Theme.of(context)
                                          .textTheme
                                          .headlineSmall
                                          ?.copyWith(fontWeight: FontWeight.w800)
                                          .tabular,
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      'Balance: ${_money(acc.account.balance, acc.account.currency)} · Solo lectura',
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall
                                          ?.copyWith(color: Colors.black54)
                                          .tabular,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 16),
                            Text(
                              'Cargos pendientes (${acc.pendingCharges.length})',
                              style: Theme.of(context)
                                  .textTheme
                                  .labelLarge
                                  ?.copyWith(color: Colors.black54),
                            ),
                            const SizedBox(height: 8),
                            if (acc.pendingCharges.isEmpty)
                              const Card(
                                child: Padding(
                                  padding: EdgeInsets.all(16),
                                  child: Text('No tienes cargos pendientes.'),
                                ),
                              )
                            else
                              ...acc.pendingCharges.map(
                                (c) => Card(
                                  margin: const EdgeInsets.only(bottom: 8),
                                  child: ListTile(
                                    title: Text(c.description),
                                    subtitle: Text(c.chargeStatus),
                                    trailing: Text(
                                      _money(
                                        c.balanceRemaining,
                                        acc.account.currency,
                                      ),
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                      ).tabular,
                                    ),
                                  ),
                                ),
                              ),
                            const SizedBox(height: 16),
                            Text(
                              'Pagos registrados (${acc.payments.length})',
                              style: Theme.of(context)
                                  .textTheme
                                  .labelLarge
                                  ?.copyWith(color: Colors.black54),
                            ),
                            const SizedBox(height: 8),
                            if (acc.payments.isEmpty)
                              const Card(
                                child: Padding(
                                  padding: EdgeInsets.all(16),
                                  child: Text('Aún no hay pagos registrados.'),
                                ),
                              )
                            else
                              ...acc.payments.map(
                                (p) => Card(
                                  margin: const EdgeInsets.only(bottom: 8),
                                  child: ListTile(
                                    title: Text(
                                      p.paymentMethodName ?? 'Pago',
                                    ),
                                    subtitle: Text(p.reference ?? p.paymentDate),
                                    trailing: Text(
                                      _money(
                                        p.paymentAmount,
                                        acc.account.currency,
                                      ),
                                      style: TextStyle(
                                        color: Theme.of(context)
                                            .colorScheme
                                            .primary,
                                        fontWeight: FontWeight.w700,
                                      ).tabular,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static String _money(double amount, String currency) {
    final symbol = currency.toUpperCase() == 'USD' ? r'$' : '$currency ';
    return '$symbol${amount.toStringAsFixed(2)}';
  }
}
