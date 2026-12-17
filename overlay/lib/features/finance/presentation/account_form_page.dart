import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/settings/settings_controller.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../shared/widgets/async_body.dart';
import '../application/finance_providers.dart';
import '../data/finance_repository.dart';
import '../domain/finance_models.dart';
import '../domain/money.dart';
import 'format_helpers.dart';

class AccountFormPage extends ConsumerStatefulWidget {
  const AccountFormPage({super.key, this.accountId});
  final String? accountId;

  @override
  ConsumerState<AccountFormPage> createState() => _AccountFormPageState();
}

class _AccountFormPageState extends ConsumerState<AccountFormPage> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _balance = TextEditingController(text: '0');
  final _description = TextEditingController();
  late final String _id;
  AccountType _type = AccountType.cash;
  late String _currency;
  DateTime? _createdAt;
  bool _loaded = false;
  bool _busy = false;
  String? _error;

  bool get _editing => widget.accountId != null;

  @override
  void initState() {
    super.initState();
    _id = widget.accountId ?? ref.read(financeRepositoryProvider).newId();
    _currency = ref.read(settingsControllerProvider).defaultCurrency;
    _loaded = !_editing;
  }

  @override
  void dispose() {
    _name.dispose();
    _balance.dispose();
    _description.dispose();
    super.dispose();
  }

  void _hydrate(FinanceData data) {
    if (_loaded) return;
    _loaded = true;
    final account = data.accountById(widget.accountId);
    if (account == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) context.pop();
      });
      return;
    }
    _name.text = account.name;
    _balance.text = minorToPlain(account.openingBalanceMinor, account.currency);
    _description.text = account.description ?? '';
    _type = account.type;
    _currency = account.currency;
    _createdAt = account.createdAt;
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final uid = ref.read(currentUidProvider);
    if (uid == null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final description = _description.text.trim();
      await ref.read(financeRepositoryProvider).saveAccount(
            uid,
            Account(
              id: _id,
              name: _name.text.trim(),
              type: _type,
              currency: _currency,
              openingBalanceMinor: parseMinor(_balance.text, _currency) ?? 0,
              createdAt: _createdAt ?? DateTime.now(),
              description: description.isEmpty ? null : description,
            ),
          );
      messenger.showSnackBar(SnackBar(content: Text(l10n.accountSaved)));
      if (mounted) context.pop();
    } on Exception {
      if (mounted) setState(() => _error = l10n.saveError);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete(FinanceData data) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final uid = ref.read(currentUidProvider);
    if (uid == null) return;
    if (data.accountHasTransactions(_id)) {
      messenger.showSnackBar(SnackBar(content: Text(l10n.deleteAccountBlocked)));
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.deleteAccountConfirm),
        actions: [
          TextButton(onPressed: () => Navigator.of(dialogContext).pop(false), child: Text(l10n.cancel)),
          FilledButton(onPressed: () => Navigator.of(dialogContext).pop(true), child: Text(l10n.delete)),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await ref.read(financeRepositoryProvider).deleteAccount(uid, _id);
      messenger.showSnackBar(SnackBar(content: Text(l10n.accountDeleted)));
      if (mounted) context.pop();
    } on Exception {
      if (mounted) setState(() => _error = l10n.saveError);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final finance = ref.watch(financeProvider);
    final data = finance.value;
    if (data != null) _hydrate(data);

    return Scaffold(
      appBar: AppBar(title: Text(_editing ? l10n.editAccount : l10n.addAccount)),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: AsyncBody(
              value: finance,
              builder: (context, data) => SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TextFormField(
                        controller: _name,
                        textCapitalization: TextCapitalization.words,
                        decoration: InputDecoration(labelText: l10n.accountName),
                        validator: (v) => (v == null || v.trim().isEmpty) ? l10n.fieldRequired : null,
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _balance,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
                        decoration: InputDecoration(labelText: l10n.openingBalance, suffixText: _currency),
                        validator: (v) => parseMinor(v ?? '', _currency) == null ? l10n.invalidOpeningBalance : null,
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _description,
                        decoration: InputDecoration(labelText: l10n.descriptionOptional),
                      ),
                      const SizedBox(height: 20),
                      Text(l10n.accountType, style: theme.textTheme.titleSmall),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final t in AccountType.values)
                            ChoiceChip(
                              label: Text(accountTypeLabel(l10n, t)),
                              selected: _type == t,
                              onSelected: (_) => setState(() => _type = t),
                            ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      Text(l10n.currency, style: theme.textTheme.titleSmall),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final c in supportedCurrencies)
                            ChoiceChip(
                              label: Text(c.code),
                              selected: _currency == c.code,
                              // A currency can't change once the account exists, because
                              // that would silently reinterpret every amount.
                              onSelected: _editing ? null : (_) => setState(() => _currency = c.code),
                            ),
                        ],
                      ),
                      const SizedBox(height: 24),
                      if (_error != null)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 16),
                          child: Text(_error!, style: TextStyle(color: theme.colorScheme.error, fontWeight: FontWeight.w600)),
                        ),
                      FilledButton(
                        onPressed: _busy ? null : _save,
                        child: _busy
                            ? const SizedBox(height: 22, width: 22, child: CircularProgressIndicator(strokeWidth: 2.5))
                            : Text(l10n.save),
                      ),
                      if (_editing) ...[
                        const SizedBox(height: 12),
                        OutlinedButton(
                          onPressed: _busy ? null : () => _delete(data),
                          style: OutlinedButton.styleFrom(minimumSize: const Size(64, 52)),
                          child: Text(l10n.deleteAccount),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
