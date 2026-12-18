import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../budgets/budget_data.dart';
import '../../budgets/budget_summary.dart';
import '../../finance/application/finance_providers.dart';
import '../../finance/domain/money.dart';
import '../../finance/presentation/format_helpers.dart';
import '../../../shared/widgets/ui.dart';

/// Overall budget for the month from the real budgets and transactions.
/// Loading and error states keep the card's height so nothing jumps.
class MonthlyBudgetCard extends ConsumerWidget {
  const MonthlyBudgetCard({super.key, required this.data, required this.currency});
  final FinanceData data;
  final String currency;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final budgets = ref.watch(budgetsProvider);

    Widget shell(Widget child, {VoidCallback? onTap}) => Card(
          child: InkWell(
            onTap: onTap,
            child: Padding(padding: const EdgeInsets.all(Space.lg), child: child),
          ),
        );

    final list = budgets.value;
    if (list == null) {
      if (budgets.hasError) {
        return shell(
          Row(
            children: [
              Icon(Icons.error_outline, size: Sizes.icon, color: theme.colorScheme.error),
              const SizedBox(width: Space.md),
              Expanded(child: Text(l10n.loadError, style: theme.textTheme.bodyMedium)),
            ],
          ),
        );
      }
      return shell(const SizedBox(height: 74));
    }

    final summary = summarizeBudgets(list, data.transactions, DateTime.now(), currency);
    if (summary == null) {
      return shell(
        Row(
          children: [
            const IconBadge(icon: Icons.pie_chart_outline, size: 40),
            const SizedBox(width: Space.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(l10n.monthlyBudget, style: theme.textTheme.titleSmall),
                  Text(l10n.budgetEmpty, style: theme.textTheme.bodySmall),
                ],
              ),
            ),
            Text(
              l10n.manageBudgets,
              style: TextStyle(color: AppColors.accent(theme.brightness), fontWeight: FontWeight.w600, fontSize: 13.5),
            ),
          ],
        ),
        onTap: () => context.go(AppRoutes.budgets),
      );
    }

    final lang = languageCodeOf(context);
    String money(int v) => formatMinor(v, currency, locale: lang);
    final status = summary.isOver
        ? theme.colorScheme.error
        : summary.percent >= 75
            ? AppColors.warning
            : AppColors.accent(theme.brightness);

    return shell(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(l10n.monthlyBudget, style: theme.textTheme.titleSmall)),
              Text('${summary.percent}%', style: TextStyle(color: status, fontWeight: FontWeight.w800)),
            ],
          ),
          const SizedBox(height: Space.xs),
          Text(
            l10n.budgetSpent(money(summary.spentMinor), money(summary.totalMinor), summary.percent),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: Space.md),
          BudgetProgressIndicator(
            fraction: summary.fraction,
            color: status,
            semanticLabel: l10n.budgetSpent(money(summary.spentMinor), money(summary.totalMinor), summary.percent),
          ),
          const SizedBox(height: Space.sm),
          Text(
            summary.isOver
                ? l10n.budgetOver(money(-summary.remainingMinor))
                : l10n.budgetLeft(money(summary.remainingMinor)),
            style: theme.textTheme.bodySmall?.copyWith(color: summary.isOver ? status : null),
          ),
        ],
      ),
      onTap: () => context.go(AppRoutes.budgets),
    );
  }
}

/// Slim animated progress bar with a gradient fill and a small end marker.
class BudgetProgressIndicator extends StatelessWidget {
  const BudgetProgressIndicator({super.key, required this.fraction, required this.color, this.semanticLabel});
  final double fraction;
  final Color color;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    const height = 8.0;
    final track = Theme.of(context).colorScheme.surfaceContainerHighest;
    return Semantics(
      label: semanticLabel,
      value: '${(fraction * 100).round()}%',
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: fraction),
        duration: Motion.reduced(context) ? Duration.zero : Motion.slow,
        curve: Motion.curve,
        builder: (context, value, _) => LayoutBuilder(
          builder: (context, constraints) {
            final fill = constraints.maxWidth * value;
            return SizedBox(
              height: height + 6,
              child: Stack(
                alignment: Alignment.centerLeft,
                children: [
                  Container(
                    height: height,
                    decoration: BoxDecoration(color: track, borderRadius: BorderRadius.circular(Radii.pill)),
                  ),
                  Container(
                    height: height,
                    width: fill,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(Radii.pill),
                      gradient: LinearGradient(colors: [color.withValues(alpha: 0.55), color]),
                    ),
                  ),
                  if (value > 0.02)
                    Positioned(
                      left: (fill - 7).clamp(0.0, constraints.maxWidth - 14),
                      child: Container(
                        width: 14,
                        height: 14,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: color,
                          border: Border.all(color: Theme.of(context).colorScheme.surface, width: 2),
                        ),
                      ),
                    ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
