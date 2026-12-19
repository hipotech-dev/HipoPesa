import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:hipopesa/app.dart';
import 'package:hipopesa/core/settings/settings_controller.dart';
import 'package:hipopesa/features/auth/data/auth_repository.dart';
import 'package:hipopesa/features/finance/data/finance_repository.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_auth_repository.dart';
import 'in_memory_finance_repository.dart';

/// Pumps the whole app with a fake auth backend. Defaults to a signed-in,
/// verified user. Pass [auth] to start signed out or unverified.
Future<FakeAuthRepository> pumpApp(
  WidgetTester tester, {
  FakeAuthRepository? auth,
  InMemoryFinanceRepository? finance,
  Size size = const Size(800, 1400),
  List<Override> overrides = const [],
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final repo = auth ?? FakeAuthRepository(initial: FakeAuthRepository.verifiedUser);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        authRepositoryProvider.overrideWithValue(repo),
        financeRepositoryProvider.overrideWithValue(finance ?? InMemoryFinanceRepository()),
        ...overrides,
      ],
      child: const HipoPesaApp(),
    ),
  );
  await tester.pumpAndSettle();
  return repo;
}

Future<void> tapAndSettle(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// `testWidgets` with the semantics tree switched off.
///
/// flutter_test enables semantics by default. On current Flutter stable the new
/// semantics pipeline can trip `debugCheckParentDataNotDirty` (an assert that
/// only exists in debug/test builds) while pumping this app, which aborts the
/// whole run. None of these tests inspect semantics, so they run without it.
/// Semantics themselves are still built in the real app.
void testApp(String description, WidgetTesterCallback callback, {Timeout? timeout, bool skip = false}) {
  testWidgets(description, callback, semanticsEnabled: false, timeout: timeout, skip: skip);
}
