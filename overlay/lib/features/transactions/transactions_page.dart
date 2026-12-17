import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/router/app_router.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../shared/widgets/app_page.dart';
import '../../shared/widgets/async_body.dart';
import '../finance/application/finance_providers.dart';
import '../finance/domain/finance_calculator.dart';
import '../finance/domain/finance_models.dart';
import '../finance/presentation/format_helpers.dart';
import '../finance/presentation/tx_tile.dart';

class TransactionsPage extends ConsumerStatefulWidget {
  const TransactionsPage({super.key});

  @override
  ConsumerState<TransactionsPage> createState() => _TransactionsPageState();
}

class _TransactionsPageState extends ConsumerState<TransactionsPage> {
  String _query = '';
  TxType? _type;
  String? _accountId;
  TxSort _sort = TxSort.newest;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AppPage(
      title: l10n.navTransactions,
      children: [
        AsyncBody(
          value: ref.watch(financeProvider),
          builder: (context, data) => _content(context, l10n, data),
        ),
      ],
    );
  }

  Widget _content(BuildContext context, AppLocalizations l10n, FinanceData data) {
    final theme = Theme.of(context);

    if (data.accounts.isEmpty) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l10n.needAccountFirst),
              const SizedBox(height: 16),
              FilledButton(onPressed: () => context.push(AppRoutes.newAccount), child: Text(l10n.addAccount)),
            ],
          ),
        ),
      );
    }

    final filtered = sortTransactions(
      filterTransactions(data.transactions, query: _query, type: _type, accountId: _accountId),
      _sort,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FilledButton.icon(
          onPressed: () => context.push(AppRoutes.newTransaction),
          icon: const Icon(Icons.add),
          label: Text(l10n.addTransaction),
        ),
        const SizedBox(height: 16),
        TextField(
          onChanged: (v) => setState(() => _query = v),
          decoration: InputDecoration(prefixIcon: const Icon(Icons.search), hintText: l10n.searchHint),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ChoiceChip(label: Text(l10n.filterAll), selected: _type == null, onSelected: (_) => setState(() => _type = null)),
            for (final t in TxType.values)
              ChoiceChip(
                label: Text(txTypeLabel(l10n, t)),
                selected: _type == t,
                onSelected: (_) => setState(() => _type = t),
              ),
          ],
        ),
        if (data.accounts.length > 1) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ChoiceChip(label: Text(l10n.filterAll), selected: _accountId == null, onSelected: (_) => setState(() => _accountId = null)),
              for (final a in data.accounts)
                ChoiceChip(
                  label: Text(a.name),
                  selected: _accountId == a.id,
                  onSelected: (_) => setState(() => _accountId = a.id),
                ),
            ],
          ),
        ],
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final (sort, label) in [
              (TxSort.newest, l10n.sortNewest),
              (TxSort.oldest, l10n.sortOldest),
              (TxSort.highest, l10n.sortHighest),
              (TxSort.lowest, l10n.sortLowest),
            ])
              ChoiceChip(label: Text(label), selected: _sort == sort, onSelected: (_) => setState(() => _sort = sort)),
          ],
        ),
        const SizedBox(height: 16),
        if (data.transactions.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(l10n.noTransactionsTitle, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 8),
                  Text(l10n.noTransactionsBody),
                ],
              ),
            ),
          )
        else if (filtered.isEmpty)
          Padding(padding: const EdgeInsets.all(16), child: Text(l10n.noMatches))
        else
          Card(
            child: Column(
              children: [
                for (final t in filtered)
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
