import 'finance_calculator.dart';
import 'finance_models.dart';

/// Business rules for posting money. Pure functions on integer minor units: no Flutter, no Firestore.
///
/// Every screen that records money must call [validatePosting] first, and the trusted backend
/// (Cloud Function) applies the same rules, so the interface and the server cannot disagree.
/// Balances are never taken from anywhere but [computeBalances].

/// Why a posting was refused. The interface maps each reason to a plain-language message.
enum PostingRejection {
  amountNotPositive,
  accountMissing,
  accountArchived,
  currencyMismatch,
  destinationMissing,
  destinationArchived,
  sameAccount,
  insufficientFunds,
  reasonRequired,
  refundMustBeIncome,
  refundNeedsExpense,
  refundWrongAccount,
  refundExceedsOriginal,
}

/// Money that can still be spent from [account] right now: the balance, plus the overdraft room
/// when the account allows an overdraft. Can be negative if the account is already beyond its limit.
int availableBalanceMinor(Account account, int balanceMinor) =>
    balanceMinor + (account.allowOverdraft ? account.overdraftLimitMinor : 0);

/// Balances as they would be if the transaction [excludeId] had never been saved. Used when EDITING a
/// transaction: its previous effect is reversed before the new effect is judged.
Map<String, int> balancesExcluding(
  Iterable<Account> accounts,
  Iterable<MoneyTransaction> transactions,
  String? excludeId,
) =>
    computeBalances(accounts, [
      for (final t in transactions)
        if (t.id != excludeId) t,
    ]);

/// Total already given back for the expense [expenseId] by refunds other than [exceptRefundId].
int refundedMinor(String expenseId, Iterable<MoneyTransaction> transactions, {String? exceptRefundId}) {
  var total = 0;
  for (final t in transactions) {
    if (t.kind == TxKind.refund && t.refundOfId == expenseId && t.id != exceptRefundId) total += t.amountMinor;
  }
  return total;
}

/// What can still be refunded for [expense] (never negative).
int refundableMinor(MoneyTransaction expense, Iterable<MoneyTransaction> transactions, {String? exceptRefundId}) {
  final left = expense.amountMinor - refundedMinor(expense.id, transactions, exceptRefundId: exceptRefundId);
  return left < 0 ? 0 : left;
}

/// Checks one transaction against every posting rule. Returns null when it may be posted.
///
/// [existing] is every transaction already saved (it may include [tx] itself when editing; it is
/// excluded automatically). With [enforceFunds] false the available-funds rule is skipped, which is
/// how genuine historical entries and imports are recorded without being blocked by today's policy.
PostingRejection? validatePosting({
  required MoneyTransaction tx,
  required Iterable<Account> accounts,
  required Iterable<MoneyTransaction> existing,
  bool enforceFunds = true,
}) {
  if (tx.amountMinor <= 0) return PostingRejection.amountNotPositive;

  Account? find(String? id) {
    if (id == null) return null;
    for (final a in accounts) {
      if (a.id == id) return a;
    }
    return null;
  }

  final source = find(tx.accountId);
  if (source == null) return PostingRejection.accountMissing;
  if (source.archived) return PostingRejection.accountArchived;
  if (source.currency != tx.currency) return PostingRejection.currencyMismatch;

  final others = [
    for (final t in existing)
      if (t.id != tx.id) t,
  ];

  if (tx.type == TxType.transfer) {
    final dest = find(tx.toAccountId);
    if (dest == null) return PostingRejection.destinationMissing;
    if (dest.id == source.id) return PostingRejection.sameAccount;
    if (dest.archived) return PostingRejection.destinationArchived;
    if (dest.currency != source.currency) return PostingRejection.currencyMismatch;
  }

  if (tx.kind == TxKind.adjustment) {
    // A correction fixes a recording mistake, so it is never blocked by spending limits.
    if ((tx.reason ?? '').trim().isEmpty) return PostingRejection.reasonRequired;
    return null;
  }

  if (tx.kind == TxKind.refund) {
    if (tx.type != TxType.income) return PostingRejection.refundMustBeIncome;
    MoneyTransaction? original;
    for (final t in others) {
      if (t.id == tx.refundOfId) original = t;
    }
    if (original == null || original.type != TxType.expense || original.kind != TxKind.standard) {
      return PostingRejection.refundNeedsExpense;
    }
    if (original.accountId != tx.accountId || original.currency != tx.currency) {
      return PostingRejection.refundWrongAccount;
    }
    if (tx.amountMinor > refundableMinor(original, others)) return PostingRejection.refundExceedsOriginal;
    return null;
  }

  final spends = tx.type == TxType.expense || tx.type == TxType.transfer;
  if (spends && enforceFunds) {
    final balances = balancesExcluding(accounts, others, null);
    final available = availableBalanceMinor(source, balances[source.id] ?? 0);
    if (tx.amountMinor > available) return PostingRejection.insufficientFunds;
  }
  return null;
}

// ---------------------------------------------------------------------------------------------
// Opening balance corrections
// ---------------------------------------------------------------------------------------------

/// An account with no transactions has no history to protect, so its opening balance can be edited
/// directly. Once it has any, use [buildOpeningBalanceCorrection] instead.
bool canEditOpeningBalanceDirectly(String accountId, Iterable<MoneyTransaction> transactions) {
  for (final t in transactions) {
    if (t.accountId == accountId || t.toAccountId == accountId) return false;
  }
  return true;
}

/// An auditable adjustment that moves the account's balance from its recorded opening balance to
/// [newOpeningMinor] WITHOUT rewriting the opening balance or any past transaction. Returns null when
/// there is nothing to correct. The adjustment records the previous amount, the new amount, the
/// difference (as the transaction amount), the reason and the date.
MoneyTransaction? buildOpeningBalanceCorrection({
  required Account account,
  required int effectiveOpeningMinor,
  required int newOpeningMinor,
  required String reason,
  required String id,
  required DateTime now,
}) {
  final diff = newOpeningMinor - effectiveOpeningMinor;
  if (diff == 0) return null;
  return MoneyTransaction(
    id: id,
    type: diff > 0 ? TxType.income : TxType.expense,
    amountMinor: diff.abs(),
    currency: account.currency,
    accountId: account.id,
    occurredAt: now,
    paymentMethod: PaymentMethod.other,
    createdAt: now,
    updatedAt: now,
    title: 'Opening balance correction',
    kind: TxKind.adjustment,
    adjustmentFromMinor: effectiveOpeningMinor,
    adjustmentToMinor: newOpeningMinor,
    reason: reason.trim(),
  );
}

/// The opening balance the user currently sees: the recorded one plus every earlier correction.
int effectiveOpeningBalanceMinor(Account account, Iterable<MoneyTransaction> transactions) {
  var total = account.openingBalanceMinor;
  for (final t in transactions) {
    if (t.accountId == account.id && t.kind == TxKind.adjustment && t.adjustmentToMinor != null) {
      total += t.type == TxType.income ? t.amountMinor : -t.amountMinor;
    }
  }
  return total;
}

// ---------------------------------------------------------------------------------------------
// Accounts
// ---------------------------------------------------------------------------------------------

enum AccountDeletionBlocker { hasTransactions, linkedSavingsGoals }

/// Why [accountId] cannot be deleted. Empty means it is safe. When blocked, the user is offered to
/// archive the account instead; financial history is never cascade-deleted.
List<AccountDeletionBlocker> accountDeletionBlockers({
  required String accountId,
  required Iterable<MoneyTransaction> transactions,
  required Iterable<String?> goalAccountIds,
}) {
  return [
    if (transactions.any((t) => t.accountId == accountId || t.toAccountId == accountId))
      AccountDeletionBlocker.hasTransactions,
    if (goalAccountIds.any((id) => id == accountId)) AccountDeletionBlocker.linkedSavingsGoals,
  ];
}

String _nameKey(String name) => name.trim().replaceAll(RegExp(r'\s+'), ' ').toLowerCase();

/// Case-insensitive, whitespace-insensitive uniqueness across ALL accounts, archived ones included.
bool accountNameTaken(String name, Iterable<Account> accounts, {String? exceptId}) {
  final key = _nameKey(name);
  if (key.isEmpty) return false;
  return accounts.any((a) => a.id != exceptId && _nameKey(a.name) == key);
}

enum AccountRejection { nameEmpty, nameTooLong, nameTaken, openingNegative, overdraftLimitInvalid }

AccountRejection? validateAccountConfig({
  required Account account,
  required Iterable<Account> accounts,
}) {
  final name = account.name.trim();
  if (name.isEmpty) return AccountRejection.nameEmpty;
  if (name.length > 60) return AccountRejection.nameTooLong;
  if (accountNameTaken(name, accounts, exceptId: account.id)) return AccountRejection.nameTaken;
  if (account.openingBalanceMinor < 0) return AccountRejection.openingNegative;
  if (account.overdraftLimitMinor < 0 || (!account.allowOverdraft && account.overdraftLimitMinor != 0)) {
    return AccountRejection.overdraftLimitInvalid;
  }
  return null;
}

// ---------------------------------------------------------------------------------------------
// Spending (the single definition budgets and reports share)
// ---------------------------------------------------------------------------------------------

class SpendingEntry {
  const SpendingEntry({
    required this.occurredAt,
    required this.currency,
    required this.accountId,
    required this.categoryId,
    required this.amountMinor,
  });

  /// When the spending counts (a refund counts on the day of the expense it reverses).
  final DateTime occurredAt;
  final String currency;
  final String accountId;
  final String? categoryId;

  /// Positive for an expense, negative for a refund.
  final int amountMinor;
}

/// What counts as spending: standard expenses, minus refunds. A refund is attributed to the expense
/// it refers to (its date, category and account), so an old period is corrected rather than the
/// current one. Income, transfers, adjustments and refunds with no matching expense never count.
List<SpendingEntry> spendingEntries(Iterable<MoneyTransaction> transactions) {
  final expenses = <String, MoneyTransaction>{};
  for (final t in transactions) {
    if (t.type == TxType.expense && t.kind == TxKind.standard) expenses[t.id] = t;
  }
  final entries = <SpendingEntry>[];
  for (final t in transactions) {
    if (t.type == TxType.expense && t.kind == TxKind.standard) {
      entries.add(SpendingEntry(
        occurredAt: t.occurredAt,
        currency: t.currency,
        accountId: t.accountId,
        categoryId: t.categoryId,
        amountMinor: t.amountMinor,
      ));
    } else if (t.kind == TxKind.refund && t.type == TxType.income) {
      final original = expenses[t.refundOfId];
      if (original == null) continue;
      entries.add(SpendingEntry(
        occurredAt: original.occurredAt,
        currency: original.currency,
        accountId: original.accountId,
        categoryId: original.categoryId,
        amountMinor: -t.amountMinor,
      ));
    }
  }
  return entries;
}
