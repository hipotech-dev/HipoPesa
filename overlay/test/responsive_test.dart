import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hipopesa/app.dart';
import 'package:hipopesa/core/router/app_router.dart';
import 'package:hipopesa/features/finance/domain/finance_models.dart';
import 'package:material_ui/material_ui.dart';

import 'support/in_memory_finance_repository.dart';
import 'support/test_app.dart';

Account _account(String id, String name, String currency) => Account(
      id: id,
      name: name,
      type: AccountType.bank,
      currency: currency,
      openingBalanceMinor: 250000,
      createdAt: DateTime(2026, 1, 1),
    );

void main() {
  // Layout overflow throws during a widget test, so visiting each page is the check.
  for (final size in const [Size(360, 740), Size(430, 930), Size(768, 1024), Size(1024, 768), Size(1440, 900)]) {
    testWidgets('pages lay out at ${size.width.toInt()}x${size.height.toInt()}', (tester) async {
      final repo = InMemoryFinanceRepository(
        accounts: [_account('a1', 'Cash', 'TZS'), _account('a2', 'Dollar savings', 'USD')],
        transactions: [
          MoneyTransaction(
            id: 't1',
            type: TxType.expense,
            amountMinor: 2500,
            currency: 'TZS',
            accountId: 'a1',
            categoryId: 'food',
            occurredAt: DateTime.now(),
            paymentMethod: PaymentMethod.cash,
            createdAt: DateTime.now(),
            updatedAt: DateTime.now(),
          ),
        ],
      );
      await pumpApp(tester, finance: repo, size: size);
      final router = ProviderScope.containerOf(tester.element(find.byType(HipoPesaApp))).read(routerProvider);

      for (final path in [
        AppRoutes.home,
        AppRoutes.transactions,
        AppRoutes.budgets,
        AppRoutes.reports,
        AppRoutes.profile,
        AppRoutes.accounts,
        AppRoutes.settings,
        AppRoutes.newAccount,
        AppRoutes.newTransaction,
      ]) {
        router.go(path);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: path);
      }
    });
  }
}
