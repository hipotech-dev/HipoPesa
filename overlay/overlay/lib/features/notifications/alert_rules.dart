import '../budgets/budget_data.dart';
import '../budgets/budget_period.dart';
import '../finance/domain/finance_models.dart';
import '../reports/domain/report_period.dart' show dateOnly, isoDate;
import '../savings/savings_goal.dart';

/// The kinds of quiet in-app alert. Only the type and its figures are stored;
/// the words are chosen at display time, so an alert reads in whichever
/// language the app is in when it is opened.
enum AlertType { budgetWarning, budgetExceeded, goalReached, goalDueSoon, goalOverdue }

/// How many days before a goal's target date the "due soon" alert appears.
const goalDueSoonDays = 7;

/// An alert that should exist, before it is saved.
///
/// [id] is worked out from what the alert is about, so the same situation
/// always gives the same id and is saved at most once.
class AlertCandidate {
  const AlertCandidate({required this.id, required this.type, required this.data});

  final String id;
  final AlertType type;

  /// Plain values only (strings and whole numbers), so it can be stored as-is.
  final Map<String, Object> data;
}

/// User choices for which alerts to create.
class AlertPreferences {
  const AlertPreferences({this.budgets = true, this.goals = true, this.warnPercent = 80});

  final bool budgets;
  final bool goals;

  /// Budget warning level, in whole percent of the limit.
  final int warnPercent;

  static const defaults = AlertPreferences();
}

/// Works out which alerts apply right now. Pure: no clock, no storage.
///
/// Budgets: only the window that contains [now] is looked at (a daily budget
/// is judged on today, a monthly one on this month, a custom one only while it
/// runs). Over the limit gives "exceeded"; from [AlertPreferences.warnPercent]
/// up to the limit gives "warning". A new day, week or month gets new ids, so
/// each period can alert once.
///
/// Goals: "reached" once per goal; "due soon" in the last [goalDueSoonDays]
/// days before the target date; "overdue" once the date has passed. Goals
/// whose linked account is missing are skipped.
List<AlertCandidate> computeAlerts({
  required Iterable<Budget> budgets,
  required Iterable<MoneyTransaction> transactions,
  required Iterable<GoalProgress> goals,
  required DateTime now,
  AlertPreferences preferences = AlertPreferences.defaults,
}) {
  final out = <AlertCandidate>[];

  if (preferences.budgets) {
    for (final budget in budgets) {
      if (budget.amountMinor <= 0) continue;
      final window = budget.windowAt(now);
      if (phaseOf(window, now) != BudgetPhase.active) continue;
      final spent = budgetSpent(budget, transactions, now);
      final key = '${budget.id}_${isoDate(window.from)}';
      final base = <String, Object>{
        'category': budget.category,
        'currency': budget.currency,
        'period': budget.period.name,
        'limitMinor': budget.amountMinor,
        'spentMinor': spent,
      };
      if (spent > budget.amountMinor) {
        out.add(AlertCandidate(id: 'be_$key', type: AlertType.budgetExceeded, data: {...base, 'percent': spent * 100 ~/ budget.amountMinor}));
      } else if (spent * 100 >= budget.amountMinor * preferences.warnPercent) {
        out.add(AlertCandidate(id: 'bw_$key', type: AlertType.budgetWarning, data: {...base, 'percent': spent * 100 ~/ budget.amountMinor}));
      }
    }
  }

  if (preferences.goals) {
    final today = dateOnly(now);
    for (final progress in goals) {
      if (progress.accountMissing) continue;
      final goal = progress.goal;
      final base = <String, Object>{
        'name': goal.name,
        'currency': goal.currency,
        'targetMinor': goal.targetMinor,
        'savedMinor': progress.savedMinor,
      };
      if (progress.reached) {
        out.add(AlertCandidate(id: 'gr_${goal.id}', type: AlertType.goalReached, data: base));
        continue;
      }
      final date = goal.targetDate;
      if (date == null) continue;
      final target = dateOnly(date);
      final withDate = {...base, 'targetDate': isoDate(target)};
      if (target.isBefore(today)) {
        out.add(AlertCandidate(id: 'go_${goal.id}_${isoDate(target)}', type: AlertType.goalOverdue, data: withDate));
      } else if (!target.isAfter(DateTime(today.year, today.month, today.day + goalDueSoonDays))) {
        out.add(AlertCandidate(id: 'gd_${goal.id}_${isoDate(target)}', type: AlertType.goalDueSoon, data: withDate));
      }
    }
  }

  return out;
}
