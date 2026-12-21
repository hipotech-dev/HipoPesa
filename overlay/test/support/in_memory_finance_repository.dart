import 'dart:async';

import 'package:hipopesa/features/finance/data/finance_repository.dart';
import 'package:hipopesa/features/finance/domain/finance_models.dart';

class InMemoryFinanceRepository implements FinanceRepository {
  InMemoryFinanceRepository({List<Account> accounts = const [], List<MoneyTransaction> transactions = const []})
      : _accounts = [...accounts],
        _transactions = [...transactions];

  final List<Account> _accounts;
  final List<MoneyTransaction> _transactions;
  final _accountsController = StreamController<List<Account>>.broadcast();
  final _transactionsController = StreamController<List<MoneyTransaction>>.broadcast();
  int _counter = 0;
  bool failSaves = false;

  List<Account> get accountsSnapshot => List.unmodifiable(_accounts);
  List<MoneyTransaction> get transactionsSnapshot => List.unmodifiable(_transactions);

  @override
  String newId() => 'id${++_counter}';

  @override
  Stream<List<Account>> watchAccounts(String uid) async* {
    yield List.of(_accounts);
    yield* _accountsController.stream;
  }

  @override
  Stream<List<MoneyTransaction>> watchTransactions(String uid) async* {
    yield List.of(_transactions);
    yield* _transactionsController.stream;
  }

  @override
  Future<void> saveAccount(String uid, Account account) async {
    if (failSaves) throw const FinanceUnavailableException();
    final i = _accounts.indexWhere((a) => a.id == account.id);
    if (i >= 0) {
      _accounts[i] = account;
    } else {
      _accounts.add(account);
    }
    _accountsController.add(List.of(_accounts));
  }

  @override
  Future<void> deleteAccount(String uid, String id) async {
    _accounts.removeWhere((a) => a.id == id);
    _accountsController.add(List.of(_accounts));
  }

  @override
  Future<void> saveTransaction(String uid, MoneyTransaction transaction) async {
    if (failSaves) throw const FinanceUnavailableException();
    final i = _transactions.indexWhere((t) => t.id == transaction.id);
    if (i >= 0) {
      _transactions[i] = transaction;
    } else {
      _transactions.add(transaction);
    }
    _transactionsController.add(List.of(_transactions));
  }

  @override
  Future<void> saveTransactions(String uid, List<MoneyTransaction> transactions) async {
    for (final t in transactions) {
      await saveTransaction(uid, t);
    }
  }

  @override
  Future<void> deleteTransaction(String uid, String id) async {
    _transactions.removeWhere((t) => t.id == id);
    _transactionsController.add(List.of(_transactions));
  }
}
