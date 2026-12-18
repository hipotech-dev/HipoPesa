import 'package:flutter_test/flutter_test.dart';
import 'package:hipopesa/features/auth/presentation/splash_page.dart';
import 'package:hipopesa/l10n/generated/app_localizations.dart';
import 'package:hipopesa/shared/widgets/brand_logo.dart';
import 'package:material_ui/material_ui.dart';

import 'support/test_app.dart';

void main() {
  testApp('splash shows the logo and name while loading', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: SplashPage(),
    ));
    // The loop animation never settles, so advance time instead of pumpAndSettle.
    await tester.pump(const Duration(milliseconds: 700));
    expect(find.byType(BrandMark), findsOneWidget);
    expect(find.text('HipoPesa'), findsOneWidget);
    expect(tester.takeException(), isNull);
    // Replace the page so the repeating animation is disposed before the test ends.
    await tester.pumpWidget(const SizedBox());
  });
}
