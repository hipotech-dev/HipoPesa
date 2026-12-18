import '../finance/domain/finance_calculator.dart';
import '../finance/domain/finance_models.dart';

/// Change of the [currency] total since the start of the month, as a percentage.
///
/// The balance at the start of the month is the current total minus everything
/// recorded from that moment on (transfers between same-currency accounts never
/// change the total). Returns null when there is nothing honest to compare:
/// no accounts in the currency, no activity this month, or a starting balance
/// that is zero or negative (a percentage would be meaningless).
double? balanceChangeSinceMonthStart({
  required Iterable<Account> accounts,
  required Map<String, int> balances,
  required Iterable<MoneyTransaction> transactions,
  required String currency,
  required DateTime now,
}) {
  final inCurrency = accounts.where((a) => a.currency == currency).toList();
  if (inCurrency.isEmpty) return null;

  final monthStart = monthRange(now).from;
  final since = summarize(transactions, currency: currency, from: monthStart, toExclusive: DateTime(9999));
  if (since.incomeMinor == 0 && since.expenseMinor == 0) return null;

  final current = totalBalance(inCurrency, balances, currency);
  final start = current - since.netMinor;
  if (start <= 0) return null;
  return (current - start) / start * 100;
}
