import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../shared/widgets/ui.dart';
import '../../finance/application/finance_providers.dart';
import '../../finance/domain/default_categories.dart';
import '../../finance/domain/finance_calculator.dart';
import '../../finance/domain/finance_models.dart';
import '../../finance/domain/money.dart';
import '../../finance/presentation/format_helpers.dart';
import 'dashboard_section_header.dart';

/// The latest five transactions, newest first, each opening its detail page.
class RecentTransactionsSection extends StatelessWidget {
  const RecentTransactionsSection({super.key, required this.data, this.limit = 5});
  final FinanceData data;
  final int limit;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final recent = sortTransactions(data.transactions, TxSort.newest).take(limit).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DashboardSectionHeader(
          title: l10n.recentTransactions,
          actionLabel: l10n.viewAll,
          onAction: () => context.go(AppRoutes.transactions),
        ),
        const SizedBox(height: Space.sm),
        if (recent.isEmpty)
          EmptyState(
            icon: Icons.receipt_long_outlined,
            title: l10n.noTransactionsTitle,
            body: l10n.noTransactionsBody,
          )
        else
          Card(
            child: Column(
              children: [
                for (var i = 0; i < recent.length; i++) ...[
                  if (i > 0) const Divider(indent: Space.lg + 40 + Space.md, endIndent: Space.lg, height: 1),
                  DashboardTransactionTile(
                    tx: recent[i],
                    accountName: data.accountById(recent[i].accountId)?.name ?? '',
                    toAccountName: data.accountById(recent[i].toAccountId)?.name,
                    onTap: () => context.push(AppRoutes.transaction(recent[i].id)),
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }
}

/// Row: category icon, title and subtitle on the left; amount and date/time on the right.
class DashboardTransactionTile extends StatelessWidget {
  const DashboardTransactionTile({
    super.key,
    required this.tx,
    required this.accountName,
    required this.onTap,
    this.toAccountName,
  });
  final MoneyTransaction tx;
  final String accountName;
  final String? toAccountName;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final lang = languageCodeOf(context);
    final category = categoryById(tx.categoryId);
    final categoryName = category?.nameFor(lang);
    final isTransfer = tx.type == TxType.transfer;

    final title = tx.title.isNotEmpty ? tx.title : (categoryName ?? txTypeLabel(l10n, tx.type));
    final subtitle = isTransfer
        ? '$accountName \u2192 ${toAccountName ?? ''}'
        : (tx.title.isNotEmpty && categoryName != null ? categoryName : accountName);

    final (String sign, Color color, IconData typeIcon) = switch (tx.type) {
      TxType.income => ('+', AppColors.incomeText(theme.brightness), Icons.south_west),
      TxType.expense => ('-', AppColors.expenseText(theme.brightness), Icons.north_east),
      TxType.transfer => ('', theme.colorScheme.onSurface, Icons.swap_horiz),
    };
    final amount = '$sign${formatMinor(tx.amountMinor, tx.currency, locale: lang)}';

    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 64),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: Space.lg, vertical: Space.md),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: (isTransfer ? theme.colorScheme.onSurfaceVariant : color).withValues(alpha: 0.13),
                  borderRadius: BorderRadius.circular(Radii.md),
                ),
                child: Icon(
                  category?.icon ?? typeIcon,
                  size: Sizes.icon,
                  color: isTransfer ? theme.colorScheme.onSurfaceVariant : color,
                ),
              ),
              const SizedBox(width: Space.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall,
                    ),
                    Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodySmall),
                  ],
                ),
              ),
              const SizedBox(width: Space.md),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 132),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerRight,
                      child: Text(
                        amount,
                        style: TextStyle(
                          color: color,
                          fontWeight: FontWeight.w700,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                    Text(
                      isTransfer
                          ? '${l10n.transfer} \u00B7 ${formatRelativeDateTime(context, tx.occurredAt)}'
                          : formatRelativeDateTime(context, tx.occurredAt),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(fontSize: 11.5),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
