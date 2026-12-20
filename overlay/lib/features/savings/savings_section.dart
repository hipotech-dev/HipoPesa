import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../shared/widgets/async_body.dart';
import '../../shared/widgets/ui.dart';
import '../finance/application/finance_providers.dart';
import '../finance/domain/finance_models.dart';
import '../finance/domain/money.dart';
import '../finance/presentation/format_helpers.dart';
import '../reports/domain/report_period.dart' show dateOnly;
import 'allocation_sheet.dart';
import 'savings_allocation.dart';
import 'savings_data.dart';
import 'savings_goal.dart';

/// The "Savings goals" half of the Budgets page.
class SavingsSection extends ConsumerWidget {
  const SavingsSection({super.key, required this.currency});
  final String currency;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FilledButton.icon(
          onPressed: () => _openGoalForm(context, currency, null),
          icon: const Icon(Icons.add),
          label: Text(l10n.goalAdd),
        ),
        const SizedBox(height: 16),
        AsyncBody(
          value: ref.watch(financeProvider),
          builder: (context, finance) => AsyncBody(
            value: ref.watch(goalsProvider),
            builder: (context, allGoals) => AsyncBody(
              value: ref.watch(goalContributionsProvider),
              builder: (context, entries) {
                final allocations = ref.watch(goalAllocationsProvider).value ?? const <AllocationEntry>[];
                final goals = [for (final g in allGoals) if (g.currency == currency) g];
                if (goals.isEmpty) {
                  return EmptyState(icon: Icons.savings_rounded, title: l10n.goalEmpty, body: l10n.goalEmptyBody);
                }
                return Column(
                  children: [
                    for (final g in goals)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: _GoalCard(
                          progress: progressFor(g,
                              contributions: entries,
                              accounts: finance.accounts,
                              balances: finance.balances,
                              allocations: allocations),
                          allocations: [for (final a in allocations) if (a.goalId == g.id) a],
                          entries: [for (final e in entries) if (e.goalId == g.id) e],
                          finance: finance,
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}

class _GoalCard extends ConsumerWidget {
  const _GoalCard({required this.progress, required this.entries, required this.finance, required this.allocations});
  final GoalProgress progress;
  final List<AllocationEntry> allocations;
  final List<GoalContribution> entries;
  final FinanceData finance;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final goal = progress.goal;
    final now = DateTime.now();
    String money(int v) => formatMinor(v, goal.currency, locale: languageCodeOf(context));
    final color = progress.reached ? AppColors.accent(theme.brightness) : theme.colorScheme.primary;
    final muted = theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    final monthly = monthlyNeededMinor(progress, now);
    final linkedAccount = finance.accountById(goal.accountId);

    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: () => _openGoalForm(context, goal.currency, goal),
            child: Row(
              children: [
                Expanded(child: Text(goal.name, style: theme.textTheme.titleMedium)),
                const Icon(Icons.edit_outlined, size: 18),
              ],
            ),
          ),
          const SizedBox(height: 8),
          LinearProgressIndicator(value: progress.fraction, color: color, minHeight: 8),
          const SizedBox(height: 8),
          Text(l10n.goalSaved(money(progress.savedMinor), money(goal.targetMinor))),
          Text(
            progress.reached ? l10n.goalReached : l10n.goalToGo(money(progress.remainingMinor)),
            style: TextStyle(color: color, fontWeight: FontWeight.w700),
          ),
          if (goal.targetDate != null) Text(l10n.goalDueOn(formatDate(context, goal.targetDate!)), style: muted),
          if (isOverdue(progress, now))
            Text(l10n.goalOverdue, style: TextStyle(color: theme.colorScheme.error, fontWeight: FontWeight.w600)),
          if (monthly != null) Text(l10n.goalMonthly(money(monthly)), style: muted),
          if (!goal.isLinked && allocatedToGoal(goal.id, allocations) != 0)
            Text('${l10n.allocTotal}: ${money(allocatedToGoal(goal.id, allocations))}', style: muted),
          if (progress.accountMissing) ...[
            const SizedBox(height: 8),
            StatusBanner(text: l10n.goalAccountMissing),
          ] else if (linkedAccount != null)
            Text(l10n.goalFollows(linkedAccount.name), style: muted),
          if (!goal.isLinked) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                FilledButton.tonalIcon(
                  onPressed: () => _openEntrySheet(context, goal, GoalEntryType.deposit, progress.savedMinor),
                  icon: const Icon(Icons.add),
                  label: Text(l10n.goalDeposit),
                ),
                OutlinedButton.icon(
                  onPressed: progress.savedMinor > 0
                      ? () => _openEntrySheet(context, goal, GoalEntryType.withdrawal, progress.savedMinor)
                      : null,
                  icon: const Icon(Icons.remove),
                  label: Text(l10n.goalWithdraw),
                ),
                FilledButton.tonalIcon(
                  onPressed: () => openAllocationSheet(context, goal, AllocationEntryType.allocate),
                  icon: const Icon(Icons.savings_outlined),
                  label: Text(l10n.allocSetAside),
                ),
                if (allocatedToGoal(goal.id, allocations) > 0)
                  OutlinedButton.icon(
                    onPressed: () => openAllocationSheet(context, goal, AllocationEntryType.release),
                    icon: const Icon(Icons.undo),
                    label: Text(l10n.allocRelease),
                  ),
              ],
            ),
            if (allocations.isNotEmpty)
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                title: Text(l10n.allocHistory, style: theme.textTheme.titleSmall),
                children: [
                  for (final a in allocations)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      title: Text(
                        '${a.type == AllocationEntryType.allocate ? '+' : '-'}${money(a.amountMinor)}',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        '${a.type == AllocationEntryType.allocate ? l10n.allocEntrySet : l10n.allocEntryRelease} \u00B7 ${finance.accountById(a.accountId)?.name ?? ''} \u00B7 ${formatDate(context, a.date)}',
                      ),
                    ),
                ],
              ),
            if (entries.isNotEmpty)
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                title: Text(l10n.goalHistory, style: theme.textTheme.titleSmall),
                children: [
                  for (final e in entries)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      title: Text(
                        '${e.type == GoalEntryType.deposit ? '+' : '-'}${money(e.amountMinor)}',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: e.type == GoalEntryType.deposit ? AppColors.accent(theme.brightness) : null,
                        ),
                      ),
                      subtitle: Text(
                        '${e.type == GoalEntryType.deposit ? l10n.goalEntryDeposit : l10n.goalEntryWithdrawal} \u00B7 ${formatDate(context, e.date)}',
                      ),
                      trailing: IconButton(
                        tooltip: l10n.delete,
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () => _deleteEntry(context, ref, e),
                      ),
                    ),
                ],
              ),
          ],
        ],
      ),
    );
  }

  Future<void> _deleteEntry(BuildContext context, WidgetRef ref, GoalContribution entry) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final uid = ref.read(currentUidProvider);
    if (uid == null) return;
    // Removing a deposit must not leave the goal with a negative total.
    if (entry.type == GoalEntryType.deposit && progress.savedMinor - entry.amountMinor < 0) {
      messenger.showSnackBar(SnackBar(content: Text(l10n.goalTooMuch)));
      return;
    }
    try {
      await SavingsWriter(uid).deleteContribution(entry.id);
    } on Exception {
      messenger.showSnackBar(SnackBar(content: Text(l10n.saveError)));
    }
  }
}

void _openGoalForm(BuildContext context, String currency, SavingsGoal? goal) {
  showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (context) => _GoalForm(currency: currency, goal: goal),
  );
}

void _openEntrySheet(BuildContext context, SavingsGoal goal, GoalEntryType type, int savedMinor) {
  showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (context) => _EntrySheet(goal: goal, type: type, savedMinor: savedMinor),
  );
}

class _GoalForm extends ConsumerStatefulWidget {
  const _GoalForm({required this.currency, this.goal});
  final String currency;
  final SavingsGoal? goal;

  @override
  ConsumerState<_GoalForm> createState() => _GoalFormState();
}

class _GoalFormState extends ConsumerState<_GoalForm> {
  late final TextEditingController _name;
  late final TextEditingController _target;
  DateTime? _date;
  String? _accountId;
  bool _linked = false;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final g = widget.goal;
    _name = TextEditingController(text: g?.name ?? '');
    _target = TextEditingController(text: g == null ? '' : minorToPlain(g.targetMinor, g.currency));
    _date = g?.targetDate;
    _accountId = g?.accountId;
    _linked = g?.isLinked ?? false;
  }

  @override
  void dispose() {
    _name.dispose();
    _target.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null) setState(() => _date = dateOnly(picked));
  }

  Future<void> _save() async {
    final l10n = AppLocalizations.of(context);
    final navigator = Navigator.of(context);
    final uid = ref.read(currentUidProvider);
    if (uid == null) return;
    final name = _name.text.trim();
    final target = parseMinor(_target.text, widget.currency);
    if (name.isEmpty) {
      setState(() => _error = l10n.goalNameRequired);
      return;
    }
    if (target == null || target <= 0) {
      setState(() => _error = l10n.budgetInvalid);
      return;
    }
    if (_linked && _accountId == null) {
      setState(() => _error = l10n.goalChooseAccount);
      return;
    }
    final writer = SavingsWriter(uid);
    final existing = widget.goal;
    final goal = SavingsGoal(
      id: existing?.id ?? writer.newId(),
      name: name,
      currency: widget.currency,
      targetMinor: target,
      createdAt: existing?.createdAt ?? DateTime.now(),
      targetDate: _date,
      accountId: _linked ? _accountId : null,
    );
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await writer.saveGoal(goal);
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

  Future<void> _delete() async {
    final l10n = AppLocalizations.of(context);
    final navigator = Navigator.of(context);
    final uid = ref.read(currentUidProvider);
    final goal = widget.goal;
    if (uid == null || goal == null) return;
    if (goalHasUnresolvedAllocation(goal.id, ref.read(goalAllocationsProvider).value ?? const <AllocationEntry>[])) {
      setState(() => _error = l10n.goalDeleteAllocated);
      return;
    }
    final ok = await confirmDelete(
      context,
      title: l10n.goalDeleteConfirm,
      cancelLabel: l10n.cancel,
      deleteLabel: l10n.delete,
    );
    if (!ok || !mounted) return;
    setState(() => _busy = true);
    try {
      await SavingsWriter(uid).deleteGoal(goal.id);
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
    final accounts = [
      for (final a in ref.watch(accountsProvider).value ?? const <Account>[])
        if (a.currency == widget.currency) a,
    ];
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(controller: _name, maxLength: 60, decoration: InputDecoration(labelText: l10n.goalName)),
          TextField(
            controller: _target,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(labelText: l10n.goalTarget, suffixText: widget.currency),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: _pickDate,
                  child: Text(_date == null ? l10n.goalTargetDate : formatDate(context, _date!)),
                ),
              ),
              if (_date != null)
                IconButton(tooltip: l10n.goalClearDate, onPressed: () => setState(() => _date = null), icon: const Icon(Icons.close)),
            ],
          ),
          const SizedBox(height: 16),
          Text(l10n.goalTracking, style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ChoiceChip(label: Text(l10n.goalManual), selected: !_linked, onSelected: (_) => setState(() => _linked = false)),
              ChoiceChip(label: Text(l10n.goalLinked), selected: _linked, onSelected: (_) => setState(() => _linked = true)),
            ],
          ),
          if (_linked) ...[
            const SizedBox(height: 12),
            if (accounts.isEmpty)
              Text(l10n.goalNoAccounts(widget.currency))
            else
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final a in accounts)
                    ChoiceChip(
                      avatar: Icon(accountTypeIcon(a.type), size: 18),
                      label: Text(a.name),
                      selected: _accountId == a.id,
                      onSelected: (_) => setState(() => _accountId = a.id),
                    ),
                ],
              ),
          ],
          const SizedBox(height: 16),
          if (_error != null) StatusBanner(text: _error!),
          FilledButton(onPressed: _busy ? null : _save, child: Text(l10n.save)),
          if (widget.goal != null) TextButton(onPressed: _busy ? null : _delete, child: Text(l10n.delete)),
        ],
      ),
    );
  }
}

class _EntrySheet extends ConsumerStatefulWidget {
  const _EntrySheet({required this.goal, required this.type, required this.savedMinor});
  final SavingsGoal goal;
  final GoalEntryType type;
  final int savedMinor;

  @override
  ConsumerState<_EntrySheet> createState() => _EntrySheetState();
}

class _EntrySheetState extends ConsumerState<_EntrySheet> {
  final _amount = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final l10n = AppLocalizations.of(context);
    final navigator = Navigator.of(context);
    final uid = ref.read(currentUidProvider);
    if (uid == null) return;
    final amount = parseMinor(_amount.text, widget.goal.currency);
    if (amount == null || amount <= 0) {
      setState(() => _error = l10n.budgetInvalid);
      return;
    }
    if (widget.type == GoalEntryType.withdrawal && amount > widget.savedMinor) {
      setState(() => _error = l10n.goalTooMuch);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await SavingsWriter(uid).addContribution(
        goalId: widget.goal.id,
        type: widget.type,
        amountMinor: amount,
        date: DateTime.now(),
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
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(widget.goal.name, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 12),
          TextField(
            controller: _amount,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(labelText: l10n.goalAmount, suffixText: widget.goal.currency),
          ),
          const SizedBox(height: 16),
          if (_error != null) StatusBanner(text: _error!),
          FilledButton(
            onPressed: _busy ? null : _save,
            child: Text(widget.type == GoalEntryType.deposit ? l10n.goalDeposit : l10n.goalWithdraw),
          ),
        ],
      ),
    );
  }
}
