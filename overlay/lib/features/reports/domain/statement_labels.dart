import '../../finance/domain/finance_models.dart';

/// Every piece of text a statement shows, already translated. Keeping this a
/// plain class means the CSV and PDF builders stay pure and testable.
class StatementLabels {
  const StatementLabels({
    required this.title,
    required this.period,
    required this.currency,
    required this.account,
    required this.allAccounts,
    required this.preparedFor,
    required this.generatedOn,
    required this.summary,
    required this.opening,
    required this.totalIncome,
    required this.totalExpenses,
    required this.netCashFlow,
    required this.transfersNet,
    required this.closing,
    required this.transactions,
    required this.date,
    required this.time,
    required this.description,
    required this.category,
    required this.type,
    required this.income,
    required this.expense,
    required this.transfer,
    required this.balance,
    required this.totals,
    required this.spendingByCategory,
    required this.incomeBreakdown,
    required this.dailyTotals,
    required this.budgetPerformance,
    required this.budgetLimit,
    required this.budgetSpent,
    required this.budgetRemaining,
    required this.budgetAll,
    required this.savingsSummary,
    required this.noTransactions,
    required this.disclaimer,
    required this.pageOf,
  });

  /// English labels, used by tests and as a safe fallback.
  factory StatementLabels.english() => StatementLabels(
        title: 'Account statement',
        period: 'Period',
        currency: 'Currency',
        account: 'Account',
        allAccounts: 'All accounts',
        preparedFor: 'Prepared for',
        generatedOn: 'Generated on',
        summary: 'Summary',
        opening: 'Opening balance',
        totalIncome: 'Total income',
        totalExpenses: 'Total expenses',
        netCashFlow: 'Net cash flow',
        transfersNet: 'Net transfers',
        closing: 'Closing balance',
        transactions: 'Transactions',
        date: 'Date',
        time: 'Time',
        description: 'Description',
        category: 'Category',
        type: 'Type',
        income: 'Income',
        expense: 'Expense',
        transfer: 'Transfer',
        balance: 'Balance',
        totals: 'Totals',
        spendingByCategory: 'Spending by category',
        incomeBreakdown: 'Income breakdown',
        dailyTotals: 'Daily totals',
        budgetPerformance: 'Budget performance',
        budgetLimit: 'Monthly limit',
        budgetSpent: 'Spent in period',
        budgetRemaining: 'Remaining',
        budgetAll: 'All spending',
        savingsSummary: 'Savings accounts',
        noTransactions: 'No transactions in this period.',
        disclaimer: 'Balances are calculated from the transactions recorded in HipoPesa. '
            'They are not confirmed by any bank or mobile money provider.',
        pageOf: (page, pages) => 'Page $page of $pages',
      );

  final String title;
  final String period;
  final String currency;
  final String account;
  final String allAccounts;
  final String preparedFor;
  final String generatedOn;
  final String summary;
  final String opening;
  final String totalIncome;
  final String totalExpenses;
  final String netCashFlow;
  final String transfersNet;
  final String closing;
  final String transactions;
  final String date;
  final String time;
  final String description;
  final String category;
  final String type;
  final String income;
  final String expense;
  final String transfer;
  final String balance;
  final String totals;
  final String spendingByCategory;
  final String incomeBreakdown;
  final String dailyTotals;
  final String budgetPerformance;
  final String budgetLimit;
  final String budgetSpent;
  final String budgetRemaining;
  final String budgetAll;
  final String savingsSummary;
  final String noTransactions;
  final String disclaimer;
  final String Function(int page, int pages) pageOf;

  String typeLabel(TxType t) => switch (t) {
        TxType.income => income,
        TxType.expense => expense,
        TxType.transfer => transfer,
      };
}
