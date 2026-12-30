import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../../core/network/connectivity_service.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/async_state_view.dart';
import '../../../../core/widgets/cache_banner.dart';
import '../../../../core/widgets/shimmer_skeleton.dart';
import '../../../../core/widgets/stage_placeholder_view.dart';
import '../../../../core/widgets/tamanaco_app_bar.dart';
import '../../../auth/presentation/view_models/auth_view_model.dart';
import '../../domain/models/player_account.dart';
import '../view_models/finances_view_model.dart';

enum _ChargeFilter { all, pending, paid, cancelled }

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
      if (vm != null &&
          (vm.account == null || vm.status == ViewStatus.error) &&
          (authVm?.isAuthenticated ?? true)) {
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
    final scheme = Theme.of(context).colorScheme;

    if (vm == null) {
      return const StagePlaceholderView(
        title: 'Mi Estado de Cuenta',
        subtitle:
            'Consulta estrictamente de solo lectura (sin pagos, cargos ni PDF).',
        icon: Icons.account_balance_wallet_outlined,
      );
    }

    final acc = vm.account;

    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: TamanacoAppBar(
          title: 'Mi Estado de Cuenta',
          subtitle: 'Consulta de solo lectura',
          actions: <Widget>[
            if (isOnline)
              IconButton(
                tooltip: 'Actualizar',
                icon: const Icon(Icons.refresh),
                onPressed: vm.load,
              ),
          ],
          bottom: TabBar(
            labelColor: scheme.primary,
            unselectedLabelColor: AppTheme.textMuted(context),
            indicatorColor: scheme.primary,
            onTap: (_) => HapticFeedback.selectionClick(),
            tabs: const <Tab>[
              Tab(text: 'Movimientos'),
              Tab(text: 'Cargos'),
              Tab(text: 'Pagos'),
            ],
          ),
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
              _PeriodPresetBar(
                selected: vm.selectedPeriod,
                onSelected: (preset) {
                  HapticFeedback.selectionClick();
                  vm.selectPeriod(preset);
                },
              ),
              Expanded(
                child: AsyncStateView(
                  status: vm.status,
                  skeletonPreset: SkeletonPreset.account,
                  errorMessage: vm.errorMessage,
                  onRetry: vm.load,
                  child: acc == null
                      ? const SizedBox.shrink()
                      : NestedScrollView(
                          headerSliverBuilder: (context, _) => <Widget>[
                            SliverToBoxAdapter(
                              child: Padding(
                                padding:
                                    const EdgeInsets.fromLTRB(16, 12, 16, 8),
                                child: _AccountHeaderSummary(account: acc),
                              ),
                            ),
                          ],
                          body: TabBarView(
                            children: <Widget>[
                              _MovementsTab(
                                account: acc,
                                onRefresh: vm.load,
                              ),
                              _ChargesTab(
                                account: acc,
                                onRefresh: vm.load,
                              ),
                              _PaymentsTab(
                                account: acc,
                                onRefresh: vm.load,
                              ),
                            ],
                          ),
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PeriodPresetBar extends StatelessWidget {
  const _PeriodPresetBar({
    required this.selected,
    required this.onSelected,
  });

  final StatementPeriodPreset selected;
  final ValueChanged<StatementPeriodPreset> onSelected;

  @override
  Widget build(BuildContext context) {
    const options = <(StatementPeriodPreset, String)>[
      (StatementPeriodPreset.all, 'Todo'),
      (StatementPeriodPreset.thisMonth, 'Mes actual'),
      (StatementPeriodPreset.last30Days, '30 días'),
      (StatementPeriodPreset.thisYear, 'Año actual'),
    ];

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
      child: Row(
        children: options.map((opt) {
          final isSelected = selected == opt.$1;
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              label: Text(opt.$2),
              selected: isSelected,
              visualDensity: VisualDensity.compact,
              onSelected: (_) => onSelected(opt.$1),
            ),
          );
        }).toList(growable: false),
      ),
    );
  }
}

class _AccountHeaderSummary extends StatelessWidget {
  const _AccountHeaderSummary({required this.account});

  final PlayerSelfAccount account;

  @override
  Widget build(BuildContext context) {
    final isDark = AppTheme.isDark(context);
    final scheme = Theme.of(context).colorScheme;
    final isDelinquent = account.isDelinquent;
    final bannerBg = isDelinquent
        ? (isDark ? AppTheme.darkDangerSoft : AppTheme.brandDangerSoft)
        : (isDark ? AppTheme.darkSecondarySoft : AppTheme.brandSecondarySoft);
    final bannerFg = isDelinquent
        ? (isDark ? AppTheme.darkDanger : AppTheme.brandDanger)
        : (isDark ? AppTheme.darkSecondary : AppTheme.brandSecondary);
    final bannerBorder = isDelinquent
        ? bannerFg.withValues(alpha: 0.35)
        : (isDark
            ? AppTheme.darkSecondaryBorder
            : AppTheme.brandSecondaryBorder);
    final currency = account.account.currency;

    final creditLimit = account.account.creditLimit;
    final usedCredit = creditLimit > 0
        ? (creditLimit - account.account.availableCredit)
            .clamp(0.0, creditLimit)
        : 0.0;
    final usageRatio =
        creditLimit > 0 ? (usedCredit / creditLimit).clamp(0.0, 1.0) : 0.0;
    final usageColor = usageRatio >= 0.85
        ? (isDark ? AppTheme.darkDanger : AppTheme.brandDanger)
        : usageRatio >= 0.6
            ? (isDark ? AppTheme.darkWarning : AppTheme.brandWarning)
            : (isDark ? AppTheme.darkSecondary : AppTheme.brandSecondary);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: bannerBg,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: bannerBorder),
          ),
          child: Row(
            children: <Widget>[
              Icon(
                isDelinquent
                    ? Icons.warning_amber_rounded
                    : Icons.check_circle_rounded,
                color: bannerFg,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      isDelinquent
                          ? 'Presentas cargos pendientes'
                          : 'Tu cuenta está al día',
                      style: TextStyle(
                        color: bannerFg,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      isDelinquent
                          ? 'Coordina tu pago con la administración del club.'
                          : 'Sin deuda vencida por encima de tu límite de crédito.',
                      style: TextStyle(
                        color: bannerFg.withValues(alpha: 0.88),
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisSpacing: 10,
          mainAxisSpacing: 10,
          childAspectRatio: 2.1,
          children: <Widget>[
            _KpiCard(
              label: 'Nro. de Cuenta',
              value:
                  '#${account.account.accountNumber.isEmpty ? '—' : account.account.accountNumber}',
              accentColor: scheme.primary,
            ),
            _KpiCard(
              label: 'Saldo Actual',
              value: _money(account.account.balance, currency),
              accentColor: account.account.balance < 0
                  ? (isDark ? AppTheme.darkDanger : AppTheme.brandDanger)
                  : (isDark
                      ? AppTheme.darkSecondary
                      : AppTheme.brandSecondary),
            ),
            _KpiCard(
              label: 'Total Pendiente',
              value: _money(account.totalPending, currency),
              accentColor: account.totalPending > 0
                  ? (isDark ? AppTheme.darkWarning : AppTheme.brandWarning)
                  : AppTheme.textMuted(context),
            ),
            _KpiCard(
              label: 'Crédito Disponible',
              value: _money(account.account.availableCredit, currency),
              accentColor:
                  isDark ? AppTheme.darkSecondary : AppTheme.brandSecondary,
            ),
          ],
        ),
        if (creditLimit > 0) ...<Widget>[
          const SizedBox(height: 10),
          Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          'Uso de crédito',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.headingColor(context),
                          ),
                        ),
                      ),
                      Text(
                        '${(usageRatio * 100).toStringAsFixed(0)}%',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: usageColor,
                        ).tabular,
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: LinearProgressIndicator(
                      value: usageRatio,
                      minHeight: 7,
                      backgroundColor: usageColor.withValues(alpha: 0.14),
                      valueColor: AlwaysStoppedAnimation<Color>(usageColor),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Utilizado ${_money(usedCredit, currency)} de ${_money(creditLimit, currency)}',
                    style: TextStyle(
                      fontSize: 11.5,
                      color: AppTheme.textMuted(context),
                    ).tabular,
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _KpiCard extends StatelessWidget {
  const _KpiCard({
    required this.label,
    required this.value,
    required this.accentColor,
  });

  final String label;
  final String value;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                color: AppTheme.textMuted(context),
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: accentColor,
              ).tabular,
            ),
          ],
        ),
      ),
    );
  }
}

class _MovementsTab extends StatelessWidget {
  const _MovementsTab({required this.account, required this.onRefresh});

  final PlayerSelfAccount account;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context) {
    final isDark = AppTheme.isDark(context);
    final currency = account.account.currency;
    if (account.movements.isEmpty) {
      return RefreshIndicator(
        onRefresh: onRefresh,
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: <Widget>[
            Center(
              child: Text(
                'No registras movimientos en este período.',
                style: TextStyle(color: AppTheme.textMuted(context)),
              ),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: account.movements.length,
        itemBuilder: (context, index) {
          final m = account.movements[index];
          final isPayment = m.type == 'PAYMENT';
          final isCancelled = m.type == 'CHARGE_CANCELLED';
          final amountColor = isCancelled
              ? AppTheme.textMuted(context)
              : isPayment
                  ? (isDark ? AppTheme.darkSecondary : AppTheme.brandSecondary)
                  : (isDark ? AppTheme.darkDanger : AppTheme.brandDanger);
          final amountText = isPayment
              ? '+${_money(m.creditUsd, currency)}'
              : m.debitUsd > 0
                  ? '-${_money(m.debitUsd, currency)}'
                  : 'Anulado';

          return Card(
            margin: const EdgeInsets.only(bottom: 10),
            child: ListTile(
              leading: CircleAvatar(
                backgroundColor: amountColor.withValues(alpha: 0.14),
                child: Icon(
                  isPayment
                      ? Icons.arrow_downward_rounded
                      : isCancelled
                          ? Icons.block_rounded
                          : Icons.arrow_upward_rounded,
                  color: amountColor,
                  size: 20,
                ),
              ),
              title: Text(
                m.description.isNotEmpty ? m.description : m.type,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: Text(
                <String>[
                  _shortDate(m.date),
                  if (m.originLabel.isNotEmpty) m.originLabel,
                  if (m.reference.isNotEmpty) m.reference,
                ].join(' · '),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12),
              ),
              trailing: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: <Widget>[
                  Text(
                    amountText,
                    style: TextStyle(
                      color: amountColor,
                      fontWeight: FontWeight.w800,
                    ).tabular,
                  ),
                  Text(
                    'Saldo ${_money(m.runningBalance, currency)}',
                    style: TextStyle(
                      fontSize: 11,
                      color: AppTheme.textMuted(context),
                    ).tabular,
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _ChargesTab extends StatefulWidget {
  const _ChargesTab({required this.account, required this.onRefresh});

  final PlayerSelfAccount account;
  final Future<void> Function() onRefresh;

  @override
  State<_ChargesTab> createState() => _ChargesTabState();
}

class _ChargesTabState extends State<_ChargesTab> {
  _ChargeFilter _filter = _ChargeFilter.all;

  @override
  Widget build(BuildContext context) {
    final isDark = AppTheme.isDark(context);
    final currency = widget.account.account.currency;
    final allCharges = widget.account.charges.isNotEmpty
        ? widget.account.charges
        : widget.account.pendingCharges;

    final filtered = allCharges.where((c) {
      return switch (_filter) {
        _ChargeFilter.all => true,
        _ChargeFilter.pending =>
          c.chargeStatus == 'PENDING' || c.chargeStatus == 'PARTIAL',
        _ChargeFilter.paid => c.chargeStatus == 'PAID',
        _ChargeFilter.cancelled => c.chargeStatus == 'CANCELLED',
      };
    }).toList(growable: false);

    return RefreshIndicator(
      onRefresh: widget.onRefresh,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        children: <Widget>[
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.only(bottom: 12),
            child: Row(
              children: const <(_ChargeFilter, String)>[
                (_ChargeFilter.all, 'Todos'),
                (_ChargeFilter.pending, 'Pendientes'),
                (_ChargeFilter.paid, 'Pagados'),
                (_ChargeFilter.cancelled, 'Anulados'),
              ].map((opt) {
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(opt.$2),
                    selected: _filter == opt.$1,
                    visualDensity: VisualDensity.compact,
                    onSelected: (_) {
                      HapticFeedback.selectionClick();
                      setState(() => _filter = opt.$1);
                    },
                  ),
                );
              }).toList(growable: false),
            ),
          ),
          if (filtered.isEmpty)
            Padding(
              padding: const EdgeInsets.all(24),
              child: Center(
                child: Text(
                  'No hay cargos para este filtro.',
                  style: TextStyle(color: AppTheme.textMuted(context)),
                ),
              ),
            )
          else
            ...filtered.map((c) {
              final (label, color) = switch (c.chargeStatus) {
                'PAID' => (
                    'Pagado',
                    isDark ? AppTheme.darkSecondary : AppTheme.brandSecondary,
                  ),
                'PARTIAL' => (
                    'Parcial',
                    isDark ? AppTheme.darkWarning : AppTheme.brandWarning,
                  ),
                'CANCELLED' => ('Anulado', AppTheme.textMuted(context)),
                _ => (
                    'Pendiente',
                    isDark ? AppTheme.darkDanger : AppTheme.brandDanger,
                  ),
              };
              return Card(
                margin: const EdgeInsets.only(bottom: 10),
                child: ListTile(
                  title: Text(
                    c.description,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    <String>[
                      if (c.chargeDate != null) _shortDate(c.chargeDate!),
                      if (c.originLabel.isNotEmpty) c.originLabel,
                      label,
                    ].join(' · '),
                    style: TextStyle(
                      color: color,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  trailing: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: <Widget>[
                      Text(
                        _money(c.chargeAmount, currency),
                        style: const TextStyle(fontWeight: FontWeight.w800)
                            .tabular,
                      ),
                      if (c.balanceRemaining > 0)
                        Text(
                          'Resta ${_money(c.balanceRemaining, currency)}',
                          style: TextStyle(
                            fontSize: 11,
                            color: isDark
                                ? AppTheme.darkDanger
                                : AppTheme.brandDanger,
                          ).tabular,
                        ),
                    ],
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }
}

class _PaymentsTab extends StatelessWidget {
  const _PaymentsTab({required this.account, required this.onRefresh});

  final PlayerSelfAccount account;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context) {
    final isDark = AppTheme.isDark(context);
    final currency = account.account.currency;
    final green = isDark ? AppTheme.darkSecondary : AppTheme.brandSecondary;
    final greenSoft =
        isDark ? AppTheme.darkSecondarySoft : AppTheme.brandSecondarySoft;

    if (account.payments.isEmpty) {
      return RefreshIndicator(
        onRefresh: onRefresh,
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: <Widget>[
            Center(
              child: Text(
                'Aún no hay pagos registrados.',
                style: TextStyle(color: AppTheme.textMuted(context)),
              ),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: account.payments.length,
        itemBuilder: (context, index) {
          final p = account.payments[index];
          return Card(
            margin: const EdgeInsets.only(bottom: 10),
            child: ListTile(
              leading: CircleAvatar(
                backgroundColor: greenSoft,
                child: Icon(
                  Icons.payments_outlined,
                  color: green,
                ),
              ),
              title: Text(
                p.paymentMethodName ?? 'Pago',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: Text(
                <String>[
                  _shortDate(p.paymentDate),
                  if (p.reference != null) p.reference!,
                  if (p.transmitter != null) p.transmitter!,
                ].join(' · '),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              trailing: Text(
                '+${_money(p.paymentAmount, currency)}',
                style: TextStyle(
                  color: green,
                  fontWeight: FontWeight.w800,
                ).tabular,
              ),
            ),
          );
        },
      ),
    );
  }
}

String _money(double amount, String currency) {
  final symbol = currency.toUpperCase() == 'USD' ? r'$' : '$currency ';
  return '$symbol${amount.toStringAsFixed(2)}';
}

String _shortDate(String raw) {
  if (raw.isEmpty) return '';
  final dt = DateTime.tryParse(raw);
  if (dt == null) return raw.length >= 10 ? raw.substring(0, 10) : raw;
  final d = dt.day.toString().padLeft(2, '0');
  final m = dt.month.toString().padLeft(2, '0');
  return '$d/$m/${dt.year}';
}
