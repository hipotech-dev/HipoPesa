import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/firebase/firebase_bootstrap.dart';
import '../../core/router/app_router.dart';
import '../../core/settings/settings_controller.dart';
import '../../core/theme/app_tokens.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../shared/widgets/ui.dart';
import '../auth/application/auth_controller.dart';
import '../finance/application/finance_providers.dart';
import '../profile/profile_photo.dart';
import 'widgets/account_card_stack.dart';
import 'widgets/balance_card.dart';
import 'widgets/dashboard_header.dart';
import 'widgets/dashboard_skeleton.dart';
import 'widgets/income_expense_summary.dart';
import 'widgets/monthly_budget_card.dart';
import 'widgets/net_cash_flow_card.dart';
import 'widgets/quick_actions.dart';
import 'widgets/recent_transactions.dart';
import 'widgets/trend_card.dart';

/// Content width from which the dashboard splits into two columns.
const _twoColumnWidth = 860.0;

/// Phones and tablets keep one column, capped so cards are never stretched.
const _singleColumnMaxWidth = 720.0;

class HomePage extends ConsumerWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final firebaseReady = ref.watch(firebaseReadyProvider);
    final currency = ref.watch(settingsControllerProvider.select((s) => s.defaultCurrency));
    final name = ref.watch(authControllerProvider.select((s) => s.user?.displayName?.trim() ?? ''));
    final finance = ref.watch(financeProvider);
    final data = finance.value;
    final gutter = Breakpoints.isDesktop(context) ? Space.xxl : Space.lg;

    final Widget body;
    if (data != null) {
      body = _Dashboard(data: data, currency: currency);
    } else if (finance.hasError) {
      body = StatusBanner(text: l10n.loadError);
    } else {
      body = const DashboardSkeleton();
    }

    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(gutter, Space.sm, gutter, Space.lg),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1200),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                DashboardHeader(name: name, photo: ref.watch(profilePhotoProvider)),
                SizedBox(height: Breakpoints.isDesktop(context) ? Space.lg : Space.md),
                body,
                if (!firebaseReady)
                  Padding(
                    padding: const EdgeInsets.only(top: Space.lg),
                    child: Card(
                      child: ListTile(
                        leading: const Icon(Icons.cloud_off_outlined),
                        title: Text(l10n.firebaseNotConfigured),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Dashboard extends StatelessWidget {
  const _Dashboard({required this.data, required this.currency});
  final FinanceData data;
  final String currency;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    if (data.accounts.isEmpty) {
      return EmptyState(
        icon: Icons.account_balance_wallet_outlined,
        headline: l10n.welcomeHeadline,
        title: l10n.noAccountsTitle,
        body: l10n.noAccountsBody,
        action: FilledButton(onPressed: () => context.push(AppRoutes.newAccount), child: Text(l10n.addAccount)),
      );
    }

    final balance = BalanceCard(data: data, currency: currency);
    final summary = IncomeExpenseSummary(transactions: data.transactions, currency: currency);
    final actions = DashboardQuickActions(data: data);
    final budget = MonthlyBudgetCard(data: data, currency: currency);
    final recent = RecentTransactionsSection(data: data);
    final net = NetCashFlowCard(transactions: data.transactions, currency: currency);
    final trend = TrendCard.fromData(data, currency);
    final accounts = AccountCardStack(data: data);

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= _twoColumnWidth) {
          // Primary column: balance, income/expense, recent activity.
          // Secondary column: actions, budget and the analytical cards.
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 3,
                child: _stagger([balance, accounts, summary, recent]),
              ),
              const SizedBox(width: Space.xl),
              Expanded(
                flex: 2,
                child: _stagger([
                  actions,
                  budget,
                  net,
                  ?trend,
                ], offset: 1),
              ),
            ],
          );
        }

        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: _singleColumnMaxWidth),
            child: _stagger(
              [
                balance,
                accounts,
                summary,
                actions,
                budget,
                recent,
                net,
                ?trend,
              ],
              gap: Space.md,
            ),
          ),
        );
      },
    );
  }

  /// Vertical stack with even spacing and a gentle staggered entrance.
  static Widget _stagger(List<Widget> children, {int offset = 0, double gap = Space.lg}) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < children.length; i++) ...[
            FadeIn(order: i + offset, child: children[i]),
            if (i < children.length - 1) SizedBox(height: gap),
          ],
        ],
      );
}
