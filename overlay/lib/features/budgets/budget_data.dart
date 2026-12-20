import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/firebase/firebase_bootstrap.dart';
import '../finance/application/finance_providers.dart';
import '../finance/domain/finance_models.dart';
import '../finance/domain/ledger_policy.dart';
import '../reports/domain/report_period.dart' show ReportRange, dateOnly, isoDate;
import 'budget_period.dart';

/// Category key for a budget that covers all spending.
const allSpending = 'all';

/// A spending limit for one currency, one category (or all spending) and one
/// period. Daily, weekly and monthly budgets repeat; a custom budget covers
/// [startDate]..[endDate] (both days included).
class Budget {
  const Budget({
    required this.currency,
    required this.category,
    required this.amountMinor,
    this.period = BudgetPeriod.monthly,
    this.startDate,
    this.endDate,
  });

  final String currency;
  final String category;
  final int amountMinor;
  final BudgetPeriod period;

  /// Date-only (local midnight). Only used when [period] is custom.
  final DateTime? startDate;
  final DateTime? endDate;

  /// Document id. One budget per currency + category + period, so saving again
  /// edits it instead of duplicating it. Monthly keeps the original
  /// `<currency>_<category>` id, so budgets saved before periods existed still work.
  /// The Firestore rules check the same formula.
  String get id => switch (period) {
        BudgetPeriod.monthly => '${currency}_$category',
        BudgetPeriod.daily || BudgetPeriod.weekly => '${currency}_${category}_${period.name}',
        BudgetPeriod.custom =>
          '${currency}_${category}_custom_${isoDate(startDate ?? DateTime(1970))}_${isoDate(endDate ?? DateTime(1970))}',
      };

  /// Days this budget covers when viewed at [reference].
  ReportRange windowAt(DateTime reference) => windowFor(period, reference, start: startDate, end: endDate);

  Map<String, Object?> toMap() => {
        'currency': currency,
        'category': category,
        'amountMinor': amountMinor,
        'period': period.name,
        if (period == BudgetPeriod.custom) 'startDate': isoDate(dateOnly(startDate ?? DateTime(1970))),
        if (period == BudgetPeriod.custom) 'endDate': isoDate(dateOnly(endDate ?? DateTime(1970))),
      };

  /// Null when the stored document is malformed, so one bad record cannot hide the rest.
  static Budget? tryParse(Map<String, dynamic> data) {
    final currency = data['currency'];
    final category = data['category'];
    final amount = data['amountMinor'];
    if (currency is! String || category is! String || amount is! int || amount <= 0) return null;
    final rawPeriod = data['period'];
    final period = enumFromName(BudgetPeriod.values, rawPeriod is String ? rawPeriod : null, BudgetPeriod.monthly);
    DateTime? start;
    DateTime? end;
    if (period == BudgetPeriod.custom) {
      final s = data['startDate'];
      final e = data['endDate'];
      start = s is String ? DateTime.tryParse(s) : null;
      end = e is String ? DateTime.tryParse(e) : null;
      if (start == null || end == null) return null;
    }
    return Budget(
      currency: currency,
      category: category,
      amountMinor: amount,
      period: period,
      startDate: start,
      endDate: end,
    );
  }
}

/// Spending counted against [budget] in the budget's window when viewed at [reference] (device time).
/// Uses the one shared definition of spending ([spendingEntries]): standard expenses minus refunds.
/// Income, transfers and adjustments never count.
int budgetSpent(Budget budget, Iterable<MoneyTransaction> transactions, DateTime reference) {
  final window = budget.windowAt(reference);
  var total = 0;
  for (final e in spendingEntries(transactions)) {
    if (e.currency == budget.currency &&
        window.contains(e.occurredAt) &&
        (budget.category == allSpending || e.categoryId == budget.category)) {
      total += e.amountMinor;
    }
  }
  return total;
}

CollectionReference<Map<String, dynamic>> budgetCollection(String uid) =>
    FirebaseFirestore.instance.collection('users').doc(uid).collection('budgets');

final budgetsProvider = StreamProvider<List<Budget>>((ref) {
  final uid = ref.watch(currentUidProvider);
  if (uid == null || !ref.watch(firebaseReadyProvider)) return Stream.value(const <Budget>[]);
  return budgetCollection(uid).snapshots().map((snapshot) => [
        for (final doc in snapshot.docs)
          ?Budget.tryParse(doc.data()),
      ]);
});
