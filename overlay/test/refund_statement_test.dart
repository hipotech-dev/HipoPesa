import 'package:flutter_test/flutter_test.dart';
import 'package:hipopesa/features/budgets/budget_data.dart';
import 'package:hipopesa/features/finance/domain/finance_models.dart';
import 'package:hipopesa/features/reports/domain/report_period.dart';
import 'package:hipopesa/features/reports/domain/statement.dart';
import 'package:hipopesa/features/savings/savings_allocation.dart';
import 'package:hipopesa/features/savings/savings_goal.dart';

MoneyTransaction _tx(String id, TxType type, int amount, DateTime at,
        {String? category, TxKind kind = TxKind.standard, String? refundOf}) =>
    MoneyTransaction(
      id: id,
      type: type,
      amountMinor: amount,
      currency: 'TZS',
      accountId: 'a',
      categoryId: category,
      occurredAt: at,
      paymentMethod: PaymentMethod.other,
      createdAt: at,
      updatedAt: at,
      kind: kind,
      refundOfId: refundOf,
    );

void main() {
  final account = Account(
      id: 'a', name: 'Bank', type: AccountType.bank, currency: 'TZS', openingBalanceMinor: 500000, createdAt: DateTime(2026, 1, 1));
  final range = ReportRange(from: DateTime(2026, 12, 1), toExclusive: DateTime(2027, 1, 1));

  test('a refund is negative spending, not income, and the closing balance still adds up', () {
    final txs = [
      _tx('salary', TxType.income, 100000, DateTime(2026, 12, 2), category: 'salary'),
      _tx('lunch', TxType.expense, 80000, DateTime(2026, 12, 3), category: 'food'),
      _tx('r1', TxType.income, 20000, DateTime(2026, 12, 5), kind: TxKind.refund, refundOf: 'lunch'),
    ];
    final s = buildStatement(
        accounts: [account], transactions: txs, budgets: const <Budget>[], currency: 'TZS', range: range, generatedAt: DateTime(2026, 12, 31));
    expect(s.incomeMinor, 100000);
    expect(s.expenseMinor, 60000);
    expect(s.closingMinor, 500000 + 100000 - 60000);
    expect(s.expenseByCategory.single.categoryId, 'food');
    expect(s.expenseByCategory.single.totalMinor, 60000);
  });

  test('money set aside for a manual goal counts toward it without touching any balance', () {
    final goal = SavingsGoal(id: 'g', name: 'Phone', currency: 'TZS', targetMinor: 300000, createdAt: DateTime(2026, 1, 1));
    final alloc = AllocationEntry(
        id: 'e', goalId: 'g', accountId: 'a', currency: 'TZS', type: AllocationEntryType.allocate, amountMinor: 100000, date: DateTime(2026, 12, 5));
    final p = progressFor(goal, contributions: const [], accounts: [account], balances: {'a': 500000}, allocations: [alloc]);
    expect(p.savedMinor, 100000);
  });
}
