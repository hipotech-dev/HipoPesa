import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/router/app_router.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../shared/widgets/async_body.dart';
import '../application/finance_providers.dart';
import '../data/finance_repository.dart';
import '../domain/default_categories.dart';
import '../domain/finance_models.dart';
import '../domain/money.dart';
import 'format_helpers.dart';

class TransactionFormPage extends ConsumerStatefulWidget {
  const TransactionFormPage({super.key, this.transactionId, this.initialType = TxType.expense});
  final String? transactionId;
  final TxType initialType;

  @override
  ConsumerState<TransactionFormPage> createState() => _TransactionFormPageState();
}

class _TransactionFormPageState extends ConsumerState<TransactionFormPage> {
  final _formKey = GlobalKey<FormState>();
  final _amount = TextEditingController();
  final _title = TextEditingController();
  final _description = TextEditingController();
  late final String _id;
  late TxType _type;
  late DateTime _date;
  String? _accountId;
  String? _toAccountId;
  String? _categoryId;
  PaymentMethod _method = PaymentMethod.cash;
  DateTime? _createdAt;
  bool _loaded = false;
  bool _busy = false;
  String? _error;

  bool get _editing => widget.transactionId != null;

  @override
  void initState() {
    super.initState();
    _type = widget.initialType;
    _date = DateTime.now();
    // The id is created once per form, so a retried save overwrites the same
    // record instead of creating a duplicate.
    _id = widget.transactionId ?? ref.read(financeRepositoryProvider).newId();
    _loaded = !_editing;
  }

  @override
  void dispose() {
    _amount.dispose();
    _title.dispose();
    _description.dispose();
    super.dispose();
  }

  void _hydrate(FinanceData data) {
    if (!_loaded) {
      _loaded = true;
      MoneyTransaction? existing;
      for (final t in data.transactions) {
        if (t.id == widget.transactionId) existing = t;
      }
      if (existing == null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) context.pop();
        });
        return;
      }
      _type = existing.type;
      _accountId = existing.accountId;
      _toAccountId = existing.toAccountId;
      _categoryId = existing.categoryId;
      _date = existing.occurredAt;
      _method = existing.paymentMethod;
      _createdAt = existing.createdAt;
      _amount.text = minorToPlain(existing.amountMinor, existing.currency);
      _title.text = existing.title;
      _description.text = existing.description ?? '';
    }
    if (_accountId == null && data.accounts.isNotEmpty) _accountId = data.accounts.first.id;
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null) {
      setState(() => _date = DateTime(picked.year, picked.month, picked.day, _date.hour, _date.minute));
    }
  }

  Future<void> _save(FinanceData data) async {
    final l10n = AppLocalizations.of(context);
    final lang = languageCodeOf(context);
    final messenger = ScaffoldMessenger.of(context);
    final uid = ref.read(currentUidProvider);
    if (uid == null) return;
    if (!_formKey.currentState!.validate()) return;

    final account = data.accountById(_accountId);
    if (account == null) {
      setState(() => _error = l10n.selectAccount);
      return;
    }
    final amount = parseMinor(_amount.text, account.currency);
    if (amount == null || amount <= 0) return;

    String? toAccountId;
    String? categoryId;
    if (_type == TxType.transfer) {
      final to = data.accountById(_toAccountId);
      if (to == null) {
        setState(() => _error = l10n.selectAccount);
        return;
      }
      if (to.id == account.id) {
        setState(() => _error = l10n.sameAccountError);
        return;
      }
      if (to.currency != account.currency) {
        setState(() => _error = l10n.transferCurrencyMismatch);
        return;
      }
      toAccountId = to.id;
    } else {
      categoryId = _categoryId;
      if (categoryId == null) {
        setState(() => _error = l10n.selectCategory);
        return;
      }
    }

    setState(() {
      _busy = true;
      _error = null;
    });
    final now = DateTime.now();
    final typedTitle = _title.text.trim();
    final description = _description.text.trim();
    final title = typedTitle.isNotEmpty
        ? typedTitle
        : (_type == TxType.transfer ? l10n.transfer : (categoryById(categoryId)?.nameFor(lang) ?? ''));
    try {
      await ref.read(financeRepositoryProvider).saveTransaction(
            uid,
            MoneyTransaction(
              id: _id,
              type: _type,
              amountMinor: amount,
              currency: account.currency,
              accountId: account.id,
              toAccountId: toAccountId,
              categoryId: categoryId,
              title: title,
              description: description.isEmpty ? null : description,
              paymentMethod: _method,
              occurredAt: _date,
              createdAt: _createdAt ?? now,
              updatedAt: now,
            ),
          );
      messenger.showSnackBar(SnackBar(content: Text(l10n.transactionSaved)));
      if (mounted) context.pop();
    } on Exception {
      if (mounted) setState(() => _error = l10n.saveError);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete() async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final uid = ref.read(currentUidProvider);
    if (uid == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.deleteTransactionConfirm),
        actions: [
          TextButton(onPressed: () => Navigator.of(dialogContext).pop(false), child: Text(l10n.cancel)),
          FilledButton(onPressed: () => Navigator.of(dialogContext).pop(true), child: Text(l10n.delete)),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await ref.read(financeRepositoryProvider).deleteTransaction(uid, _id);
      messenger.showSnackBar(SnackBar(content: Text(l10n.transactionDeleted)));
      if (mounted) context.pop();
    } on Exception {
      if (mounted) setState(() => _error = l10n.saveError);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final finance = ref.watch(financeProvider);
    final data = finance.value;
    if (data != null) _hydrate(data);

    return Scaffold(
      appBar: AppBar(title: Text(_editing ? l10n.editTransaction : l10n.addTransaction)),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: AsyncBody(
              value: finance,
              builder: (context, data) => data.accounts.isEmpty ? _needAccount(context, l10n) : _form(context, l10n, data),
            ),
          ),
        ),
      ),
    );
  }

  Widget _needAccount(BuildContext context, AppLocalizations l10n) {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l10n.needAccountFirst),
          const SizedBox(height: 16),
          FilledButton(onPressed: () => context.push(AppRoutes.newAccount), child: Text(l10n.addAccount)),
        ],
      ),
    );
  }

  Widget _form(BuildContext context, AppLocalizations l10n, FinanceData data) {
    final theme = Theme.of(context);
    final lang = languageCodeOf(context);
    final account = data.accountById(_accountId);
    final categories = categoriesFor(_type);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SegmentedButton<TxType>(
              segments: [
                for (final t in TxType.values) ButtonSegment(value: t, label: Text(txTypeLabel(l10n, t))),
              ],
              selected: {_type},
              onSelectionChanged: (s) => setState(() {
                _type = s.first;
                final current = categoryById(_categoryId);
                if (current == null || current.type != _type) _categoryId = null;
              }),
            ),
            const SizedBox(height: 20),
            TextFormField(
              controller: _amount,
              autofocus: !_editing,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
              decoration: InputDecoration(labelText: l10n.amount, suffixText: account?.currency),
              validator: (v) {
                final minor = parseMinor(v ?? '', account?.currency ?? 'TZS');
                return (minor == null || minor <= 0) ? l10n.invalidAmount : null;
              },
            ),
            const SizedBox(height: 20),
            Text(_type == TxType.transfer ? l10n.fromAccount : l10n.account, style: theme.textTheme.titleSmall),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final a in data.accounts)
                  ChoiceChip(
                    label: Text(a.name),
                    selected: _accountId == a.id,
                    onSelected: (_) => setState(() => _accountId = a.id),
                  ),
              ],
            ),
            if (_type == TxType.transfer) ...[
              const SizedBox(height: 20),
              Text(l10n.toAccount, style: theme.textTheme.titleSmall),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final a in data.accounts)
                    if (a.id != _accountId)
                      ChoiceChip(
                        label: Text(a.name),
                        selected: _toAccountId == a.id,
                        onSelected: (_) => setState(() => _toAccountId = a.id),
                      ),
                ],
              ),
            ] else ...[
              const SizedBox(height: 20),
              Text(l10n.category, style: theme.textTheme.titleSmall),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final c in categories)
                    ChoiceChip(
                      avatar: Icon(c.icon, size: 18),
                      label: Text(c.nameFor(lang)),
                      selected: _categoryId == c.id,
                      onSelected: (_) => setState(() => _categoryId = c.id),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 12),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.event),
              title: Text(l10n.date),
              subtitle: Text(formatDate(context, _date)),
              onTap: _pickDate,
            ),
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: Text(l10n.moreDetails),
              children: [
                TextFormField(controller: _title, decoration: InputDecoration(labelText: l10n.titleOptional)),
                const SizedBox(height: 16),
                TextFormField(controller: _description, decoration: InputDecoration(labelText: l10n.descriptionOptional)),
                const SizedBox(height: 16),
                Align(alignment: Alignment.centerLeft, child: Text(l10n.paymentMethod, style: theme.textTheme.titleSmall)),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final m in PaymentMethod.values)
                        ChoiceChip(
                          label: Text(paymentMethodLabel(l10n, m)),
                          selected: _method == m,
                          onSelected: (_) => setState(() => _method = m),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
              ],
            ),
            const SizedBox(height: 16),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: Text(_error!, style: TextStyle(color: theme.colorScheme.error, fontWeight: FontWeight.w600)),
              ),
            FilledButton(
              onPressed: _busy ? null : () => _save(data),
              child: _busy
                  ? const SizedBox(height: 22, width: 22, child: CircularProgressIndicator(strokeWidth: 2.5))
                  : Text(l10n.save),
            ),
            if (_editing) ...[
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: _busy ? null : _delete,
                style: OutlinedButton.styleFrom(minimumSize: const Size(64, 52)),
                child: Text(l10n.delete),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
