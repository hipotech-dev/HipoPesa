import 'package:flutter_test/flutter_test.dart';
import 'package:hipopesa/features/finance/domain/finance_calculator.dart';
import 'package:hipopesa/features/finance/domain/finance_models.dart';
import 'package:hipopesa/features/finance/domain/integrity_check.dart';
import 'package:hipopesa/features/finance/domain/ledger_policy.dart';
import 'package:hipopesa/features/savings/savings_allocation.dart';

import 'ledger_policy_test.dart' show acct, tx;

/// The ten-step journey from the engineering brief. Every figure must agree.
void main() {
  test('cash and bank, transfer, savings allocation, food budget, partial refund', () {
    final cash = acct('cash', 'Cash');
    final bank = acct('bank', 'NBC');
    final accounts = [cash, bank];
    final ledger = <MoneyTransaction>[];

    void post(MoneyTransaction t) {
      expect(validatePosting(tx: t, accounts: accounts, existing: ledger), isNull);
      ledger.add(t);
    }

    final dec = DateTime(2026, 12, 10);
    post(tx('salary', TxType.income, 500000, 'cash', category: 'salary', at: dec));
    post(tx('move', TxType.transfer, 300000, 'cash', to: 'bank', at: dec));

    var balances = computeBalances(accounts, ledger);
    expect(balances['cash'], 200000);
    expect(balances['bank'], 300000);
    expect(totalBalance(accounts, balances, 'TZS'), 500000);

    final goal = AllocationEntry(
        id: 'al1', goalId: 'emergency', accountId: 'bank', currency: 'TZS', type: AllocationEntryType.allocate, amountMinor: 100000, date: dec);
    expect(validateAllocation(entry: goal, account: bank, accountBalanceMinor: balances['bank']!, existing: const []), isNull);
    final allocations = [goal];
    expect(unallocatedMinor(bank, balances['bank']!, allocations), 200000);
    expect(totalBalance(accounts, computeBalances(accounts, ledger), 'TZS'), 500000);

    // The bank has 300,000 but 100,000 is earmarked: free money is 200,000.
    post(tx('lunch', TxType.expense, 80000, 'bank', category: 'food', at: dec));
    post(tx('refund', TxType.income, 20000, 'bank', kind: TxKind.refund, refundOf: 'lunch', at: DateTime(2026, 12, 12)));

    balances = computeBalances(accounts, ledger);
    expect(balances['bank'], 240000);
    expect(totalBalance(accounts, balances, 'TZS'), 440000);

    final food = spendingEntries(ledger).where((e) => e.categoryId == 'food').fold<int>(0, (s, e) => s + e.amountMinor);
    expect(food, 60000);

    final earned = ledger.where((t) => t.type == TxType.income && t.kind == TxKind.standard).fold<int>(0, (s, t) => s + t.amountMinor);
    expect(earned, 500000);

    expect(checkIntegrity(accounts: accounts, transactions: ledger, shownBalances: balances), isEmpty);
  });
}
