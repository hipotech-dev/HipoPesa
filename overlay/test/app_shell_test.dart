import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hipopesa/app.dart';
import 'package:hipopesa/core/settings/settings_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> pumpApp(WidgetTester tester) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      child: const HipoPesaApp(),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('shows five navigation destinations in English', (tester) async {
    await pumpApp(tester);
    for (final label in ['Home', 'Transactions', 'Budgets', 'Reports', 'Profile']) {
      expect(find.text(label), findsWidgets);
    }
  });

  testWidgets('switching to Kiswahili keeps the user on the same screen', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('Profile').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kiswahili'));
    await tester.pumpAndSettle();
    // Still on the settings screen, now in Swahili.
    expect(find.text('Mipangilio'), findsOneWidget);
    expect(find.text('Lugha'), findsOneWidget);
  });

  testWidgets('theme can be switched to dark', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('Profile').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dark'));
    await tester.pumpAndSettle();
    final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(app.themeMode, ThemeMode.dark);
  });
}
