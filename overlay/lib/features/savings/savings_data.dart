import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/firebase/firebase_bootstrap.dart';
import '../finance/application/finance_providers.dart';
import 'savings_allocation.dart';
import 'savings_goal.dart';

CollectionReference<Map<String, dynamic>> goalCollection(String uid) =>
    FirebaseFirestore.instance.collection('users').doc(uid).collection('goals');

CollectionReference<Map<String, dynamic>> contributionCollection(String uid) =>
    FirebaseFirestore.instance.collection('users').doc(uid).collection('goalContributions');

CollectionReference<Map<String, dynamic>> allocationCollection(String uid) =>
    FirebaseFirestore.instance.collection('users').doc(uid).collection('goalAllocations');

DateTime? _time(Object? value) => value is Timestamp ? value.toDate() : null;

final goalsProvider = StreamProvider<List<SavingsGoal>>((ref) {
  final uid = ref.watch(currentUidProvider);
  if (uid == null || !ref.watch(firebaseReadyProvider)) return Stream.value(const <SavingsGoal>[]);
  return goalCollection(uid).snapshots().map((snapshot) {
    final goals = [
      for (final doc in snapshot.docs)
        ?SavingsGoal.tryParse(doc.id, doc.data(), _time(doc.data()['createdAt'])),
    ];
    goals.sort((a, b) => a.createdAt.compareTo(b.createdAt));
    return goals;
  });
});

final goalContributionsProvider = StreamProvider<List<GoalContribution>>((ref) {
  final uid = ref.watch(currentUidProvider);
  if (uid == null || !ref.watch(firebaseReadyProvider)) return Stream.value(const <GoalContribution>[]);
  return contributionCollection(uid).snapshots().map((snapshot) {
    final entries = [
      for (final doc in snapshot.docs)
        ?GoalContribution.tryParse(doc.id, doc.data(), _time(doc.data()['date'])),
    ];
    entries.sort((a, b) => b.date.compareTo(a.date));
    return entries;
  });
});

AllocationEntry? _parseAllocation(String id, Map<String, dynamic> m) {
  final type = AllocationEntryType.values.where((t) => t.name == m['type']).firstOrNull;
  final amount = m['amountMinor'];
  final date = _time(m['date']);
  final goalId = m['goalId'];
  final accountId = m['accountId'];
  final currency = m['currency'];
  if (type == null || amount is! int || amount <= 0 || date == null) return null;
  if (goalId is! String || accountId is! String || currency is! String) return null;
  return AllocationEntry(
    id: id,
    goalId: goalId,
    accountId: accountId,
    currency: currency,
    type: type,
    amountMinor: amount,
    date: date,
  );
}

final goalAllocationsProvider = StreamProvider<List<AllocationEntry>>((ref) {
  final uid = ref.watch(currentUidProvider);
  if (uid == null || !ref.watch(firebaseReadyProvider)) return Stream.value(const <AllocationEntry>[]);
  return allocationCollection(uid).snapshots().map((snapshot) {
    final entries = [
      for (final doc in snapshot.docs) ?_parseAllocation(doc.id, doc.data()),
    ];
    entries.sort((a, b) => b.date.compareTo(a.date));
    return entries;
  });
});

/// Writes for savings goals. Thin on purpose: every figure shown is calculated
/// from what these methods store, nothing is cached.
class SavingsWriter {
  const SavingsWriter(this.uid);
  final String uid;

  String newId() => goalCollection(uid).doc().id;

  Future<void> saveGoal(SavingsGoal goal) => goalCollection(uid).doc(goal.id).set({
        ...goal.toMap(),
        'createdAt': Timestamp.fromDate(goal.createdAt),
      });

  /// Deletes the goal and its manual deposits and withdrawals together.
  Future<void> deleteGoal(String goalId) async {
    final entries = await contributionCollection(uid).where('goalId', isEqualTo: goalId).get();
    final batch = FirebaseFirestore.instance.batch();
    for (final doc in entries.docs) {
      batch.delete(doc.reference);
    }
    // Only released (net zero) allocation history can be here: the screen refuses to delete otherwise.
    final allocations = await allocationCollection(uid).where('goalId', isEqualTo: goalId).get();
    for (final doc in allocations.docs) {
      batch.delete(doc.reference);
    }
    batch.delete(goalCollection(uid).doc(goalId));
    await batch.commit();
  }

  /// Sets money aside (or releases it). Nothing moves between accounts and no balance changes.
  /// Entries are never edited; a mistake is undone with an opposite entry.
  Future<void> addAllocation({
    required String goalId,
    required String accountId,
    required String currency,
    required AllocationEntryType type,
    required int amountMinor,
    required DateTime date,
  }) {
    return allocationCollection(uid).doc().set({
      'goalId': goalId,
      'accountId': accountId,
      'currency': currency,
      'type': type.name,
      'amountMinor': amountMinor,
      'date': Timestamp.fromDate(date),
      'createdAt': Timestamp.now(),
    });
  }

  Future<void> addContribution({
    required String goalId,
    required GoalEntryType type,
    required int amountMinor,
    required DateTime date,
  }) {
    final now = Timestamp.now();
    return contributionCollection(uid).doc().set({
      'goalId': goalId,
      'type': type.name,
      'amountMinor': amountMinor,
      'date': Timestamp.fromDate(date),
      'createdAt': now,
    });
  }

  Future<void> deleteContribution(String id) => contributionCollection(uid).doc(id).delete();
}
