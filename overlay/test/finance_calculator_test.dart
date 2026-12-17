import 'package:flutter_test/flutter_test.dart';
import 'package:hipopesa/features/finance/domain/finance_calculator.dart';
import 'package:hipopesa/features/finance/domain/finance_models.dart';

Account account(String id, int opening, {String currency = 'TZS'}) => Account(
      id: id,
      name: id,
      type: AccountType.cash,
      currency: currency,
      openingBalanceMinor: opening,
      createdAt: DateTime(2026, 1, 1),
    );

MoneyTransaction tx(
  String id,
  TxType type,
  int amount, {
  String account = 'a',
  String? to,
  DateTime? at,
  String currency = 'TZS',
  String title = '',
  String? category,
}) =>
    MoneyTransaction(
      id: id,
      type: type,
      amountMinor: amount,
      currency: currency,
      accountId: account,
      toAccountId: to,
      categoryId: category,
      title: title,
      occurredAt: at ?? DateTime(2026, 5, 10, 12),
      paymentMethod: PaymentMethod.cash,
      createdAt: at ?? DateTime(2026, 5, 10, 12),
      updatedAt: at ?? DateTime(2026, 5, 10, 12),
    );

void main() {
  group('computeBalances', () {
    test('applies income and expenses to one account', () {
      final b = computeBalances(
        [account('a', 100000)],
        [tx('1', TxType.income, 20000), tx('2', TxType.expense, 5000)],
      );
      expect(b['a'], 115000);
    });

    test('transfers move money between accounts without changing the total', () {
      final accounts = [account('a', 100000), account('b', 50000)];
      final before = totalBalance(accounts, computeBalances(accounts, const []), 'TZS');
      final balances = computeBalances(accounts, [tx('t', TxType.transfer, 30000, account: 'a', to: 'b')]);
      expect(balances['a'], 70000);
      expect(balances['b'], 80000);
      expect(totalBalance(accounts, balances, 'TZS'), before);
    });

    test('multiple accounts calculate independently', () {
      final accounts = [account('a', 0), account('b', 1000)];
      final b = computeBalances(accounts, [
        tx('1', TxType.income, 500, account: 'a'),
        tx('2', TxType.expense, 200, account: 'b'),
      ]);
      expect(b, {'a': 500, 'b': 800});
    });

    test('ignores transactions for unknown accounts instead of inventing balances', () {
      final b = computeBalances([account('a', 100)], [tx('1', TxType.income, 50, account: 'ghost')]);
      expect(b, {'a': 100});
    });
  });

  group('totalBalance', () {
    test('never mixes currencies', () {
      final accounts = [account('a', 1000), account('u', 5000, currency: 'USD')];
      final balances = computeBalances(accounts, const []);
      expect(totalBalance(accounts, balances, 'TZS'), 1000);
      expect(totalBalance(accounts, balances, 'USD'), 5000);
    });
  });

  group('summarize', () {
    final from = DateTime(2026, 5);
    final to = DateTime(2026, 6);

    test('excludes transfers from income and expense', () {
      final s = summarize(
        [
          tx('1', TxType.income, 1000),
          tx('2', TxType.expense, 400),
          tx('3', TxType.transfer, 9999, account: 'a', to: 'b'),
        ],
        currency: 'TZS',
        from: from,
        toExclusive: to,
      );
      expect(s.incomeMinor, 1000);
      expect(s.expenseMinor, 400);
      expect(s.netMinor, 600);
    });

    test('start is inclusive and end is exclusive', () {
      final s = summarize(
        [
          tx('start', TxType.income, 1, at: DateTime(2026, 5)),
          tx('last', TxType.income, 10, at: DateTime(2026, 5, 31, 23, 59)),
          tx('end', TxType.income, 100, at: DateTime(2026, 6)),
          tx('before', TxType.income, 1000, at: DateTime(2026, 4, 30, 23, 59)),
        ],
        currency: 'TZS',
        from: from,
        toExclusive: to,
      );
      expect(s.incomeMinor, 11);
    });

    test('only counts the requested currency', () {
      final s = summarize(
        [tx('1', TxType.income, 1000), tx('2', TxType.income, 5000, currency: 'USD')],
        currency: 'TZS',
        from: from,
        toExclusive: to,
      );
      expect(s.incomeMinor, 1000);
    });
  });

  test('monthRange rolls over the year', () {
    final r = monthRange(DateTime(2026, 12, 17));
    expect(r.from, DateTime(2026, 12));
    expect(r.toExclusive, DateTime(2027));
  });

  group('filter and sort', () {
    final list = [
      tx('1', TxType.expense, 2500, title: 'Lunch', category: 'food', at: DateTime(2026, 5, 1)),
      tx('2', TxType.income, 90000, title: 'Pay', category: 'salary', at: DateTime(2026, 5, 3)),
      tx('3', TxType.expense, 15000, category: 'transport', at: DateTime(2026, 5, 2)),
      tx('4', TxType.transfer, 5000, account: 'a', to: 'b', at: DateTime(2026, 5, 4)),
    ];

    test('search matches titles and category names in both languages', () {
      expect(filterTransactions(list, query: 'lunch').map((t) => t.id), ['1']);
      expect(filterTransactions(list, query: 'usafiri').map((t) => t.id), ['3']);
      expect(filterTransactions(list, query: 'transport').map((t) => t.id), ['3']);
      expect(filterTransactions(list, query: 'zzz'), isEmpty);
    });

    test('filters by type and account', () {
      expect(filterTransactions(list, type: TxType.expense).length, 2);
      expect(filterTransactions(list, accountId: 'b').map((t) => t.id), ['4']);
    });

    test('sorts by date and amount', () {
      expect(sortTransactions(list, TxSort.newest).map((t) => t.id), ['4', '2', '3', '1']);
      expect(sortTransactions(list, TxSort.oldest).map((t) => t.id), ['1', '3', '2', '4']);
      expect(sortTransactions(list, TxSort.highest).first.id, '2');
      expect(sortTransactions(list, TxSort.lowest).first.id, '1');
    });
  });
}
