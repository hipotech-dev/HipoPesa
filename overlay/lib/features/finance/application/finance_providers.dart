import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/application/auth_controller.dart';
import '../data/finance_repository.dart';
import '../domain/finance_calculator.dart';
import '../domain/finance_models.dart';

final currentUidProvider = Provider<String?>(
  (ref) => ref.watch(authControllerProvider.select((s) => s.user?.uid)),
);

final accountsProvider = StreamProvider<List<Account>>((ref) {
  final uid = ref.watch(currentUidProvider);
  if (uid == null) return Stream.value(const <Account>[]);
  return ref.watch(financeRepositoryProvider).watchAccounts(uid);
});

final transactionsProvider = StreamProvider<List<MoneyTransaction>>((ref) {
  final uid = ref.watch(currentUidProvider);
  if (uid == null) return Stream.value(const <MoneyTransaction>[]);
  return ref.watch(financeRepositoryProvider).watchTransactions(uid);
});

class FinanceData {
  FinanceData(this.accounts, this.transactions) : balances = computeBalances(accounts, transactions);

  final List<Account> accounts;
  final List<MoneyTransaction> transactions;
  final Map<String, int> balances;

  Account? accountById(String? id) {
    if (id == null) return null;
    for (final a in accounts) {
      if (a.id == id) return a;
    }
    return null;
  }

  bool accountHasTransactions(String id) =>
      transactions.any((t) => t.accountId == id || t.toAccountId == id);
}

/// Accounts and transactions together. Only has data once BOTH have loaded, so
/// balances are never shown from half-loaded data.
final financeProvider = Provider<AsyncValue<FinanceData>>((ref) {
  final accounts = ref.watch(accountsProvider);
  final transactions = ref.watch(transactionsProvider);
  final a = accounts.value;
  final t = transactions.value;
  if (a != null && t != null) return AsyncValue.data(FinanceData(a, t));
  final error = accounts.error ?? transactions.error;
  if (error != null) {
    return AsyncValue.error(error, accounts.stackTrace ?? transactions.stackTrace ?? StackTrace.current);
  }
  return const AsyncValue.loading();
});
