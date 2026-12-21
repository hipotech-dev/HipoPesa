import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../finance/domain/finance_calculator.dart';
import '../../finance/domain/finance_models.dart';
import '../../finance/domain/money.dart';
import '../../finance/presentation/format_helpers.dart';

/// This month's income and expenses side by side. Transfers are excluded by
/// [summarize]; only the selected currency is counted.
class IncomeExpenseSummary extends StatelessWidget {
  const IncomeExpenseSummary({super.key, required this.transactions, required this.currency});
  final List<MoneyTransaction> transactions;
  final String currency;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final lang = languageCodeOf(context);
    final brightness = Theme.of(context).brightness;
    final range = monthRange(DateTime.now());
    final s = summarize(transactions, currency: currency, from: range.from, toExclusive: range.toExclusive);

    // IntrinsicHeight: this sits in a scrolling column (unbounded height), where a
    // stretched Row would be forced to infinite height. It keeps both cards equally tall.
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: FinancialMetricCard(
              icon: Icons.south_west,
              color: AppColors.incomeText(brightness),
              label: l10n.income,
              amount: formatMinor(s.incomeMinor, currency, locale: lang),
            ),
          ),
          const SizedBox(width: Space.sm + 2),
          Expanded(
            child: FinancialMetricCard(
              icon: Icons.north_east,
              color: AppColors.expenseText(brightness),
              label: l10n.expense,
              amount: formatMinor(s.expenseMinor, currency, locale: lang),
            ),
          ),
        ],
      ),
    );
  }
}

/// Compact card: coloured round icon, label and amount.
class FinancialMetricCard extends StatelessWidget {
  const FinancialMetricCard({
    super.key,
    required this.icon,
    required this.color,
    required this.label,
    required this.amount,
  });
  final IconData icon;
  final Color color;
  final String label;
  final String amount;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: Space.md, vertical: Space.sm + 2),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(Radii.md),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(shape: BoxShape.circle, color: color.withValues(alpha: 0.14)),
            child: Icon(icon, size: 17, color: color),
          ),
          const SizedBox(width: Space.sm + 2),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodySmall),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    amount,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
