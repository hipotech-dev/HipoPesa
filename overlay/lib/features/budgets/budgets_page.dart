import 'package:flutter_riverpod/flutter_riverpod.dart';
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
import 'budget_data.dart';

class BudgetsPage extends ConsumerWidget {
  const BudgetsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final currency = ref.watch(settingsControllerProvider.select((s) => s.defaultCurrency));
    return AppPage(
      title: l10n.navBudgets,
      subtitle: l10n.budgetThisMonth(currency),
      children: [
        FilledButton.icon(
          onPressed: () => _openForm(context, currency, null),
          icon: const Icon(Icons.add),
          label: Text(l10n.budgetAdd),
        ),
        AsyncBody(
          value: ref.watch(financeProvider),
          builder: (context, finance) => AsyncBody(
            value: ref.watch(budgetsProvider),
            builder: (context, all) {
              final budgets = [for (final b in all) if (b.currency == currency) b];
              if (budgets.isEmpty) {
                return EmptyState(icon: Icons.pie_chart_rounded, title: l10n.budgetEmpty);
              }
              return Column(
                children: [
                  for (final b in budgets)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _BudgetCard(
                        budget: b,
                        spent: budgetSpent(b, finance.transactions, DateTime.now()),
                        onTap: () => _openForm(context, currency, b),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}

String _categoryName(BuildContext context, String id) => id == allSpending
    ? AppLocalizations.of(context).budgetAll
    : categoryById(id)?.nameFor(languageCodeOf(context)) ?? id;

class _BudgetCard extends StatelessWidget {
  const _BudgetCard({required this.budget, required this.spent, required this.onTap});
  final Budget budget;
  final int spent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final percent = spent * 100 ~/ budget.amountMinor;
    final color = spent >= budget.amountMinor
        ? theme.colorScheme.error
        : percent >= 75
            ? AppColors.warning
            : theme.colorScheme.primary;
    String money(int value) => formatMinor(value, budget.currency, locale: languageCodeOf(context));
    final left = budget.amountMinor - spent;
    return InkWell(
      onTap: onTap,
      child: SurfaceCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(_categoryName(context, budget.category), style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            LinearProgressIndicator(value: (percent / 100).clamp(0.0, 1.0), color: color, minHeight: 8),
            const SizedBox(height: 8),
            Text(l10n.budgetSpent(money(spent), money(budget.amountMinor), percent)),
            Text(
              left >= 0 ? l10n.budgetLeft(money(left)) : l10n.budgetOver(money(-left)),
              style: TextStyle(color: color, fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
    );
  }
}

void _openForm(BuildContext context, String currency, Budget? budget) {
  showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (context) => _BudgetForm(currency: currency, budget: budget),
  );
}

class _BudgetForm extends ConsumerStatefulWidget {
  const _BudgetForm({required this.currency, this.budget});
  final String currency;
  final Budget? budget;

  @override
  ConsumerState<_BudgetForm> createState() => _BudgetFormState();
}

class _BudgetFormState extends ConsumerState<_BudgetForm> {
  late final TextEditingController _amount;
  late String _category;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final b = widget.budget;
    _category = b?.category ?? allSpending;
    _amount = TextEditingController(text: b == null ? '' : minorToPlain(b.amountMinor, b.currency));
  }

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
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
    final budget = Budget(currency: widget.currency, category: _category, amountMinor: amount ?? 0);
    setState(() => _busy = true);
    try {
      final doc = budgetCollection(uid).doc(budget.id);
      if (delete) {
        await doc.delete();
      } else {
        await doc.set({'currency': budget.currency, 'category': budget.category, 'amountMinor': budget.amountMinor});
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
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _amount,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(labelText: l10n.budgetLimit, suffixText: widget.currency),
          ),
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
