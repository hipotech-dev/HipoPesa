import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/generated/app_localizations.dart';
import '../../shared/widgets/ui.dart';
import '../finance/application/finance_providers.dart';
import '../finance/domain/finance_models.dart';
import '../finance/domain/money.dart';
import '../finance/presentation/format_helpers.dart';
import 'savings_allocation.dart';
import 'savings_data.dart';
import 'savings_goal.dart';

/// Opens the sheet that sets money aside for [goal] (or releases it). Nothing is moved between
/// accounts and no balance changes: the money stays where it is and is only earmarked.
void openAllocationSheet(BuildContext context, SavingsGoal goal, AllocationEntryType type) {
  showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (context) => _AllocationSheet(goal: goal, type: type),
  );
}

class _AllocationSheet extends ConsumerStatefulWidget {
  const _AllocationSheet({required this.goal, required this.type});
  final SavingsGoal goal;
  final AllocationEntryType type;

  @override
  ConsumerState<_AllocationSheet> createState() => _AllocationSheetState();
}

class _AllocationSheetState extends ConsumerState<_AllocationSheet> {
  final _amount = TextEditingController();
  String? _accountId;
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  Future<void> _save(FinanceData finance, List<AllocationEntry> all) async {
    final l10n = AppLocalizations.of(context);
    final navigator = Navigator.of(context);
    final uid = ref.read(currentUidProvider);
    final goal = widget.goal;
    final accountId = _accountId;
    final amount = parseMinor(_amount.text, goal.currency);
    if (uid == null || accountId == null) return;
    if (amount == null || amount <= 0) {
      setState(() => _error = l10n.budgetInvalid);
      return;
    }
    final entry = AllocationEntry(
      id: 'new',
      goalId: goal.id,
      accountId: accountId,
      currency: goal.currency,
      type: widget.type,
      amountMinor: amount,
      date: DateTime.now(),
    );
    final rejection = validateAllocation(
      entry: entry,
      account: finance.accountById(accountId),
      accountBalanceMinor: finance.balances[accountId] ?? 0,
      existing: all,
    );
    if (rejection != null) {
      setState(() => _error = switch (rejection) {
            AllocationRejection.exceedsUnallocated => l10n.allocTooMuch,
            AllocationRejection.exceedsAllocated => l10n.allocReleaseTooMuch,
            AllocationRejection.accountArchived => l10n.postingAccountArchived,
            _ => l10n.postingRejected,
          });
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await SavingsWriter(uid).addAllocation(
        goalId: goal.id,
        accountId: accountId,
        currency: goal.currency,
        type: widget.type,
        amountMinor: amount,
        date: entry.date,
      );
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
    final goal = widget.goal;
    final releasing = widget.type == AllocationEntryType.release;
    final finance = ref.watch(financeProvider).value;
    final all = ref.watch(goalAllocationsProvider).value ?? const <AllocationEntry>[];
    if (finance == null) return const SizedBox(height: 120, child: Center(child: CircularProgressIndicator()));

    // Setting aside: open accounts in the goal's currency. Releasing: accounts that hold money for this goal.
    final accounts = [
      for (final a in finance.accounts)
        if (a.currency == goal.currency &&
            (releasing ? allocatedToGoal(goal.id, all, accountId: a.id) > 0 : !a.archived))
          a,
    ];
    if (_accountId == null && accounts.isNotEmpty) _accountId = accounts.first.id;
    final selected = finance.accountById(_accountId);
    final lang = languageCodeOf(context);
    final int? hint = selected == null
        ? null
        : (releasing
            ? allocatedToGoal(goal.id, all, accountId: selected.id)
            : unallocatedMinor(selected, finance.balances[selected.id] ?? 0, all));

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(goal.name, style: theme.textTheme.titleMedium),
          const SizedBox(height: 4),
          Text(l10n.allocNote, style: theme.textTheme.bodySmall),
          const SizedBox(height: 12),
          if (accounts.isEmpty)
            StatusBanner(text: l10n.allocNoAccount)
          else ...[
            Text(l10n.allocFrom, style: theme.textTheme.labelLarge),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final a in accounts)
                  ChoiceChip(
                    label: Text(a.name),
                    selected: a.id == _accountId,
                    onSelected: (_) => setState(() {
                      _accountId = a.id;
                      _error = null;
                    }),
                  ),
              ],
            ),
            if (hint != null) ...[
              const SizedBox(height: 8),
              Text(
                '${releasing ? l10n.allocTotal : l10n.allocFree}: ${formatMinor(hint, goal.currency, locale: lang)}',
                style: theme.textTheme.bodyMedium,
              ),
            ],
            const SizedBox(height: 12),
            TextField(
              controller: _amount,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
              decoration: InputDecoration(labelText: l10n.goalAmount, suffixText: goal.currency),
            ),
          ],
          const SizedBox(height: 16),
          if (_error != null) StatusBanner(text: _error!),
          FilledButton(
            onPressed: (_busy || accounts.isEmpty) ? null : () => _save(finance, all),
            child: Text(releasing ? l10n.allocRelease : l10n.allocSetAside),
          ),
        ],
      ),
    );
  }
}
