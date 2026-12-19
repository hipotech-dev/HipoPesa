import 'package:flutter_test/flutter_test.dart';
import 'package:hipopesa/features/budgets/budget_data.dart';
import 'package:hipopesa/features/budgets/budget_period.dart';
import 'package:hipopesa/features/finance/domain/finance_models.dart';
import 'package:hipopesa/features/notifications/alert_rules.dart';
import 'package:hipopesa/features/notifications/app_notification.dart';
import 'package:hipopesa/features/savings/savings_goal.dart';

// Friday 18 December 2026, midday.
final _now = DateTime(2026, 12, 18, 12);

MoneyTransaction _expense(int amount, {DateTime? date, String category = 'food', String currency = 'TZS'}) {
  final when = date ?? DateTime(2026, 12, 10);
  return MoneyTransaction(
    id: 'e$amount${when.toIso8601String()}$category$currency',
    type: TxType.expense,
    amountMinor: amount,
    currency: currency,
    accountId: 'a',
    occurredAt: when,
    paymentMethod: PaymentMethod.cash,
    createdAt: when,
    updatedAt: when,
    categoryId: category,
  );
}

Budget _budget({int limit = 100000, BudgetPeriod period = BudgetPeriod.monthly, String category = 'food'}) =>
    Budget(currency: 'TZS', category: category, amountMinor: limit, period: period);

GoalProgress _goal({
  String id = 'g1',
  int target = 1000000,
  int saved = 0,
  DateTime? date,
  bool missing = false,
}) =>
    GoalProgress(
      goal: SavingsGoal(
        id: id,
        name: 'Laptop',
        currency: 'TZS',
        targetMinor: target,
        createdAt: DateTime(2026, 1, 1),
        targetDate: date,
      ),
      savedMinor: saved,
      accountMissing: missing,
    );

List<AlertCandidate> _run({
  List<Budget> budgets = const [],
  List<MoneyTransaction> transactions = const [],
  List<GoalProgress> goals = const [],
  AlertPreferences preferences = AlertPreferences.defaults,
}) =>
    computeAlerts(budgets: budgets, transactions: transactions, goals: goals, now: _now, preferences: preferences);

void main() {
  group('budget alerts', () {
    test('nothing below the warning level', () {
      expect(_run(budgets: [_budget()], transactions: [_expense(79999)]), isEmpty);
    });

    test('warning from the warning level up to the limit', () {
      final at80 = _run(budgets: [_budget()], transactions: [_expense(80000)]);
      expect(at80.single.type, AlertType.budgetWarning);
      expect(at80.single.data['percent'], 80);
      expect(at80.single.data['spentMinor'], 80000);

      final atLimit = _run(budgets: [_budget()], transactions: [_expense(100000)]);
      expect(atLimit.single.type, AlertType.budgetWarning);
      expect(atLimit.single.data['percent'], 100);
    });

    test('exceeded only when strictly over the limit, and it replaces the warning', () {
      final over = _run(budgets: [_budget()], transactions: [_expense(100001)]);
      expect(over, hasLength(1));
      expect(over.single.type, AlertType.budgetExceeded);
      expect(over.single.data['limitMinor'], 100000);
    });

    test('the warning level is adjustable', () {
      final tx = [_expense(75000)];
      expect(_run(budgets: [_budget()], transactions: tx), isEmpty);
      final lower = _run(
        budgets: [_budget()],
        transactions: tx,
        preferences: const AlertPreferences(warnPercent: 70),
      );
      expect(lower.single.type, AlertType.budgetWarning);
    });

    test('only spending in the budget window counts', () {
      // Spent last month: this month is untouched.
      expect(_run(budgets: [_budget()], transactions: [_expense(150000, date: DateTime(2026, 11, 30))]), isEmpty);
    });

    test('other categories and other currencies do not count', () {
      expect(_run(budgets: [_budget()], transactions: [_expense(150000, category: 'rent')]), isEmpty);
      expect(_run(budgets: [_budget()], transactions: [_expense(150000, currency: 'USD')]), isEmpty);
    });

    test('an all-spending budget counts every category', () {
      final alerts = _run(
        budgets: [_budget(category: allSpending)],
        transactions: [_expense(60000), _expense(50000, category: 'rent')],
      );
      expect(alerts.single.type, AlertType.budgetExceeded);
    });

    test('a daily budget is judged on today only', () {
      final yesterday = DateTime(2026, 12, 17, 10);
      final today = DateTime(2026, 12, 18, 9);
      final b = _budget(period: BudgetPeriod.daily);
      expect(_run(budgets: [b], transactions: [_expense(500000, date: yesterday)]), isEmpty);
      expect(_run(budgets: [b], transactions: [_expense(500000, date: today)]).single.type, AlertType.budgetExceeded);
    });

    test('a custom budget is silent before it starts and after it ends', () {
      Budget custom(DateTime start, DateTime end) => Budget(
            currency: 'TZS',
            category: 'food',
            amountMinor: 1000,
            period: BudgetPeriod.custom,
            startDate: start,
            endDate: end,
          );
      final tx = [_expense(5000, date: DateTime(2026, 12, 1))];
      expect(_run(budgets: [custom(DateTime(2026, 12, 20), DateTime(2026, 12, 31))], transactions: tx), isEmpty);
      expect(_run(budgets: [custom(DateTime(2026, 11, 1), DateTime(2026, 11, 30))], transactions: tx), isEmpty);
      expect(
        _run(budgets: [custom(DateTime(2026, 12, 1), DateTime(2026, 12, 31))], transactions: tx).single.type,
        AlertType.budgetExceeded,
      );
    });

    test('transfers and income never count', () {
      final income = MoneyTransaction(
        id: 'i',
        type: TxType.income,
        amountMinor: 999999,
        currency: 'TZS',
        accountId: 'a',
        occurredAt: DateTime(2026, 12, 10),
        paymentMethod: PaymentMethod.cash,
        createdAt: DateTime(2026, 12, 10),
        updatedAt: DateTime(2026, 12, 10),
        categoryId: 'food',
      );
      expect(_run(budgets: [_budget()], transactions: [income]), isEmpty);
    });

    test('ids repeat for the same period and change in the next one', () {
      final id1 = _run(budgets: [_budget()], transactions: [_expense(90000)]).single.id;
      final id2 = _run(budgets: [_budget()], transactions: [_expense(95000)]).single.id;
      expect(id1, id2);

      final nextMonth = computeAlerts(
        budgets: [_budget()],
        transactions: [_expense(90000, date: DateTime(2027, 1, 5))],
        goals: const [],
        now: DateTime(2027, 1, 20),
      );
      expect(nextMonth.single.id, isNot(id1));
    });

    test('warning and exceeded have different ids', () {
      final warn = _run(budgets: [_budget()], transactions: [_expense(90000)]).single.id;
      final over = _run(budgets: [_budget()], transactions: [_expense(110000)]).single.id;
      expect(warn, isNot(over));
    });

    test('switched off in preferences', () {
      final alerts = _run(
        budgets: [_budget()],
        transactions: [_expense(150000)],
        preferences: const AlertPreferences(budgets: false),
      );
      expect(alerts, isEmpty);
    });
  });

  group('goal alerts', () {
    test('reached once, and nothing else for that goal', () {
      final alerts = _run(goals: [_goal(saved: 1000000, date: DateTime(2026, 12, 20))]);
      expect(alerts.single.type, AlertType.goalReached);
      expect(alerts.single.id, 'gr_g1');
    });

    test('due soon within seven days, including today and the seventh day', () {
      expect(_run(goals: [_goal(saved: 10, date: DateTime(2026, 12, 18))]).single.type, AlertType.goalDueSoon);
      expect(_run(goals: [_goal(saved: 10, date: DateTime(2026, 12, 25))]).single.type, AlertType.goalDueSoon);
    });

    test('not due soon when the date is further away or there is no date', () {
      expect(_run(goals: [_goal(saved: 10, date: DateTime(2026, 12, 26))]), isEmpty);
      expect(_run(goals: [_goal(saved: 10)]), isEmpty);
    });

    test('overdue after the target date', () {
      final alerts = _run(goals: [_goal(saved: 10, date: DateTime(2026, 12, 17))]);
      expect(alerts.single.type, AlertType.goalOverdue);
      expect(alerts.single.data['targetDate'], '2026-12-17');
    });

    test('a goal whose account is missing is skipped', () {
      expect(_run(goals: [_goal(missing: true, date: DateTime(2026, 12, 17))]), isEmpty);
    });

    test('switched off in preferences', () {
      final alerts = _run(
        goals: [_goal(saved: 1000000)],
        preferences: const AlertPreferences(goals: false),
      );
      expect(alerts, isEmpty);
    });
  });

  group('saved alerts', () {
    AppNotification note(String id, {bool read = false, bool dismissed = false, DateTime? at}) => AppNotification(
          id: id,
          type: AlertType.goalReached,
          createdAt: at ?? DateTime(2026, 12, 1),
          data: const {},
          read: read,
          dismissed: dismissed,
        );

    test('anything already saved is not created again, even if dismissed', () {
      const candidates = [
        AlertCandidate(id: 'a', type: AlertType.goalReached, data: {}),
        AlertCandidate(id: 'b', type: AlertType.goalReached, data: {}),
        AlertCandidate(id: 'c', type: AlertType.goalReached, data: {}),
      ];
      final fresh = newCandidates(candidates, [note('a'), note('b', dismissed: true)]);
      expect([for (final c in fresh) c.id], ['c']);
    });

    test('the list hides dismissed alerts and shows the newest first', () {
      final list = visibleNotifications([
        note('old', at: DateTime(2026, 12, 1)),
        note('gone', dismissed: true),
        note('new', at: DateTime(2026, 12, 9)),
      ]);
      expect([for (final n in list) n.id], ['new', 'old']);
    });

    test('unread counts only visible, unread alerts', () {
      expect(unreadCount([note('a'), note('b', read: true), note('c', dismissed: true)]), 1);
    });

    test('parsing skips unknown or incomplete records', () {
      final when = DateTime(2026, 12, 1);
      expect(AppNotification.tryParse('x', {'type': 'nope'}, when), isNull);
      expect(AppNotification.tryParse('x', {'type': 'goalReached'}, null), isNull);
      final ok = AppNotification.tryParse('x', {
        'type': 'goalReached',
        'data': {'name': 'Laptop', 'targetMinor': 5},
        'read': true,
      }, when);
      expect(ok, isNotNull);
      expect(ok!.read, isTrue);
      expect(ok.dismissed, isFalse);
      expect(ok.text('name'), 'Laptop');
      expect(ok.number('targetMinor'), 5);
      expect(ok.number('name'), isNull);
    });
  });
}
