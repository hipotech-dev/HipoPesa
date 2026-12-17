import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/firebase/firebase_bootstrap.dart';
import '../finance/application/finance_providers.dart';
import '../finance/domain/finance_models.dart';

/// Category key for a budget that covers all spending.
const allSpending = 'all';

/// A monthly spending limit. One per currency and category.
class Budget {
  const Budget({required this.currency, required this.category, required this.amountMinor});
  final String currency;
  final String category;
  final int amountMinor;

  String get id => '${currency}_$category';
}

/// Expenses counted against [budget] in the calendar month of [month] (device time).
int budgetSpent(Budget budget, Iterable<MoneyTransaction> transactions, DateTime month) {
  var total = 0;
  for (final t in transactions) {
    final date = t.occurredAt.toLocal();
    if (t.type == TxType.expense &&
        t.currency == budget.currency &&
        date.year == month.year &&
        date.month == month.month &&
        (budget.category == allSpending || t.categoryId == budget.category)) {
      total += t.amountMinor;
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
          Budget(
            currency: doc.data()['currency'] as String,
            category: doc.data()['category'] as String,
            amountMinor: doc.data()['amountMinor'] as int,
          ),
      ]);
});
