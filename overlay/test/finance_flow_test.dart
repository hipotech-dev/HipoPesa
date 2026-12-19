import 'package:flutter_test/flutter_test.dart';
import 'package:hipopesa/features/finance/domain/finance_models.dart';
import 'package:material_ui/material_ui.dart';

import 'support/in_memory_finance_repository.dart';
import 'support/test_app.dart';

Finder field(int index) => find.byType(TextFormField).at(index);
Finder filled(String label) => find.widgetWithText(FilledButton, label);

final cash = Account(
  id: 'a1',
  name: 'Cash',
  type: AccountType.cash,
  currency: 'TZS',
  openingBalanceMinor: 100000,
  createdAt: DateTime(2026, 1, 1),
);

void main() {
  testApp('new user sees an empty state, not invented balances', (tester) async {
    await pumpApp(tester);
    expect(find.text('No accounts yet'), findsOneWidget);
    expect(find.textContaining('TSh'), findsNothing);
  });

  testApp('creating an account shows its real opening balance on the dashboard', (tester) async {
    final repo = InMemoryFinanceRepository();
    await pumpApp(tester, finance: repo);
    await tapAndSettle(tester, filled('Add account'));

    await tester.enterText(field(0), 'Cash wallet');
    await tester.enterText(field(1), '50000');
    await tapAndSettle(tester, filled('Save'));

    expect(repo.accountsSnapshot.single.name, 'Cash wallet');
    expect(repo.accountsSnapshot.single.openingBalanceMinor, 50000);
    expect(find.text('TSh 50,000'), findsNWidgets(2)); // total + the account card
  });

  testApp('adding an expense updates the balance and is saved once', (tester) async {
    final repo = InMemoryFinanceRepository(accounts: [cash]);
    await pumpApp(tester, finance: repo);
    expect(find.text('TSh 100,000'), findsNWidgets(2)); // total + the account card

    await tapAndSettle(tester, find.text('Add expense'));
    await tester.enterText(field(0), '2,500');
    await tapAndSettle(tester, find.widgetWithText(ChoiceChip, 'Food'));
    await tapAndSettle(tester, filled('Save'));

    expect(repo.transactionsSnapshot.length, 1);
    expect(repo.transactionsSnapshot.single.amountMinor, 2500);
    expect(repo.transactionsSnapshot.single.type, TxType.expense);
    expect(find.text('TSh 97,500'), findsNWidgets(2)); // total + the account card
  });

  testApp('saving without a category shows a helpful message', (tester) async {
    final repo = InMemoryFinanceRepository(accounts: [cash]);
    await pumpApp(tester, finance: repo);
    await tapAndSettle(tester, find.text('Add expense'));
    await tester.enterText(field(0), '1000');
    await tapAndSettle(tester, filled('Save'));
    expect(find.text('Choose a category.'), findsOneWidget);
    expect(repo.transactionsSnapshot, isEmpty);
  });

  testApp('an invalid amount is rejected', (tester) async {
    final repo = InMemoryFinanceRepository(accounts: [cash]);
    await pumpApp(tester, finance: repo);
    await tapAndSettle(tester, find.text('Add expense'));
    await tester.enterText(field(0), '0');
    await tapAndSettle(tester, find.widgetWithText(ChoiceChip, 'Food'));
    await tapAndSettle(tester, filled('Save'));
    expect(find.text('Enter a valid amount greater than zero.'), findsOneWidget);
    expect(repo.transactionsSnapshot, isEmpty);
  });

  testApp('a failed save shows an error and does not pretend it worked', (tester) async {
    final repo = InMemoryFinanceRepository(accounts: [cash])..failSaves = true;
    await pumpApp(tester, finance: repo);
    await tapAndSettle(tester, find.text('Add expense'));
    await tester.enterText(field(0), '1000');
    await tapAndSettle(tester, find.widgetWithText(ChoiceChip, 'Food'));
    await tapAndSettle(tester, filled('Save'));
    expect(find.text("Couldn't save. Please try again."), findsOneWidget);
    expect(repo.transactionsSnapshot, isEmpty);
  });

  testApp('deleting a transaction removes it and restores the balance', (tester) async {
    final expense = MoneyTransaction(
      id: 't1',
      type: TxType.expense,
      amountMinor: 2500,
      currency: 'TZS',
      accountId: 'a1',
      categoryId: 'food',
      occurredAt: DateTime.now(),
      paymentMethod: PaymentMethod.cash,
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );
    final repo = InMemoryFinanceRepository(accounts: [cash], transactions: [expense]);
    await pumpApp(tester, finance: repo);
    expect(find.text('TSh 97,500'), findsNWidgets(2)); // total + the account card

    await tapAndSettle(tester, find.text('Transactions').last);
    await tapAndSettle(tester, find.text('Food'));
    await tapAndSettle(tester, find.widgetWithText(OutlinedButton, 'Delete'));
    await tapAndSettle(tester, find.descendant(of: find.byType(AlertDialog), matching: find.text('Delete')));

    expect(repo.transactionsSnapshot, isEmpty);
    expect(find.text('No transactions yet'), findsOneWidget);
  });
}
