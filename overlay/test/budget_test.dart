import 'package:flutter_test/flutter_test.dart';
import 'package:hipopesa/features/budgets/budget_data.dart';
import 'package:hipopesa/features/finance/domain/finance_models.dart';

MoneyTransaction _tx(TxType type, int amount, DateTime date, String category) => MoneyTransaction(
      id: '$amount',
      type: type,
      amountMinor: amount,
      currency: 'TZS',
      accountId: 'a',
      occurredAt: date,
      paymentMethod: PaymentMethod.cash,
      createdAt: date,
      updatedAt: date,
      categoryId: category,
    );

void main() {
  test('counts only this month\'s expenses in the budget category', () {
    final month = DateTime(2026, 12, 17);
    final transactions = [
      _tx(TxType.expense, 100, DateTime(2026, 12, 1), 'food'),
      _tx(TxType.expense, 200, DateTime(2026, 11, 30), 'food'),
      _tx(TxType.expense, 400, DateTime(2026, 12, 2), 'rent'),
      _tx(TxType.income, 800, DateTime(2026, 12, 3), 'salary'),
    ];
    const food = Budget(currency: 'TZS', category: 'food', amountMinor: 1000);
    const all = Budget(currency: 'TZS', category: allSpending, amountMinor: 1000);
    expect(budgetSpent(food, transactions, month), 100);
    expect(budgetSpent(all, transactions, month), 500);
  });
}
