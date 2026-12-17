import 'package:cloud_firestore/cloud_firestore.dart';

import '../domain/finance_models.dart';
import 'finance_repository.dart';

DateTime _dateOf(Object? value) => value is Timestamp ? value.toDate() : DateTime.fromMillisecondsSinceEpoch(0);

Map<String, dynamic> accountToMap(Account a, DateTime now) => {
      'name': a.name,
      'type': a.type.name,
      'currency': a.currency,
      'openingBalanceMinor': a.openingBalanceMinor,
      'createdAt': Timestamp.fromDate(a.createdAt),
      'updatedAt': Timestamp.fromDate(now),
      if (a.description != null && a.description!.isNotEmpty) 'description': a.description,
    };

Account accountFromMap(String id, Map<String, dynamic> m) => Account(
      id: id,
      name: (m['name'] as String?) ?? '',
      type: enumFromName(AccountType.values, m['type'] as String?, AccountType.other),
      currency: (m['currency'] as String?) ?? 'TZS',
      openingBalanceMinor: (m['openingBalanceMinor'] as num?)?.toInt() ?? 0,
      createdAt: _dateOf(m['createdAt']),
      description: m['description'] as String?,
    );

Map<String, dynamic> transactionToMap(MoneyTransaction t) => {
      'type': t.type.name,
      'title': t.title,
      'amountMinor': t.amountMinor,
      'currency': t.currency,
      'accountId': t.accountId,
      'paymentMethod': t.paymentMethod.name,
      'occurredAt': Timestamp.fromDate(t.occurredAt),
      'createdAt': Timestamp.fromDate(t.createdAt),
      'updatedAt': Timestamp.fromDate(t.updatedAt),
      if (t.toAccountId != null) 'toAccountId': t.toAccountId,
      if (t.categoryId != null) 'categoryId': t.categoryId,
      if (t.description != null && t.description!.isNotEmpty) 'description': t.description,
    };

MoneyTransaction transactionFromMap(String id, Map<String, dynamic> m) => MoneyTransaction(
      id: id,
      type: enumFromName(TxType.values, m['type'] as String?, TxType.expense),
      title: (m['title'] as String?) ?? '',
      amountMinor: (m['amountMinor'] as num?)?.toInt() ?? 0,
      currency: (m['currency'] as String?) ?? 'TZS',
      accountId: (m['accountId'] as String?) ?? '',
      toAccountId: m['toAccountId'] as String?,
      categoryId: m['categoryId'] as String?,
      description: m['description'] as String?,
      paymentMethod: enumFromName(PaymentMethod.values, m['paymentMethod'] as String?, PaymentMethod.other),
      occurredAt: _dateOf(m['occurredAt']),
      createdAt: _dateOf(m['createdAt']),
      updatedAt: _dateOf(m['updatedAt']),
    );

class FirestoreFinanceRepository implements FinanceRepository {
  FirestoreFinanceRepository(this._db);
  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> _col(String uid, String name) =>
      _db.collection('users').doc(uid).collection(name);

  @override
  String newId() => _db.collection('users').doc().id;

  @override
  Stream<List<Account>> watchAccounts(String uid) => _col(uid, 'accounts')
      .orderBy('createdAt')
      .snapshots()
      .map((s) => [for (final d in s.docs) accountFromMap(d.id, d.data())]);

  @override
  Stream<List<MoneyTransaction>> watchTransactions(String uid) => _col(uid, 'transactions')
      .orderBy('occurredAt', descending: true)
      .snapshots()
      .map((s) => [for (final d in s.docs) transactionFromMap(d.id, d.data())]);

  @override
  Future<void> saveAccount(String uid, Account account) =>
      _col(uid, 'accounts').doc(account.id).set(accountToMap(account, DateTime.now()));

  @override
  Future<void> deleteAccount(String uid, String id) => _col(uid, 'accounts').doc(id).delete();

  @override
  Future<void> saveTransaction(String uid, MoneyTransaction transaction) =>
      _col(uid, 'transactions').doc(transaction.id).set(transactionToMap(transaction));

  @override
  Future<void> deleteTransaction(String uid, String id) => _col(uid, 'transactions').doc(id).delete();
}
