import 'package:flutter_test/flutter_test.dart';
import 'package:hipopesa/features/finance/domain/finance_calculator.dart';
import 'package:hipopesa/features/finance/domain/finance_models.dart';
import 'package:hipopesa/features/home/dashboard_metrics.dart';

Account _account(String id, int opening, {String currency = 'TZS'}) => Account(
      id: id,
      name: id,
      type: AccountType.cash,
      currency: currency,
      openingBalanceMinor: opening,
      createdAt: DateTime(2026, 1, 1),
    );

MoneyTransaction _tx(TxType type, int amount, DateTime date, {String account = 'a', String? to}) => MoneyTransaction(
      id: '${type.name}$amount${date.day}',
      type: type,
      amountMinor: amount,
      currency: 'TZS',
      accountId: account,
      toAccountId: to,
      occurredAt: date,
      paymentMethod: PaymentMethod.cash,
      createdAt: date,
      updatedAt: date,
    );

double? _change(List<Account> accounts, List<MoneyTransaction> txs, {String currency = 'TZS'}) =>
    balanceChangeSinceMonthStart(
      accounts: accounts,
      balances: computeBalances(accounts, txs),
      transactions: txs,
      currency: currency,
      now: DateTime(2026, 12, 17),
    );

void main() {
  test('no activity this month: nothing to compare', () {
    expect(_change([_account('a', 1000)], [_tx(TxType.income, 500, DateTime(2026, 11, 20))]), isNull);
  });

  test('income this month raises the balance by the right percentage', () {
    // Start of month 1000, +250 income -> 1250, which is +25%.
    expect(_change([_account('a', 1000)], [_tx(TxType.income, 250, DateTime(2026, 12, 5))]), closeTo(25, 1e-9));
  });

  test('expenses give a negative change; transfers between accounts change nothing', () {
    final accounts = [_account('a', 1000), _account('b', 1000)];
    final txs = [
      _tx(TxType.expense, 200, DateTime(2026, 12, 5)),
      _tx(TxType.transfer, 700, DateTime(2026, 12, 6), to: 'b'),
    ];
    expect(_change(accounts, txs), closeTo(-10, 1e-9)); // 2000 -> 1800
  });

  test('a non-positive starting balance gives no percentage', () {
    expect(_change([_account('a', 0)], [_tx(TxType.income, 500, DateTime(2026, 12, 5))]), isNull);
  });

  test('other currencies are ignored', () {
    expect(_change([_account('a', 1000, currency: 'USD')], [_tx(TxType.income, 500, DateTime(2026, 12, 5))]), isNull);
  });
}
