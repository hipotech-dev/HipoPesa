import '../finance/domain/finance_models.dart';
import '../reports/domain/report_period.dart' show dateOnly, isoDate;
import 'savings_allocation.dart';

/// A savings goal. Money is integer minor units, like everywhere else.
///
/// The saved amount is never stored on the goal. It is calculated:
/// - Linked goal ([accountId] set): the current balance of that account, which
///   is itself calculated from the account's opening balance and transactions.
/// - Manual goal: deposits minus withdrawals recorded for the goal. These do
///   not move money between accounts; they are the user's own tally.
class SavingsGoal {
  const SavingsGoal({
    required this.id,
    required this.name,
    required this.currency,
    required this.targetMinor,
    required this.createdAt,
    this.targetDate,
    this.accountId,
  });

  final String id;
  final String name;
  final String currency;
  final int targetMinor;
  final DateTime createdAt;

  /// Date-only (local midnight). Optional.
  final DateTime? targetDate;
  final String? accountId;

  bool get isLinked => accountId != null;

  Map<String, Object?> toMap() => {
        'name': name,
        'currency': currency,
        'targetMinor': targetMinor,
        if (targetDate != null) 'targetDate': isoDate(dateOnly(targetDate!)),
        if (accountId != null) 'accountId': accountId,
      };

  /// Null when the stored document is malformed.
  static SavingsGoal? tryParse(String id, Map<String, dynamic> data, DateTime? createdAt) {
    final name = data['name'];
    final currency = data['currency'];
    final target = data['targetMinor'];
    if (name is! String || currency is! String || target is! int || target <= 0 || createdAt == null) return null;
    final rawDate = data['targetDate'];
    final rawAccount = data['accountId'];
    return SavingsGoal(
      id: id,
      name: name,
      currency: currency,
      targetMinor: target,
      createdAt: createdAt,
      targetDate: rawDate is String ? DateTime.tryParse(rawDate) : null,
      accountId: rawAccount is String && rawAccount.isNotEmpty ? rawAccount : null,
    );
  }
}

enum GoalEntryType { deposit, withdrawal }

/// A manual deposit into, or withdrawal from, a manual goal.
class GoalContribution {
  const GoalContribution({
    required this.id,
    required this.goalId,
    required this.type,
    required this.amountMinor,
    required this.date,
  });

  final String id;
  final String goalId;
  final GoalEntryType type;

  /// Always positive; [type] says which way it moves the total.
  final int amountMinor;
  final DateTime date;

  int get signedMinor => type == GoalEntryType.deposit ? amountMinor : -amountMinor;

  static GoalContribution? tryParse(String id, Map<String, dynamic> data, DateTime? date) {
    final goalId = data['goalId'];
    final amount = data['amountMinor'];
    if (goalId is! String || amount is! int || amount <= 0 || date == null) return null;
    final rawType = data['type'];
    final type = enumFromName(GoalEntryType.values, rawType is String ? rawType : null, GoalEntryType.deposit);
    return GoalContribution(id: id, goalId: goalId, type: type, amountMinor: amount, date: date);
  }
}

class GoalProgress {
  const GoalProgress({required this.goal, required this.savedMinor, this.accountMissing = false});

  final SavingsGoal goal;

  /// Never negative.
  final int savedMinor;

  /// The goal is linked to an account that no longer exists (or uses another currency).
  final bool accountMissing;

  bool get reached => savedMinor >= goal.targetMinor;
  int get remainingMinor => reached ? 0 : goal.targetMinor - savedMinor;

  /// 0..1 for drawing the bar.
  double get fraction => (savedMinor / goal.targetMinor).clamp(0.0, 1.0);

  /// Whole percent saved, capped at 100 for display.
  int get percent => (savedMinor * 100 ~/ goal.targetMinor).clamp(0, 100);
}

/// Progress of every goal. [balances] are the calculated account balances.
GoalProgress progressFor(
  SavingsGoal goal, {
  required Iterable<GoalContribution> contributions,
  required Iterable<Account> accounts,
  required Map<String, int> balances,
  Iterable<AllocationEntry> allocations = const [],
}) {
  if (goal.isLinked) {
    final linked = accounts.where((a) => a.id == goal.accountId && a.currency == goal.currency).firstOrNull;
    if (linked == null) return GoalProgress(goal: goal, savedMinor: 0, accountMissing: true);
    final balance = balances[linked.id] ?? 0;
    return GoalProgress(goal: goal, savedMinor: balance < 0 ? 0 : balance);
  }
  var saved = 0;
  for (final c in contributions) {
    if (c.goalId == goal.id) saved += c.signedMinor;
  }
  // Money set aside in accounts counts toward a manual goal; it is shown separately on the card.
  saved += allocatedToGoal(goal.id, allocations);
  return GoalProgress(goal: goal, savedMinor: saved < 0 ? 0 : saved);
}

/// Calendar months from [now] to the goal's target date, at least 1. Null when
/// the goal has no target date or the date is today or already past.
int? monthsLeft(DateTime? targetDate, DateTime now) {
  if (targetDate == null) return null;
  final today = dateOnly(now);
  final target = dateOnly(targetDate);
  if (!target.isAfter(today)) return null;
  final months = (target.year - today.year) * 12 + (target.month - today.month);
  return months < 1 ? 1 : months;
}

/// What to save each month, rounded UP so the target is actually reached.
/// Null when the goal is reached, has no future target date, or is overdue.
int? monthlyNeededMinor(GoalProgress progress, DateTime now) {
  if (progress.reached) return null;
  final months = monthsLeft(progress.goal.targetDate, now);
  if (months == null) return null;
  return (progress.remainingMinor + months - 1) ~/ months;
}

/// True when the target date has passed and the goal is not reached.
bool isOverdue(GoalProgress progress, DateTime now) {
  final date = progress.goal.targetDate;
  if (date == null || progress.reached) return false;
  return dateOnly(date).isBefore(dateOnly(now));
}
