import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../finance/domain/finance_calculator.dart';
import '../../finance/domain/finance_models.dart';
import '../../finance/domain/money.dart';
import '../../finance/presentation/format_helpers.dart';

/// One slim row: this month's net cash flow (income minus expenses, no transfers).
class NetCashFlowCard extends StatelessWidget {
  const NetCashFlowCard({super.key, required this.transactions, required this.currency});
  final List<MoneyTransaction> transactions;
  final String currency;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final range = monthRange(DateTime.now());
    final net = summarize(transactions, currency: currency, from: range.from, toExclusive: range.toExclusive).netMinor;
    final color = net < 0 ? AppColors.expenseText(theme.brightness) : theme.colorScheme.onSurface;

    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: Space.lg, vertical: Space.md),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(l10n.netCashFlow, style: theme.textTheme.titleSmall),
                  Text(l10n.thisMonth, style: theme.textTheme.bodySmall),
                ],
              ),
            ),
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  formatMinor(net, currency, locale: languageCodeOf(context)),
                  style: theme.textTheme.titleMedium?.copyWith(color: color, fontWeight: FontWeight.w800),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
