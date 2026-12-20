import '../../budgets/budget_data.dart';
import '../../finance/domain/default_categories.dart';
import '../../finance/domain/finance_calculator.dart';
import '../../finance/domain/finance_models.dart';
import 'report_period.dart';
import 'statement_labels.dart';

/// A statement is built only from persisted accounts, transactions and budgets.
/// All amounts are integer minor units. Nothing here uses floating point.
///
/// Rules:
/// - Scope = the accounts in [currency] (or the single chosen account).
/// - Opening = scope opening balances + every transaction before the range.
/// - Income and expenses only count when their account is in scope.
/// - A transfer moves money only for the side(s) that are in scope. With all
///   accounts selected both sides are in scope, so a transfer nets to zero and is
///   never income or an expense. With one account selected it is shown as a
///   transfer in or out, separate from income and expenses.
/// - Closing = opening + income - expenses + net transfers. Net cash flow is
///   income - expenses only.
class StatementRow {
  const StatementRow({
    required this.tx,
    required this.incomeMinor,
    required this.expenseMinor,
    required this.transferMinor,
    required this.balanceMinor,
    required this.accountName,
    this.toAccountName,
  });

  final MoneyTransaction tx;
  final int incomeMinor;
  final int expenseMinor;

  /// Signed effect of a transfer on the statement's scope (0 for income/expense).
  final int transferMinor;

  /// Running balance after this row.
  final int balanceMinor;
  final String accountName;
  final String? toAccountName;
}

class CategoryTotal {
  const CategoryTotal({required this.categoryId, required this.totalMinor, required this.tenthsOfPercent});
  final String categoryId;
  final int totalMinor;

  /// Share of the section total in tenths of a percent (253 = 25.3%).
  final int tenthsOfPercent;
}

class DailyTotal {
  const DailyTotal({required this.date, required this.incomeMinor, required this.expenseMinor});
  final DateTime date;
  final int incomeMinor;
  final int expenseMinor;
  int get netMinor => incomeMinor - expenseMinor;
}

class BudgetLine {
  const BudgetLine({required this.category, required this.limitMinor, required this.spentMinor});
  final String category;
  final int limitMinor;
  final int spentMinor;
  int get remainingMinor => limitMinor - spentMinor;
}

class SavingsLine {
  const SavingsLine({required this.name, required this.openingMinor, required this.closingMinor});
  final String name;
  final int openingMinor;
  final int closingMinor;
}

class Statement {
  const Statement({
    required this.userName,
    required this.currency,
    required this.range,
    required this.accountName,
    required this.generatedAt,
    required this.openingMinor,
    required this.incomeMinor,
    required this.expenseMinor,
    required this.transferNetMinor,
    required this.closingMinor,
    required this.rows,
    required this.expenseByCategory,
    required this.incomeByCategory,
    required this.daily,
    required this.budgets,
    required this.savings,
  });

  final String? userName;
  final String currency;
  final ReportRange range;

  /// Null means all accounts in [currency].
  final String? accountName;
  final DateTime generatedAt;
  final int openingMinor;
  final int incomeMinor;
  final int expenseMinor;
  final int transferNetMinor;
  final int closingMinor;
  final List<StatementRow> rows;
  final List<CategoryTotal> expenseByCategory;
  final List<CategoryTotal> incomeByCategory;
  final List<DailyTotal> daily;

  /// Empty unless the range is inside one month and all accounts are selected.
  final List<BudgetLine> budgets;
  final List<SavingsLine> savings;

  int get netMinor => incomeMinor - expenseMinor;
  bool get hasTransferEffect => rows.any((r) => r.transferMinor != 0);
  bool get isEmpty => rows.isEmpty;
}

/// Share of [part] in [total] in tenths of a percent, using integer maths that
/// stays exact on the web (no multiplication by 1000).
int tenthsOfPercent(int part, int total) {
  if (total <= 0 || part <= 0) return 0;
  final whole = part * 100 ~/ total;
  final remainder = part * 100 % total;
  return whole * 10 + remainder * 10 ~/ total;
}

String formatTenths(int tenths) => '${tenths ~/ 10}.${tenths % 10}%';

Statement buildStatement({
  required Iterable<Account> accounts,
  required Iterable<MoneyTransaction> transactions,
  required Iterable<Budget> budgets,
  required String currency,
  required ReportRange range,
  required DateTime generatedAt,
  String? accountId,
  String? userName,
}) {
  final scopeAccounts = [
    for (final a in accounts)
      if (a.currency == currency && (accountId == null || a.id == accountId)) a,
  ];
  final scope = {for (final a in scopeAccounts) a.id};
  final names = {for (final a in accounts) a.id: a.name};

  bool relevant(MoneyTransaction t) =>
      scope.contains(t.accountId) || (t.toAccountId != null && scope.contains(t.toAccountId));

  int delta(MoneyTransaction t) => switch (t.type) {
        TxType.income => scope.contains(t.accountId) ? t.amountMinor : 0,
        TxType.expense => scope.contains(t.accountId) ? -t.amountMinor : 0,
        TxType.transfer => (scope.contains(t.toAccountId) ? t.amountMinor : 0) -
            (scope.contains(t.accountId) ? t.amountMinor : 0),
      };

  final inScope = [for (final t in transactions) if (relevant(t)) t];
  final before = [for (final t in inScope) if (t.occurredAt.isBefore(range.from)) t];
  final during = [for (final t in inScope) if (range.contains(t.occurredAt)) t]
    ..sort((a, b) {
      final c = a.occurredAt.compareTo(b.occurredAt);
      if (c != 0) return c;
      final d = a.createdAt.compareTo(b.createdAt);
      return d != 0 ? d : a.id.compareTo(b.id);
    });

  final openingBalances = computeBalances(scopeAccounts, before);
  final opening = openingBalances.values.fold<int>(0, (sum, v) => sum + v);

  var running = opening;
  var income = 0;
  var expense = 0;
  var transferNet = 0;
  final rows = <StatementRow>[];
  final expenseTotals = <String, int>{};
  final incomeTotals = <String, int>{};
  final dailyIncome = <DateTime, int>{};
  final dailyExpense = <DateTime, int>{};
  final refundedCategory = <String, String>{
    for (final t in transactions)
      if (t.type == TxType.expense) t.id: t.categoryId ?? 'other_expense',
  };

  for (final t in during) {
    final d = delta(t);
    running += d;
    var rowIncome = 0;
    var rowExpense = 0;
    var rowTransfer = 0;
    final day = dateOnly(t.occurredAt.toLocal());
    switch (t.type) {
      case TxType.income when t.kind == TxKind.refund:
        // A refund is not income: it is shown as negative spending in the category of the expense
        // it gives money back for, so spending and the closing balance both stay correct.
        rowExpense = -t.amountMinor;
        expense += rowExpense;
        final key = refundedCategory[t.refundOfId] ?? 'other_expense';
        expenseTotals[key] = (expenseTotals[key] ?? 0) + rowExpense;
        dailyExpense[day] = (dailyExpense[day] ?? 0) + rowExpense;
      case TxType.income:
        rowIncome = t.amountMinor;
        income += rowIncome;
        final key = t.categoryId ?? 'other_income';
        incomeTotals[key] = (incomeTotals[key] ?? 0) + rowIncome;
        dailyIncome[day] = (dailyIncome[day] ?? 0) + rowIncome;
      case TxType.expense:
        rowExpense = t.amountMinor;
        expense += rowExpense;
        final key = t.categoryId ?? 'other_expense';
        expenseTotals[key] = (expenseTotals[key] ?? 0) + rowExpense;
        dailyExpense[day] = (dailyExpense[day] ?? 0) + rowExpense;
      case TxType.transfer:
        rowTransfer = d;
        transferNet += d;
    }
    rows.add(StatementRow(
      tx: t,
      incomeMinor: rowIncome,
      expenseMinor: rowExpense,
      transferMinor: rowTransfer,
      balanceMinor: running,
      accountName: names[t.accountId] ?? '',
      toAccountName: t.toAccountId == null ? null : names[t.toAccountId],
    ));
  }

  final closing = opening + income - expense + transferNet;

  List<CategoryTotal> ranked(Map<String, int> totals, int sum) {
    final entries = totals.entries.toList()
      ..sort((a, b) {
        final c = b.value.compareTo(a.value);
        return c != 0 ? c : a.key.compareTo(b.key);
      });
    return [
      for (final e in entries)
        CategoryTotal(categoryId: e.key, totalMinor: e.value, tenthsOfPercent: tenthsOfPercent(e.value, sum)),
    ];
  }

  final days = {...dailyIncome.keys, ...dailyExpense.keys}.toList()..sort();

  final budgetLines = <BudgetLine>[];
  if (accountId == null && range.withinOneMonth) {
    for (final b in budgets) {
      if (b.currency != currency) continue;
      final spent = b.category == allSpending ? expense : (expenseTotals[b.category] ?? 0);
      budgetLines.add(BudgetLine(category: b.category, limitMinor: b.amountMinor, spentMinor: spent));
    }
  }

  final savingsAccounts = [for (final a in scopeAccounts) if (a.type == AccountType.savings) a];
  final savingsAtEnd = computeBalances(savingsAccounts, [for (final t in inScope) if (t.occurredAt.isBefore(range.toExclusive)) t]);
  final savingsAtStart = computeBalances(savingsAccounts, before);
  final savingsLines = [
    for (final a in savingsAccounts)
      SavingsLine(name: a.name, openingMinor: savingsAtStart[a.id] ?? 0, closingMinor: savingsAtEnd[a.id] ?? 0),
  ];

  return Statement(
    userName: userName,
    currency: currency,
    range: range,
    accountName: accountId == null ? null : names[accountId],
    generatedAt: generatedAt,
    openingMinor: opening,
    incomeMinor: income,
    expenseMinor: expense,
    transferNetMinor: transferNet,
    closingMinor: closing,
    rows: rows,
    expenseByCategory: ranked(expenseTotals, expense),
    incomeByCategory: ranked(incomeTotals, income),
    daily: [
      for (final d in days)
        DailyTotal(date: d, incomeMinor: dailyIncome[d] ?? 0, expenseMinor: dailyExpense[d] ?? 0),
    ],
    budgets: budgetLines,
    savings: savingsLines,
  );
}

String statementCategoryName(String? id, String lang, StatementLabels labels) {
  if (id == allSpending) return labels.budgetAll;
  return categoryById(id)?.nameFor(lang) ?? '';
}

/// Row text: the title if there is one, otherwise the category, then the note.
String statementRowTitle(StatementRow row, String lang, StatementLabels labels) {
  final t = row.tx;
  if (t.type == TxType.transfer) {
    final route = '${row.accountName} > ${row.toAccountName ?? ''}';
    return t.title.isNotEmpty ? '${t.title} ($route)' : route;
  }
  final base = t.title.isNotEmpty ? t.title : statementCategoryName(t.categoryId, lang, labels);
  final note = (t.description ?? '').trim();
  return note.isEmpty ? base : '$base - $note';
}

String statementFileName(Statement s, String extension) =>
    'hipopesa-statement-${isoDate(s.range.from)}_${isoDate(s.range.lastDay)}-${s.currency}.$extension';
