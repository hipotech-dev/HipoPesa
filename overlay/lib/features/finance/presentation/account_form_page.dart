import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/settings/settings_controller.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../shared/widgets/app_shell.dart';
import '../../../shared/widgets/async_body.dart';
import '../../../shared/widgets/ui.dart';
import '../../savings/savings_data.dart';
import '../../savings/savings_goal.dart';
import '../application/finance_providers.dart';
import '../data/finance_repository.dart';
import '../domain/finance_models.dart';
import '../domain/ledger_policy.dart';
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
  final _overdraft = TextEditingController();
  bool _allowOverdraft = false;
  bool _archived = false;
  bool _openingLocked = false;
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
    _overdraft.dispose();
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
    _allowOverdraft = account.allowOverdraft;
    _archived = account.archived;
    _overdraft.text = account.overdraftLimitMinor > 0 ? minorToPlain(account.overdraftLimitMinor, account.currency) : '';
    // With history, the opening balance is protected: it changes only through an audited correction.
    _openingLocked = !canEditOpeningBalanceDirectly(account.id, data.transactions);
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final uid = ref.read(currentUidProvider);
    if (uid == null) return;
    final data = ref.read(financeProvider).value;
    final original = data?.accountById(_id);
    final description = _description.text.trim();
    final account = Account(
      id: _id,
      name: _name.text.trim(),
      type: _type,
      currency: _currency,
      // A protected opening balance is never rewritten here; see the correction button.
      openingBalanceMinor: (_openingLocked && original != null)
          ? original.openingBalanceMinor
          : (parseMinor(_balance.text, _currency) ?? 0),
      createdAt: _createdAt ?? DateTime.now(),
      description: description.isEmpty ? null : description,
      archived: original?.archived ?? false,
      allowOverdraft: _allowOverdraft,
      overdraftLimitMinor: _allowOverdraft ? (parseMinor(_overdraft.text, _currency) ?? 0) : 0,
    );
    final rejection = validateAccountConfig(account: account, accounts: data?.accounts ?? const <Account>[]);
    if (rejection != null) {
      setState(() => _error = switch (rejection) {
            AccountRejection.nameEmpty => l10n.fieldRequired,
            AccountRejection.nameTaken => l10n.accountNameTaken,
            AccountRejection.overdraftLimitInvalid => l10n.invalidOverdraftLimit,
            _ => l10n.invalidOpeningBalance,
          });
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(financeRepositoryProvider).saveAccount(uid, account);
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
    final goalAccountIds = <String?>[for (final g in ref.read(goalsProvider).value ?? const <SavingsGoal>[]) g.accountId];
    final blockers = accountDeletionBlockers(
      accountId: _id,
      transactions: data.transactions,
      goalAccountIds: goalAccountIds,
    );
    if (blockers.isNotEmpty) {
      messenger.showSnackBar(SnackBar(content: Text(l10n.deleteAccountBlockedArchive)));
      return;
    }
    final confirmed = await confirmDelete(
      context,
      title: l10n.deleteAccountConfirm,
      cancelLabel: l10n.cancel,
      deleteLabel: l10n.delete,
    );
    if (!confirmed || !mounted) return;
    try {
      await ref.read(financeRepositoryProvider).deleteAccount(uid, _id);
      messenger.showSnackBar(SnackBar(content: Text(l10n.accountDeleted)));
      if (mounted) context.pop();
    } on Exception {
      if (mounted) setState(() => _error = l10n.saveError);
    }
  }

  Future<void> _setArchived(FinanceData data, bool archived) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final uid = ref.read(currentUidProvider);
    final a = data.accountById(_id);
    if (uid == null || a == null) return;
    try {
      await ref.read(financeRepositoryProvider).saveAccount(
            uid,
            Account(
              id: a.id,
              name: a.name,
              type: a.type,
              currency: a.currency,
              openingBalanceMinor: a.openingBalanceMinor,
              createdAt: a.createdAt,
              description: a.description,
              archived: archived,
              allowOverdraft: a.allowOverdraft,
              overdraftLimitMinor: a.overdraftLimitMinor,
            ),
          );
      messenger.showSnackBar(SnackBar(content: Text(l10n.accountSaved)));
      if (mounted) setState(() => _archived = archived);
    } on Exception {
      if (mounted) setState(() => _error = l10n.saveError);
    }
  }

  Future<void> _correctOpening(FinanceData data) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final uid = ref.read(currentUidProvider);
    final account = data.accountById(_id);
    if (uid == null || account == null) return;
    final effective = effectiveOpeningBalanceMinor(account, data.transactions);
    final amountCtl = TextEditingController(text: minorToPlain(effective, account.currency));
    final reasonCtl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.correctOpeningBalance),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: amountCtl,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
              decoration: InputDecoration(labelText: l10n.openingBalance, suffixText: account.currency),
            ),
            const SizedBox(height: 12),
            TextField(controller: reasonCtl, decoration: InputDecoration(labelText: l10n.correctionReason)),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text(l10n.cancel)),
          FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: Text(l10n.save)),
        ],
      ),
    );
    final newOpening = parseMinor(amountCtl.text, account.currency);
    final reason = reasonCtl.text;
    amountCtl.dispose();
    reasonCtl.dispose();
    if (ok != true || !mounted) return;
    if (newOpening == null) {
      setState(() => _error = l10n.invalidOpeningBalance);
      return;
    }
    final repo = ref.read(financeRepositoryProvider);
    final correction = buildOpeningBalanceCorrection(
      account: account,
      effectiveOpeningMinor: effective,
      newOpeningMinor: newOpening,
      reason: reason,
      id: repo.newId(),
      now: DateTime.now(),
    );
    if (correction == null) return;
    if (validatePosting(tx: correction, accounts: data.accounts, existing: data.transactions) != null) {
      setState(() => _error = l10n.fieldRequired);
      return;
    }
    try {
      await repo.saveTransaction(uid, correction);
      messenger.showSnackBar(SnackBar(content: Text(l10n.correctionSaved)));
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
      appBar: AppBar(automaticallyImplyLeading: false, leading: const HomeBackButton(), title: Text(_editing ? l10n.editAccount : l10n.addAccount)),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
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
                        readOnly: _openingLocked,
                        decoration: InputDecoration(
                          labelText: l10n.openingBalance,
                          suffixText: _currency,
                          helperText: _openingLocked ? l10n.openingBalanceLocked : null,
                          helperMaxLines: 3,
                        ),
                        validator: (v) =>
                            (_openingLocked || parseMinor(v ?? '', _currency) != null) ? null : l10n.invalidOpeningBalance,
                      ),
                      if (_openingLocked) ...[
                        const SizedBox(height: 8),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton(
                            onPressed: _busy ? null : () => _correctOpening(data),
                            child: Text(l10n.correctOpeningBalance),
                          ),
                        ),
                      ],
                      const SizedBox(height: 8),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(l10n.allowOverdraft),
                        subtitle: Text(l10n.allowOverdraftHint),
                        value: _allowOverdraft,
                        onChanged: (v) => setState(() => _allowOverdraft = v),
                      ),
                      if (_allowOverdraft)
                        TextFormField(
                          controller: _overdraft,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
                          decoration: InputDecoration(labelText: l10n.overdraftLimit, suffixText: _currency),
                          validator: (v) => parseMinor(v ?? '', _currency) == null ? l10n.invalidOverdraftLimit : null,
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
                        StatusBanner(text: _error!),
                      FilledButton(
                        onPressed: _busy ? null : _save,
                        child: _busy
                            ? const SizedBox(height: 22, width: 22, child: CircularProgressIndicator(strokeWidth: 2.5))
                            : Text(l10n.save),
                      ),
                      if (_editing) ...[
                        const SizedBox(height: 12),
                        if (_archived) Text(l10n.accountArchivedNote, style: theme.textTheme.bodySmall),
                        OutlinedButton(
                          onPressed: _busy ? null : () => _setArchived(data, !_archived),
                          style: OutlinedButton.styleFrom(minimumSize: const Size(64, 52)),
                          child: Text(_archived ? l10n.unarchiveAccount : l10n.archiveAccount),
                        ),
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
