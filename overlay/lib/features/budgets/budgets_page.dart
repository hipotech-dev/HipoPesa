import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/settings/settings_controller.dart';
import '../../core/theme/app_colors.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../shared/widgets/app_page.dart';
import '../../shared/widgets/async_body.dart';
import '../../shared/widgets/ui.dart';
import '../finance/application/finance_providers.dart';
import '../finance/domain/default_categories.dart';
import '../finance/domain/money.dart';
import '../finance/presentation/format_helpers.dart';
import '../reports/domain/report_period.dart' show dateOnly, formatRange;
import '../savings/savings_section.dart';
import 'budget_data.dart';
import 'budget_period.dart';

enum _Section { budgets, goals }

String _periodLabel(AppLocalizations l10n, BudgetPeriod p) => switch (p) {
      BudgetPeriod.daily => l10n.periodDaily,
      BudgetPeriod.weekly => l10n.periodWeekly,
      BudgetPeriod.monthly => l10n.periodMonthly,
      BudgetPeriod.custom => l10n.periodCustom,
    };

class BudgetsPage extends ConsumerStatefulWidget {
  const BudgetsPage({super.key});

  @override
  ConsumerState<BudgetsPage> createState() => _BudgetsPageState();
}

class _BudgetsPageState extends ConsumerState<BudgetsPage> {
  _Section _section = _Section.budgets;
  BudgetPeriod _period = BudgetPeriod.monthly;
  DateTime _reference = dateOnly(DateTime.now());

  void _setPeriod(BudgetPeriod p) => setState(() {
        _period = p;
        _reference = dateOnly(DateTime.now());
      });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final currency = ref.watch(settingsControllerProvider.select((s) => s.defaultCurrency));
    return AppPage(
      title: l10n.navBudgets,
      subtitle: l10n.budgetsIn(currency),
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ChoiceChip(
              label: Text(l10n.budgetsTab),
              selected: _section == _Section.budgets,
              onSelected: (_) => setState(() => _section = _Section.budgets),
            ),
            ChoiceChip(
              label: Text(l10n.goalsTab),
              selected: _section == _Section.goals,
              onSelected: (_) => setState(() => _section = _Section.goals),
            ),
          ],
        ),
        if (_section == _Section.goals)
          SavingsSection(currency: currency)
        else ...[
          FilledButton.icon(
            onPressed: () => _openForm(context, currency, null, _period),
            icon: const Icon(Icons.add),
            label: Text(l10n.budgetAdd),
          ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final p in BudgetPeriod.values)
                ChoiceChip(label: Text(_periodLabel(l10n, p)), selected: _period == p, onSelected: (_) => _setPeriod(p)),
            ],
          ),
          if (_period != BudgetPeriod.custom) _PeriodNavigator(
            period: _period,
            reference: _reference,
            onMove: (steps) => setState(() => _reference = shiftReference(_period, _reference, steps)),
            onCurrent: () => setState(() => _reference = dateOnly(DateTime.now())),
          ),
          AsyncBody(
            value: ref.watch(financeProvider),
            builder: (context, finance) => AsyncBody(
              value: ref.watch(budgetsProvider),
              builder: (context, all) {
                final budgets = [
                  for (final b in all)
                    if (b.currency == currency && b.period == _period) b,
                ];
                if (_period == BudgetPeriod.custom) {
                  budgets.sort((a, b) => (b.startDate ?? DateTime(1970)).compareTo(a.startDate ?? DateTime(1970)));
                }
                if (budgets.isEmpty) {
                  return EmptyState(
                    icon: Icons.pie_chart_rounded,
                    title: l10n.budgetEmpty,
                    body: l10n.budgetEmptyBody,
                  );
                }
                return Column(
                  children: [
                    for (final b in budgets)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: _BudgetCard(
                          budget: b,
                          reference: _reference,
                          spent: budgetSpent(b, finance.transactions, _reference),
                          onTap: () => _openForm(context, currency, b, _period),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        ],
      ],
    );
  }
}

class _PeriodNavigator extends StatelessWidget {
  const _PeriodNavigator({
    required this.period,
    required this.reference,
    required this.onMove,
    required this.onCurrent,
  });

  final BudgetPeriod period;
  final DateTime reference;
  final void Function(int steps) onMove;
  final VoidCallback onCurrent;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final lang = languageCodeOf(context);
    final window = windowFor(period, reference);
    final isCurrent = window.contains(DateTime.now());
    final label = period == BudgetPeriod.monthly
        ? DateFormat.yMMMM(lang).format(window.from)
        : formatRange(window, lang);
    return Row(
      children: [
        IconButton(tooltip: l10n.budgetPrevious, onPressed: () => onMove(-1), icon: const Icon(Icons.chevron_left)),
        Expanded(
          child: Text(label, textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleMedium),
        ),
        IconButton(tooltip: l10n.budgetNext, onPressed: () => onMove(1), icon: const Icon(Icons.chevron_right)),
        if (!isCurrent) TextButton(onPressed: onCurrent, child: Text(l10n.budgetCurrent)),
      ],
    );
  }
}

String _categoryName(BuildContext context, String id) => id == allSpending
    ? AppLocalizations.of(context).budgetAll
    : categoryById(id)?.nameFor(languageCodeOf(context)) ?? id;

class _BudgetCard extends StatelessWidget {
  const _BudgetCard({required this.budget, required this.reference, required this.spent, required this.onTap});
  final Budget budget;
  final DateTime reference;
  final int spent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final lang = languageCodeOf(context);
    final now = DateTime.now();
    final window = budget.windowAt(reference);
    final phase = phaseOf(window, now);
    final percent = spent * 100 ~/ budget.amountMinor;
    final color = spent >= budget.amountMinor
        ? theme.colorScheme.error
        : percent >= 75
            ? AppColors.warning
            : theme.colorScheme.primary;
    String money(int value) => formatMinor(value, budget.currency, locale: lang);
    final left = budget.amountMinor - spent;
    final perDay = perDayLeftMinor(remainingMinor: left, window: window, now: now);
    final muted = theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    return InkWell(
      onTap: onTap,
      child: SurfaceCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(_categoryName(context, budget.category), style: theme.textTheme.titleMedium),
            if (budget.period == BudgetPeriod.custom) ...[
              Text(formatRange(window, lang), style: muted),
              if (phase == BudgetPhase.upcoming) Text(l10n.budgetUpcoming(formatDate(context, window.from)), style: muted),
              if (phase == BudgetPhase.ended) Text(l10n.budgetEnded(formatDate(context, window.lastDay)), style: muted),
            ],
            const SizedBox(height: 8),
            LinearProgressIndicator(value: (percent / 100).clamp(0.0, 1.0), color: color, minHeight: 8),
            const SizedBox(height: 8),
            Text(l10n.budgetSpent(money(spent), money(budget.amountMinor), percent)),
            Text(
              left >= 0 ? l10n.budgetLeft(money(left)) : l10n.budgetOver(money(-left)),
              style: TextStyle(color: color, fontWeight: FontWeight.w700),
            ),
            if (perDay != null && budget.period != BudgetPeriod.daily) Text(l10n.budgetPerDay(money(perDay)), style: muted),
          ],
        ),
      ),
    );
  }
}

void _openForm(BuildContext context, String currency, Budget? budget, BudgetPeriod period) {
  showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (context) => _BudgetForm(currency: currency, budget: budget, initialPeriod: period),
  );
}

class _BudgetForm extends ConsumerStatefulWidget {
  const _BudgetForm({required this.currency, required this.initialPeriod, this.budget});
  final String currency;
  final Budget? budget;
  final BudgetPeriod initialPeriod;

  @override
  ConsumerState<_BudgetForm> createState() => _BudgetFormState();
}

class _BudgetFormState extends ConsumerState<_BudgetForm> {
  late final TextEditingController _amount;
  late String _category;
  late BudgetPeriod _period;
  DateTime? _start;
  DateTime? _end;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final b = widget.budget;
    _category = b?.category ?? allSpending;
    _period = b?.period ?? widget.initialPeriod;
    _start = b?.startDate;
    _end = b?.endDate;
    _amount = TextEditingController(text: b == null ? '' : minorToPlain(b.amountMinor, b.currency));
  }

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  Future<void> _pickDate({required bool start}) async {
    final initial = (start ? _start : _end) ?? DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked == null) return;
    setState(() {
      if (start) {
        _start = dateOnly(picked);
      } else {
        _end = dateOnly(picked);
      }
    });
  }

  Future<void> _write({required bool delete}) async {
    final l10n = AppLocalizations.of(context);
    final navigator = Navigator.of(context);
    final uid = ref.read(currentUidProvider);
    final amount = parseMinor(_amount.text, widget.currency);
    if (uid == null) return;
    if (!delete && (amount == null || amount <= 0)) {
      setState(() => _error = l10n.budgetInvalid);
      return;
    }
    var start = _start;
    var end = _end;
    if (!delete && _period == BudgetPeriod.custom) {
      if (start == null || end == null) {
        setState(() => _error = l10n.budgetDatesRequired);
        return;
      }
      if (end.isBefore(start)) (start, end) = (end, start);
    }
    final budget = Budget(
      currency: widget.currency,
      category: _category,
      amountMinor: amount ?? 0,
      period: _period,
      startDate: _period == BudgetPeriod.custom ? start : null,
      endDate: _period == BudgetPeriod.custom ? end : null,
    );
    setState(() => _busy = true);
    try {
      final doc = budgetCollection(uid).doc(widget.budget?.id ?? budget.id);
      if (delete) {
        await doc.delete();
      } else {
        await doc.set(budget.toMap());
      }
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
    final editing = widget.budget != null;
    String dateText(DateTime? d) => d == null ? l10n.budgetChooseDate : formatDate(context, d);
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _amount,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(labelText: l10n.budgetLimitAmount, suffixText: widget.currency),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final p in BudgetPeriod.values)
                ChoiceChip(
                  label: Text(_periodLabel(l10n, p)),
                  selected: _period == p,
                  onSelected: editing ? null : (_) => setState(() => _period = p),
                ),
            ],
          ),
          if (_period == BudgetPeriod.custom) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: editing ? null : () => _pickDate(start: true),
                    child: Text('${l10n.budgetStartDate}: ${dateText(_start)}'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton(
                    onPressed: editing ? null : () => _pickDate(start: false),
                    child: Text('${l10n.budgetEndDate}: ${dateText(_end)}'),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final id in [allSpending, for (final c in expenseCategories) c.id])
                ChoiceChip(
                  label: Text(_categoryName(context, id)),
                  selected: _category == id,
                  onSelected: editing ? null : (_) => setState(() => _category = id),
                ),
            ],
          ),
          const SizedBox(height: 16),
          if (_error != null) StatusBanner(text: _error!),
          FilledButton(onPressed: _busy ? null : () => _write(delete: false), child: Text(l10n.save)),
          if (editing)
            TextButton(onPressed: _busy ? null : () => _write(delete: true), child: Text(l10n.delete)),
        ],
      ),
    );
  }
}
