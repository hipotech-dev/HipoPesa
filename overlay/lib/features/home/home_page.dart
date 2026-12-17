import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/firebase/firebase_bootstrap.dart';
import '../../core/router/app_router.dart';
import '../../core/settings/settings_controller.dart';
import '../../core/theme/app_colors.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../shared/widgets/app_page.dart';
import '../../shared/widgets/async_body.dart';
import '../finance/application/finance_providers.dart';
import '../finance/domain/finance_calculator.dart';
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

    return AppPage(
      title: l10n.navHome,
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
    final theme = Theme.of(context);
    final lang = languageCodeOf(context);

    if (data.accounts.isEmpty) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l10n.welcomeHeadline, style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: 16),
              Text(l10n.noAccountsTitle, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Text(l10n.noAccountsBody),
              const SizedBox(height: 16),
              FilledButton(onPressed: () => context.push(AppRoutes.newAccount), child: Text(l10n.addAccount)),
            ],
          ),
        ),
      );
    }

    final inCurrency = data.accounts.where((a) => a.currency == currency).toList();
    final others = data.accounts.where((a) => a.currency != currency).toList();
    final range = monthRange(DateTime.now());
    final summary = summarize(data.transactions, currency: currency, from: range.from, toExclusive: range.toExclusive);
    final recent = sortTransactions(data.transactions, TxSort.newest).take(5).toList();
    final brightness = theme.brightness;

    Widget row(String label, String value, {Color? color}) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(
            children: [
              Expanded(child: Text(label)),
              Text(value, style: TextStyle(fontWeight: FontWeight.w700, color: color)),
            ],
          ),
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (inCurrency.isNotEmpty) ...[
                  Text(l10n.totalBalance, style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
                  const SizedBox(height: 4),
                  Text(
                    formatMinor(totalBalance(inCurrency, data.balances, currency), currency, locale: lang),
                    style: theme.textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w800),
                  ),
                ],
                if (others.isNotEmpty) ...[
                  if (inCurrency.isNotEmpty) const SizedBox(height: 16),
                  Text(l10n.otherCurrencies, style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
                  const SizedBox(height: 4),
                  for (final a in others) row(a.name, formatMinor(data.balances[a.id] ?? 0, a.currency, locale: lang)),
                ],
                const SizedBox(height: 12),
                Text(l10n.manualBalanceNote, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l10n.thisMonth, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                row(l10n.income, formatMinor(summary.incomeMinor, currency, locale: lang), color: AppColors.incomeText(brightness)),
                row(l10n.expense, formatMinor(summary.expenseMinor, currency, locale: lang), color: AppColors.expenseText(brightness)),
                const Divider(),
                row(l10n.netCashFlow, formatMinor(summary.netMinor, currency, locale: lang)),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            FilledButton.icon(
              onPressed: () => context.push('${AppRoutes.newTransaction}?type=income'),
              icon: const Icon(Icons.add),
              label: Text(l10n.addIncome),
            ),
            FilledButton.tonalIcon(
              onPressed: () => context.push('${AppRoutes.newTransaction}?type=expense'),
              icon: const Icon(Icons.remove),
              label: Text(l10n.addExpense),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: Text(l10n.recentTransactions, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
            ),
            TextButton(onPressed: () => context.go(AppRoutes.transactions), child: Text(l10n.viewAll)),
          ],
        ),
        if (recent.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(l10n.noTransactionsBody),
          )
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
