import 'package:flutter_test/flutter_test.dart';
import 'package:hipopesa/features/finance/domain/finance_calculator.dart';
import 'package:hipopesa/features/finance/domain/finance_models.dart';
import 'package:hipopesa/features/finance/domain/ledger_policy.dart';

final _t0 = DateTime(2026, 12, 1, 9);

Account acct(String id, String name,
        {int opening = 0, String currency = 'TZS', bool archived = false, bool overdraft = false, int limit = 0}) =>
    Account(
      id: id,
      name: name,
      type: AccountType.bank,
      currency: currency,
      openingBalanceMinor: opening,
      createdAt: _t0,
      archived: archived,
      allowOverdraft: overdraft,
      overdraftLimitMinor: limit,
    );

MoneyTransaction tx(
  String id,
  TxType type,
  int amount,
  String accountId, {
  String? to,
  String currency = 'TZS',
  String? category,
  TxKind kind = TxKind.standard,
  String? refundOf,
  String? reason,
  DateTime? at,
}) =>
    MoneyTransaction(
      id: id,
      type: type,
      amountMinor: amount,
      currency: currency,
      accountId: accountId,
      toAccountId: to,
      categoryId: category,
      occurredAt: at ?? _t0,
      paymentMethod: PaymentMethod.other,
      createdAt: _t0,
      updatedAt: _t0,
      kind: kind,
      refundOfId: refundOf,
      reason: reason,
    );

void main() {
  group('available balance and overdraft', () {
    test('no overdraft: available equals balance', () {
      expect(availableBalanceMinor(acct('a', 'Cash'), 50000), 50000);
    });
    test('overdraft adds its limit', () {
      expect(availableBalanceMinor(acct('a', 'Cash', overdraft: true, limit: 20000), 50000), 70000);
    });
    test('spending beyond the balance is refused by default', () {
      final a = acct('a', 'Cash', opening: 100000);
      final r = validatePosting(tx: tx('x', TxType.expense, 100001, 'a'), accounts: [a], existing: const []);
      expect(r, PostingRejection.insufficientFunds);
    });
    test('spending exactly the balance is allowed', () {
      final a = acct('a', 'Cash', opening: 100000);
      expect(validatePosting(tx: tx('x', TxType.expense, 100000, 'a'), accounts: [a], existing: const []), isNull);
    });
    test('overdraft allows going negative inside the limit only', () {
      final a = acct('a', 'Cash', opening: 100000, overdraft: true, limit: 30000);
      expect(validatePosting(tx: tx('x', TxType.expense, 130000, 'a'), accounts: [a], existing: const []), isNull);
      expect(validatePosting(tx: tx('x', TxType.expense, 130001, 'a'), accounts: [a], existing: const []),
          PostingRejection.insufficientFunds);
    });
    test('an overdrawn account is judged by what is left of its limit', () {
      final a = acct('a', 'Cash', opening: 0, overdraft: true, limit: 50000);
      final spent = tx('s', TxType.expense, 40000, 'a');
      expect(validatePosting(tx: tx('x', TxType.expense, 10000, 'a'), accounts: [a], existing: [spent]), isNull);
      expect(validatePosting(tx: tx('x', TxType.expense, 10001, 'a'), accounts: [a], existing: [spent]),
          PostingRejection.insufficientFunds);
    });
    test('historical mode skips the funds rule only', () {
      final a = acct('a', 'Cash', opening: 0);
      expect(
          validatePosting(tx: tx('x', TxType.expense, 5000, 'a'), accounts: [a], existing: const [], enforceFunds: false),
          isNull);
      expect(
          validatePosting(
              tx: tx('x', TxType.expense, 5000, 'zzz'), accounts: [a], existing: const [], enforceFunds: false),
          PostingRejection.accountMissing);
    });
  });

  group('editing reverses the previous effect first', () {
    test('editing an expense up to the full balance is allowed', () {
      final a = acct('a', 'Cash', opening: 100000);
      final old = tx('e', TxType.expense, 60000, 'a');
      final edited = tx('e', TxType.expense, 100000, 'a');
      expect(validatePosting(tx: edited, accounts: [a], existing: [old]), isNull);
      expect(validatePosting(tx: tx('e', TxType.expense, 100001, 'a'), accounts: [a], existing: [old]),
          PostingRejection.insufficientFunds);
    });
  });

  group('transfers', () {
    final cash = acct('cash', 'Cash', opening: 300000);
    final bank = acct('bank', 'NBC', opening: 200000);
    test('spec example: combined balance unchanged', () {
      final t = tx('t', TxType.transfer, 100000, 'cash', to: 'bank');
      expect(validatePosting(tx: t, accounts: [cash, bank], existing: const []), isNull);
      final b = computeBalances([cash, bank], [t]);
      expect(b['cash'], 200000);
      expect(b['bank'], 300000);
      expect(totalBalance([cash, bank], b, 'TZS'), 500000);
    });
    test('same account refused', () {
      expect(validatePosting(tx: tx('t', TxType.transfer, 1, 'cash', to: 'cash'), accounts: [cash, bank], existing: const []),
          PostingRejection.sameAccount);
    });
    test('cross currency refused', () {
      final usd = acct('usd', 'Dollar', currency: 'USD');
      expect(validatePosting(tx: tx('t', TxType.transfer, 1, 'cash', to: 'usd'), accounts: [cash, usd], existing: const []),
          PostingRejection.currencyMismatch);
    });
    test('archived destination refused, missing destination refused', () {
      final old = acct('old', 'Old', archived: true);
      expect(validatePosting(tx: tx('t', TxType.transfer, 1, 'cash', to: 'old'), accounts: [cash, old], existing: const []),
          PostingRejection.destinationArchived);
      expect(validatePosting(tx: tx('t', TxType.transfer, 1, 'cash', to: 'nope'), accounts: [cash], existing: const []),
          PostingRejection.destinationMissing);
    });
    test('transfer beyond available funds refused', () {
      expect(validatePosting(tx: tx('t', TxType.transfer, 300001, 'cash', to: 'bank'), accounts: [cash, bank], existing: const []),
          PostingRejection.insufficientFunds);
    });
    test('amount must be positive, archived source refused, wrong currency refused', () {
      expect(validatePosting(tx: tx('t', TxType.income, 0, 'cash'), accounts: [cash], existing: const []),
          PostingRejection.amountNotPositive);
      expect(validatePosting(tx: tx('t', TxType.income, 5, 'o'), accounts: [acct('o', 'O', archived: true)], existing: const []),
          PostingRejection.accountArchived);
      expect(validatePosting(tx: tx('t', TxType.income, 5, 'cash', currency: 'USD'), accounts: [cash], existing: const []),
          PostingRejection.currencyMismatch);
    });
  });

  group('refunds', () {
    final bank = acct('bank', 'NBC', opening: 500000);
    final food = tx('food', TxType.expense, 100000, 'bank', category: 'food');
    MoneyTransaction refund(String id, int amount, {String? of = 'food', String account = 'bank'}) =>
        tx(id, TxType.income, amount, account, kind: TxKind.refund, refundOf: of);

    test('a partial refund is accepted and restores the balance', () {
      final r = refund('r1', 30000);
      expect(validatePosting(tx: r, accounts: [bank], existing: [food]), isNull);
      expect(computeBalances([bank], [food, r])['bank'], 430000);
    });
    test('cumulative refunds cannot exceed the expense', () {
      final r1 = refund('r1', 70000);
      expect(refundableMinor(food, [food, r1]), 30000);
      expect(validatePosting(tx: refund('r2', 30000), accounts: [bank], existing: [food, r1]), isNull);
      expect(validatePosting(tx: refund('r2', 30001), accounts: [bank], existing: [food, r1]),
          PostingRejection.refundExceedsOriginal);
    });
    test('editing a refund does not count itself twice', () {
      final r1 = refund('r1', 70000);
      expect(validatePosting(tx: refund('r1', 100000), accounts: [bank], existing: [food, r1]), isNull);
    });
    test('needs an existing expense on the same account', () {
      expect(validatePosting(tx: refund('r', 1, of: 'ghost'), accounts: [bank], existing: [food]),
          PostingRejection.refundNeedsExpense);
      expect(validatePosting(tx: refund('r', 1, of: null), accounts: [bank], existing: [food]),
          PostingRejection.refundNeedsExpense);
      final other = acct('other', 'Other', opening: 1);
      expect(validatePosting(tx: refund('r', 1, account: 'other'), accounts: [bank, other], existing: [food]),
          PostingRejection.refundWrongAccount);
    });
    test('a refund must be income-direction', () {
      final bad = tx('r', TxType.expense, 1, 'bank', kind: TxKind.refund, refundOf: 'food');
      expect(validatePosting(tx: bad, accounts: [bank], existing: [food]), PostingRejection.refundMustBeIncome);
    });
    test('refund reduces the spending of the ORIGINAL day and category, not income', () {
      final dec = DateTime(2026, 12, 3);
      final jan = DateTime(2027, 1, 2);
      final e = tx('food', TxType.expense, 100000, 'bank', category: 'food', at: dec);
      final r = tx('r1', TxType.income, 30000, 'bank', kind: TxKind.refund, refundOf: 'food', at: jan);
      final entries = spendingEntries([e, r]);
      expect(entries.map((x) => x.amountMinor).toList(), [100000, -30000]);
      expect(entries.every((x) => x.occurredAt == dec && x.categoryId == 'food'), isTrue);
    });
    test('income, transfers, adjustments and orphan refunds are not spending', () {
      final entries = spendingEntries([
        tx('i', TxType.income, 5, 'bank'),
        tx('t', TxType.transfer, 5, 'bank', to: 'x'),
        tx('a', TxType.expense, 5, 'bank', kind: TxKind.adjustment, reason: 'fix'),
        tx('o', TxType.income, 5, 'bank', kind: TxKind.refund, refundOf: 'ghost'),
      ]);
      expect(entries, isEmpty);
    });
  });

  group('opening balance corrections', () {
    final a = acct('a', 'Cash', opening: 100000);
    test('direct edit only while the account has no history', () {
      expect(canEditOpeningBalanceDirectly('a', const []), isTrue);
      expect(canEditOpeningBalanceDirectly('a', [tx('x', TxType.income, 1, 'a')]), isFalse);
      expect(canEditOpeningBalanceDirectly('a', [tx('x', TxType.transfer, 1, 'b', to: 'a')]), isFalse);
    });
    test('correction is an audited adjustment and leaves the opening balance untouched', () {
      final c = buildOpeningBalanceCorrection(
          account: a,
          effectiveOpeningMinor: 100000,
          newOpeningMinor: 130000,
          reason: ' typo ',
          id: 'c1',
          now: _t0)!;
      expect(c.kind, TxKind.adjustment);
      expect(c.type, TxType.income);
      expect(c.amountMinor, 30000);
      expect(c.adjustmentFromMinor, 100000);
      expect(c.adjustmentToMinor, 130000);
      expect(c.reason, 'typo');
      expect(a.openingBalanceMinor, 100000);
      expect(computeBalances([a], [c])['a'], 130000);
      expect(validatePosting(tx: c, accounts: [a], existing: const []), isNull);
    });
    test('a lower opening balance is an expense-direction adjustment, allowed even past the limit', () {
      final c = buildOpeningBalanceCorrection(
          account: a, effectiveOpeningMinor: 100000, newOpeningMinor: 20000, reason: 'wrong', id: 'c', now: _t0)!;
      expect(c.type, TxType.expense);
      expect(c.amountMinor, 80000);
      final spent = tx('s', TxType.expense, 90000, 'a');
      expect(validatePosting(tx: c, accounts: [a], existing: [spent]), isNull);
    });
    test('no difference means no entry; a reason is mandatory', () {
      expect(
          buildOpeningBalanceCorrection(
              account: a, effectiveOpeningMinor: 5, newOpeningMinor: 5, reason: 'x', id: 'c', now: _t0),
          isNull);
      final c = buildOpeningBalanceCorrection(
          account: a, effectiveOpeningMinor: 1, newOpeningMinor: 2, reason: '  ', id: 'c', now: _t0)!;
      expect(validatePosting(tx: c, accounts: [a], existing: const []), PostingRejection.reasonRequired);
    });
    test('the effective opening balance accumulates earlier corrections', () {
      final c1 = buildOpeningBalanceCorrection(
          account: a, effectiveOpeningMinor: 100000, newOpeningMinor: 130000, reason: 'r', id: 'c1', now: _t0)!;
      expect(effectiveOpeningBalanceMinor(a, [c1]), 130000);
      final c2 = buildOpeningBalanceCorrection(
          account: a, effectiveOpeningMinor: 130000, newOpeningMinor: 120000, reason: 'r', id: 'c2', now: _t0)!;
      expect(effectiveOpeningBalanceMinor(a, [c1, c2]), 120000);
      expect(computeBalances([a], [c1, c2])['a'], 120000);
    });
  });

  group('account rules', () {
    test('deletion is blocked by history and by linked goals', () {
      expect(accountDeletionBlockers(accountId: 'a', transactions: const [], goalAccountIds: const []), isEmpty);
      expect(
          accountDeletionBlockers(
              accountId: 'a', transactions: [tx('x', TxType.income, 1, 'a')], goalAccountIds: const [null]),
          [AccountDeletionBlocker.hasTransactions]);
      expect(
          accountDeletionBlockers(
              accountId: 'a', transactions: [tx('x', TxType.transfer, 1, 'b', to: 'a')], goalAccountIds: ['a']),
          [AccountDeletionBlocker.hasTransactions, AccountDeletionBlocker.linkedSavingsGoals]);
    });
    test('names are unique case-insensitively, ignoring spacing, archived included', () {
      final list = [acct('a', 'NBC  Bank'), acct('b', 'Old', archived: true)];
      expect(accountNameTaken(' nbc bank ', list), isTrue);
      expect(accountNameTaken('old', list), isTrue);
      expect(accountNameTaken('NBC Bank', list, exceptId: 'a'), isFalse);
      expect(accountNameTaken('Cash', list), isFalse);
    });
    test('configuration validation', () {
      final list = [acct('a', 'Cash')];
      expect(validateAccountConfig(account: acct('n', '  '), accounts: list), AccountRejection.nameEmpty);
      expect(validateAccountConfig(account: acct('n', 'x' * 61), accounts: list), AccountRejection.nameTooLong);
      expect(validateAccountConfig(account: acct('n', 'cash'), accounts: list), AccountRejection.nameTaken);
      expect(validateAccountConfig(account: acct('n', 'New', opening: -1), accounts: list),
          AccountRejection.openingNegative);
      expect(validateAccountConfig(account: acct('n', 'New', limit: 5), accounts: list),
          AccountRejection.overdraftLimitInvalid);
      expect(validateAccountConfig(account: acct('n', 'New', overdraft: true, limit: 5), accounts: list), isNull);
    });
  });
}
