import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hipopesa/app.dart';
import 'package:hipopesa/core/router/app_router.dart';
import 'package:hipopesa/features/auth/domain/auth_models.dart';
import 'package:hipopesa/shared/widgets/language_toggle.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fake_auth_repository.dart';
import 'support/test_app.dart';

Finder field(int index) => find.byType(TextFormField).at(index);
Finder filled(String label) => find.widgetWithText(FilledButton, label);

void main() {
  group('authRedirect', () {
    test('unknown state waits on splash', () {
      expect(authRedirect(const AuthState.unknown(), '/home'), AppRoutes.splash);
      expect(authRedirect(const AuthState.unknown(), AppRoutes.splash), isNull);
    });

    test('signed-out users are kept on public screens', () {
      expect(authRedirect(const AuthState.signedOut(), '/home'), AppRoutes.login);
      expect(authRedirect(const AuthState.signedOut(), '/transactions'), AppRoutes.login);
      expect(authRedirect(const AuthState.signedOut(), AppRoutes.register), isNull);
    });

    test('unverified users can only see the verification screen', () {
      final state = AuthState.signedIn(FakeAuthRepository.unverifiedUser);
      expect(authRedirect(state, '/home'), AppRoutes.verifyEmail);
      expect(authRedirect(state, AppRoutes.verifyEmail), isNull);
    });

    test('verified users are moved off auth screens', () {
      final state = AuthState.signedIn(FakeAuthRepository.verifiedUser);
      expect(authRedirect(state, AppRoutes.login), AppRoutes.home);
      expect(authRedirect(state, AppRoutes.verifyEmail), AppRoutes.home);
      expect(authRedirect(state, '/budgets'), isNull);
    });
  });

  testApp('signed-out user lands on the sign-in screen', (tester) async {
    await pumpApp(tester, auth: FakeAuthRepository());
    expect(find.text('Welcome back'), findsOneWidget);
  });

  testApp('protected routes redirect to sign-in when signed out', (tester) async {
    await pumpApp(tester, auth: FakeAuthRepository());
    final container = ProviderScope.containerOf(tester.element(find.byType(HipoPesaApp)));
    container.read(routerProvider).go(AppRoutes.transactions);
    await tester.pumpAndSettle();
    expect(find.text('Welcome back'), findsOneWidget);
  });

  testApp('sign-in validates the email field', (tester) async {
    await pumpApp(tester, auth: FakeAuthRepository());
    await tester.enterText(field(0), 'not-an-email');
    await tester.enterText(field(1), 'secret123');
    await tapAndSettle(tester, filled('Sign in'));
    expect(find.text('Enter a valid email address.'), findsOneWidget);
  });

  testApp('wrong credentials show a clear message', (tester) async {
    final repo = FakeAuthRepository()..failNextWith = AuthFailure.invalidCredentials;
    await pumpApp(tester, auth: repo);
    await tester.enterText(field(0), 'amina@example.com');
    await tester.enterText(field(1), 'wrongpass');
    await tapAndSettle(tester, filled('Sign in'));
    expect(find.text('Incorrect email or password.'), findsOneWidget);
  });

  testApp('successful sign-in opens the app', (tester) async {
    await pumpApp(tester, auth: FakeAuthRepository());
    await tester.enterText(field(0), 'amina@example.com');
    await tester.enterText(field(1), 'secret123');
    await tapAndSettle(tester, filled('Sign in'));
    expect(find.text('Take Control of Your Money.'), findsOneWidget);
  });

  testApp('language can be switched on the sign-in screen without losing input', (tester) async {
    await pumpApp(tester, auth: FakeAuthRepository());
    await tester.enterText(field(0), 'amina@example.com');
    await tapAndSettle(tester, find.byType(LanguageToggle));
    await tapAndSettle(tester, find.widgetWithText(MenuItemButton, 'Kiswahili'));
    expect(find.text('Karibu tena'), findsOneWidget);
    expect(find.text('amina@example.com'), findsOneWidget);
  });

  testApp('registration sends a verification email and shows the verify screen', (tester) async {
    final repo = await pumpApp(tester, auth: FakeAuthRepository());
    await tapAndSettle(tester, find.widgetWithText(TextButton, 'Create account'));
    expect(find.text('Create your account'), findsOneWidget);

    await tester.enterText(field(0), 'Amina Juma');
    await tester.enterText(field(1), 'amina@example.com');
    await tester.enterText(field(2), 'secret123');
    await tester.enterText(field(3), 'secret123');
    await tapAndSettle(tester, filled('Create account'));

    expect(find.text('Verify your email'), findsOneWidget);
    expect(repo.verificationsSent, 1);
  });

  testApp('registration rejects mismatched passwords', (tester) async {
    await pumpApp(tester, auth: FakeAuthRepository());
    await tapAndSettle(tester, find.widgetWithText(TextButton, 'Create account'));
    await tester.enterText(field(0), 'Amina Juma');
    await tester.enterText(field(1), 'amina@example.com');
    await tester.enterText(field(2), 'secret123');
    await tester.enterText(field(3), 'different1');
    await tapAndSettle(tester, filled('Create account'));
    expect(find.text("Passwords don't match."), findsOneWidget);
  });

  testApp('password reset request confirms without revealing account existence', (tester) async {
    final repo = await pumpApp(tester, auth: FakeAuthRepository());
    await tapAndSettle(tester, find.text('Forgot password?'));
    await tester.enterText(field(0), 'amina@example.com');
    await tapAndSettle(tester, filled('Send reset link'));
    expect(find.text('If an account exists for that email, a reset link is on its way.'), findsOneWidget);
    expect(repo.lastResetEmail, 'amina@example.com');
  });

  testApp('unverified user is sent to the verify screen and can continue once verified', (tester) async {
    final repo = FakeAuthRepository(initial: FakeAuthRepository.unverifiedUser);
    await pumpApp(tester, auth: repo);
    expect(find.text('Verify your email'), findsOneWidget);

    await tapAndSettle(tester, filled("I've verified my email"));
    expect(find.text('Your email isn\'t verified yet. Check your inbox and spam folder.'), findsOneWidget);

    repo.verifyAfterReload = true;
    await tapAndSettle(tester, filled("I've verified my email"));
    expect(find.text('Take Control of Your Money.'), findsOneWidget);
  });

  testApp('signing out from the profile returns to sign-in', (tester) async {
    await pumpApp(tester);
    await tapAndSettle(tester, find.text('Profile').last);
    await tapAndSettle(tester, find.widgetWithText(OutlinedButton, 'Sign out'));
    expect(find.text('Welcome back'), findsOneWidget);
  });

  testApp('profile shows the signed-in email and saves a new display name', (tester) async {
    await pumpApp(tester);
    await tapAndSettle(tester, find.text('Profile').last);
    expect(find.text('amina@example.com'), findsOneWidget);
    await tester.enterText(field(0), 'Amina J.');
    await tapAndSettle(tester, filled('Save'));
    expect(find.text('Profile updated.'), findsOneWidget);
  });
}
