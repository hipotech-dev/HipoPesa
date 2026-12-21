import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../finance/application/finance_providers.dart';
import '../../finance/domain/finance_models.dart';
import 'dashboard_section_header.dart';

/// Exactly three actions: Add expense, Income, Transfer.
///
/// Transfer needs two accounts in the same currency (the existing rule). When
/// that is not met the pill stays visible but disabled, with an explanation.
class DashboardQuickActions extends StatelessWidget {
  const DashboardQuickActions({super.key, required this.data});
  final FinanceData data;

  static bool canTransfer(FinanceData data) {
    final counts = <String, int>{};
    for (final a in data.accounts) {
      counts[a.currency] = (counts[a.currency] ?? 0) + 1;
    }
    return counts.values.any((n) => n >= 2);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    void open(TxType type) => context.push('${AppRoutes.newTransaction}?type=${type.name}');
    final transferOk = canTransfer(data);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DashboardSectionHeader(title: l10n.quickActions),
        const SizedBox(height: Space.xs),
        // One equal-width row: the three actions fit side by side from 320dp up,
        // so they never wrap onto a second line or push below the fold.
        Row(
          children: [
            Expanded(
              child: QuickActionButton(icon: Icons.add, label: l10n.addExpense, onTap: () => open(TxType.expense)),
            ),
            const SizedBox(width: Space.sm),
            Expanded(
              child: QuickActionButton(icon: Icons.south_west, label: l10n.income, onTap: () => open(TxType.income)),
            ),
            const SizedBox(width: Space.sm),
            Expanded(
              child: QuickActionButton(
                icon: Icons.swap_horiz,
                label: l10n.transfer,
                onTap: transferOk ? () => open(TxType.transfer) : null,
                disabledHint: l10n.transferUnavailable,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// Compact pill with a pressed state. A null [onTap] renders it disabled.
class QuickActionButton extends StatefulWidget {
  const QuickActionButton({super.key, required this.icon, required this.label, required this.onTap, this.disabledHint});
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final String? disabledHint;

  @override
  State<QuickActionButton> createState() => _QuickActionButtonState();
}

class _QuickActionButtonState extends State<QuickActionButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final enabled = widget.onTap != null;
    final accent = AppColors.accent(theme.brightness);
    final reduced = Motion.reduced(context);

    final pill = AnimatedScale(
      scale: _pressed && !reduced ? 0.96 : 1,
      duration: Motion.fast,
      curve: Motion.curve,
      child: Opacity(
        opacity: enabled ? 1 : 0.45,
        child: Material(
          color: theme.colorScheme.surface,
          shape: StadiumBorder(side: BorderSide(color: theme.colorScheme.outlineVariant)),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: widget.onTap,
            onHighlightChanged: (v) => setState(() => _pressed = v),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: Sizes.touch),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: Space.sm),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(widget.icon, size: 17, color: accent),
                    const SizedBox(width: Space.xs + 2),
                    Flexible(
                      child: Text(
                        widget.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelLarge?.copyWith(fontSize: 13.5),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );

    final semantic = Semantics(
      button: true,
      enabled: enabled,
      label: widget.label,
      onTap: widget.onTap,
      excludeSemantics: true,
      child: pill,
    );
    return !enabled && widget.disabledHint != null ? Tooltip(message: widget.disabledHint!, child: semantic) : semantic;
  }
}
