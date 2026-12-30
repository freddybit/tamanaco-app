/// Strictly read-only player account models matching `GET /finances/my-account`.
/// No mutations or PDF exports exist in Phase 1.
final class AccountSummary {
  const AccountSummary({
    required this.accountKey,
    required this.accountNumber,
    required this.statusAccount,
    required this.balance,
    required this.currency,
  });

  final int accountKey;
  final String accountNumber;
  final String statusAccount;
  final double balance;
  final String currency;

  factory AccountSummary.fromJson(Map<String, Object?> json) {
    return AccountSummary(
      accountKey: (json['accountKey'] as num?)?.toInt() ?? 0,
      accountNumber: (json['accountNumber'] as String?) ?? '',
      statusAccount: (json['statusAccount'] as String?) ?? '',
      balance: (json['balance'] as num?)?.toDouble() ?? 0,
      currency: (json['currency'] as String?) ?? 'USD',
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'accountKey': accountKey,
        'accountNumber': accountNumber,
        'statusAccount': statusAccount,
        'balance': balance,
        'currency': currency,
      };
}

final class AccountChargeItem {
  const AccountChargeItem({
    required this.description,
    required this.chargeStatus,
    required this.chargeAmount,
    required this.balanceRemaining,
    this.chargeDate,
  });

  final String description;
  final String chargeStatus;
  final double chargeAmount;
  final double balanceRemaining;
  final String? chargeDate;

  factory AccountChargeItem.fromJson(Map<String, Object?> json) {
    final desc = json['description'] ?? json['productName'] ?? 'Cargo';
    return AccountChargeItem(
      description: desc.toString(),
      chargeStatus: (json['chargeStatus'] as String?) ?? '',
      chargeAmount: (json['chargeAmount'] as num?)?.toDouble() ?? 0,
      balanceRemaining: (json['balanceRemaining'] as num?)?.toDouble() ?? 0,
      chargeDate: json['chargeDate']?.toString(),
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'description': description,
        'chargeStatus': chargeStatus,
        'chargeAmount': chargeAmount,
        'balanceRemaining': balanceRemaining,
        'chargeDate': chargeDate,
      };
}

final class AccountPaymentItem {
  const AccountPaymentItem({
    required this.paymentAmount,
    required this.paymentDate,
    this.reference,
    this.paymentMethodName,
  });

  final double paymentAmount;
  final String paymentDate;
  final String? reference;
  final String? paymentMethodName;

  factory AccountPaymentItem.fromJson(Map<String, Object?> json) {
    return AccountPaymentItem(
      paymentAmount: (json['paymentAmount'] as num?)?.toDouble() ?? 0,
      paymentDate: json['paymentDate']?.toString() ?? '',
      reference: json['reference'] as String?,
      paymentMethodName: json['paymentMethodName'] as String?,
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'paymentAmount': paymentAmount,
        'paymentDate': paymentDate,
        'reference': reference,
        'paymentMethodName': paymentMethodName,
      };
}

final class PlayerSelfAccount {
  const PlayerSelfAccount({
    required this.account,
    required this.delinquencyStatus,
    required this.totalPending,
    required this.pendingCharges,
    required this.completedCharges,
    required this.payments,
  });

  final AccountSummary account;
  final String delinquencyStatus;
  final double totalPending;
  final List<AccountChargeItem> pendingCharges;
  final List<AccountChargeItem> completedCharges;
  final List<AccountPaymentItem> payments;

  factory PlayerSelfAccount.fromJson(Map<String, Object?> json) {
    List<AccountChargeItem> parseCharges(String key) {
      final raw = json[key];
      if (raw is! List<Object?>) return const <AccountChargeItem>[];
      return raw
          .whereType<Map<String, Object?>>()
          .map(AccountChargeItem.fromJson)
          .toList(growable: false);
    }

    final paymentsRaw = json['payments'];
    final accountRaw = json['account'];

    return PlayerSelfAccount(
      account: accountRaw is Map<String, Object?>
          ? AccountSummary.fromJson(accountRaw)
          : const AccountSummary(
              accountKey: 0,
              accountNumber: '',
              statusAccount: '',
              balance: 0,
              currency: 'USD',
            ),
      delinquencyStatus: (json['delinquencyStatus'] as String?) ?? '',
      totalPending: (json['totalPending'] as num?)?.toDouble() ?? 0,
      pendingCharges: parseCharges('pendingCharges'),
      completedCharges: parseCharges('completedCharges'),
      payments: paymentsRaw is List<Object?>
          ? paymentsRaw
              .whereType<Map<String, Object?>>()
              .map(AccountPaymentItem.fromJson)
              .toList(growable: false)
          : const <AccountPaymentItem>[],
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'account': account.toJson(),
        'delinquencyStatus': delinquencyStatus,
        'totalPending': totalPending,
        'pendingCharges':
            pendingCharges.map((c) => c.toJson()).toList(growable: false),
        'completedCharges':
            completedCharges.map((c) => c.toJson()).toList(growable: false),
        'payments': payments.map((p) => p.toJson()).toList(growable: false),
      };
}
