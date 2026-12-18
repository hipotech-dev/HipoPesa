import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart' show ByteData;
import 'package:flutter_test/flutter_test.dart';
import 'package:hipopesa/features/budgets/budget_data.dart';
import 'package:hipopesa/features/finance/domain/finance_calculator.dart';
import 'package:hipopesa/features/finance/domain/finance_models.dart';
import 'package:hipopesa/features/reports/data/statement_pdf.dart';
import 'package:hipopesa/features/reports/domain/report_period.dart';
import 'package:hipopesa/features/reports/domain/statement.dart';
import 'package:hipopesa/features/reports/domain/statement_csv.dart';
import 'package:hipopesa/features/reports/domain/statement_labels.dart';
import 'package:intl/date_symbol_data_local.dart';

Account acct(String id, int opening, {AccountType type = AccountType.cash, String currency = 'TZS'}) => Account(
      id: id,
      name: 'Acc $id',
      type: type,
      currency: currency,
      openingBalanceMinor: opening,
      createdAt: DateTime(2026, 1, 1),
    );

MoneyTransaction tx(
  String id,
  TxType type,
  int amount,
  DateTime at, {
  String account = 'a',
  String? to,
  String? category,
  String title = '',
}) =>
    MoneyTransaction(
      id: id,
      type: type,
      amountMinor: amount,
      currency: 'TZS',
      accountId: account,
      toAccountId: to,
      categoryId: category,
      title: title,
      occurredAt: at,
      paymentMethod: PaymentMethod.cash,
      createdAt: at,
      updatedAt: at,
    );

void main() {
  setUpAll(() async {
    await initializeDateFormatting();
  });

  group('resolveRange', () {
    final now = DateTime(2026, 12, 17, 15, 30); // a Thursday

    test('day presets', () {
      expect(resolveRange(ReportPreset.today, now), ReportRange(from: DateTime(2026, 12, 17), toExclusive: DateTime(2026, 12, 18)));
      expect(resolveRange(ReportPreset.yesterday, now)!.from, DateTime(2026, 12, 16));
      final last7 = resolveRange(ReportPreset.last7Days, now)!;
      expect(last7.from, DateTime(2026, 12, 11));
      expect(last7.lastDay, DateTime(2026, 12, 17));
      expect(resolveRange(ReportPreset.last30Days, now)!.from, DateTime(2026, 11, 18));
    });

    test('weeks run Monday to Sunday', () {
      final week = resolveRange(ReportPreset.thisWeek, now)!;
      expect(week.from, DateTime(2026, 12, 14));
      expect(week.lastDay, DateTime(2026, 12, 20));
      final last = resolveRange(ReportPreset.lastWeek, now)!;
      expect(last.from, DateTime(2026, 12, 7));
      expect(last.lastDay, DateTime(2026, 12, 13));
    });

    test('months and years, including across a year boundary', () {
      expect(resolveRange(ReportPreset.thisMonth, now)!.lastDay, DateTime(2026, 12, 31));
      final jan = DateTime(2027, 1, 10);
      final lastMonth = resolveRange(ReportPreset.lastMonth, jan)!;
      expect(lastMonth.from, DateTime(2026, 12));
      expect(lastMonth.lastDay, DateTime(2026, 12, 31));
      expect(resolveRange(ReportPreset.thisYear, now)!.from, DateTime(2026));
      expect(resolveRange(ReportPreset.lastYear, now)!.lastDay, DateTime(2025, 12, 31));
    });

    test('custom range is inclusive, ordered, and null until complete', () {
      expect(resolveRange(ReportPreset.custom, now), isNull);
      final r = resolveRange(ReportPreset.custom, now, customStart: DateTime(2026, 3, 20), customEnd: DateTime(2026, 3, 5))!;
      expect(r.from, DateTime(2026, 3, 5));
      expect(r.lastDay, DateTime(2026, 3, 20));
      expect(r.contains(DateTime(2026, 3, 20, 23, 59)), isTrue);
      expect(r.contains(DateTime(2026, 3, 21)), isFalse);
    });
  });

  group('buildStatement', () {
    final accounts = [acct('a', 100000), acct('b', 50000), acct('usd', 500, currency: 'USD')];
    final range = ReportRange(from: DateTime(2026, 5, 1), toExclusive: DateTime(2026, 6, 1));
    final txs = [
      tx('old', TxType.income, 20000, DateTime(2026, 4, 30, 23, 59)),
      tx('i1', TxType.income, 300000, DateTime(2026, 5, 1), category: 'salary'),
      tx('e1', TxType.expense, 40000, DateTime(2026, 5, 3, 9), category: 'food', title: 'Lunch'),
      tx('e2', TxType.expense, 10000, DateTime(2026, 5, 3, 18), category: 'transport'),
      tx('tr', TxType.transfer, 70000, DateTime(2026, 5, 10), to: 'b'),
      tx('last', TxType.expense, 5000, DateTime(2026, 5, 31, 23, 59), category: 'food'),
      tx('next', TxType.expense, 9999, DateTime(2026, 6, 1)),
      tx('other', TxType.expense, 100, DateTime(2026, 5, 4), account: 'usd'),
    ];

    Statement build({String? accountId, List<Budget> budgets = const []}) => buildStatement(
          accounts: accounts,
          transactions: txs,
          budgets: budgets,
          currency: 'TZS',
          range: range,
          generatedAt: DateTime(2026, 12, 17),
          accountId: accountId,
          userName: 'Amina',
        );

    test('opening, totals and closing add up and ignore other currencies', () {
      final s = build();
      expect(s.openingMinor, 170000); // 100000 + 50000 + 20000 from April
      expect(s.incomeMinor, 300000);
      expect(s.expenseMinor, 55000);
      expect(s.netMinor, 245000);
      expect(s.transferNetMinor, 0);
      expect(s.closingMinor, 170000 + 300000 - 55000);
      expect(s.rows.map((r) => r.tx.id), ['i1', 'e1', 'e2', 'tr', 'last']);
    });

    test('transfers are not income or expenses and net to zero across all accounts', () {
      final s = build();
      final transfer = s.rows.firstWhere((r) => r.tx.id == 'tr');
      expect(transfer.incomeMinor, 0);
      expect(transfer.expenseMinor, 0);
      expect(transfer.transferMinor, 0);
    });

    test('running balance is chronological and ends at the closing balance', () {
      final s = build();
      expect(s.rows.map((r) => r.balanceMinor), [470000, 430000, 420000, 420000, 415000]);
      expect(s.rows.last.balanceMinor, s.closingMinor);
    });

    test('closing matches computeBalances for the same moment', () {
      final s = build();
      final balances = computeBalances(
        accounts.where((a) => a.currency == 'TZS'),
        txs.where((t) => t.occurredAt.isBefore(range.toExclusive)),
      );
      expect(s.closingMinor, balances.values.fold<int>(0, (a, b) => a + b));
    });

    test('one account shows the transfer as a transfer out, outside income and expenses', () {
      final s = build(accountId: 'a');
      expect(s.accountName, 'Acc a');
      expect(s.transferNetMinor, -70000);
      expect(s.incomeMinor, 300000);
      expect(s.expenseMinor, 55000);
      expect(s.closingMinor, s.openingMinor + 300000 - 55000 - 70000);
      expect(s.hasTransferEffect, isTrue);
      final b = build(accountId: 'b');
      expect(b.transferNetMinor, 70000);
      expect(b.closingMinor, 50000 + 70000);
    });

    test('category totals are ranked with exact percentages', () {
      final s = build();
      expect(s.expenseByCategory.map((c) => c.categoryId), ['food', 'transport']);
      expect(s.expenseByCategory.first.totalMinor, 45000);
      expect(s.expenseByCategory.first.tenthsOfPercent, 818); // 45000 / 55000 = 81.8%
      expect(formatTenths(818), '81.8%');
      expect(s.incomeByCategory.single.tenthsOfPercent, 1000);
    });

    test('daily totals group by day', () {
      final s = build();
      final day3 = s.daily.firstWhere((d) => d.date == DateTime(2026, 5, 3));
      expect(day3.expenseMinor, 50000);
      expect(day3.incomeMinor, 0);
    });

    test('budget section appears only for a single month and all accounts', () {
      const food = Budget(currency: 'TZS', category: 'food', amountMinor: 50000);
      const all = Budget(currency: 'TZS', category: allSpending, amountMinor: 100000);
      final s = build(budgets: [food, all]);
      expect(s.budgets.map((b) => b.spentMinor), [45000, 55000]);
      expect(s.budgets.first.remainingMinor, 5000);
      expect(build(accountId: 'a', budgets: [food]).budgets, isEmpty);
      final wide = buildStatement(
        accounts: accounts,
        transactions: txs,
        budgets: [food],
        currency: 'TZS',
        range: ReportRange(from: DateTime(2026, 4), toExclusive: DateTime(2026, 7)),
        generatedAt: DateTime(2026, 12, 17),
      );
      expect(wide.budgets, isEmpty);
    });

    test('savings accounts get opening and closing balances', () {
      final s = buildStatement(
        accounts: [acct('a', 1000), acct('sv', 5000, type: AccountType.savings)],
        transactions: [
          tx('t1', TxType.transfer, 2000, DateTime(2026, 4, 1), to: 'sv'),
          tx('t2', TxType.transfer, 500, DateTime(2026, 5, 5), to: 'sv'),
        ],
        budgets: const [],
        currency: 'TZS',
        range: range,
        generatedAt: DateTime(2026, 12, 17),
      );
      expect(s.savings.single.openingMinor, 7000);
      expect(s.savings.single.closingMinor, 7500);
    });

    test('an empty period still has opening equal to closing', () {
      final s = buildStatement(
        accounts: accounts,
        transactions: txs,
        budgets: const [],
        currency: 'TZS',
        range: ReportRange(from: DateTime(2026, 8), toExclusive: DateTime(2026, 9)),
        generatedAt: DateTime(2026, 12, 17),
      );
      expect(s.isEmpty, isTrue);
      expect(s.openingMinor, s.closingMinor);
    });

    test('large amounts stay exact', () {
      expect(tenthsOfPercent(1, 3), 333);
      expect(tenthsOfPercent(9999999999999, 9999999999999), 1000);
      expect(tenthsOfPercent(0, 0), 0);
    });
  });

  group('CSV', () {
    final labels = StatementLabels.english();
    final s = buildStatement(
      accounts: [acct('a', 100000)],
      transactions: [
        tx('1', TxType.income, 250000, DateTime(2026, 5, 2, 8, 5), title: '=HYPERLINK("x")', category: 'salary'),
        tx('2', TxType.expense, 12345, DateTime(2026, 5, 3, 9), title: 'Lunch, with "friends"', category: 'food'),
      ],
      budgets: const [],
      currency: 'TZS',
      range: ReportRange(from: DateTime(2026, 5), toExclusive: DateTime(2026, 6)),
      generatedAt: DateTime(2026, 12, 17),
      userName: 'Amina',
    );

    test('plain CSV is just the table with exact numbers and CRLF', () {
      final csv = buildStatementCsv(s, labels, 'en');
      expect(csv.startsWith('\uFEFF'), isFalse);
      final lines = csv.trimRight().split('\r\n');
      expect(lines.first, 'Date,Time,Description,Category,Type,Account,Income,Expense,Transfer,Balance');
      expect(lines[1], startsWith('2026-05-02,08:05,"\'=HYPERLINK(""x"")"'));
      expect(lines[1], endsWith(',250000,,,350000'));
      expect(lines[2], contains('"Lunch, with ""friends"""'));
      expect(lines[2], endsWith(',,12345,,337655'));
      expect(lines.last, ',,Totals,,,,250000,12345,0,337655');
    });

    test('Excel CSV has a BOM, a separator hint and a summary block', () {
      final csv = buildStatementCsv(s, labels, 'en', excel: true);
      expect(csv.startsWith('\uFEFFsep=,\r\n'), isTrue);
      expect(csv, contains('Opening balance,100000'));
      expect(csv, contains('Closing balance,337655'));
      expect(csv, contains('Prepared for,Amina'));
      expect(utf8.encode(csv).take(3), [0xEF, 0xBB, 0xBF]);
    });

    test('decimal currencies write plain decimals', () {
      final usd = buildStatement(
        accounts: [acct('a', 1050, currency: 'USD')],
        transactions: const [],
        budgets: const [],
        currency: 'USD',
        range: ReportRange(from: DateTime(2026, 5), toExclusive: DateTime(2026, 6)),
        generatedAt: DateTime(2026, 12, 17),
      );
      expect(buildStatementCsv(usd, labels, 'en', excel: true), contains('Opening balance,10.50'));
    });
  });

  group('PDF', () {
    ByteData font(String name) => ByteData.sublistView(Uint8List.fromList(File('assets/fonts/$name').readAsBytesSync()));

    test('builds a valid PDF, including empty and multi-page statements', () async {
      final labels = StatementLabels.english();
      final many = [
        for (var i = 0; i < 120; i++)
          tx('t$i', i.isEven ? TxType.expense : TxType.income, 1000 + i, DateTime(2026, 5, 1 + i % 28, 8), category: i.isEven ? 'food' : 'salary', title: 'Item $i \u2192 test'),
      ];
      for (final list in [const <MoneyTransaction>[], many]) {
        final s = buildStatement(
          accounts: [acct('a', 1000), acct('b', 0)],
          transactions: [...list, tx('tr', TxType.transfer, 10, DateTime(2026, 5, 2), to: 'b')],
          budgets: const [Budget(currency: 'TZS', category: allSpending, amountMinor: 500000)],
          currency: 'TZS',
          range: ReportRange(from: DateTime(2026, 5), toExclusive: DateTime(2026, 6)),
          generatedAt: DateTime(2026, 12, 17, 10, 30),
          accountId: 'a',
          userName: 'Amina',
        );
        final bytes = await buildStatementPdf(
          statement: s,
          labels: labels,
          lang: 'en',
          regularFont: font('Inter-Regular.ttf'),
          boldFont: font('Inter-Bold.ttf'),
        );
        expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
        expect(bytes.length, greaterThan(2000));
      }
    });
  });
}
