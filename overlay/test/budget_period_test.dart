import 'package:flutter_test/flutter_test.dart';
import 'package:hipopesa/features/budgets/budget_data.dart';
import 'package:hipopesa/features/budgets/budget_period.dart';
import 'package:hipopesa/features/finance/domain/finance_models.dart';

MoneyTransaction _tx(
  TxType type,
  int amount,
  DateTime date, {
  String category = 'food',
  String currency = 'TZS',
}) =>
    MoneyTransaction(
      id: '$type$amount${date.toIso8601String()}$category$currency',
      type: type,
      amountMinor: amount,
      currency: currency,
      accountId: 'a',
      toAccountId: type == TxType.transfer ? 'b' : null,
      occurredAt: date,
      paymentMethod: PaymentMethod.cash,
      createdAt: date,
      updatedAt: date,
      categoryId: category,
    );

void main() {
  group('windowFor', () {
    test('daily covers exactly one day', () {
      final w = windowFor(BudgetPeriod.daily, DateTime(2026, 12, 18, 15, 30));
      expect(w.from, DateTime(2026, 12, 18));
      expect(w.toExclusive, DateTime(2026, 12, 19));
      expect(windowDays(w), 1);
    });

    test('weekly runs Monday to Sunday', () {
      // 18 Dec 2026 is a Friday.
      final w = windowFor(BudgetPeriod.weekly, DateTime(2026, 12, 18));
      expect(w.from, DateTime(2026, 12, 14));
      expect(w.lastDay, DateTime(2026, 12, 20));
      expect(windowDays(w), 7);
      // A Monday starts its own week and a Sunday belongs to the week before it.
      expect(windowFor(BudgetPeriod.weekly, DateTime(2026, 12, 14)).from, DateTime(2026, 12, 14));
      expect(windowFor(BudgetPeriod.weekly, DateTime(2026, 12, 20)).from, DateTime(2026, 12, 14));
      expect(windowFor(BudgetPeriod.weekly, DateTime(2026, 12, 21)).from, DateTime(2026, 12, 21));
    });

    test('weekly crosses a month and a year boundary', () {
      final w = windowFor(BudgetPeriod.weekly, DateTime(2027, 1, 1)); // Friday
      expect(w.from, DateTime(2026, 12, 28));
      expect(w.lastDay, DateTime(2027, 1, 3));
    });

    test('monthly handles month lengths and leap years', () {
      expect(windowDays(windowFor(BudgetPeriod.monthly, DateTime(2026, 2, 10))), 28);
      expect(windowDays(windowFor(BudgetPeriod.monthly, DateTime(2028, 2, 10))), 29);
      expect(windowDays(windowFor(BudgetPeriod.monthly, DateTime(2026, 12, 31))), 31);
      expect(windowFor(BudgetPeriod.monthly, DateTime(2026, 12, 31)).toExclusive, DateTime(2027, 1, 1));
    });

    test('custom ignores the reference date and puts backwards dates in order', () {
      final w = windowFor(
        BudgetPeriod.custom,
        DateTime(2030, 1, 1),
        start: DateTime(2026, 12, 20, 14),
        end: DateTime(2026, 12, 10),
      );
      expect(w.from, DateTime(2026, 12, 10));
      expect(w.lastDay, DateTime(2026, 12, 20));
      expect(windowDays(w), 11);
    });
  });

  group('shiftReference', () {
    test('moves by days, weeks and months', () {
      expect(shiftReference(BudgetPeriod.daily, DateTime(2026, 12, 31), 1), DateTime(2027, 1, 1));
      expect(shiftReference(BudgetPeriod.weekly, DateTime(2026, 12, 18), -1), DateTime(2026, 12, 11));
    });

    test('31 January plus one month is February, not March', () {
      final next = shiftReference(BudgetPeriod.monthly, DateTime(2026, 1, 31), 1);
      expect(next.month, 2);
      expect(next.year, 2026);
      expect(shiftReference(BudgetPeriod.monthly, DateTime(2026, 1, 15), -1), DateTime(2025, 12));
    });
  });

  group('budgetSpent for each period', () {
    final txs = [
      _tx(TxType.expense, 100, DateTime(2026, 12, 18, 0, 0)), // Fri, first instant of the day
      _tx(TxType.expense, 200, DateTime(2026, 12, 18, 23, 59, 59)), // Fri, last second
      _tx(TxType.expense, 400, DateTime(2026, 12, 19)), // Sat, next day
      _tx(TxType.expense, 800, DateTime(2026, 12, 14)), // Mon of the same week
      _tx(TxType.expense, 1600, DateTime(2026, 12, 13)), // Sun of the week before
      _tx(TxType.expense, 3200, DateTime(2026, 11, 30)), // previous month
      _tx(TxType.income, 9999, DateTime(2026, 12, 18)), // income never counts
      _tx(TxType.transfer, 9999, DateTime(2026, 12, 18)), // transfers never count
      _tx(TxType.expense, 9999, DateTime(2026, 12, 18), currency: 'USD'), // other currency
      _tx(TxType.expense, 50, DateTime(2026, 12, 18), category: 'rent'),
    ];
    final friday = DateTime(2026, 12, 18, 12);

    test('daily counts only that day, up to the last second', () {
      const food = Budget(currency: 'TZS', category: 'food', amountMinor: 1000, period: BudgetPeriod.daily);
      expect(budgetSpent(food, txs, friday), 300);
      // Historical day.
      expect(budgetSpent(food, txs, DateTime(2026, 12, 19)), 400);
      expect(budgetSpent(food, txs, DateTime(2026, 12, 17)), 0);
    });

    test('weekly counts Monday to Sunday and excludes the neighbouring weeks', () {
      const food = Budget(currency: 'TZS', category: 'food', amountMinor: 1000, period: BudgetPeriod.weekly);
      expect(budgetSpent(food, txs, friday), 100 + 200 + 400 + 800);
      expect(budgetSpent(food, txs, DateTime(2026, 12, 10)), 1600); // the week of 7-13 Dec
    });

    test('monthly (the default) counts the calendar month, and past months stay correct', () {
      const food = Budget(currency: 'TZS', category: 'food', amountMinor: 1000);
      expect(budgetSpent(food, txs, friday), 100 + 200 + 400 + 800 + 1600);
      expect(budgetSpent(food, txs, DateTime(2026, 11, 15)), 3200);
    });

    test('an all-spending budget includes every category but only expenses in its currency', () {
      const all = Budget(currency: 'TZS', category: allSpending, amountMinor: 1000, period: BudgetPeriod.daily);
      expect(budgetSpent(all, txs, friday), 350);
    });

    test('custom budgets use their fixed dates whatever the reference is', () {
      final custom = Budget(
        currency: 'TZS',
        category: 'food',
        amountMinor: 5000,
        period: BudgetPeriod.custom,
        startDate: DateTime(2026, 12, 14),
        endDate: DateTime(2026, 12, 18),
      );
      expect(budgetSpent(custom, txs, friday), 100 + 200 + 800);
      expect(budgetSpent(custom, txs, DateTime(2020, 1, 1)), 100 + 200 + 800);
    });
  });

  group('budget ids and storage', () {
    test('monthly keeps the original id so older budgets still match', () {
      const b = Budget(currency: 'TZS', category: 'food', amountMinor: 1);
      expect(b.id, 'TZS_food');
    });

    test('each period gets its own id', () {
      const daily = Budget(currency: 'TZS', category: 'food', amountMinor: 1, period: BudgetPeriod.daily);
      const weekly = Budget(currency: 'TZS', category: 'food', amountMinor: 1, period: BudgetPeriod.weekly);
      expect(daily.id, 'TZS_food_daily');
      expect(weekly.id, 'TZS_food_weekly');
      final custom = Budget(
        currency: 'TZS',
        category: 'all',
        amountMinor: 1,
        period: BudgetPeriod.custom,
        startDate: DateTime(2026, 12, 1),
        endDate: DateTime(2026, 12, 31),
      );
      expect(custom.id, 'TZS_all_custom_2026-12-01_2026-12-31');
    });

    test('a document saved before periods existed loads as monthly', () {
      final b = Budget.tryParse({'currency': 'TZS', 'category': 'food', 'amountMinor': 5000})!;
      expect(b.period, BudgetPeriod.monthly);
      expect(b.amountMinor, 5000);
    });

    test('round trip through the stored map', () {
      final original = Budget(
        currency: 'USD',
        category: 'rent',
        amountMinor: 12050,
        period: BudgetPeriod.custom,
        startDate: DateTime(2026, 12, 1),
        endDate: DateTime(2026, 12, 31),
      );
      final restored = Budget.tryParse(original.toMap())!;
      expect(restored.id, original.id);
      expect(restored.startDate, DateTime(2026, 12, 1));
      expect(restored.endDate, DateTime(2026, 12, 31));
    });

    test('malformed documents are skipped instead of crashing', () {
      expect(Budget.tryParse({'currency': 'TZS', 'category': 'food', 'amountMinor': '5'}), isNull);
      expect(Budget.tryParse({'currency': 'TZS', 'category': 'food', 'amountMinor': 0}), isNull);
      expect(Budget.tryParse({'currency': 'TZS', 'category': 'food', 'amountMinor': 5, 'period': 'custom'}), isNull);
    });
  });

  group('phase and per-day allowance', () {
    final monthly = windowFor(BudgetPeriod.monthly, DateTime(2026, 12, 1));

    test('phase is upcoming, active or ended', () {
      expect(phaseOf(monthly, DateTime(2026, 11, 30, 23, 59)), BudgetPhase.upcoming);
      expect(phaseOf(monthly, DateTime(2026, 12, 1)), BudgetPhase.active);
      expect(phaseOf(monthly, DateTime(2026, 12, 31, 23, 59)), BudgetPhase.active);
      expect(phaseOf(monthly, DateTime(2027, 1, 1)), BudgetPhase.ended);
    });

    test('per-day allowance divides what is left over the remaining days, today included', () {
      // 18 Dec to 31 Dec inclusive is 14 days.
      expect(perDayLeftMinor(remainingMinor: 14000, window: monthly, now: DateTime(2026, 12, 18, 9)), 1000);
      expect(perDayLeftMinor(remainingMinor: 14013, window: monthly, now: DateTime(2026, 12, 18)), 1000);
    });

    test('no allowance when over budget, on the last day, or outside the window', () {
      expect(perDayLeftMinor(remainingMinor: -5, window: monthly, now: DateTime(2026, 12, 18)), isNull);
      expect(perDayLeftMinor(remainingMinor: 0, window: monthly, now: DateTime(2026, 12, 18)), isNull);
      expect(perDayLeftMinor(remainingMinor: 500, window: monthly, now: DateTime(2026, 12, 31)), isNull);
      expect(perDayLeftMinor(remainingMinor: 500, window: monthly, now: DateTime(2027, 1, 5)), isNull);
    });
  });
}
