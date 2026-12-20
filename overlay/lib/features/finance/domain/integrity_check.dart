import 'finance_calculator.dart';
import 'finance_models.dart';
import 'ledger_policy.dart';

/// Reconciliation: finds records that break the ledger's rules. It only REPORTS. Nothing here changes
/// financial history; a fix is always a new, audited correction entry chosen by the user.

enum IntegrityIssueType {
  missingAccount,
  missingDestination,
  sameAccountTransfer,
  currencyMismatch,
  nonPositiveAmount,
  refundWithoutExpense,
  refundExceedsOriginal,
  balanceMismatch,
}

class IntegrityIssue {
  const IntegrityIssue({
    required this.type,
    this.accountId,
    this.transactionId,
    this.expectedMinor,
    this.actualMinor,
  });

  final IntegrityIssueType type;
  final String? accountId;
  final String? transactionId;

  /// For [IntegrityIssueType.balanceMismatch]: the balance the ledger gives and the one that was shown/stored.
  final int? expectedMinor;
  final int? actualMinor;

  int? get differenceMinor => (expectedMinor == null || actualMinor == null) ? null : actualMinor! - expectedMinor!;
}

/// Checks accounts and transactions against each other. [shownBalances] (optional) are balances some
/// part of the app displays or stores (a projection); each is compared with the ledger.
List<IntegrityIssue> checkIntegrity({
  required Iterable<Account> accounts,
  required Iterable<MoneyTransaction> transactions,
  Map<String, int>? shownBalances,
}) {
  final byId = {for (final a in accounts) a.id: a};
  final byTxId = {for (final t in transactions) t.id: t};
  final issues = <IntegrityIssue>[];

  for (final t in transactions) {
    if (t.amountMinor <= 0) {
      issues.add(IntegrityIssue(type: IntegrityIssueType.nonPositiveAmount, transactionId: t.id, accountId: t.accountId));
    }
    final source = byId[t.accountId];
    if (source == null) {
      issues.add(IntegrityIssue(type: IntegrityIssueType.missingAccount, transactionId: t.id, accountId: t.accountId));
      continue;
    }
    if (source.currency != t.currency) {
      issues.add(IntegrityIssue(type: IntegrityIssueType.currencyMismatch, transactionId: t.id, accountId: source.id));
    }
    if (t.type == TxType.transfer) {
      final dest = byId[t.toAccountId];
      if (t.toAccountId == t.accountId) {
        issues.add(IntegrityIssue(type: IntegrityIssueType.sameAccountTransfer, transactionId: t.id, accountId: source.id));
      } else if (dest == null) {
        issues.add(IntegrityIssue(
            type: IntegrityIssueType.missingDestination, transactionId: t.id, accountId: t.toAccountId));
      } else if (dest.currency != source.currency) {
        issues.add(IntegrityIssue(type: IntegrityIssueType.currencyMismatch, transactionId: t.id, accountId: dest.id));
      }
    }
    if (t.kind == TxKind.refund) {
      final original = byTxId[t.refundOfId];
      if (original == null || original.type != TxType.expense) {
        issues.add(IntegrityIssue(type: IntegrityIssueType.refundWithoutExpense, transactionId: t.id, accountId: t.accountId));
      }
    }
  }

  // A refund total above its expense, reported once per expense.
  final refundTotals = <String, int>{};
  for (final t in transactions) {
    if (t.kind == TxKind.refund && t.refundOfId != null) {
      refundTotals[t.refundOfId!] = (refundTotals[t.refundOfId!] ?? 0) + t.amountMinor;
    }
  }
  refundTotals.forEach((expenseId, total) {
    final original = byTxId[expenseId];
    if (original != null && total > original.amountMinor) {
      issues.add(IntegrityIssue(
        type: IntegrityIssueType.refundExceedsOriginal,
        transactionId: expenseId,
        accountId: original.accountId,
        expectedMinor: original.amountMinor,
        actualMinor: total,
      ));
    }
  });

  if (shownBalances != null) {
    final ledger = computeBalances(accounts, transactions);
    ledger.forEach((id, expected) {
      final shown = shownBalances[id];
      if (shown != null && shown != expected) {
        issues.add(IntegrityIssue(
            type: IntegrityIssueType.balanceMismatch, accountId: id, expectedMinor: expected, actualMinor: shown));
      }
    });
  }
  return issues;
}
