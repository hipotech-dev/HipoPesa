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
      'description': (a.description != null && a.description!.isNotEmpty) ? a.description : FieldValue.delete(),
      // Always written, so un-archiving or switching the overdraft off really clears the stored value
      // (accounts are saved with merge, which keeps fields that are not in the map).
      'archived': a.archived,
      'allowOverdraft': a.allowOverdraft,
      'overdraftLimitMinor': a.allowOverdraft ? a.overdraftLimitMinor : FieldValue.delete(),
    };

Account accountFromMap(String id, Map<String, dynamic> m) => Account(
      id: id,
      name: (m['name'] as String?) ?? '',
      type: enumFromName(AccountType.values, m['type'] as String?, AccountType.other),
      currency: (m['currency'] as String?) ?? 'TZS',
      openingBalanceMinor: (m['openingBalanceMinor'] as num?)?.toInt() ?? 0,
      createdAt: _dateOf(m['createdAt']),
      description: m['description'] as String?,
      archived: m['archived'] == true,
      allowOverdraft: m['allowOverdraft'] == true,
      overdraftLimitMinor: (m['overdraftLimitMinor'] as num?)?.toInt() ?? 0,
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
      if (t.kind != TxKind.standard) 'kind': t.kind.name,
      if (t.refundOfId != null) 'refundOfId': t.refundOfId,
      if (t.adjustmentFromMinor != null) 'adjustmentFromMinor': t.adjustmentFromMinor,
      if (t.adjustmentToMinor != null) 'adjustmentToMinor': t.adjustmentToMinor,
      if (t.reason != null && t.reason!.isNotEmpty) 'reason': t.reason,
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
      kind: enumFromName(TxKind.values, m['kind'] as String?, TxKind.standard),
      refundOfId: m['refundOfId'] as String?,
      adjustmentFromMinor: (m['adjustmentFromMinor'] as num?)?.toInt(),
      adjustmentToMinor: (m['adjustmentToMinor'] as num?)?.toInt(),
      reason: m['reason'] as String?,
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
      // merge keeps hasActivity, which only the transaction batch below may set and nothing may clear.
      _col(uid, 'accounts').doc(account.id).set(accountToMap(account, DateTime.now()), SetOptions(merge: true));

  @override
  Future<void> deleteAccount(String uid, String id) => _col(uid, 'accounts').doc(id).delete();

  @override
  Future<void> saveTransaction(String uid, MoneyTransaction transaction) {
    // One atomic batch: the transaction and the hasActivity mark on every account it touches. The
    // security rules require the mark, and use it to refuse deleting an account that has history.
    final batch = _db.batch();
    batch.set(_col(uid, 'transactions').doc(transaction.id), transactionToMap(transaction));
    final touched = {transaction.accountId, if (transaction.toAccountId != null) transaction.toAccountId!};
    for (final id in touched) {
      batch.update(_col(uid, 'accounts').doc(id), {'hasActivity': true});
    }
    return batch.commit();
  }

  @override
  Future<void> saveTransactions(String uid, List<MoneyTransaction> transactions) {
    // One batch, so either every row is saved or none is.
    final batch = _db.batch();
    for (final t in transactions) {
      batch.set(_col(uid, 'transactions').doc(t.id), transactionToMap(t));
    }
    for (final id in {for (final t in transactions) t.accountId}) {
      batch.update(_col(uid, 'accounts').doc(id), {'hasActivity': true});
    }
    return batch.commit();
  }

  @override
  Future<void> deleteTransaction(String uid, String id) => _col(uid, 'transactions').doc(id).delete();
}
