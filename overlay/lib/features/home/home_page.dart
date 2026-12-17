import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/firebase/firebase_bootstrap.dart';
import '../../core/router/app_router.dart';
import '../../core/settings/settings_controller.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_tokens.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../shared/widgets/app_page.dart';
import '../../shared/widgets/async_body.dart';
import '../../shared/widgets/brand_logo.dart';
import '../../shared/widgets/ui.dart';
import '../auth/application/auth_controller.dart';
import '../finance/application/finance_providers.dart';
import '../finance/domain/finance_calculator.dart';
import '../finance/domain/finance_models.dart';
import '../finance/domain/money.dart';
import '../finance/presentation/format_helpers.dart';
import '../finance/presentation/tx_tile.dart';

class HomePage extends ConsumerWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final firebaseReady = ref.watch(firebaseReadyProvider);
    final currency = ref.watch(settingsControllerProvider.select((s) => s.defaultCurrency));
    final name = ref.watch(authControllerProvider).user?.displayName?.trim() ?? '';

    return AppPage(
      title: l10n.navHome,
      subtitle: name.isEmpty ? l10n.greetingPlain : l10n.greeting(name.split(' ').first),
      leading: Breakpoints.isDesktop(context) ? null : const BrandMark(size: 40),
      children: [
        AsyncBody(
          value: ref.watch(financeProvider),
          builder: (context, data) => _Dashboard(data: data, currency: currency),
        ),
        if (!firebaseReady)
          Card(
            child: ListTile(
              leading: const Icon(Icons.cloud_off_outlined),
              title: Text(l10n.firebaseNotConfigured),
            ),
          ),
      ],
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

    final balance = _BalanceCard(data: data, currency: currency);
    // With a single account its balance IS the total, so don't repeat it.
    final accounts = data.accounts.length > 1 ? _AccountsOverview(data: data) : null;
    final actions = _QuickActions(canTransfer: data.accounts.length > 1);
    final month = _MonthCard(data: data, currency: currency);
    final trend = _TrendCard.fromData(data, currency);
    final recent = _Recent(data: data);
    const gap = SizedBox(height: Space.lg);

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 860) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 3,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [balance, gap, if (accounts != null) ...[accounts, gap], recent],
                ),
              ),
              const SizedBox(width: Space.lg),
              Expanded(
                flex: 2,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [actions, gap, month, if (trend != null) ...[gap, trend]],
                ),
              ),
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            balance,
            gap,
            if (accounts != null) ...[accounts, gap],
            month,
            gap,
            actions,
            gap,
            if (trend != null) ...[trend, gap],
            recent,
          ],
        );
      },
    );
  }
}

class _BalanceCard extends StatelessWidget {
  const _BalanceCard({required this.data, required this.currency});
  final FinanceData data;
  final String currency;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final lang = languageCodeOf(context);
    final inCurrency = data.accounts.where((a) => a.currency == currency).toList();
    final others = data.accounts.where((a) => a.currency != currency).toList();
    const faded = Color(0xB3FFFFFF);
    const label = TextStyle(color: faded, fontWeight: FontWeight.w500);

    // Always navy, in both themes, so the headline figure reads as the brand card.
    return Container(
      padding: const EdgeInsets.all(Space.xl),
      decoration: BoxDecoration(
        color: const Color(0xFF10243A),
        borderRadius: BorderRadius.circular(Radii.xl),
        border: Border.all(color: AppColors.emerald.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (inCurrency.isNotEmpty) ...[
            Text(l10n.totalBalance, style: label),
            const SizedBox(height: Space.sm),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                formatMinor(totalBalance(inCurrency, data.balances, currency), currency, locale: lang),
                style: const TextStyle(
                  color: AppColors.white,
                  fontSize: 38,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -1,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ],
          if (others.isNotEmpty) ...[
            if (inCurrency.isNotEmpty) const SizedBox(height: Space.lg),
            Text(l10n.otherCurrencies, style: label),
            const SizedBox(height: Space.xs),
            // With several accounts, their balances are listed in the overview below.
            if (data.accounts.length == 1)
              Text(
                formatMinor(data.balances[others.first.id] ?? 0, others.first.currency, locale: lang),
                style: const TextStyle(color: AppColors.white, fontSize: 28, fontWeight: FontWeight.w800),
              )
            else
              Text(
                others.map((a) => a.currency).toSet().join('  \u00B7  '),
                style: const TextStyle(color: AppColors.white, fontWeight: FontWeight.w700),
              ),
          ],
          const SizedBox(height: Space.lg),
          Text(l10n.manualBalanceNote, style: const TextStyle(color: faded, fontSize: 12)),
        ],
      ),
    );
  }
}

class _AccountsOverview extends StatelessWidget {
  const _AccountsOverview({required this.data});
  final FinanceData data;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final lang = languageCodeOf(context);
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(
          title: l10n.yourAccounts,
          action: TextButton(onPressed: () => context.push(AppRoutes.accounts), child: Text(l10n.viewAll)),
        ),
        const SizedBox(height: Space.sm),
        LayoutBuilder(
          builder: (context, constraints) {
            final columns = constraints.maxWidth >= 620 ? 3 : (constraints.maxWidth >= 340 ? 2 : 1);
            final width = (constraints.maxWidth - Space.md * (columns - 1)) / columns;
            return Wrap(
              spacing: Space.md,
              runSpacing: Space.md,
              children: [
                for (final a in data.accounts)
                  SizedBox(
                    width: width,
                    child: Card(
                      child: InkWell(
                        onTap: () => context.push(AppRoutes.account(a.id)),
                        child: Padding(
                          padding: const EdgeInsets.all(Space.lg),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              IconBadge(icon: accountTypeIcon(a.type), size: 36),
                              const SizedBox(height: Space.md),
                              Text(a.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodySmall),
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  formatMinor(data.balances[a.id] ?? 0, a.currency, locale: lang),
                                  style: theme.textTheme.titleMedium,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _QuickActions extends StatelessWidget {
  const _QuickActions({required this.canTransfer});
  final bool canTransfer;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    void add(TxType type) => context.push('${AppRoutes.newTransaction}?type=${type.name}');

    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader(title: l10n.quickActions),
          const SizedBox(height: Space.md),
          Wrap(
            spacing: Space.md,
            runSpacing: Space.md,
            children: [
              FilledButton.icon(
                onPressed: () => add(TxType.income),
                icon: const Icon(Icons.add),
                label: Text(l10n.addIncome),
              ),
              FilledButton.tonalIcon(
                onPressed: () => add(TxType.expense),
                icon: const Icon(Icons.remove),
                label: Text(l10n.addExpense),
              ),
              if (canTransfer)
                OutlinedButton.icon(
                  onPressed: () => add(TxType.transfer),
                  icon: const Icon(Icons.swap_horiz),
                  label: Text(l10n.transfer),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MonthCard extends StatelessWidget {
  const _MonthCard({required this.data, required this.currency});
  final FinanceData data;
  final String currency;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final lang = languageCodeOf(context);
    final range = monthRange(DateTime.now());
    final summary = summarize(data.transactions, currency: currency, from: range.from, toExclusive: range.toExclusive);

    Widget row(IconData icon, String label, int minor, Color color) => Padding(
          padding: const EdgeInsets.symmetric(vertical: Space.sm),
          child: Row(
            children: [
              IconBadge(icon: icon, color: color, size: 36),
              const SizedBox(width: Space.md),
              Expanded(child: Text(label)),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    formatMinor(minor, currency, locale: lang),
                    style: theme.textTheme.titleMedium?.copyWith(color: color),
                  ),
                ),
              ),
            ],
          ),
        );

    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader(title: l10n.thisMonth),
          const SizedBox(height: Space.sm),
          row(Icons.south_west, l10n.income, summary.incomeMinor, AppColors.incomeText(theme.brightness)),
          row(Icons.north_east, l10n.expense, summary.expenseMinor, AppColors.expenseText(theme.brightness)),
          const Padding(padding: EdgeInsets.symmetric(vertical: Space.sm), child: Divider()),
          row(Icons.account_balance, l10n.netCashFlow, summary.netMinor, theme.colorScheme.onSurface),
        ],
      ),
    );
  }
}

typedef _Month = ({DateTime month, int income, int expense});

/// Income and expenses for the last six months, from recorded transactions only.
class _TrendCard extends StatelessWidget {
  const _TrendCard({required this.months, required this.currency});
  final List<_Month> months;
  final String currency;

  /// Null when there is nothing to draw.
  static _TrendCard? fromData(FinanceData data, String currency) {
    final now = DateTime.now();
    final months = <_Month>[
      for (var back = 5; back >= 0; back--)
        () {
          final range = monthRange(DateTime(now.year, now.month - back));
          final s = summarize(data.transactions, currency: currency, from: range.from, toExclusive: range.toExclusive);
          return (month: range.from, income: s.incomeMinor, expense: s.expenseMinor);
        }(),
    ];
    if (months.every((m) => m.income == 0 && m.expense == 0)) return null;
    return _TrendCard(months: months, currency: currency);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final lang = languageCodeOf(context);
    final peak = months.fold(1, (p, m) => math.max(p, math.max(m.income, m.expense)));
    const chartHeight = 120.0;

    Widget bar(int minor, Color color, String label) => Tooltip(
          message: '$label: ${formatMinor(minor, currency, locale: lang)}',
          child: AnimatedContainer(
            duration: Motion.slow,
            curve: Motion.curve,
            width: 10,
            height: minor == 0 ? 2 : math.max(4.0, chartHeight * minor / peak),
            decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(4)),
          ),
        );

    Widget legend(Color color, String label) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.circle, size: 10, color: color),
            const SizedBox(width: Space.xs),
            Text(label, style: theme.textTheme.bodySmall),
          ],
        );

    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader(title: l10n.last6Months),
          const SizedBox(height: Space.lg),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (final m in months)
                Expanded(
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          bar(m.income, AppColors.income, l10n.income),
                          const SizedBox(width: 3),
                          bar(m.expense, AppColors.expense, l10n.expense),
                        ],
                      ),
                      const SizedBox(height: Space.sm),
                      Text(
                        DateFormat.MMM(lang).format(m.month),
                        maxLines: 1,
                        overflow: TextOverflow.clip,
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: Space.md),
          Wrap(
            spacing: Space.lg,
            children: [legend(AppColors.income, l10n.income), legend(AppColors.expense, l10n.expense)],
          ),
        ],
      ),
    );
  }
}

class _Recent extends StatelessWidget {
  const _Recent({required this.data});
  final FinanceData data;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final recent = sortTransactions(data.transactions, TxSort.newest).take(5).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(
          title: l10n.recentTransactions,
          action: TextButton(onPressed: () => context.go(AppRoutes.transactions), child: Text(l10n.viewAll)),
        ),
        const SizedBox(height: Space.sm),
        if (recent.isEmpty)
          SurfaceCard(child: Text(l10n.noTransactionsBody))
        else
          Card(
            child: Column(
              children: [
                for (final t in recent)
                  TxTile(
                    tx: t,
                    accountName: data.accountById(t.accountId)?.name ?? '',
                    toAccountName: data.accountById(t.toAccountId)?.name,
                    onTap: () => context.push(AppRoutes.transaction(t.id)),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}
