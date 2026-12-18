import 'package:flutter_test/flutter_test.dart';
import 'package:hipopesa/features/finance/domain/finance_calculator.dart';
import 'package:hipopesa/features/finance/domain/finance_models.dart';
import 'package:hipopesa/features/savings/savings_goal.dart';

SavingsGoal _goal({
  String id = 'g1',
  int target = 1000000,
  String currency = 'TZS',
  DateTime? date,
  String? accountId,
}) =>
    SavingsGoal(
      id: id,
      name: 'Laptop',
      currency: currency,
      targetMinor: target,
      createdAt: DateTime(2026, 1, 1),
      targetDate: date,
      accountId: accountId,
    );

GoalContribution _entry(GoalEntryType type, int amount, {String goalId = 'g1'}) => GoalContribution(
      id: '$type$amount$goalId',
      goalId: goalId,
      type: type,
      amountMinor: amount,
      date: DateTime(2026, 12, 1),
    );

Account _account(String id, int opening, {String currency = 'TZS', AccountType type = AccountType.savings}) => Account(
      id: id,
      name: id,
      type: type,
      currency: currency,
      openingBalanceMinor: opening,
      createdAt: DateTime(2026, 1, 1),
    );

void main() {
  group('manual goals', () {
    test('saved is deposits minus withdrawals for that goal only', () {
      final p = progressFor(
        _goal(),
        contributions: [
          _entry(GoalEntryType.deposit, 300000),
          _entry(GoalEntryType.deposit, 200000),
          _entry(GoalEntryType.withdrawal, 50000),
          _entry(GoalEntryType.deposit, 999999, goalId: 'other'),
        ],
        accounts: const [],
        balances: const {},
      );
      expect(p.savedMinor, 450000);
      expect(p.remainingMinor, 550000);
      expect(p.percent, 45);
      expect(p.fraction, closeTo(0.45, 1e-9));
      expect(p.reached, isFalse);
    });

    test('a goal with no entries has saved nothing, never a made-up figure', () {
      final p = progressFor(_goal(), contributions: const [], accounts: const [], balances: const {});
      expect(p.savedMinor, 0);
      expect(p.percent, 0);
    });

    test('withdrawing more than was saved cannot go below zero', () {
      final p = progressFor(
        _goal(),
        contributions: [_entry(GoalEntryType.deposit, 100), _entry(GoalEntryType.withdrawal, 500)],
        accounts: const [],
        balances: const {},
      );
      expect(p.savedMinor, 0);
    });

    test('reaching or passing the target is capped at 100 percent', () {
      final p = progressFor(
        _goal(target: 1000),
        contributions: [_entry(GoalEntryType.deposit, 1500)],
        accounts: const [],
        balances: const {},
      );
      expect(p.reached, isTrue);
      expect(p.percent, 100);
      expect(p.fraction, 1.0);
      expect(p.remainingMinor, 0);
    });

    test('percent rounds down so 99.9 percent is not shown as complete', () {
      final p = progressFor(
        _goal(target: 1000),
        contributions: [_entry(GoalEntryType.deposit, 999)],
        accounts: const [],
        balances: const {},
      );
      expect(p.percent, 99);
      expect(p.reached, isFalse);
    });
  });

  group('goals linked to an account', () {
    test('saved is the real calculated balance of the account', () {
      final accounts = [_account('s', 200000)];
      final tx = [
        MoneyTransaction(
          id: 't1',
          type: TxType.income,
          amountMinor: 50000,
          currency: 'TZS',
          accountId: 's',
          occurredAt: DateTime(2026, 12, 2),
          paymentMethod: PaymentMethod.bank,
          createdAt: DateTime(2026, 12, 2),
          updatedAt: DateTime(2026, 12, 2),
        ),
        MoneyTransaction(
          id: 't2',
          type: TxType.transfer,
          amountMinor: 30000,
          currency: 'TZS',
          accountId: 'c',
          toAccountId: 's',
          occurredAt: DateTime(2026, 12, 3),
          paymentMethod: PaymentMethod.cash,
          createdAt: DateTime(2026, 12, 3),
          updatedAt: DateTime(2026, 12, 3),
        ),
      ];
      final balances = computeBalances([...accounts, _account('c', 100000, type: AccountType.cash)], tx);
      final p = progressFor(
        _goal(accountId: 's'),
        contributions: [_entry(GoalEntryType.deposit, 777)], // ignored for linked goals
        accounts: accounts,
        balances: balances,
      );
      expect(p.savedMinor, 280000);
      expect(p.accountMissing, isFalse);
    });

    test('a deleted account is reported, not silently shown as saved money', () {
      final p = progressFor(_goal(accountId: 'gone'), contributions: const [], accounts: const [], balances: const {});
      expect(p.accountMissing, isTrue);
      expect(p.savedMinor, 0);
    });

    test('an account in another currency is not used', () {
      final accounts = [_account('s', 5000, currency: 'USD')];
      final p = progressFor(
        _goal(accountId: 's'),
        contributions: const [],
        accounts: accounts,
        balances: computeBalances(accounts, const []),
      );
      expect(p.accountMissing, isTrue);
      expect(p.savedMinor, 0);
    });

    test('an overdrawn account counts as zero saved', () {
      final accounts = [_account('s', 0)];
      final p = progressFor(_goal(accountId: 's'), contributions: const [], accounts: accounts, balances: const {'s': -2500});
      expect(p.savedMinor, 0);
    });
  });

  group('monthly amount needed', () {
    final now = DateTime(2026, 12, 18);
    GoalProgress at(int saved, {DateTime? date, int target = 1000000}) =>
        GoalProgress(goal: _goal(target: target, date: date), savedMinor: saved);

    test('divides what is left over the calendar months left, rounded up', () {
      // 18 Dec 2026 -> 18 Jun 2027 is 6 months. 1,000,000 - 400,000 = 600,000 -> 100,000 a month.
      expect(monthlyNeededMinor(at(400000, date: DateTime(2027, 6, 18)), now), 100000);
      // 7 months: 600,000 / 7 = 85,714.28 -> 85,715 so the target is not missed by a few shillings.
      expect(monthlyNeededMinor(at(400000, date: DateTime(2027, 7, 18)), now), 85715);
    });

    test('a date later this month still counts as one month', () {
      expect(monthsLeft(DateTime(2026, 12, 30), now), 1);
      expect(monthlyNeededMinor(at(0, date: DateTime(2026, 12, 30)), now), 1000000);
    });

    test('no amount when there is no date, the goal is reached, or the date has passed', () {
      expect(monthlyNeededMinor(at(0), now), isNull);
      expect(monthlyNeededMinor(at(1000000, date: DateTime(2027, 6, 18)), now), isNull);
      expect(monthlyNeededMinor(at(0, date: DateTime(2026, 12, 18)), now), isNull);
      expect(monthlyNeededMinor(at(0, date: DateTime(2026, 6, 1)), now), isNull);
    });

    test('overdue means past the date and not reached', () {
      expect(isOverdue(at(0, date: DateTime(2026, 12, 17)), now), isTrue);
      expect(isOverdue(at(0, date: DateTime(2026, 12, 18)), now), isFalse);
      expect(isOverdue(at(1000000, date: DateTime(2026, 12, 17)), now), isFalse);
      expect(isOverdue(at(0), now), isFalse);
    });
  });

  group('storage', () {
    test('goal round trip and malformed documents', () {
      final goal = _goal(date: DateTime(2027, 3, 5), accountId: 's');
      final restored = SavingsGoal.tryParse('g1', goal.toMap(), goal.createdAt)!;
      expect(restored.targetDate, DateTime(2027, 3, 5));
      expect(restored.accountId, 's');
      expect(restored.targetMinor, 1000000);
      expect(SavingsGoal.tryParse('x', {'name': 'A', 'currency': 'TZS', 'targetMinor': 0}, DateTime(2026)), isNull);
      expect(SavingsGoal.tryParse('x', {'name': 'A', 'currency': 'TZS', 'targetMinor': 5}, null), isNull);
    });

    test('contribution parsing keeps the direction', () {
      final w = GoalContribution.tryParse(
        'e',
        {'goalId': 'g1', 'type': 'withdrawal', 'amountMinor': 40},
        DateTime(2026, 12, 1),
      )!;
      expect(w.signedMinor, -40);
      expect(GoalContribution.tryParse('e', {'goalId': 'g1', 'amountMinor': -1}, DateTime(2026)), isNull);
    });
  });
}
