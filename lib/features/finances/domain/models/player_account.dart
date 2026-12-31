import '../../../../core/network/json_parsers.dart';

/// Strictly read-only player account models matching
/// `GET /finances/my-account/statement` (and backward-compatible with cached
/// `GET /finances/my-account` payloads).
/// No mutations or PDF exports exist in Phase 1.
final class AccountSummary {
  const AccountSummary({
    required this.accountKey,
    required this.accountNumber,
    required this.statusAccount,
    required this.balance,
    required this.creditLimit,
    required this.availableCredit,
    required this.currency,
  });

  final int accountKey;
  final String accountNumber;
  final String statusAccount;
  final double balance;
  /// Retained strictly for API DTO deserialization; admin-only, never display in player UI.
  final double creditLimit;
  /// Retained strictly for API DTO deserialization; admin-only, never display in player UI.
  final double availableCredit;
  final String currency;

  factory AccountSummary.fromJson(Map<String, Object?> json) {
    return AccountSummary(
      accountKey: jsonInt(json['accountKey']),
      // Backend returns accountNumber as an integer (`number`); parse defensively.
      accountNumber: jsonString(json['accountNumber']),
      statusAccount: jsonString(json['statusAccount']),
      balance: jsonDouble(json['balance']),
      creditLimit: jsonDouble(json['creditLimit']),
      availableCredit: jsonDouble(json['availableCredit']),
      currency: jsonString(json['currency'], 'USD'),
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'accountKey': accountKey,
        'accountNumber': accountNumber,
        'statusAccount': statusAccount,
        'balance': balance,
        'creditLimit': creditLimit,
        'availableCredit': availableCredit,
        'currency': currency,
      };
}

final class AccountChargeItem {
  const AccountChargeItem({
    this.chargeKey = 0,
    required this.description,
    this.originLabel = '',
    required this.chargeStatus,
    required this.chargeAmount,
    this.paidAmount = 0,
    required this.balanceRemaining,
    this.chargeDate,
  });

  final int chargeKey;
  final String description;
  final String originLabel;
  final String chargeStatus;
  final double chargeAmount;
  final double paidAmount;
  final double balanceRemaining;
  final String? chargeDate;

  bool get isPending =>
      chargeStatus == 'PENDING' || chargeStatus == 'PARTIAL';

  factory AccountChargeItem.fromJson(Map<String, Object?> json) {
    final desc = jsonString(
      json['description'] ?? json['productName'],
      'Cargo',
    );
    return AccountChargeItem(
      chargeKey: jsonInt(json['chargeKey']),
      description: desc,
      originLabel: jsonString(json['originLabel']),
      chargeStatus: jsonString(json['chargeStatus']),
      chargeAmount: jsonDouble(json['chargeAmount']),
      paidAmount: jsonDouble(json['paidAmount']),
      balanceRemaining: jsonDouble(json['balanceRemaining']),
      chargeDate: jsonNullableString(json['chargeDate']),
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'chargeKey': chargeKey,
        'description': description,
        'originLabel': originLabel,
        'chargeStatus': chargeStatus,
        'chargeAmount': chargeAmount,
        'paidAmount': paidAmount,
        'balanceRemaining': balanceRemaining,
        'chargeDate': chargeDate,
      };
}

final class AccountPaymentItem {
  const AccountPaymentItem({
    this.paymentKey = 0,
    required this.paymentAmount,
    this.originalAmount = 0,
    this.badge = 'USD',
    required this.paymentDate,
    this.reference,
    this.paymentMethodName,
    this.transmitter,
  });

  final int paymentKey;
  final double paymentAmount;
  final double originalAmount;
  final String badge;
  final String paymentDate;
  final String? reference;
  final String? paymentMethodName;
  final String? transmitter;

  factory AccountPaymentItem.fromJson(Map<String, Object?> json) {
    final amount = jsonDouble(json['paymentAmount']);
    return AccountPaymentItem(
      paymentKey: jsonInt(json['paymentKey']),
      paymentAmount: amount,
      originalAmount: jsonDouble(json['originalAmount'], amount),
      badge: jsonString(json['badge'], 'USD'),
      paymentDate: jsonString(json['paymentDate']),
      reference: jsonNullableString(json['reference']),
      paymentMethodName: jsonNullableString(json['paymentMethodName']),
      transmitter: jsonNullableString(json['transmitter']),
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'paymentKey': paymentKey,
        'paymentAmount': paymentAmount,
        'originalAmount': originalAmount,
        'badge': badge,
        'paymentDate': paymentDate,
        'reference': reference,
        'paymentMethodName': paymentMethodName,
        'transmitter': transmitter,
      };
}

final class AccountMovementItem {
  const AccountMovementItem({
    required this.date,
    required this.type,
    required this.reference,
    required this.description,
    required this.originLabel,
    required this.debitUsd,
    required this.creditUsd,
    required this.runningBalance,
    required this.status,
  });

  final String date;
  final String type;
  final String reference;
  final String description;
  final String originLabel;
  final double debitUsd;
  final double creditUsd;
  final double runningBalance;
  final String status;

  factory AccountMovementItem.fromJson(Map<String, Object?> json) {
    return AccountMovementItem(
      date: jsonString(json['date']),
      type: jsonString(json['type']),
      reference: jsonString(json['reference']),
      description: jsonString(json['description']),
      originLabel: jsonString(json['originLabel']),
      debitUsd: jsonDouble(json['debitUsd']),
      creditUsd: jsonDouble(json['creditUsd']),
      runningBalance: jsonDouble(json['runningBalance']),
      status: jsonString(json['status']),
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'date': date,
        'type': type,
        'reference': reference,
        'description': description,
        'originLabel': originLabel,
        'debitUsd': debitUsd,
        'creditUsd': creditUsd,
        'runningBalance': runningBalance,
        'status': status,
      };
}

final class PlayerSelfAccount {
  const PlayerSelfAccount({
    required this.account,
    required this.delinquencyStatus,
    required this.totalPending,
    this.charges = const <AccountChargeItem>[],
    required this.pendingCharges,
    required this.completedCharges,
    required this.payments,
    this.movements = const <AccountMovementItem>[],
  });

  final AccountSummary account;
  final String delinquencyStatus;
  final double totalPending;
  final List<AccountChargeItem> charges;
  final List<AccountChargeItem> pendingCharges;
  final List<AccountChargeItem> completedCharges;
  final List<AccountPaymentItem> payments;
  final List<AccountMovementItem> movements;

  bool get isDelinquent => delinquencyStatus.toLowerCase().contains('moroso');

  factory PlayerSelfAccount.fromJson(Map<String, Object?> json) {
    final accountMap = jsonMap(json['account']);
    final allChargesRaw = jsonMapList(json['charges']);
    final pendingRaw = jsonMapList(json['pendingCharges']);
    final completedRaw = jsonMapList(json['completedCharges']);

    final allCharges = allChargesRaw
        .map(AccountChargeItem.fromJson)
        .toList(growable: false);
    final pendingCharges = pendingRaw.isNotEmpty
        ? pendingRaw.map(AccountChargeItem.fromJson).toList(growable: false)
        : allCharges.where((c) => c.isPending).toList(growable: false);
    final completedCharges = completedRaw.isNotEmpty
        ? completedRaw.map(AccountChargeItem.fromJson).toList(growable: false)
        : allCharges
            .where((c) => c.chargeStatus == 'PAID')
            .toList(growable: false);

    final mergedCharges = allCharges.isNotEmpty
        ? allCharges
        : <AccountChargeItem>[...pendingCharges, ...completedCharges];

    return PlayerSelfAccount(
      account: accountMap != null
          ? AccountSummary.fromJson(accountMap)
          : const AccountSummary(
              accountKey: 0,
              accountNumber: '',
              statusAccount: '',
              balance: 0,
              creditLimit: 0,
              availableCredit: 0,
              currency: 'USD',
            ),
      delinquencyStatus: jsonString(json['delinquencyStatus'], 'Al día'),
      totalPending: jsonDouble(json['totalPending']),
      charges: mergedCharges,
      pendingCharges: pendingCharges,
      completedCharges: completedCharges,
      payments: jsonMapList(json['payments'])
          .map(AccountPaymentItem.fromJson)
          .toList(growable: false),
      movements: jsonMapList(json['movements'])
          .map(AccountMovementItem.fromJson)
          .toList(growable: false),
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'account': account.toJson(),
        'delinquencyStatus': delinquencyStatus,
        'totalPending': totalPending,
        'charges': charges.map((c) => c.toJson()).toList(growable: false),
        'pendingCharges':
            pendingCharges.map((c) => c.toJson()).toList(growable: false),
        'completedCharges':
            completedCharges.map((c) => c.toJson()).toList(growable: false),
        'payments': payments.map((p) => p.toJson()).toList(growable: false),
        'movements': movements.map((m) => m.toJson()).toList(growable: false),
      };
}
