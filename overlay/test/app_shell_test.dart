import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/test_app.dart';

void main() {
  testWidgets('shows five navigation destinations in English', (tester) async {
    await pumpApp(tester);
    for (final label in ['Home', 'Transactions', 'Budgets', 'Reports', 'Profile']) {
      expect(find.text(label), findsWidgets);
    }
  });

  testWidgets('switching to Kiswahili keeps the user on the same screen', (tester) async {
    await pumpApp(tester);
    await tapAndSettle(tester, find.text('Profile').last);
    await tapAndSettle(tester, find.text('Settings'));
    await tapAndSettle(tester, find.text('Kiswahili'));
    expect(find.text('Mipangilio'), findsOneWidget);
    expect(find.text('Lugha'), findsOneWidget);
  });

  testWidgets('theme can be switched to dark', (tester) async {
    await pumpApp(tester);
    await tapAndSettle(tester, find.text('Profile').last);
    await tapAndSettle(tester, find.text('Settings'));
    await tapAndSettle(tester, find.text('Dark'));
    final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(app.themeMode, ThemeMode.dark);
  });
}
