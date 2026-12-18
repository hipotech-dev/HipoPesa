import 'package:flutter_test/flutter_test.dart';
import 'package:hipopesa/features/budgets/budget_data.dart';
import 'package:hipopesa/features/budgets/budget_summary.dart';
import 'package:hipopesa/features/finance/domain/finance_models.dart';

MoneyTransaction _expense(int amount, DateTime date, String category, {String currency = 'TZS'}) => MoneyTransaction(
      id: '$amount$category$currency',
      type: TxType.expense,
      amountMinor: amount,
      currency: currency,
      accountId: 'a',
      occurredAt: date,
      paymentMethod: PaymentMethod.cash,
      createdAt: date,
      updatedAt: date,
      categoryId: category,
    );

void main() {
  final month = DateTime(2026, 12, 17);
  final txs = [
    _expense(300, DateTime(2026, 12, 2), 'food'),
    _expense(200, DateTime(2026, 12, 3), 'rent'),
    _expense(100, DateTime(2026, 12, 4), 'fun'),
    _expense(999, DateTime(2026, 12, 4), 'food', currency: 'USD'),
    _expense(500, DateTime(2026, 11, 30), 'food'),
  ];

  test('no budget in the currency gives no summary', () {
    expect(summarizeBudgets(const [], txs, month, 'TZS'), isNull);
    const usd = Budget(currency: 'USD', category: 'food', amountMinor: 1000);
    expect(summarizeBudgets(const [usd], txs, month, 'TZS'), isNull);
  });

  test('category budgets add up; spending counts only those categories', () {
    const budgets = [
      Budget(currency: 'TZS', category: 'food', amountMinor: 1000),
      Budget(currency: 'TZS', category: 'rent', amountMinor: 1000),
    ];
    final s = summarizeBudgets(budgets, txs, month, 'TZS')!;
    expect(s.totalMinor, 2000);
    expect(s.spentMinor, 500); // food 300 + rent 200; "fun" has no budget
    expect(s.percent, 25);
    expect(s.remainingMinor, 1500);
    expect(s.isOver, isFalse);
  });

  test('an all-spending budget is the overall limit and is not added to category budgets', () {
    const budgets = [
      Budget(currency: 'TZS', category: allSpending, amountMinor: 1200),
      Budget(currency: 'TZS', category: 'food', amountMinor: 1000),
    ];
    final s = summarizeBudgets(budgets, txs, month, 'TZS')!;
    expect(s.totalMinor, 1200);
    expect(s.spentMinor, 600);
    expect(s.percent, 50);
  });

  test('going over is reported and the bar is capped at full', () {
    const budgets = [Budget(currency: 'TZS', category: 'food', amountMinor: 200)];
    final s = summarizeBudgets(budgets, txs, month, 'TZS')!;
    expect(s.isOver, isTrue);
    expect(s.percent, 150);
    expect(s.fraction, 1.0);
    expect(s.remainingMinor, -100);
  });
}
