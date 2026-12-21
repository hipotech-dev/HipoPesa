import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../application/finance_providers.dart';
import '../data/finance_repository.dart';
import '../domain/bulk_entry.dart';
import '../domain/default_categories.dart';
import '../domain/finance_models.dart';
import '../domain/ledger_policy.dart';
import '../domain/money.dart';
import 'format_helpers.dart';

class _Row {
  _Row({this.type = TxType.expense, this.categoryId, this.amount = '', this.note = '', DateTime? date})
      : date = date ?? DateTime.now();
  TxType type;
  String? categoryId;
  String amount, note;
  DateTime date;
  _Row copy() => _Row(type: type, categoryId: categoryId, amount: amount, note: note, date: date);
}

class BulkEntryPage extends ConsumerStatefulWidget {
  const BulkEntryPage({super.key});
  @override
  ConsumerState<BulkEntryPage> createState() => _BulkEntryPageState();
}

class _BulkEntryPageState extends ConsumerState<BulkEntryPage> {
  late final String _opId = ref.read(financeRepositoryProvider).newId();
  final _createdAt = DateTime.now();
  final _rows = [_Row()];
  String? _accountId, _error;
  bool _busy = false;
  int? _badRow;

  String t(String en, String sw) => languageCodeOf(context) == 'sw' ? sw : en;

  List<MoneyTransaction> _build(Account a) => [
        for (final (i, r) in _rows.indexed)
          MoneyTransaction(
            id: bulkTxId(_opId, i),
            type: r.type,
            amountMinor: parseMinor(r.amount, a.currency) ?? 0,
            currency: a.currency,
            accountId: a.id,
            categoryId: r.categoryId,
            title: categoryById(r.categoryId)?.nameFor(languageCodeOf(context)) ?? '',
            description: r.note.trim().isEmpty ? null : r.note.trim(),
            paymentMethod: switch (a.type) {
              AccountType.cash => PaymentMethod.cash,
              AccountType.bank || AccountType.savings => PaymentMethod.bank,
              AccountType.mobileMoney => PaymentMethod.mobileMoney,
              AccountType.other => PaymentMethod.other,
            },
            occurredAt: r.date,
            createdAt: _createdAt,
            updatedAt: _createdAt,
          )
      ];

  Future<void> _submit(FinanceData data, Account a) async {
    final uid = ref.read(currentUidProvider);
    if (uid == null || _busy) return;
    final messenger = ScaffoldMessenger.of(context);
    final saved = t('All transactions have been saved.', 'Miamala yote imehifadhiwa.');
    if (bulkAlreadySaved(_opId, data.transactions)) {
      messenger.showSnackBar(SnackBar(content: Text(saved)));
      context.pop();
      return;
    }
    final txs = _build(a);
    final missing = txs.indexWhere((x) => x.amountMinor <= 0 || x.categoryId == null);
    final bad = missing >= 0
        ? null
        : validateBulk(rows: txs, accounts: data.accounts, existing: data.transactions, today: DateTime.now());
    if (missing >= 0 || bad != null) {
      final n = (bad?.row ?? missing) + 1;
      final noCategory = missing >= 0 && txs[missing].categoryId == null;
      setState(() {
        _badRow = n - 1;
        _error = bad?.reason == PostingRejection.insufficientFunds
            ? t('Transaction $n is more than the money available.', 'Muamala $n unazidi salio lililopo.')
            : noCategory
                ? t('Choose a category for transaction $n.', 'Chagua kipengele cha muamala $n.')
                : t('Enter a valid amount for transaction $n.', 'Ingiza kiasi sahihi cha muamala $n.');
      });
      return;
    }
    setState(() {
      _error = null;
      _badRow = null;
    });
    final sum = bulkTotals(txs);
    final net = sum.income - sum.expense;
    String money(int v) => formatMinor(v, a.currency, locale: languageCodeOf(context));
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(t('Review ${txs.length} transactions', 'Hakiki miamala ${txs.length}')),
        scrollable: true,
        content: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(a.name),
          for (final x in txs)
            Text('${formatDate(context, x.occurredAt)}  ${x.title}  '
                '${x.type == TxType.income ? '+' : '-'}${money(x.amountMinor)}  ${x.description ?? ''}'),
          const Divider(),
          Text('${t('Income', 'Mapato')}: ${money(sum.income)}'),
          Text('${t('Expenses', 'Matumizi')}: ${money(sum.expense)}'),
          Text('${t('Net change', 'Mabadiliko halisi')}: ${money(net)}'),
          Text('${t('New balance', 'Salio jipya')}: ${money((data.balances[a.id] ?? 0) + net)}'),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialog, false), child: Text(t('Edit', 'Hariri'))),
          FilledButton(onPressed: () => Navigator.pop(dialog, true), child: Text(t('Save all', 'Hifadhi yote'))),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await ref.read(financeRepositoryProvider).saveTransactions(uid, txs);
      messenger.showSnackBar(SnackBar(content: Text(saved)));
      if (mounted) context.pop();
    } on Exception {
      if (mounted) {
        setState(() => _error = t('Saving failed. Your entries are still here.',
            'Uhifadhi umeshindikana. Taarifa zako bado zipo.'));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _edit(VoidCallback change) => setState(() {
        change();
        _error = null;
        _badRow = null;
      });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final data = ref.watch(financeProvider).value;
    final accounts = data?.accounts.where((a) => !a.archived).toList() ?? <Account>[];
    final bar = AppBar(
      title: Text(t('Add several', 'Ongeza nyingi')),
      leading: BackButton(onPressed: () => context.canPop() ? context.pop() : context.go('/transactions')),
    );
    if (data == null || accounts.isEmpty) {
      return Scaffold(
        appBar: bar,
        body: Center(
            child: data == null
                ? const CircularProgressIndicator()
                : Text(t('Add an account first.', 'Ongeza akaunti kwanza.'))),
      );
    }
    final a = accounts.firstWhere((x) => x.id == _accountId, orElse: () => accounts.first);
    final sum = bulkTotals(_build(a));
    final balance = data.balances[a.id] ?? 0;
    final next = balance + sum.income - sum.expense;
    String money(int v) => formatMinor(v, a.currency, locale: languageCodeOf(context));
    Widget figure(String label, int value, [Color? color]) => Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: theme.textTheme.bodySmall),
            FittedBox(child: Text(money(value), style: theme.textTheme.titleMedium?.copyWith(color: color))),
          ]),
        );

    return Scaffold(
      appBar: bar,
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: ListView(padding: const EdgeInsets.all(16), children: [
            DropdownButtonFormField<String>(
              initialValue: a.id,
              isExpanded: true,
              decoration: InputDecoration(
                  labelText: t('Account', 'Akaunti'),
                  helperText: '${t('Balance', 'Salio')}: ${money(balance)}'),
              items: [for (final x in accounts) DropdownMenuItem(value: x.id, child: Text('${x.name} (${x.currency})'))],
              onChanged: _busy ? null : (v) => _edit(() => _accountId = v),
            ),
            const SizedBox(height: 12),
            for (final (i, r) in _rows.indexed)
              Card(
                key: ObjectKey(r),
                margin: const EdgeInsets.only(bottom: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(color: _badRow == i ? theme.colorScheme.error : theme.colorScheme.outlineVariant),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Row(children: [
                      Expanded(child: Text('${t('Transaction', 'Muamala')} ${i + 1}', style: theme.textTheme.titleSmall)),
                      IconButton(
                        tooltip: t('Duplicate', 'Nakili'),
                        icon: const Icon(Icons.copy_rounded, size: 20),
                        onPressed: _rows.length < maxBulkRows ? () => _edit(() => _rows.insert(i + 1, r.copy())) : null,
                      ),
                      IconButton(
                        tooltip: t('Remove', 'Ondoa'),
                        icon: const Icon(Icons.delete_outline_rounded, size: 20),
                        onPressed: _rows.length > 1 ? () => _edit(() => _rows.removeAt(i)) : null,
                      ),
                    ]),
                    SegmentedButton<TxType>(
                      segments: [
                        ButtonSegment(value: TxType.expense, label: Text(t('Expense', 'Matumizi'))),
                        ButtonSegment(value: TxType.income, label: Text(t('Income', 'Mapato'))),
                      ],
                      selected: {r.type},
                      onSelectionChanged: (s) => _edit(() {
                        r.type = s.first;
                        r.categoryId = null;
                      }),
                    ),
                    const SizedBox(height: 12),
                    Row(children: [
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          key: ValueKey(r.type),
                          initialValue: r.categoryId,
                          isExpanded: true,
                          decoration: InputDecoration(labelText: t('Category', 'Kipengele')),
                          items: [
                            for (final c in categoriesFor(r.type))
                              DropdownMenuItem(value: c.id, child: Text(c.nameFor(languageCodeOf(context))))
                          ],
                          onChanged: (v) => _edit(() => r.categoryId = v),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextFormField(
                          initialValue: r.amount,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          textInputAction: TextInputAction.next,
                          decoration: InputDecoration(labelText: t('Amount', 'Kiasi')),
                          onChanged: (v) => _edit(() => r.amount = v),
                        ),
                      ),
                    ]),
                    const SizedBox(height: 12),
                    TextFormField(
                      initialValue: r.note,
                      maxLength: 500,
                      decoration: InputDecoration(labelText: t('Description (optional)', 'Maelezo (si lazima)'), counterText: ''),
                      onChanged: (v) => r.note = v,
                    ),
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: TextButton.icon(
                        icon: const Icon(Icons.calendar_today_rounded, size: 18),
                        label: Text(formatDate(context, r.date)),
                        onPressed: () async {
                          final d = await showDatePicker(
                              context: context, initialDate: r.date, firstDate: DateTime(2000), lastDate: DateTime.now());
                          if (d != null) _edit(() => r.date = d);
                        },
                      ),
                    ),
                  ]),
                ),
              ),
            OutlinedButton.icon(
              onPressed: _rows.length < maxBulkRows ? () => _edit(() => _rows.add(_Row(type: _rows.last.type))) : null,
              icon: const Icon(Icons.add_rounded),
              label: Text(t('Add transaction', 'Ongeza muamala')),
            ),
          ]),
        ),
      ),
      bottomNavigationBar: Material(
        elevation: 8,
        color: theme.colorScheme.surface,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                figure(t('Income', 'Mapato'), sum.income),
                figure(t('Expenses', 'Matumizi'), sum.expense),
                figure(t('New balance', 'Salio jipya'), next, next < 0 ? theme.colorScheme.error : null),
              ]),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(_error!, style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.error)),
                ),
              const SizedBox(height: 8),
              FilledButton(
                onPressed: _busy ? null : () => _submit(data, a),
                child: Text(_busy ? t('Saving...', 'Inahifadhi...') : t('Review', 'Hakiki')),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
