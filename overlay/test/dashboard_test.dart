import 'package:flutter_test/flutter_test.dart';
import 'package:hipopesa/features/finance/domain/finance_models.dart';
import 'package:hipopesa/features/home/balance_visibility.dart';
import 'package:hipopesa/features/home/widgets/quick_actions.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/in_memory_finance_repository.dart';
import 'support/test_app.dart';

Account _account(String id, {int opening = 100000, String currency = 'TZS'}) => Account(
      id: id,
      name: 'Acc $id',
      type: AccountType.cash,
      currency: currency,
      openingBalanceMinor: opening,
      createdAt: DateTime(2026, 1, 1),
    );

MoneyTransaction _tx(String id, TxType type, int amount, {String account = 'a1', String? to}) {
  final now = DateTime.now();
  return MoneyTransaction(
    id: id,
    type: type,
    amountMinor: amount,
    currency: 'TZS',
    accountId: account,
    toAccountId: to,
    categoryId: type == TxType.transfer ? null : (type == TxType.income ? 'salary' : 'food'),
    occurredAt: now,
    paymentMethod: PaymentMethod.cash,
    createdAt: now,
    updatedAt: now,
  );
}

void main() {
  testApp('shows exactly three quick actions and no Budget plan', (tester) async {
    final repo = InMemoryFinanceRepository(accounts: [_account('a1'), _account('a2')]);
    await pumpApp(tester, finance: repo);
    expect(find.byType(QuickActionButton), findsNWidgets(3));
    expect(find.text('Add expense'), findsOneWidget);
    expect(find.text('Transfer'), findsOneWidget);
    expect(find.textContaining('Budget plan'), findsNothing);
  });

  testApp('transfer is disabled with a single account', (tester) async {
    await pumpApp(tester, finance: InMemoryFinanceRepository(accounts: [_account('a1')]));
    final buttons = tester.widgetList<QuickActionButton>(find.byType(QuickActionButton)).toList();
    expect(buttons.length, 3);
    expect(buttons.where((b) => b.onTap == null).length, 1);
  });

  testApp('income and expense cards exclude transfers', (tester) async {
    final repo = InMemoryFinanceRepository(
      accounts: [_account('a1'), _account('a2')],
      transactions: [
        _tx('t1', TxType.income, 5000),
        _tx('t2', TxType.expense, 2000),
        _tx('t3', TxType.transfer, 1000, to: 'a2'),
      ],
    );
    await pumpApp(tester, finance: repo);
    expect(find.text('TSh 5,000'), findsOneWidget); // income card
    expect(find.text('TSh 2,000'), findsOneWidget); // expense card
    expect(find.text('TSh 203,000'), findsOneWidget); // total balance (transfer is neutral)
  });

  testApp('hiding the balance masks it and remembers the choice', (tester) async {
    final repo = InMemoryFinanceRepository(accounts: [_account('a1')]);
    await pumpApp(tester, finance: repo);
    expect(find.text('TSh 100,000'), findsNWidgets(2)); // total + the account card

    await tapAndSettle(tester, find.byTooltip('Hide balance'));
    expect(find.text('TSh 100,000'), findsNothing);
    expect(find.text(maskedAmount), findsWidgets);
    expect((await SharedPreferences.getInstance()).getBool('settings.balanceHidden'), isTrue);

    await tapAndSettle(tester, find.byTooltip('Show balance'));
    expect(find.text('TSh 100,000'), findsNWidgets(2));
  });

  testApp('the dashboard search opens Transactions with the query', (tester) async {
    final repo = InMemoryFinanceRepository(accounts: [_account('a1')], transactions: [_tx('t1', TxType.expense, 2500)]);
    await pumpApp(tester, finance: repo);
    await tester.enterText(find.byType(TextField).first, 'food');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    final field = tester.widget<TextField>(find.byType(TextField).first);
    expect(field.controller?.text, 'food');
    expect(find.text('Add transaction'), findsOneWidget);
  });
}
