import '../finance/domain/finance_models.dart';

/// Savings ALLOCATIONS: money that already sits in an account, set aside for a goal.
///
/// An allocation never creates money and never moves it. The account balance is unchanged; the
/// account's UNALLOCATED balance (balance minus everything set aside) is what can be set aside again,
/// so the same money cannot be earmarked twice. Only integer minor units are used.

enum AllocationEntryType { allocate, release }

class AllocationEntry {
  const AllocationEntry({
    required this.id,
    required this.goalId,
    required this.accountId,
    required this.currency,
    required this.type,
    required this.amountMinor,
    required this.date,
    this.note,
  });

  final String id;
  final String goalId;
  final String accountId;
  final String currency;
  final AllocationEntryType type;

  /// Always positive; [type] says which way it moves the earmarked total.
  final int amountMinor;
  final DateTime date;
  final String? note;
}

enum AllocationRejection {
  amountNotPositive,
  accountMissing,
  accountArchived,
  currencyMismatch,
  exceedsUnallocated,
  exceedsAllocated,
}

int _signed(AllocationEntry e) => e.type == AllocationEntryType.allocate ? e.amountMinor : -e.amountMinor;

/// Net amount set aside in [accountId], over all goals.
int allocatedInAccount(String accountId, Iterable<AllocationEntry> entries) {
  var total = 0;
  for (final e in entries) {
    if (e.accountId == accountId) total += _signed(e);
  }
  return total;
}

/// Net amount set aside for [goalId], optionally only from one account.
int allocatedToGoal(String goalId, Iterable<AllocationEntry> entries, {String? accountId}) {
  var total = 0;
  for (final e in entries) {
    if (e.goalId == goalId && (accountId == null || e.accountId == accountId)) total += _signed(e);
  }
  return total;
}

/// Balance of the account that is not yet set aside for any goal (never below zero).
int unallocatedMinor(Account account, int balanceMinor, Iterable<AllocationEntry> entries) {
  final free = balanceMinor - allocatedInAccount(account.id, entries);
  return free < 0 ? 0 : free;
}

AllocationRejection? validateAllocation({
  required AllocationEntry entry,
  required Account? account,
  required int accountBalanceMinor,
  required Iterable<AllocationEntry> existing,
}) {
  if (entry.amountMinor <= 0) return AllocationRejection.amountNotPositive;
  if (account == null) return AllocationRejection.accountMissing;
  if (account.currency != entry.currency) return AllocationRejection.currencyMismatch;
  final others = [
    for (final e in existing)
      if (e.id != entry.id) e,
  ];
  if (entry.type == AllocationEntryType.allocate) {
    if (account.archived) return AllocationRejection.accountArchived;
    if (entry.amountMinor > unallocatedMinor(account, accountBalanceMinor, others)) {
      return AllocationRejection.exceedsUnallocated;
    }
  } else if (entry.amountMinor > allocatedToGoal(entry.goalId, others, accountId: entry.accountId)) {
    return AllocationRejection.exceedsAllocated;
  }
  return null;
}

/// A goal may be deleted only when nothing is still set aside for it.
bool goalHasUnresolvedAllocation(String goalId, Iterable<AllocationEntry> entries) =>
    allocatedToGoal(goalId, entries) != 0;
