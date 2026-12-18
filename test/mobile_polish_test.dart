import 'dart:ui' show Size;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hipopesa/app.dart';
import 'package:hipopesa/core/settings/settings_controller.dart';
import 'package:hipopesa/features/finance/domain/finance_models.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fake_auth_repository.dart';
import 'support/in_memory_finance_repository.dart';
import 'support/test_app.dart';

void main() {
  testApp('phone sign-in form sits in the vertical middle', (tester) async {
    await pumpApp(tester, auth: FakeAuthRepository(), size: const Size(390, 844));
    final field = tester.getCenter(find.byType(TextFormField).first);
    // Centred, not pinned to the top of the screen.
    expect(field.dy, greaterThan(844 * 0.3));
  });

  testApp('dashboard still shows an amount after switching to a currency with no accounts', (tester) async {
    final repo = InMemoryFinanceRepository(accounts: [
      Account(
        id: 'a1',
        name: 'Cash',
        type: AccountType.cash,
        currency: 'TZS',
        openingBalanceMinor: 159400,
        createdAt: DateTime(2026, 1, 1),
      ),
    ]);
    await pumpApp(tester, finance: repo);
    expect(find.text('TSh 159,400'), findsWidgets);

    final container = ProviderScope.containerOf(tester.element(find.byType(HipoPesaApp)));
    await container.read(settingsControllerProvider.notifier).setDefaultCurrency('USD');
    await tester.pumpAndSettle();

    expect(find.text(r'$0.00'), findsWidgets);
    expect(find.textContaining('No USD accounts yet'), findsOneWidget);
  });
}
