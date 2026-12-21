import 'finance_models.dart';
import 'ledger_policy.dart';

const maxBulkRows = 50;

/// Ids are derived from the operation id, so a retry writes the same documents, never new ones.
String bulkTxId(String opId, int row) => 'bulk_${opId}_$row';

bool bulkAlreadySaved(String opId, Iterable<MoneyTransaction> existing) =>
    existing.any((t) => t.id.startsWith('bulk_${opId}_'));

({int income, int expense}) bulkTotals(Iterable<MoneyTransaction> rows) {
  var income = 0, expense = 0;
  for (final t in rows) {
    t.type == TxType.income ? income += t.amountMinor : expense += t.amountMinor;
  }
  return (income: income, expense: expense);
}

/// Checks rows as one submission: income first, then each expense against what is left.
/// Returns the failing row index and reason, or null when every row may be posted.
({int row, PostingRejection reason})? validateBulk({
  required List<MoneyTransaction> rows,
  required List<Account> accounts,
  required List<MoneyTransaction> existing,
  required DateTime today,
}) {
  final start = DateTime(today.year, today.month, today.day);
  final posted = [...existing];
  for (final type in [TxType.income, TxType.expense]) {
    for (var i = 0; i < rows.length; i++) {
      final t = rows[i];
      if (t.type != type) continue;
      final reason = validatePosting(
          tx: t, accounts: accounts, existing: posted, enforceFunds: !t.occurredAt.isBefore(start));
      if (reason != null) return (row: i, reason: reason);
      posted.add(t);
    }
  }
  return null;
}
