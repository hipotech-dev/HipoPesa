import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hipopesa/app.dart';
import 'package:hipopesa/core/router/app_router.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fake_auth_repository.dart';
import 'support/test_app.dart';

const _sizes = [
  Size(320, 640),
  Size(360, 740),
  Size(375, 667),
  Size(390, 844),
  Size(430, 930),
  Size(1024, 768),
  Size(1280, 650),
  Size(1366, 650),
  Size(1600, 900),
  Size(1920, 960),
];

void main() {
  // Layout overflow throws during a widget test, so visiting each screen is the check.
  for (final size in _sizes) {
    final name = '${size.width.toInt()}x${size.height.toInt()}';

    testWidgets('signed-out screens lay out at $name', (tester) async {
      await pumpApp(tester, auth: FakeAuthRepository(), size: size);
      final router = ProviderScope.containerOf(tester.element(find.byType(HipoPesaApp))).read(routerProvider);
      for (final path in [AppRoutes.login, AppRoutes.register, AppRoutes.forgotPassword]) {
        router.go(path);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: path);
      }
    });

    testWidgets('verification screen lays out at $name', (tester) async {
      await pumpApp(tester, auth: FakeAuthRepository(initial: FakeAuthRepository.unverifiedUser), size: size);
      expect(tester.takeException(), isNull);
    });
  }
}
