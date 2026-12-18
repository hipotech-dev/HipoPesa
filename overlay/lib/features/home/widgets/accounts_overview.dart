import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/router/app_router.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../shared/widgets/ui.dart';
import '../../finance/application/finance_providers.dart';
import '../../finance/domain/money.dart';
import '../../finance/presentation/format_helpers.dart';
import '../balance_visibility.dart';
import 'dashboard_section_header.dart';

/// Per-account balances. Only shown with more than one account: with a single
/// account its balance already is the headline total.
class AccountsOverview extends ConsumerWidget {
  const AccountsOverview({super.key, required this.data, this.maxColumns = 3});
  final FinanceData data;
  final int maxColumns;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final lang = languageCodeOf(context);
    final theme = Theme.of(context);
    final hidden = ref.watch(balanceHiddenProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DashboardSectionHeader(
          title: l10n.yourAccounts,
          actionLabel: l10n.viewAll,
          onAction: () => context.push(AppRoutes.accounts),
        ),
        const SizedBox(height: Space.sm),
        LayoutBuilder(
          builder: (context, constraints) {
            var columns = constraints.maxWidth >= 620 ? 3 : (constraints.maxWidth >= 340 ? 2 : 1);
            if (columns > maxColumns) columns = maxColumns;
            final width = (constraints.maxWidth - Space.md * (columns - 1)) / columns;
            return Wrap(
              spacing: Space.md,
              runSpacing: Space.md,
              children: [
                for (final a in data.accounts)
                  SizedBox(
                    width: width,
                    child: Card(
                      child: InkWell(
                        onTap: () => context.push(AppRoutes.account(a.id)),
                        child: Padding(
                          padding: const EdgeInsets.all(Space.lg),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              IconBadge(icon: accountTypeIcon(a.type), size: 36),
                              const SizedBox(height: Space.md),
                              Text(a.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodySmall),
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  hidden ? maskedAmount : formatMinor(data.balances[a.id] ?? 0, a.currency, locale: lang),
                                  style: theme.textTheme.titleMedium,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}
