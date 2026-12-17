enum AccountType { cash, bank, mobileMoney, savings, other }

enum TxType { income, expense, transfer }

enum PaymentMethod { cash, bank, mobileMoney, card, other }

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
  });

  final String id;
  final String name;
  final AccountType type;
  final String currency;
  final int openingBalanceMinor;
  final DateTime createdAt;
  final String? description;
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
}
