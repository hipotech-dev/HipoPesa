import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/firebase/firebase_bootstrap.dart';
import '../domain/finance_models.dart';
import 'firestore_finance_repository.dart';

abstract class FinanceRepository {
  /// A fresh id generated locally. Creating the id once per form makes retries
  /// overwrite the same record instead of creating duplicates.
  String newId();
  Stream<List<Account>> watchAccounts(String uid);
  Stream<List<MoneyTransaction>> watchTransactions(String uid);
  Future<void> saveAccount(String uid, Account account);
  Future<void> deleteAccount(String uid, String id);
  Future<void> saveTransaction(String uid, MoneyTransaction transaction);
  Future<void> saveTransactions(String uid, List<MoneyTransaction> transactions);
  Future<void> deleteTransaction(String uid, String id);
}

class FinanceUnavailableException implements Exception {
  const FinanceUnavailableException();
}

/// Used when Firebase is not configured: empty data, and saving fails clearly.
class UnavailableFinanceRepository implements FinanceRepository {
  const UnavailableFinanceRepository();

  @override
  String newId() => DateTime.now().microsecondsSinceEpoch.toString();
  @override
  Stream<List<Account>> watchAccounts(String uid) => Stream.value(const <Account>[]);
  @override
  Stream<List<MoneyTransaction>> watchTransactions(String uid) => Stream.value(const <MoneyTransaction>[]);
  @override
  Future<void> saveAccount(String uid, Account account) async => throw const FinanceUnavailableException();
  @override
  Future<void> deleteAccount(String uid, String id) async => throw const FinanceUnavailableException();
  @override
  Future<void> saveTransaction(String uid, MoneyTransaction transaction) async =>
      throw const FinanceUnavailableException();
  @override
  Future<void> saveTransactions(String uid, List<MoneyTransaction> transactions) async =>
      throw const FinanceUnavailableException();
  @override
  Future<void> deleteTransaction(String uid, String id) async => throw const FinanceUnavailableException();
}

final financeRepositoryProvider = Provider<FinanceRepository>((ref) {
  if (!ref.watch(firebaseReadyProvider)) return const UnavailableFinanceRepository();
  return FirestoreFinanceRepository(FirebaseFirestore.instance);
});
