import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/router/app_router.dart';
import '../../core/theme/app_tokens.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../shared/widgets/app_page.dart';
import '../../shared/widgets/async_body.dart';
import '../../shared/widgets/ui.dart';
import '../finance/application/finance_providers.dart';
import '../finance/domain/money.dart';
import '../finance/presentation/format_helpers.dart';
import 'application/report_providers.dart';
import 'domain/report_period.dart';
import 'domain/statement_labels.dart';
import 'presentation/statement_actions.dart';
import 'presentation/statement_labels_l10n.dart';
import 'presentation/statement_view.dart';

String presetLabel(AppLocalizations l10n, ReportPreset p) => switch (p) {
      ReportPreset.today => l10n.presetToday,
      ReportPreset.yesterday => l10n.presetYesterday,
      ReportPreset.last7Days => l10n.presetLast7,
      ReportPreset.last30Days => l10n.presetLast30,
      ReportPreset.thisWeek => l10n.presetThisWeek,
      ReportPreset.lastWeek => l10n.presetLastWeek,
      ReportPreset.thisMonth => l10n.thisMonth,
      ReportPreset.lastMonth => l10n.presetLastMonth,
      ReportPreset.thisYear => l10n.presetThisYear,
      ReportPreset.lastYear => l10n.presetLastYear,
      ReportPreset.custom => l10n.presetCustom,
    };

class ReportsPage extends ConsumerWidget {
  const ReportsPage({super.key});

  Future<void> _pickRange(BuildContext context, WidgetRef ref) async {
    final selection = ref.read(reportSelectionProvider);
    final now = ref.read(clockProvider)();
    final today = dateOnly(now);
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: DateTime(today.year + 1, 12, 31),
      initialDateRange: selection.customStart != null && selection.customEnd != null
          ? DateTimeRange(start: selection.customStart!, end: selection.customEnd!)
          : null,
    );
    if (picked != null) ref.read(reportSelectionProvider.notifier).setCustomRange(picked.start, picked.end);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final lang = languageCodeOf(context);
    final selection = ref.watch(reportSelectionProvider);
    final range = ref.watch(reportRangeProvider);
    final currency = ref.watch(reportCurrencyProvider);

    return AppPage(
      title: l10n.navReports,
      subtitle: l10n.reportsSubtitle,
      maxWidth: 960,
      children: [
        AsyncBody(
          value: ref.watch(financeProvider),
          builder: (context, finance) {
            if (finance.accounts.isEmpty) {
              return EmptyState(
                icon: Icons.insert_chart_outlined,
                title: l10n.noAccountsTitle,
                body: l10n.noAccountsBody,
                action: FilledButton.icon(
                  onPressed: () => context.push(AppRoutes.newAccount),
                  icon: const Icon(Icons.add),
                  label: Text(l10n.addAccount),
                ),
              );
            }
            final currencies = {
              currency,
              for (final a in finance.accounts) a.currency,
            }.toList()
              ..sort();
            final accounts = [for (final a in finance.accounts) if (a.currency == currency) a];
            final accountValue = accounts.any((a) => a.id == selection.accountId) ? selection.accountId : null;
            final statement = ref.watch(statementProvider).value;

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SurfaceCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(l10n.periodHeading, style: theme.textTheme.titleMedium),
                      const SizedBox(height: Space.md),
                      Wrap(
                        spacing: Space.sm,
                        runSpacing: Space.sm,
                        children: [
                          for (final p in ReportPreset.values)
                            ChoiceChip(
                              label: Text(presetLabel(l10n, p)),
                              selected: selection.preset == p,
                              onSelected: (_) => p == ReportPreset.custom
                                  ? _pickRange(context, ref)
                                  : ref.read(reportSelectionProvider.notifier).setPreset(p),
                            ),
                        ],
                      ),
                      const SizedBox(height: Space.md),
                      if (range != null)
                        Row(
                          children: [
                            const Icon(Icons.date_range_outlined, size: 18),
                            const SizedBox(width: Space.sm),
                            Expanded(child: Text(formatRange(range, lang), style: theme.textTheme.bodyMedium)),
                            if (selection.preset == ReportPreset.custom)
                              TextButton(onPressed: () => _pickRange(context, ref), child: Text(l10n.pickDateRange)),
                          ],
                        )
                      else
                        Text(l10n.customRangeNeeded, style: theme.textTheme.bodyMedium),
                      const SizedBox(height: Space.lg),
                      Wrap(
                        spacing: Space.md,
                        runSpacing: Space.md,
                        children: [
                          if (currencies.length > 1)
                            SizedBox(
                              width: 160,
                              child: DropdownButtonFormField<String>(
                                key: ValueKey('currency-$currency'),
                                initialValue: currency,
                                decoration: InputDecoration(labelText: l10n.currency),
                                items: [for (final c in currencies) DropdownMenuItem(value: c, child: Text(c))],
                                onChanged: (v) {
                                  if (v != null) ref.read(reportSelectionProvider.notifier).setCurrency(v);
                                },
                              ),
                            ),
                          SizedBox(
                            width: 260,
                            child: DropdownButtonFormField<String?>(
                              key: ValueKey('account-$currency-$accountValue'),
                              initialValue: accountValue,
                              isExpanded: true,
                              decoration: InputDecoration(labelText: l10n.account),
                              items: [
                                DropdownMenuItem<String?>(value: null, child: Text(l10n.allAccounts)),
                                for (final a in accounts) DropdownMenuItem<String?>(value: a.id, child: Text(a.name, overflow: TextOverflow.ellipsis)),
                              ],
                              onChanged: (v) => ref.read(reportSelectionProvider.notifier).setAccount(v),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: Space.sm),
                      Text(l10n.reportCurrencyNote, style: theme.textTheme.bodySmall),
                    ],
                  ),
                ),
                const SizedBox(height: Space.lg),
                if (statement == null)
                  EmptyState(icon: Icons.date_range_outlined, title: l10n.customRangeNeeded)
                else ...[
                  SurfaceCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(l10n.stmtSummary, style: theme.textTheme.titleMedium),
                        const SizedBox(height: Space.lg),
                        StatementSummaryGrid(statement: statement, labels: statementLabelsFor(l10n), lang: lang),
                        if (statement.isEmpty) ...[
                          const SizedBox(height: Space.lg),
                          Text(l10n.noTxInPeriod, style: theme.textTheme.bodyMedium),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: Space.lg),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: FilledButton.tonalIcon(
                      onPressed: () => context.push(AppRoutes.statement),
                      icon: const Icon(Icons.visibility_outlined),
                      label: Text(l10n.previewStatement),
                    ),
                  ),
                  const SizedBox(height: Space.md),
                  StatementActionBar(statement: statement),
                ],
              ],
            );
          },
        ),
      ],
    );
  }
}
