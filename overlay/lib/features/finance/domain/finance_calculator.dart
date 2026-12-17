import 'default_categories.dart';
import 'finance_models.dart';

/// All money maths lives here as pure functions on integer minor units.
///
/// Rules:
/// - Balance(account) = opening + income - expense - transfers out + transfers in.
/// - Transfers between the user's own accounts never count as income or expense.
/// - Date ranges are in the device's local time: start inclusive, end exclusive.

Map<String, int> computeBalances(Iterable<Account> accounts, Iterable<MoneyTransaction> transactions) {
  final balances = <String, int>{for (final a in accounts) a.id: a.openingBalanceMinor};
  void add(String id, int delta) {
    final current = balances[id];
    if (current != null) balances[id] = current + delta;
  }

  for (final t in transactions) {
    switch (t.type) {
      case TxType.income:
        add(t.accountId, t.amountMinor);
      case TxType.expense:
        add(t.accountId, -t.amountMinor);
      case TxType.transfer:
        add(t.accountId, -t.amountMinor);
        final to = t.toAccountId;
        if (to != null) add(to, t.amountMinor);
    }
  }
  return balances;
}

/// Sum of balances of the accounts that use [currency]. Other currencies are never mixed in.
int totalBalance(Iterable<Account> accounts, Map<String, int> balances, String currency) {
  var total = 0;
  for (final a in accounts) {
    if (a.currency == currency) total += balances[a.id] ?? 0;
  }
  return total;
}

class PeriodSummary {
  const PeriodSummary({required this.incomeMinor, required this.expenseMinor});
  final int incomeMinor;
  final int expenseMinor;
  int get netMinor => incomeMinor - expenseMinor;
}

PeriodSummary summarize(
  Iterable<MoneyTransaction> transactions, {
  required String currency,
  required DateTime from,
  required DateTime toExclusive,
}) {
  var income = 0;
  var expense = 0;
  for (final t in transactions) {
    if (t.currency != currency || t.type == TxType.transfer) continue;
    if (t.occurredAt.isBefore(from) || !t.occurredAt.isBefore(toExclusive)) continue;
    if (t.type == TxType.income) {
      income += t.amountMinor;
    } else {
      expense += t.amountMinor;
    }
  }
  return PeriodSummary(incomeMinor: income, expenseMinor: expense);
}

({DateTime from, DateTime toExclusive}) monthRange(DateTime now) =>
    (from: DateTime(now.year, now.month), toExclusive: DateTime(now.year, now.month + 1));

enum TxSort { newest, oldest, highest, lowest }

List<MoneyTransaction> filterTransactions(
  Iterable<MoneyTransaction> transactions, {
  String query = '',
  TxType? type,
  String? accountId,
}) {
  final q = query.trim().toLowerCase();
  return [
    for (final t in transactions)
      if ((type == null || t.type == type) &&
          (accountId == null || t.accountId == accountId || t.toAccountId == accountId) &&
          (q.isEmpty || _matches(t, q)))
        t,
  ];
}

bool _matches(MoneyTransaction t, String q) {
  final category = categoryById(t.categoryId);
  final haystack = [t.title, t.description ?? '', category?.en ?? '', category?.sw ?? ''].join(' ').toLowerCase();
  return haystack.contains(q);
}

List<MoneyTransaction> sortTransactions(Iterable<MoneyTransaction> transactions, TxSort sort) {
  int byDateDesc(MoneyTransaction a, MoneyTransaction b) {
    final c = b.occurredAt.compareTo(a.occurredAt);
    return c != 0 ? c : b.createdAt.compareTo(a.createdAt);
  }

  final list = [...transactions];
  switch (sort) {
    case TxSort.newest:
      list.sort(byDateDesc);
    case TxSort.oldest:
      list.sort((a, b) => byDateDesc(b, a));
    case TxSort.highest:
      list.sort((a, b) => b.amountMinor.compareTo(a.amountMinor));
    case TxSort.lowest:
      list.sort((a, b) => a.amountMinor.compareTo(b.amountMinor));
  }
  return list;
}
