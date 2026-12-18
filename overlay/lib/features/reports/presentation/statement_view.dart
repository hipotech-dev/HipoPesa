import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../shared/widgets/ui.dart';
import '../../finance/domain/finance_models.dart';
import '../../finance/domain/money.dart';
import '../domain/report_period.dart';
import '../domain/statement.dart';
import '../domain/statement_labels.dart';
import 'statement_labels_l10n.dart';

/// On-screen preview of a statement. It shows exactly the figures that go into
/// the PDF and CSV, because all three read the same [Statement].
class StatementView extends StatelessWidget {
  const StatementView({super.key, required this.statement, required this.lang});
  final Statement statement;
  final String lang;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final labels = statementLabelsFor(l10n);
    final theme = Theme.of(context);
    final s = statement;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SurfaceCard(child: _Header(statement: s, labels: labels, lang: lang)),
        const SizedBox(height: Space.lg),
        SurfaceCard(child: StatementSummaryGrid(statement: s, labels: labels, lang: lang)),
        const SizedBox(height: Space.lg),
        SurfaceCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(labels.transactions, style: theme.textTheme.titleMedium),
              const SizedBox(height: Space.md),
              if (s.isEmpty)
                Text(labels.noTransactions, style: theme.textTheme.bodyMedium)
              else
                for (final r in s.rows) _RowTile(row: r, statement: s, labels: labels, lang: lang),
            ],
          ),
        ),
        if (s.expenseByCategory.isNotEmpty) ...[
          const SizedBox(height: Space.lg),
          _CategoryCard(title: labels.spendingByCategory, items: s.expenseByCategory, color: AppColors.expense, currency: s.currency, labels: labels, lang: lang),
        ],
        if (s.incomeByCategory.isNotEmpty) ...[
          const SizedBox(height: Space.lg),
          _CategoryCard(title: labels.incomeBreakdown, items: s.incomeByCategory, color: AppColors.income, currency: s.currency, labels: labels, lang: lang),
        ],
        if (s.daily.isNotEmpty) ...[
          const SizedBox(height: Space.lg),
          SurfaceCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(labels.dailyTotals, style: theme.textTheme.titleMedium),
                const SizedBox(height: Space.md),
                for (final d in s.daily)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: Space.xs),
                    child: Row(
                      children: [
                        Expanded(child: Text(DateFormat.yMMMd(lang).format(d.date))),
                        Text(
                          '+${formatMinor(d.incomeMinor, s.currency, locale: lang)}  -${formatMinor(d.expenseMinor, s.currency, locale: lang)}',
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
        if (s.budgets.isNotEmpty) ...[
          const SizedBox(height: Space.lg),
          SurfaceCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(labels.budgetPerformance, style: theme.textTheme.titleMedium),
                const SizedBox(height: Space.md),
                for (final b in s.budgets)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: Space.xs),
                    child: Row(
                      children: [
                        Expanded(child: Text(statementCategoryName(b.category, lang, labels))),
                        Text(
                          '${formatMinor(b.spentMinor, s.currency, locale: lang)} / ${formatMinor(b.limitMinor, s.currency, locale: lang)}',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: b.remainingMinor < 0 ? theme.colorScheme.error : null,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
        if (s.savings.isNotEmpty) ...[
          const SizedBox(height: Space.lg),
          SurfaceCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(labels.savingsSummary, style: theme.textTheme.titleMedium),
                const SizedBox(height: Space.md),
                for (final a in s.savings)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: Space.xs),
                    child: Row(
                      children: [
                        Expanded(child: Text(a.name)),
                        Text(
                          '${formatMinor(a.openingMinor, s.currency, locale: lang)} \u2192 ${formatMinor(a.closingMinor, s.currency, locale: lang)}',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
        const SizedBox(height: Space.lg),
        Text(labels.disclaimer, style: theme.textTheme.bodySmall),
      ],
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.statement, required this.labels, required this.lang});
  final Statement statement;
  final StatementLabels labels;
  final String lang;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = statement;
    final stamp = DateFormat.yMMMd(lang).add_Hm().format(s.generatedAt);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(labels.title, style: theme.textTheme.titleLarge),
        const SizedBox(height: Space.xs),
        Text(formatRange(s.range, lang), style: theme.textTheme.titleMedium),
        const SizedBox(height: Space.md),
        Text(
          [
            if ((s.userName ?? '').isNotEmpty) '${labels.preparedFor}: ${s.userName}',
            '${labels.account}: ${s.accountName ?? labels.allAccounts}',
            '${labels.currency}: ${s.currency}',
            '${labels.generatedOn}: $stamp',
          ].join('\n'),
          style: theme.textTheme.bodySmall,
        ),
      ],
    );
  }
}

/// Opening, income, expenses, net and closing figures.
class StatementSummaryGrid extends StatelessWidget {
  const StatementSummaryGrid({super.key, required this.statement, required this.labels, required this.lang});
  final Statement statement;
  final StatementLabels labels;
  final String lang;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = statement;
    String money(int v) => formatMinor(v, s.currency, locale: lang);
    Widget item(String label, int value, {Color? color}) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: theme.textTheme.bodySmall),
            const SizedBox(height: Space.xs),
            Text(
              money(value),
              style: theme.textTheme.titleMedium?.copyWith(color: color, fontFeatures: const [FontFeature.tabularFigures()]),
            ),
          ],
        );
    final items = [
      item(labels.opening, s.openingMinor),
      item(labels.totalIncome, s.incomeMinor, color: AppColors.incomeText(theme.brightness)),
      item(labels.totalExpenses, s.expenseMinor, color: AppColors.expenseText(theme.brightness)),
      item(labels.netCashFlow, s.netMinor,
          color: s.netMinor < 0 ? AppColors.expenseText(theme.brightness) : AppColors.incomeText(theme.brightness)),
      if (s.transferNetMinor != 0) item(labels.transfersNet, s.transferNetMinor),
      item(labels.closing, s.closingMinor),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 640 ? 3 : 2;
        final width = (constraints.maxWidth - Space.lg * (columns - 1)) / columns;
        return Wrap(
          spacing: Space.lg,
          runSpacing: Space.lg,
          children: [for (final i in items) SizedBox(width: width, child: i)],
        );
      },
    );
  }
}

class _RowTile extends StatelessWidget {
  const _RowTile({required this.row, required this.statement, required this.labels, required this.lang});
  final StatementRow row;
  final Statement statement;
  final StatementLabels labels;
  final String lang;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = statement.currency;
    final (String amount, Color? color) = switch (row.tx.type) {
      TxType.income => ('+${formatMinor(row.incomeMinor, c, locale: lang)}', AppColors.incomeText(theme.brightness)),
      TxType.expense => ('-${formatMinor(row.expenseMinor, c, locale: lang)}', AppColors.expenseText(theme.brightness)),
      TxType.transfer => (
          row.transferMinor == 0 ? formatMinor(row.tx.amountMinor, c, locale: lang) : formatMinor(row.transferMinor, c, locale: lang),
          null
        ),
    };
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: Space.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(statementRowTitle(row, lang, labels), maxLines: 2, overflow: TextOverflow.ellipsis),
                Text(
                  '${DateFormat.yMMMd(lang).format(row.tx.occurredAt.toLocal())} \u00B7 ${labels.typeLabel(row.tx.type)}',
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
          const SizedBox(width: Space.md),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(amount, style: TextStyle(color: color, fontWeight: FontWeight.w700, fontFeatures: const [FontFeature.tabularFigures()])),
              Text(formatMinor(row.balanceMinor, c, locale: lang), style: theme.textTheme.bodySmall),
            ],
          ),
        ],
      ),
    );
  }
}

class _CategoryCard extends StatelessWidget {
  const _CategoryCard({
    required this.title,
    required this.items,
    required this.color,
    required this.currency,
    required this.labels,
    required this.lang,
  });
  final String title;
  final List<CategoryTotal> items;
  final Color color;
  final String currency;
  final StatementLabels labels;
  final String lang;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: theme.textTheme.titleMedium),
          const SizedBox(height: Space.md),
          for (final item in items)
            Padding(
              padding: const EdgeInsets.only(bottom: Space.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(child: Text(statementCategoryName(item.categoryId, lang, labels))),
                      Text(
                        '${formatMinor(item.totalMinor, currency, locale: lang)} \u00B7 ${formatTenths(item.tenthsOfPercent)}',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                  const SizedBox(height: Space.xs),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: item.tenthsOfPercent / 1000,
                      minHeight: 6,
                      color: color,
                      backgroundColor: color.withValues(alpha: 0.15),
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
