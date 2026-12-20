import 'package:flutter_test/flutter_test.dart';
import 'package:hipopesa/features/finance/domain/finance_models.dart';
import 'package:hipopesa/features/savings/savings_allocation.dart';

import 'ledger_policy_test.dart' show acct;

AllocationEntry alloc(String id, String goal, int amount,
        {String account = 'nbc', AllocationEntryType type = AllocationEntryType.allocate, String currency = 'TZS'}) =>
    AllocationEntry(
        id: id, goalId: goal, accountId: account, currency: currency, type: type, amountMinor: amount, date: DateTime(2026, 12, 5));

void main() {
  final nbc = acct('nbc', 'NBC', opening: 500000);

  group('savings allocation', () {
    test('spec example: allocation leaves the balance and leaves 400,000 unallocated', () {
      final e = alloc('1', 'emergency', 100000);
      expect(validateAllocation(entry: e, account: nbc, accountBalanceMinor: 500000, existing: const []), isNull);
      expect(unallocatedMinor(nbc, 500000, [e]), 400000);
      expect(allocatedToGoal('emergency', [e]), 100000);
    });
    test('the same money cannot be earmarked twice', () {
      final first = alloc('1', 'emergency', 400000);
      expect(validateAllocation(entry: alloc('2', 'phone', 100000), account: nbc, accountBalanceMinor: 500000, existing: [first]), isNull);
      expect(validateAllocation(entry: alloc('2', 'phone', 100001), account: nbc, accountBalanceMinor: 500000, existing: [first]),
          AllocationRejection.exceedsUnallocated);
    });
    test('spending shrinks what can be allocated, never below zero', () {
      final e = alloc('1', 'emergency', 400000);
      expect(unallocatedMinor(nbc, 300000, [e]), 0);
    });
    test('release cannot exceed what is allocated to that goal', () {
      final e = alloc('1', 'emergency', 100000);
      final back = alloc('2', 'emergency', 100001, type: AllocationEntryType.release);
      expect(validateAllocation(entry: back, account: nbc, accountBalanceMinor: 500000, existing: [e]),
          AllocationRejection.exceedsAllocated);
      expect(validateAllocation(entry: alloc('2', 'emergency', 100000, type: AllocationEntryType.release), account: nbc, accountBalanceMinor: 500000, existing: [e]), isNull);
      expect(validateAllocation(entry: alloc('2', 'phone', 1, type: AllocationEntryType.release), account: nbc, accountBalanceMinor: 500000, existing: [e]),
          AllocationRejection.exceedsAllocated);
    });
    test('currency, archived account, missing account and amount are checked', () {
      expect(validateAllocation(entry: alloc('1', 'g', 1, currency: 'USD'), account: nbc, accountBalanceMinor: 500000, existing: const []),
          AllocationRejection.currencyMismatch);
      expect(validateAllocation(entry: alloc('1', 'g', 1), account: acct('nbc', 'NBC', opening: 5, archived: true), accountBalanceMinor: 5, existing: const []),
          AllocationRejection.accountArchived);
      expect(validateAllocation(entry: alloc('1', 'g', 1), account: null, accountBalanceMinor: 0, existing: const []),
          AllocationRejection.accountMissing);
      expect(validateAllocation(entry: alloc('1', 'g', 0), account: nbc, accountBalanceMinor: 500000, existing: const []),
          AllocationRejection.amountNotPositive);
    });
    test('a goal with money still set aside cannot be deleted', () {
      final e = alloc('1', 'emergency', 100);
      expect(goalHasUnresolvedAllocation('emergency', [e]), isTrue);
      expect(goalHasUnresolvedAllocation('emergency', [e, alloc('2', 'emergency', 100, type: AllocationEntryType.release)]), isFalse);
    });
    test('editing an entry does not count it twice', () {
      final e = alloc('1', 'g', 400000);
      expect(validateAllocation(entry: alloc('1', 'g', 500000), account: nbc, accountBalanceMinor: 500000, existing: [e]), isNull);
    });
  });
}
