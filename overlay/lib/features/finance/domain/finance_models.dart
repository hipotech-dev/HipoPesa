enum AccountType { cash, bank, mobileMoney, savings, other }

enum TxType { income, expense, transfer }

enum PaymentMethod { cash, bank, mobileMoney, card, other }

/// What a transaction MEANS, separate from which way it moves money ([TxType]).
///
/// - standard: an ordinary income, expense or transfer (every record saved before this field existed).
/// - refund: money returned for an earlier expense. Stored as income so balances stay exact,
///   but it is NOT earned income: it reduces the spending of the expense it refers to.
/// - adjustment: an audited correction (for example of an opening balance). Stored as income or
///   expense by sign, but it is neither earned income nor spending.
enum TxKind { standard, refund, adjustment }

T enumFromName<T extends Enum>(List<T> values, String? name, T fallback) {
  for (final v in values) {
    if (v.name == name) return v;
  }
  return fallback;
}

class Account {
  const Account({
    required this.id,
    required this.name,
    required this.type,
    required this.currency,
    required this.openingBalanceMinor,
    required this.createdAt,
    this.description,
    this.archived = false,
    this.allowOverdraft = false,
    this.overdraftLimitMinor = 0,
  });

  final String id;
  final String name;
  final AccountType type;
  final String currency;
  final int openingBalanceMinor;
  final DateTime createdAt;
  final String? description;

  /// Archived accounts keep their history and appear in reports, but accept no new transactions.
  final bool archived;

  /// When false (the default) spending and transfers cannot take the balance below zero.
  final bool allowOverdraft;

  /// How far below zero the balance may go when [allowOverdraft] is true. Minor units, >= 0.
  final int overdraftLimitMinor;
}

/// Named MoneyTransaction to avoid clashing with Firestore's Transaction.
/// A transfer is ONE record (accountId -> toAccountId), so it is atomic by construction.
class MoneyTransaction {
  const MoneyTransaction({
    required this.id,
    required this.type,
    required this.amountMinor,
    required this.currency,
    required this.accountId,
    required this.occurredAt,
    required this.paymentMethod,
    required this.createdAt,
    required this.updatedAt,
    this.title = '',
    this.toAccountId,
    this.categoryId,
    this.description,
    this.kind = TxKind.standard,
    this.refundOfId,
    this.adjustmentFromMinor,
    this.adjustmentToMinor,
    this.reason,
  });

  final String id;
  final TxType type;
  final int amountMinor;
  final String currency;
  final String accountId;
  final DateTime occurredAt;
  final PaymentMethod paymentMethod;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String title;
  final String? toAccountId;
  final String? categoryId;
  final String? description;

  final TxKind kind;

  /// For a refund: the id of the expense it gives money back for.
  final String? refundOfId;

  /// For an adjustment of an opening balance: the amounts before and after the correction.
  final int? adjustmentFromMinor;
  final int? adjustmentToMinor;

  /// Why a correction or refund was recorded.
  final String? reason;
}
