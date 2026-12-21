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
      setState(() => _error = bad?.reason == PostingRejection.insufficientFunds
          ? t('Row $n: not enough funds.', 'Mstari $n: salio halitoshi.')
          : t('Row $n: check the amount and category.', 'Mstari $n: hakiki kiasi na kipengele.'));
      return;
    }
    setState(() => _error = null);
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

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(financeProvider).value;
    if (data == null) return const Center(child: CircularProgressIndicator());
    final accounts = data.accounts.where((a) => !a.archived).toList();
    if (accounts.isEmpty) return Center(child: Text(t('Add an account first.', 'Ongeza akaunti kwanza.')));
    final a = accounts.firstWhere((x) => x.id == _accountId, orElse: () => accounts.first);
    final sum = bulkTotals(_build(a));
    final balance = data.balances[a.id] ?? 0;
    String money(int v) => formatMinor(v, a.currency, locale: languageCodeOf(context));

    return ListView(padding: const EdgeInsets.all(16), children: [
      Text(t('Add several transactions', 'Ongeza miamala mingi'), style: Theme.of(context).textTheme.headlineSmall),
      DropdownButtonFormField<String>(
        initialValue: a.id,
        decoration: InputDecoration(labelText: t('Account', 'Akaunti'), helperText: money(balance)),
        items: [for (final x in accounts) DropdownMenuItem(value: x.id, child: Text('${x.name} (${x.currency})'))],
        onChanged: _busy ? null : (v) => setState(() => _accountId = v),
      ),
      for (final (i, r) in _rows.indexed)
        Card(
          key: ObjectKey(r),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Wrap(spacing: 12, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
              SegmentedButton<TxType>(
                segments: [
                  ButtonSegment(value: TxType.expense, label: Text(t('Expense', 'Matumizi'))),
                  ButtonSegment(value: TxType.income, label: Text(t('Income', 'Mapato'))),
                ],
                selected: {r.type},
                onSelectionChanged: (s) => setState(() {
                  r.type = s.first;
                  r.categoryId = null;
                }),
              ),
              SizedBox(
                width: 200,
                child: DropdownButtonFormField<String>(
                  key: ValueKey(r.type),
                  initialValue: r.categoryId,
                  isExpanded: true,
                  decoration: InputDecoration(labelText: t('Category', 'Kipengele')),
                  items: [
                    for (final c in categoriesFor(r.type))
                      DropdownMenuItem(value: c.id, child: Text(c.nameFor(languageCodeOf(context))))
                  ],
                  onChanged: (v) => r.categoryId = v,
                ),
              ),
              SizedBox(
                width: 160,
                child: TextFormField(
                  initialValue: r.amount,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  textInputAction: TextInputAction.next,
                  decoration: InputDecoration(labelText: t('Amount', 'Kiasi')),
                  onChanged: (v) => setState(() => r.amount = v),
                ),
              ),
              SizedBox(
                width: 240,
                child: TextFormField(
                  initialValue: r.note,
                  maxLength: 500,
                  decoration: InputDecoration(labelText: t('Description', 'Maelezo'), counterText: ''),
                  onChanged: (v) => r.note = v,
                ),
              ),
              TextButton(
                onPressed: () async {
                  final d = await showDatePicker(
                      context: context, initialDate: r.date, firstDate: DateTime(2000), lastDate: DateTime.now());
                  if (d != null) setState(() => r.date = d);
                },
                child: Text(formatDate(context, r.date)),
              ),
              IconButton(
                tooltip: t('Duplicate', 'Nakili'),
                icon: const Icon(Icons.copy_rounded),
                onPressed: _rows.length < maxBulkRows ? () => setState(() => _rows.insert(i + 1, r.copy())) : null,
              ),
              IconButton(
                tooltip: t('Remove', 'Ondoa'),
                icon: const Icon(Icons.delete_outline_rounded),
                onPressed: _rows.length > 1 ? () => setState(() => _rows.removeAt(i)) : null,
              ),
            ]),
          ),
        ),
      OutlinedButton.icon(
        onPressed: _rows.length < maxBulkRows ? () => setState(() => _rows.add(_Row(type: _rows.last.type))) : null,
        icon: const Icon(Icons.add_rounded),
        label: Text(t('Add row', 'Ongeza mstari')),
      ),
      const SizedBox(height: 12),
      Text('${_rows.length} | +${money(sum.income)} | -${money(sum.expense)}'),
      Text('${t('New balance', 'Salio jipya')}: ${money(balance + sum.income - sum.expense)}',
          style: Theme.of(context).textTheme.titleMedium),
      if (_error != null) Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
      const SizedBox(height: 12),
      FilledButton(
        onPressed: _busy ? null : () => _submit(data, a),
        child: Text(_busy ? t('Saving...', 'Inahifadhi...') : t('Review', 'Hakiki')),
      ),
    ]);
  }
}
