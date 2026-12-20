import 'package:flutter_test/flutter_test.dart';
import 'package:hipopesa/features/finance/domain/finance_calculator.dart';
import 'package:hipopesa/features/finance/domain/finance_models.dart';
import 'package:hipopesa/features/finance/domain/integrity_check.dart';

import 'ledger_policy_test.dart' show acct, tx;

void main() {
  group('integrity check', () {
    final cash = acct('cash', 'Cash', opening: 300000);
    final bank = acct('bank', 'NBC', opening: 200000);

    test('a clean ledger has no issues and matching projections', () {
      final txs = [tx('t', TxType.transfer, 100000, 'cash', to: 'bank')];
      expect(checkIntegrity(accounts: [cash, bank], transactions: txs, shownBalances: computeBalances([cash, bank], txs)),
          isEmpty);
    });
    test('detects orphan, same-account, currency and amount problems', () {
      final issues = checkIntegrity(accounts: [cash, bank], transactions: [
        tx('a', TxType.income, 5, 'ghost'),
        tx('b', TxType.transfer, 5, 'cash', to: 'ghost'),
        tx('c', TxType.transfer, 5, 'cash', to: 'cash'),
        tx('d', TxType.expense, 5, 'cash', currency: 'USD'),
        tx('e', TxType.expense, 0, 'cash'),
      ]);
      final types = issues.map((i) => i.type).toSet();
      expect(types.contains(IntegrityIssueType.missingAccount), isTrue);
      expect(types.contains(IntegrityIssueType.missingDestination), isTrue);
      expect(types.contains(IntegrityIssueType.sameAccountTransfer), isTrue);
      expect(types.contains(IntegrityIssueType.currencyMismatch), isTrue);
      expect(types.contains(IntegrityIssueType.nonPositiveAmount), isTrue);
    });
    test('detects refunds without an expense and refunds above the expense', () {
      final food = tx('food', TxType.expense, 100, 'cash');
      final issues = checkIntegrity(accounts: [cash], transactions: [
        food,
        tx('r1', TxType.income, 70, 'cash', kind: TxKind.refund, refundOf: 'food'),
        tx('r2', TxType.income, 50, 'cash', kind: TxKind.refund, refundOf: 'food'),
        tx('r3', TxType.income, 5, 'cash', kind: TxKind.refund, refundOf: 'ghost'),
      ]);
      expect(issues.where((i) => i.type == IntegrityIssueType.refundExceedsOriginal).length, 1);
      expect(issues.where((i) => i.type == IntegrityIssueType.refundWithoutExpense).length, 1);
      final over = issues.firstWhere((i) => i.type == IntegrityIssueType.refundExceedsOriginal);
      expect(over.differenceMinor, 20);
    });
    test('reports a balance mismatch with expected, actual and difference, and changes nothing', () {
      final txs = [tx('i', TxType.income, 1000, 'cash')];
      final issues = checkIntegrity(
          accounts: [cash], transactions: txs, shownBalances: {'cash': 301500});
      expect(issues.length, 1);
      expect(issues.single.type, IntegrityIssueType.balanceMismatch);
      expect(issues.single.expectedMinor, 301000);
      expect(issues.single.actualMinor, 301500);
      expect(issues.single.differenceMinor, 500);
      expect(txs.length, 1);
    });
  });
}
