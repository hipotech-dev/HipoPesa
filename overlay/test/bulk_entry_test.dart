import 'package:flutter_test/flutter_test.dart';
import 'package:hipopesa/features/finance/domain/bulk_entry.dart';
import 'package:hipopesa/features/finance/domain/finance_models.dart';
import 'package:hipopesa/features/finance/domain/ledger_policy.dart';

void main() {
  final now = DateTime(2026, 12, 21);
  final account = Account(
      id: 'a', name: 'Cash', type: AccountType.cash, currency: 'TZS', openingBalanceMinor: 10000, createdAt: now);
  MoneyTransaction tx(int i, TxType type, int amount) => MoneyTransaction(
      id: bulkTxId('op', i), type: type, amountMinor: amount, currency: 'TZS', accountId: 'a',
      occurredAt: now, paymentMethod: PaymentMethod.cash, createdAt: now, updatedAt: now);
  check(List<MoneyTransaction> rows) =>
      validateBulk(rows: rows, accounts: [account], existing: [], today: now);

  test('totals, income covering expenses, combined overspend, retry detection', () {
    final rows = [tx(0, TxType.expense, 15000), tx(1, TxType.income, 5000)];
    expect(bulkTotals(rows), (income: 5000, expense: 15000));
    expect(check(rows), isNull);
    final over = check([tx(0, TxType.expense, 6000), tx(1, TxType.expense, 6000)]);
    expect(over, (row: 1, reason: PostingRejection.insufficientFunds));
    expect(bulkAlreadySaved('op', rows), isTrue);
    expect(bulkAlreadySaved('other', rows), isFalse);
  });
}
