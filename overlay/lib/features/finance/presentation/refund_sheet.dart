import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/generated/app_localizations.dart';
import '../../../shared/widgets/ui.dart';
import '../application/finance_providers.dart';
import '../data/finance_repository.dart';
import '../domain/finance_models.dart';
import '../domain/ledger_policy.dart';
import '../domain/money.dart';
import 'format_helpers.dart';

/// Records a refund (full or partial) of [expense]. The money returns to the same account, the
/// expense's spending goes down, and the refund is reported as a refund, never as income.
void openRefundSheet(BuildContext context, MoneyTransaction expense) {
  showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (context) => _RefundSheet(expense: expense),
  );
}

class _RefundSheet extends ConsumerStatefulWidget {
  const _RefundSheet({required this.expense});
  final MoneyTransaction expense;

  @override
  ConsumerState<_RefundSheet> createState() => _RefundSheetState();
}

class _RefundSheetState extends ConsumerState<_RefundSheet> {
  final _amount = TextEditingController();
  final _reason = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _amount.dispose();
    _reason.dispose();
    super.dispose();
  }

  Future<void> _save(FinanceData data) async {
    final l10n = AppLocalizations.of(context);
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final uid = ref.read(currentUidProvider);
    final expense = widget.expense;
    final amount = parseMinor(_amount.text, expense.currency);
    if (uid == null) return;
    if (amount == null || amount <= 0) {
      setState(() => _error = l10n.budgetInvalid);
      return;
    }
    final repo = ref.read(financeRepositoryProvider);
    final now = DateTime.now();
    final reason = _reason.text.trim();
    final refund = MoneyTransaction(
      id: repo.newId(),
      type: TxType.income,
      amountMinor: amount,
      currency: expense.currency,
      accountId: expense.accountId,
      categoryId: null,
      title: '${l10n.refundTitlePrefix}: ${expense.title}'.trim(),
      paymentMethod: expense.paymentMethod,
      occurredAt: now,
      createdAt: now,
      updatedAt: now,
      kind: TxKind.refund,
      refundOfId: expense.id,
      reason: reason.isEmpty ? null : reason,
    );
    final rejection = validatePosting(tx: refund, accounts: data.accounts, existing: data.transactions);
    if (rejection != null) {
      setState(() => _error = switch (rejection) {
            PostingRejection.refundExceedsOriginal => l10n.refundTooMuch,
            PostingRejection.accountArchived => l10n.postingAccountArchived,
            _ => l10n.postingRejected,
          });
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await repo.saveTransaction(uid, refund);
      messenger.showSnackBar(SnackBar(content: Text(l10n.refundRecorded)));
      if (mounted) navigator.pop();
    } on Exception {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = l10n.saveError;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final data = ref.watch(financeProvider).value;
    if (data == null) return const SizedBox(height: 120, child: Center(child: CircularProgressIndicator()));
    final expense = widget.expense;
    final left = refundableMinor(expense, data.transactions);
    final lang = languageCodeOf(context);
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l10n.refundAction, style: theme.textTheme.titleMedium),
          const SizedBox(height: 4),
          Text(expense.title, style: theme.textTheme.bodyMedium),
          const SizedBox(height: 4),
          Text(l10n.refundNote, style: theme.textTheme.bodySmall),
          const SizedBox(height: 12),
          Text(
            '${l10n.refundRemaining}: ${formatMinor(left, expense.currency, locale: lang)}',
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _amount,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
            decoration: InputDecoration(labelText: l10n.refundAmount, suffixText: expense.currency),
          ),
          const SizedBox(height: 12),
          TextField(controller: _reason, decoration: InputDecoration(labelText: l10n.correctionReason)),
          const SizedBox(height: 16),
          if (_error != null) StatusBanner(text: _error!),
          FilledButton(
            onPressed: (_busy || left <= 0) ? null : () => _save(data),
            child: Text(l10n.refundAction),
          ),
        ],
      ),
    );
  }
}
