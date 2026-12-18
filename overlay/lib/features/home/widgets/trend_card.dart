import 'dart:math' as math;

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../shared/widgets/ui.dart';
import '../../finance/application/finance_providers.dart';
import '../../finance/domain/finance_calculator.dart';
import '../../finance/domain/money.dart';
import '../../finance/presentation/format_helpers.dart';

typedef TrendMonth = ({DateTime month, int income, int expense});

/// Income and expenses for the last six months, from recorded transactions only.
class TrendCard extends StatelessWidget {
  const TrendCard({super.key, required this.months, required this.currency});
  final List<TrendMonth> months;
  final String currency;

  /// Null when there is nothing to draw.
  static TrendCard? fromData(FinanceData data, String currency) {
    final now = DateTime.now();
    final months = <TrendMonth>[
      for (var back = 5; back >= 0; back--)
        () {
          final range = monthRange(DateTime(now.year, now.month - back));
          final s = summarize(data.transactions, currency: currency, from: range.from, toExclusive: range.toExclusive);
          return (month: range.from, income: s.incomeMinor, expense: s.expenseMinor);
        }(),
    ];
    if (months.every((m) => m.income == 0 && m.expense == 0)) return null;
    return TrendCard(months: months, currency: currency);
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
