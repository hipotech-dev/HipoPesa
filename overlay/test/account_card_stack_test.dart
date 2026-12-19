import 'package:flutter_test/flutter_test.dart';
import 'package:hipopesa/features/finance/domain/finance_models.dart';
import 'package:hipopesa/features/home/balance_visibility.dart';
import 'package:hipopesa/features/home/widgets/account_card_stack.dart';
import 'package:material_ui/material_ui.dart';

import 'support/in_memory_finance_repository.dart';
import 'support/test_app.dart';

Account _acc(String id, int opening, {String currency = 'TZS', AccountType type = AccountType.cash}) => Account(
      id: id,
      name: 'Acc $id',
      type: type,
      currency: currency,
      openingBalanceMinor: opening,
      createdAt: DateTime(2026, 1, 1),
    );

/// The tappable Details button (the invisible placeholder that reserves its space has no key).
final _details = find.byKey(const ValueKey('details'));

Finder _card(String id) => find.byKey(ValueKey('account-card-$id'));

/// The foreground card is the lowest one in the stack.
Rect _frontRect(WidgetTester tester, List<String> ids) {
  Rect? best;
  for (final id in ids) {
    final r = tester.getRect(_card(id));
    if (best == null || r.top > best.top) best = r;
  }
  return best!;
}

/// A tap on the body of the front card (clear of the Details button).
Future<void> _tapFront(WidgetTester tester, List<String> ids) async {
  final r = _frontRect(tester, ids);
  await tester.tapAt(Offset(r.left + 60, r.center.dy));
  await tester.pumpAndSettle();
}


void main() {
  testApp('one account shows one card and no pager', (tester) async {
    await pumpApp(tester, finance: InMemoryFinanceRepository(accounts: [_acc('a1', 100000)]));
    expect(find.byType(AccountCardStack), findsOneWidget);
    expect(_card('a1'), findsOneWidget);
    expect(_details, findsOneWidget);
  });

  testApp('cards are real accounts and the front one shows its own balance', (tester) async {
    final repo = InMemoryFinanceRepository(
      accounts: [_acc('a1', 100000), _acc('a2', 250000), _acc('a3', 70000)],
    );
    await pumpApp(tester, finance: repo);
    expect(_card('a1'), findsOneWidget);
    expect(_card('a2'), findsOneWidget);
    expect(_card('a3'), findsOneWidget);
    expect(find.text('Acc a2'), findsOneWidget);
    // Front card (a1) shows its balance; the headline total is the sum.
    expect(find.text('TSh 100,000'), findsOneWidget);
    expect(find.text('TSh 420,000'), findsOneWidget);
  });

  testApp('selecting a card changes the card balance but never the total', (tester) async {
    final repo = InMemoryFinanceRepository(
      accounts: [_acc('a1', 100000), _acc('a2', 250000), _acc('a3', 70000)],
    );
    await pumpApp(tester, finance: repo);

    await tapAndSettle(tester, find.text('Acc a2'));
    expect(find.text('TSh 250,000'), findsOneWidget);
    expect(find.text('TSh 100,000'), findsNothing);
    expect(find.text('TSh 420,000'), findsOneWidget); // total unchanged

    await _tapFront(tester, ['a1', 'a2', 'a3']);
    expect(find.text('TSh 70,000'), findsOneWidget);
    expect(find.text('TSh 420,000'), findsOneWidget);

    final front = _frontRect(tester, ['a1', 'a2', 'a3']);
    await tester.flingFrom(front.center, const Offset(300, 0), 1000);
    await tester.pumpAndSettle();
    expect(find.text('TSh 250,000'), findsOneWidget);
    expect(find.text('TSh 420,000'), findsOneWidget);

    // Selection is presentation only: nothing was written.
    expect(repo.transactionsSnapshot, isEmpty);
    expect(repo.accountsSnapshot.map((a) => a.openingBalanceMinor), [100000, 250000, 70000]);
  });

  testApp('more than three accounts are all reachable', (tester) async {
    final repo = InMemoryFinanceRepository(
      accounts: [for (var i = 1; i <= 5; i++) _acc('a$i', i * 10000)],
    );
    await pumpApp(tester, finance: repo);
    for (var i = 1; i <= 4; i++) {
      await _tapFront(tester, [for (var k = 1; k <= 5; k++) 'a$k']);
    }
    expect(find.text('TSh 50,000'), findsOneWidget); // fifth account in front
    expect(find.text('TSh 150,000'), findsOneWidget); // total
  });

  testApp('hiding balances masks the card balance too', (tester) async {
    final repo = InMemoryFinanceRepository(accounts: [_acc('a1', 100000), _acc('a2', 250000)]);
    await pumpApp(tester, finance: repo);
    expect(find.text('TSh 100,000'), findsOneWidget);

    await tapAndSettle(tester, find.byTooltip('Hide balance'));
    expect(find.text('TSh 100,000'), findsNothing);
    expect(find.text('TSh 350,000'), findsNothing);
    expect(find.text('Acc a1'), findsOneWidget); // names stay visible
    expect(find.text(maskedAmount), findsNWidgets(2)); // total + card

    await tapAndSettle(tester, find.byTooltip('Show balance'));
    expect(find.text('TSh 100,000'), findsOneWidget);
  });

  testApp('accounts in other currencies keep their own currency on the card', (tester) async {
    final repo = InMemoryFinanceRepository(accounts: [_acc('a1', 100000), _acc('a2', 5000, currency: 'USD')]);
    await pumpApp(tester, finance: repo);
    await tapAndSettle(tester, find.text('Acc a2'));
    expect(find.text(r'$50.00'), findsWidgets);
    expect(find.text('TSh 100,000'), findsOneWidget); // total of the default currency only
  });

  testApp('tapping the front card shows the next card; Details opens the account', (tester) async {
    final repo = InMemoryFinanceRepository(accounts: [_acc('a1', 100000), _acc('a2', 250000)]);
    await pumpApp(tester, finance: repo);

    await _tapFront(tester, ['a1', 'a2']);
    expect(find.byType(AccountCardStack), findsOneWidget); // still on the dashboard
    expect(find.text('TSh 250,000'), findsOneWidget); // a2 now in front

    await tapAndSettle(tester, _details);
    expect(find.byType(AccountCardStack), findsNothing); // account page opened
  });

  testApp('desktop two-column layout keeps the stack in the left column without overflow', (tester) async {
    final repo = InMemoryFinanceRepository(
      accounts: [for (var i = 1; i <= 4; i++) _acc('a$i', i * 10000)],
    );
    await pumpApp(tester, finance: repo, size: const Size(1440, 1000));
    expect(tester.takeException(), isNull);

    final stack = tester.getRect(find.byType(AccountCardStack));
    final front = tester.getRect(_card('a1'));
    expect(front.width, lessThanOrEqualTo(AccountCardStack.maxWideCardWidth));
    expect(stack.right, lessThan(1440 * 0.7)); // left column, not full width

    await _tapFront(tester, ['a1', 'a2', 'a3', 'a4']);
    expect(find.text('TSh 20,000'), findsOneWidget);
    expect(find.text('TSh 100,000'), findsOneWidget); // total unchanged
    expect(tester.takeException(), isNull);
  });
}
