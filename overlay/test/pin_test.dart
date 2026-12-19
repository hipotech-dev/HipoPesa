import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hipopesa/app.dart';
import 'package:hipopesa/core/router/app_router.dart';
import 'package:hipopesa/features/auth/domain/auth_models.dart';
import 'package:hipopesa/features/pin/application/pin_gate_controller.dart';
import 'package:hipopesa/features/pin/data/pin_backend.dart';
import 'package:hipopesa/features/pin/domain/pin_models.dart';
import 'package:hipopesa/features/pin/presentation/pin_pad.dart';
import 'package:hipopesa/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fake_pin_backend.dart';
import 'support/test_app.dart';

Future<void> enter(WidgetTester tester, String digits) async {
  for (final d in digits.split('')) {
    await tester.tap(find.widgetWithText(FilledButton, d));
    await tester.pump();
  }
  await tester.pumpAndSettle();
}

Widget padHost(Widget child) => MaterialApp(
      localizationsDelegates: [AppLocalizations.delegate, ...GlobalMaterialLocalizations.delegates],
      supportedLocales: AppLocalizations.supportedLocales,
      home: Material(child: child),
    );

Future<FakePinBackend> pump(WidgetTester tester, FakePinBackend backend, {PinMode mode = PinMode.required}) async {
  await pumpApp(tester, overrides: [
    pinModeProvider.overrideWithValue(mode),
    pinBackendProvider.overrideWithValue(backend),
  ]);
  return backend;
}

void main() {
  group('weak PIN rule', () {
    test('rejects repeated and sequential PINs', () {
      for (final p in ['0000', '1111', '1234', '4321', '2345', '9876']) {
        expect(isWeakPin(p), isTrue, reason: p);
      }
      for (final p in ['0482', '1357', '2580', '1212']) {
        expect(isWeakPin(p), isFalse, reason: p);
      }
    });
  });

  group('authRedirect with the PIN gate', () {
    final signedIn = AuthState.signedIn(const AuthUser(uid: 'u', email: 'a@b.c', emailVerified: true));
    test('loading shows the splash', () => expect(authRedirect(signedIn, '/home', pin: PinGate.loading), AppRoutes.splash));
    test('needs setup goes to setup', () => expect(authRedirect(signedIn, '/home', pin: PinGate.needsSetup), AppRoutes.pinSetup));
    test('locked goes to unlock from anywhere', () {
      expect(authRedirect(signedIn, '/transactions', pin: PinGate.locked), AppRoutes.pinUnlock);
      expect(authRedirect(signedIn, AppRoutes.settings, pin: PinGate.locked), AppRoutes.pinUnlock);
    });
    test('locked may use recovery', () => expect(authRedirect(signedIn, AppRoutes.pinRecover, pin: PinGate.locked), isNull));
    test('unlocked leaves the PIN screens', () => expect(authRedirect(signedIn, AppRoutes.pinUnlock, pin: PinGate.unlocked), AppRoutes.home));
    test('unlocked may open change-PIN', () => expect(authRedirect(signedIn, AppRoutes.pinRecover, pin: PinGate.unlocked), isNull));
    test('problem goes to the problem page', () => expect(authRedirect(signedIn, '/home', pin: PinGate.problem), AppRoutes.pinProblem));
    test('unverified email still wins over the PIN', () {
      final unverified = AuthState.signedIn(const AuthUser(uid: 'u', email: 'a@b.c', emailVerified: false));
      expect(authRedirect(unverified, '/home', pin: PinGate.locked), AppRoutes.verifyEmail);
    });
    test('signed-out users never reach the PIN screens', () {
      expect(authRedirect(const AuthState.signedOut(), AppRoutes.pinUnlock, pin: PinGate.locked), AppRoutes.login);
    });
  });

  group('PinPad', () {
    testApp('reports four digits and never shows them', (tester) async {
      String? done;
      await tester.pumpWidget(padHost(PinPad(onCompleted: (p) => done = p)));
      await enter(tester, '0482');
      expect(done, '0482');
      // The keypad labels exist once each; no extra text echoes the entered PIN.
      expect(find.text('0482'), findsNothing);
    });

    testApp('keyboard digits and backspace work', (tester) async {
      String? done;
      await tester.pumpWidget(padHost(PinPad(onCompleted: (p) => done = p)));
      await tester.sendKeyEvent(LogicalKeyboardKey.digit1, character: '1');
      await tester.sendKeyEvent(LogicalKeyboardKey.digit3, character: '3');
      await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
      await tester.sendKeyEvent(LogicalKeyboardKey.digit5, character: '5');
      await tester.sendKeyEvent(LogicalKeyboardKey.digit7, character: '7');
      await tester.sendKeyEvent(LogicalKeyboardKey.digit9, character: '9');
      expect(done, '1579');
    });

    testApp('ignores input while disabled', (tester) async {
      String? done;
      await tester.pumpWidget(padHost(PinPad(enabled: false, onCompleted: (p) => done = p)));
      await tester.tap(find.widgetWithText(FilledButton, '1'), warnIfMissed: false);
      expect(done, isNull);
    });
  });

  group('first-time setup', () {
    testApp('create, confirm, then enter the app', (tester) async {
      final backend = await pump(tester, FakePinBackend());
      expect(find.text('Create your PIN'), findsOneWidget);
      await enter(tester, '0482');
      expect(find.text('Confirm your PIN'), findsOneWidget);
      await enter(tester, '0482');
      expect(backend.hasPin, isTrue);
      expect(backend.pin, '0482');
      expect(find.byType(PinPad), findsNothing);
    });

    testApp('a simple PIN is refused before it is sent', (tester) async {
      final backend = await pump(tester, FakePinBackend());
      await enter(tester, '1234');
      expect(find.text("Choose a PIN that isn't a repeated or sequential number."), findsOneWidget);
      expect(backend.hasPin, isFalse);
    });

    testApp('mismatched confirmation starts over', (tester) async {
      final backend = await pump(tester, FakePinBackend());
      await enter(tester, '0482');
      await enter(tester, '0483');
      expect(find.text("The PINs didn't match. Start again."), findsOneWidget);
      expect(find.text('Create your PIN'), findsOneWidget);
      expect(backend.hasPin, isFalse);
    });

    testApp('optional mode lets the user skip; required mode does not', (tester) async {
      await pump(tester, FakePinBackend(), mode: PinMode.optional);
      expect(find.text('Skip for now'), findsOneWidget);
      await tapAndSettle(tester, find.text('Skip for now'));
      expect(find.byType(PinPad), findsNothing);
    });

    testApp('required mode has no skip button', (tester) async {
      await pump(tester, FakePinBackend());
      expect(find.text('Skip for now'), findsNothing);
    });
  });

  group('unlock', () {
    testApp('right PIN unlocks', (tester) async {
      final backend = await pump(tester, FakePinBackend(hasPin: true));
      expect(find.text('Enter your four-digit PIN'), findsOneWidget);
      expect(find.text('Hello, Amina'), findsOneWidget);
      await enter(tester, '0482');
      expect(backend.unlocked, isTrue);
      expect(find.byType(PinPad), findsNothing);
    });

    testApp('wrong PIN shows a discreet message and allows a retry', (tester) async {
      final backend = await pump(tester, FakePinBackend(hasPin: true));
      await enter(tester, '9051');
      expect(find.text("That PIN isn't right. Try again."), findsOneWidget);
      expect(backend.unlocked, isFalse);
      await enter(tester, '0482');
      expect(find.byType(PinPad), findsNothing);
    });

    testApp('repeated failures show the cooldown', (tester) async {
      await pump(tester, FakePinBackend(hasPin: true));
      for (var i = 0; i < 3; i++) {
        await enter(tester, '9051');
      }
      expect(find.textContaining('Too many attempts'), findsOneWidget);
    });

    testApp('a disabled PIN offers a reset instead of the keypad', (tester) async {
      await pump(tester, FakePinBackend(hasPin: true)..failed = pinMaxFailures);
      expect(find.byType(PinPad), findsNothing);
      expect(find.text('Reset your PIN'), findsOneWidget);
    });

    testApp('a leftover unlock is closed on a page reload', (tester) async {
      final backend = await pump(tester, FakePinBackend(hasPin: true)..unlocked = true);
      expect(backend.lockCalls, 1);
      expect(find.text('Enter your four-digit PIN'), findsOneWidget);
    });
  });

  group('problems', () {
    testApp('an unreachable security service shows a retry', (tester) async {
      final backend = await pump(tester, FakePinBackend(hasPin: true)..statusFails = true);
      expect(find.text("We can't reach the security service. Check your connection and try again."), findsOneWidget);
      backend.statusFails = false;
      await tapAndSettle(tester, find.text('Try again'));
      expect(find.text('Enter your four-digit PIN'), findsOneWidget);
    });

    testApp('a new sign-in on a PIN account without a recent password sign-in must sign in again', (tester) async {
      await pump(tester, FakePinBackend(hasPin: true, sessionExists: false)..needsRecentSignIn = true);
      expect(find.text('Sign in again'), findsOneWidget);
      expect(find.byType(PinPad), findsNothing);
    });

    testApp('a removed device must sign in again', (tester) async {
      await pump(tester, FakePinBackend(hasPin: true)..sessionRevoked = true);
      expect(find.text('Sign in again'), findsOneWidget);
    });

    testApp('a fresh password sign-in goes straight in without asking for the PIN', (tester) async {
      final backend = await pump(tester, FakePinBackend(hasPin: true, sessionExists: false));
      expect(backend.sessionExists, isTrue);
      expect(find.byType(PinPad), findsNothing);
    });
  });

  group('forgot PIN', () {
    testApp('password, new PIN, back into the app', (tester) async {
      final backend = await pump(tester, FakePinBackend(hasPin: true));
      await tapAndSettle(tester, find.text('Forgot PIN?'));
      expect(find.text('Reset your PIN'), findsOneWidget);
      await tester.enterText(find.byType(TextField), FakePinBackend.password);
      await tapAndSettle(tester, find.widgetWithText(FilledButton, 'Confirm'));
      expect(find.text('Create a new PIN'), findsOneWidget);
      await enter(tester, '9051');
      await enter(tester, '9051');
      expect(find.text('PIN updated'), findsOneWidget);
      expect(backend.pin, '9051');
      await tapAndSettle(tester, find.text('Continue to HipoPesa'));
      expect(find.byType(PinPad), findsNothing);
    });

    testApp('a wrong password keeps the user on the password step and changes nothing', (tester) async {
      final backend = await pump(tester, FakePinBackend(hasPin: true));
      await tapAndSettle(tester, find.text('Forgot PIN?'));
      await tester.enterText(find.byType(TextField), 'not-the-password');
      await tapAndSettle(tester, find.widgetWithText(FilledButton, 'Confirm'));
      expect(find.text("That password isn't right."), findsOneWidget);
      expect(find.text('Create a new PIN'), findsNothing);
      expect(backend.pin, '0482');
    });

    testApp('a disabled PIN can be reset with the password', (tester) async {
      final backend = await pump(tester, FakePinBackend(hasPin: true)..failed = pinMaxFailures);
      await tapAndSettle(tester, find.widgetWithText(FilledButton, 'Reset your PIN'));
      await tester.enterText(find.byType(TextField), FakePinBackend.password);
      await tapAndSettle(tester, find.widgetWithText(FilledButton, 'Confirm'));
      await enter(tester, '9051');
      await enter(tester, '9051');
      expect(backend.failed, 0);
      expect(backend.pin, '9051');
    });
  });

  group('locking', () {
    testApp('leaving the app with "immediately" locks it', (tester) async {
      final backend = await pump(tester, FakePinBackend(hasPin: true));
      await enter(tester, '0482');
      final container = ProviderScope.containerOf(tester.element(find.byType(HipoPesaApp)));
      await container.read(autoLockProvider.notifier).set(0);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      await tester.pump(const Duration(milliseconds: 600));
      expect(backend.unlocked, isFalse);
      // Flutter draws no frames while the app is hidden, so come back to see the lock screen.
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(find.text('Enter your four-digit PIN'), findsOneWidget);
    });

    testApp('inactivity locks after the chosen time', (tester) async {
      final backend = await pump(tester, FakePinBackend(hasPin: true));
      await enter(tester, '0482');
      final container = ProviderScope.containerOf(tester.element(find.byType(HipoPesaApp)));
      await container.read(autoLockProvider.notifier).set(60);
      container.read(pinGateProvider.notifier).noteActivity();
      await tester.pump(const Duration(seconds: 2));
      container.read(pinGateProvider.notifier).noteActivity();
      await tester.pump(const Duration(seconds: 61));
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pumpAndSettle();
      expect(backend.unlocked, isFalse);
      expect(find.text('Enter your four-digit PIN'), findsOneWidget);
    });
  });

  group('security settings', () {
    testApp('lists devices, marks this one and revokes another', (tester) async {
      final backend = await pump(tester, FakePinBackend(hasPin: true));
      await enter(tester, '0482');
      final container = ProviderScope.containerOf(tester.element(find.byType(HipoPesaApp)));
      container.read(routerProvider).go(AppRoutes.security);
      await tester.pumpAndSettle();
      expect(find.textContaining('This device'), findsOneWidget);
      expect(find.text('Old phone'), findsOneWidget);
      await tapAndSettle(tester, find.widgetWithText(TextButton, 'Remove'));
      await tester.enterText(find.byType(TextField), FakePinBackend.password);
      await tapAndSettle(tester, find.widgetWithText(FilledButton, 'Confirm'));
      expect(backend.revoked, ['other']);
    });
  });

  group('switched off', () {
    testApp('default build never shows a PIN screen', (tester) async {
      await pumpApp(tester);
      expect(find.byType(PinPad), findsNothing);
      expect(find.text('Create your PIN'), findsNothing);
    });
  });
}
