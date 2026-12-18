import '../finance/domain/finance_models.dart';
import 'budget_data.dart';
import 'budget_period.dart';

/// One overall figure for the dashboard, for a single currency.
///
/// Only MONTHLY budgets are used: the dashboard card is the monthly budget, and
/// daily, weekly or custom budgets have their own windows on the Budgets page.
///
/// - If an "all spending" budget exists it IS the overall limit: category budgets
///   are slices of that same spending, so adding them would count it twice.
/// - Otherwise the category limits are added together and compared with the
///   spending in those categories only (one budget per category, so no overlap).
/// - Percentages are derived from the totals, never averaged.
class BudgetSummary {
  const BudgetSummary({required this.currency, required this.totalMinor, required this.spentMinor});

  final String currency;
  final int totalMinor;
  final int spentMinor;

  int get remainingMinor => totalMinor - spentMinor;
  bool get isOver => spentMinor > totalMinor;

  /// 0..1 for drawing the bar.
  double get fraction => totalMinor <= 0 ? 0 : (spentMinor / totalMinor).clamp(0.0, 1.0);

  /// Whole percent used; can exceed 100 when over budget.
  int get percent => totalMinor <= 0 ? 0 : (spentMinor / totalMinor * 100).floor();
}

/// Null when there is no budget in [currency].
BudgetSummary? summarizeBudgets(
  Iterable<Budget> budgets,
  Iterable<MoneyTransaction> transactions,
  DateTime month,
  String currency,
) {
  final mine = [
    for (final b in budgets)
      if (b.currency == currency && b.period == BudgetPeriod.monthly && b.amountMinor > 0) b,
  ];
  if (mine.isEmpty) return null;

  final overall = mine.where((b) => b.category == allSpending).firstOrNull;
  if (overall != null) {
    return BudgetSummary(
      currency: currency,
      totalMinor: overall.amountMinor,
      spentMinor: budgetSpent(overall, transactions, month),
    );
  }

  var total = 0;
  var spent = 0;
  for (final b in mine) {
    total += b.amountMinor;
    spent += budgetSpent(b, transactions, month);
  }
  return BudgetSummary(currency: currency, totalMinor: total, spentMinor: spent);
}
