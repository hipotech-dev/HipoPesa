import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart' show CurveTween, FadeTransition, Offset, SlideTransition, Tween, Widget;

import '../../features/auth/application/auth_controller.dart';
import '../../features/auth/domain/auth_models.dart';
import '../../features/auth/presentation/forgot_password_page.dart';
import '../../features/auth/presentation/login_page.dart';
import '../../features/auth/presentation/register_page.dart';
import '../../features/auth/presentation/splash_page.dart';
import '../../features/auth/presentation/verify_email_page.dart';
import '../../features/budgets/budgets_page.dart';
import '../../features/finance/domain/finance_models.dart';
import '../../features/finance/presentation/account_form_page.dart';
import '../../features/finance/presentation/accounts_page.dart';
import '../../features/finance/presentation/transaction_form_page.dart';
import '../../features/home/home_page.dart';
import '../../features/notifications/notifications_page.dart';
import '../../features/profile/profile_page.dart';
import '../../features/reports/presentation/statement_page.dart';
import '../../features/reports/reports_page.dart';
import '../../features/settings/settings_page.dart';
import '../../features/transactions/transactions_page.dart';
import '../../shared/widgets/app_shell.dart';
import '../theme/app_tokens.dart';

abstract final class AppRoutes {
  static const splash = '/splash';
  static const login = '/login';
  static const register = '/register';
  static const forgotPassword = '/forgot-password';
  static const verifyEmail = '/verify-email';

  static const home = '/home';
  static const transactions = '/transactions';
  static const budgets = '/budgets';
  static const reports = '/reports';
  static const statement = '/reports/statement';
  static const profile = '/profile';
  static const settings = '/settings';
  static const notifications = '/notifications';

  static const accounts = '/accounts';
  static const newAccount = '/accounts/new';
  static String account(String id) => '/accounts/$id';
  static const newTransaction = '/transactions/new';
  static String transaction(String id) => '/transactions/$id';

  static const publicPaths = {login, register, forgotPassword};
}

/// Decides where a user may be, based only on their authentication state.
/// Exposed for unit testing.
String? authRedirect(AuthState auth, String location) {
  switch (auth.status) {
    case AuthStatus.unknown:
      return location == AppRoutes.splash ? null : AppRoutes.splash;
    case AuthStatus.signedOut:
      return AppRoutes.publicPaths.contains(location) ? null : AppRoutes.login;
    case AuthStatus.signedIn:
      final verified = auth.user?.emailVerified ?? false;
      if (!verified) return location == AppRoutes.verifyEmail ? null : AppRoutes.verifyEmail;
      final onAuthScreen = AppRoutes.publicPaths.contains(location) ||
          location == AppRoutes.verifyEmail ||
          location == AppRoutes.splash;
      return onAuthScreen ? AppRoutes.home : null;
  }
}

final routerProvider = Provider<GoRouter>((ref) {
  final refresh = ValueNotifier<int>(0);
  ref.listen<AuthState>(authControllerProvider, (previous, next) => refresh.value++);
  ref.onDispose(refresh.dispose);

  return GoRouter(
    initialLocation: AppRoutes.home,
    refreshListenable: refresh,
    redirect: (context, state) => authRedirect(ref.read(authControllerProvider), state.matchedLocation),
    routes: [
      GoRoute(path: AppRoutes.splash, builder: (context, state) => const SplashPage()),
      GoRoute(path: AppRoutes.login, builder: (context, state) => const LoginPage()),
      GoRoute(path: AppRoutes.register, builder: (context, state) => const RegisterPage()),
      GoRoute(path: AppRoutes.forgotPassword, builder: (context, state) => const ForgotPasswordPage()),
      GoRoute(path: AppRoutes.verifyEmail, builder: (context, state) => const VerifyEmailPage()),
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => AppShell(location: state.matchedLocation, child: shell),
        branches: [
          StatefulShellBranch(routes: [GoRoute(path: AppRoutes.home, builder: (context, state) => const HomePage())]),
          StatefulShellBranch(routes: [GoRoute(path: AppRoutes.transactions, builder: (context, state) => TransactionsPage(initialQuery: state.uri.queryParameters['q']))]),
          StatefulShellBranch(routes: [GoRoute(path: AppRoutes.budgets, builder: (context, state) => const BudgetsPage())]),
          StatefulShellBranch(routes: [GoRoute(path: AppRoutes.reports, builder: (context, state) => const ReportsPage())]),
          StatefulShellBranch(routes: [GoRoute(path: AppRoutes.profile, builder: (context, state) => const ProfilePage())]),
        ],
      ),
      GoRoute(
        path: AppRoutes.settings,
        pageBuilder: (context, state) => _page(
          state,
          AppShell(location: state.matchedLocation, bottomBar: false, child: const SettingsPage()),
        ),
      ),
      GoRoute(
        path: AppRoutes.notifications,
        pageBuilder: (context, state) => _page(
          state,
          AppShell(location: state.matchedLocation, bottomBar: false, child: const NotificationsPage()),
        ),
      ),
      GoRoute(
        path: AppRoutes.statement,
        pageBuilder: (context, state) => _page(
          state,
          AppShell(location: state.matchedLocation, bottomBar: false, child: const StatementPage()),
        ),
      ),
      GoRoute(
        path: AppRoutes.accounts,
        pageBuilder: (context, state) => _page(
          state,
          AppShell(location: state.matchedLocation, bottomBar: false, child: const AccountsPage()),
        ),
      ),
      GoRoute(
        path: AppRoutes.newAccount,
        pageBuilder: (context, state) => _page(
          state,
          AppShell(location: state.matchedLocation, bottomBar: false, child: const AccountFormPage()),
        ),
      ),
      GoRoute(
        path: '/accounts/:id',
        pageBuilder: (context, state) => _page(
          state,
          AppShell(location: state.matchedLocation, bottomBar: false, child: AccountFormPage(accountId: state.pathParameters['id'])),
        ),
      ),
      GoRoute(
        path: AppRoutes.newTransaction,
        pageBuilder: (context, state) => _page(
          state,
          AppShell(location: state.matchedLocation, bottomBar: false, child: TransactionFormPage(
            initialType: enumFromName(TxType.values, state.uri.queryParameters['type'], TxType.expense),
          )),
        ),
      ),
      GoRoute(
        path: '/transactions/:id',
        pageBuilder: (context, state) => _page(
          state,
          AppShell(location: state.matchedLocation, bottomBar: false, child: TransactionFormPage(transactionId: state.pathParameters['id'])),
        ),
      ),
    ],
  );
});

/// Short fade and lift between pages, skipped when the user asks for less motion.
CustomTransitionPage<void> _page(GoRouterState state, Widget child) => CustomTransitionPage<void>(
      key: state.pageKey,
      transitionDuration: Motion.medium,
      reverseTransitionDuration: Motion.fast,
      child: child,
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        if (Motion.reduced(context)) return child;
        final curved = animation.drive(CurveTween(curve: Motion.curve));
        return FadeTransition(
          opacity: curved,
          child: SlideTransition(
            position: curved.drive(Tween(begin: const Offset(0, 0.02), end: Offset.zero)),
            child: child,
          ),
        );
      },
    );
