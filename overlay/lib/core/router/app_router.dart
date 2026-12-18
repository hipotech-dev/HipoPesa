import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/budgets/budgets_page.dart';
import '../../features/home/home_page.dart';
import '../../features/profile/profile_page.dart';
import '../../features/reports/reports_page.dart';
import '../../features/settings/settings_page.dart';
import '../../features/transactions/transactions_page.dart';
import '../../shared/widgets/app_shell.dart';

abstract final class AppRoutes {
  static const home = '/home';
  static const transactions = '/transactions';
  static const budgets = '/budgets';
  static const reports = '/reports';
  static const profile = '/profile';
  static const settings = '/settings';
}

/// Milestone 2 adds an auth redirect so protected routes require sign-in.
final routerProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: AppRoutes.home,
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => AppShell(navigationShell: shell),
        branches: [
          StatefulShellBranch(routes: [GoRoute(path: AppRoutes.home, builder: (context, state) => const HomePage())]),
          StatefulShellBranch(routes: [GoRoute(path: AppRoutes.transactions, builder: (context, state) => const TransactionsPage())]),
          StatefulShellBranch(routes: [GoRoute(path: AppRoutes.budgets, builder: (context, state) => const BudgetsPage())]),
          StatefulShellBranch(routes: [GoRoute(path: AppRoutes.reports, builder: (context, state) => const ReportsPage())]),
          StatefulShellBranch(routes: [GoRoute(path: AppRoutes.profile, builder: (context, state) => const ProfilePage())]),
        ],
      ),
      GoRoute(path: AppRoutes.settings, builder: (context, state) => const SettingsPage()),
    ],
  );
});
