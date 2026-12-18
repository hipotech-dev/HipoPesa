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
import '../finance/domain/finance_calculator.dart';
import '../finance/domain/finance_models.dart';
import '../finance/presentation/format_helpers.dart';
import '../finance/presentation/tx_tile.dart';

class TransactionsPage extends ConsumerStatefulWidget {
  /// [initialQuery] pre-fills the search box (the dashboard search opens this page with it).
  const TransactionsPage({super.key, this.initialQuery});
  final String? initialQuery;

  @override
  ConsumerState<TransactionsPage> createState() => _TransactionsPageState();
}

class _TransactionsPageState extends ConsumerState<TransactionsPage> {
  late final TextEditingController _searchController = TextEditingController(text: widget.initialQuery ?? '');
  late String _query = widget.initialQuery ?? '';
  TxType? _type;
  String? _accountId;
  TxSort _sort = TxSort.newest;

  @override
  void didUpdateWidget(TransactionsPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    // The tab stays alive, so a new search from the dashboard arrives as a changed argument.
    if (widget.initialQuery != oldWidget.initialQuery) {
      final query = widget.initialQuery ?? '';
      _searchController.text = query;
      setState(() => _query = query);
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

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
      return EmptyState(
        icon: Icons.account_balance_wallet_outlined,
        title: l10n.needAccountFirst,
        action: FilledButton(onPressed: () => context.push(AppRoutes.newAccount), child: Text(l10n.addAccount)),
      );
    }

    final filtered = sortTransactions(
      filterTransactions(data.transactions, query: _query, type: _type, accountId: _accountId),
      _sort,
    );
    final sorts = {
      TxSort.newest: l10n.sortNewest,
      TxSort.oldest: l10n.sortOldest,
      TxSort.highest: l10n.sortHighest,
      TxSort.lowest: l10n.sortLowest,
    };
    // Date headings only make sense when the list is in date order.
    final grouped = _sort == TxSort.newest || _sort == TxSort.oldest;
    final days = <DateTime, List<MoneyTransaction>>{};
    if (grouped) {
      for (final t in filtered) {
        final d = t.occurredAt;
        days.putIfAbsent(DateTime(d.year, d.month, d.day), () => []).add(t);
      }
    }

    Widget list(List<MoneyTransaction> items) => Card(
          child: Column(
            children: [
              for (final t in items)
                TxTile(
                  tx: t,
                  showDate: !grouped,
                  accountName: data.accountById(t.accountId)?.name ?? '',
                  toAccountName: data.accountById(t.toAccountId)?.name,
                  onTap: () => context.push(AppRoutes.transaction(t.id)),
                ),
            ],
          ),
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: FilledButton.icon(
            onPressed: () => context.push(AppRoutes.newTransaction),
            icon: const Icon(Icons.add),
            label: Text(l10n.addTransaction),
          ),
        ),
        const SizedBox(height: Space.lg),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _searchController,
                onChanged: (v) => setState(() => _query = v),
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(prefixIcon: const Icon(Icons.search), hintText: l10n.searchHint),
              ),
            ),
            const SizedBox(width: Space.sm),
            PopupMenuButton<TxSort>(
              tooltip: l10n.sortBy,
              icon: const Icon(Icons.sort),
              initialValue: _sort,
              onSelected: (s) => setState(() => _sort = s),
              itemBuilder: (context) => [
                for (final e in sorts.entries) PopupMenuItem(value: e.key, child: Text(e.value)),
              ],
            ),
          ],
        ),
        const SizedBox(height: Space.md),
        Wrap(
          spacing: Space.sm,
          runSpacing: Space.sm,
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
          const SizedBox(height: Space.sm),
          Wrap(
            spacing: Space.sm,
            runSpacing: Space.sm,
            children: [
              ChoiceChip(
                label: Text(l10n.filterAll),
                selected: _accountId == null,
                onSelected: (_) => setState(() => _accountId = null),
              ),
              for (final a in data.accounts)
                ChoiceChip(
                  label: Text(a.name),
                  selected: _accountId == a.id,
                  onSelected: (_) => setState(() => _accountId = a.id),
                ),
            ],
          ),
        ],
        const SizedBox(height: Space.lg),
        if (data.transactions.isEmpty)
          EmptyState(icon: Icons.receipt_long_outlined, title: l10n.noTransactionsTitle, body: l10n.noTransactionsBody)
        else if (filtered.isEmpty)
          EmptyState(icon: Icons.search_off, title: l10n.noMatches)
        else if (!grouped)
          list(filtered)
        else
          for (final day in days.entries) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(Space.xs, Space.sm, Space.xs, Space.sm),
              child: Text(formatDate(context, day.key), style: theme.textTheme.titleSmall),
            ),
            list(day.value),
          ],
      ],
    );
  }
}
