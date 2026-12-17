import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/router/app_router.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../shared/widgets/app_shell.dart';
import '../../../shared/widgets/async_body.dart';
import '../../../shared/widgets/ui.dart';
import '../application/finance_providers.dart';
import '../domain/money.dart';
import 'format_helpers.dart';

class AccountsPage extends ConsumerWidget {
  const AccountsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final lang = languageCodeOf(context);

    return Scaffold(
      appBar: AppBar(automaticallyImplyLeading: false, leading: const HomeBackButton(), title: Text(l10n.accounts)),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 960),
            child: ListView(
              padding: const EdgeInsets.all(Space.xl),
              children: [
                AsyncBody(
                  value: ref.watch(financeProvider),
                  builder: (context, data) {
                    if (data.accounts.isEmpty) {
                      return EmptyState(
                        icon: Icons.account_balance_wallet_outlined,
                        title: l10n.noAccountsTitle,
                        body: l10n.noAccountsBody,
                      );
                    }
                    return FadeIn(
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          final columns = constraints.maxWidth >= 680 ? 2 : 1;
                          final width = (constraints.maxWidth - Space.md * (columns - 1)) / columns;
                          return Wrap(
                            spacing: Space.md,
                            runSpacing: Space.md,
                            children: [
                              for (final a in data.accounts)
                                SizedBox(
                                  width: width,
                                  child: Card(
                                    child: ListTile(
                                      contentPadding: const EdgeInsets.all(Space.lg),
                                      onTap: () => context.push(AppRoutes.account(a.id)),
                                      leading: IconBadge(icon: accountTypeIcon(a.type)),
                                      title: Text(a.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                                      subtitle: Text(accountTypeLabel(l10n, a.type)),
                                      trailing: Text(
                                        formatMinor(data.balances[a.id] ?? 0, a.currency, locale: lang),
                                        style: theme.textTheme.titleMedium,
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          );
                        },
                      ),
                    );
                  },
                ),
                const SizedBox(height: Space.md),
                Text(l10n.manualBalanceNote, style: theme.textTheme.bodySmall),
                const SizedBox(height: Space.xl),
                Align(
                  alignment: Alignment.centerLeft,
                  child: FilledButton.icon(
                    onPressed: () => context.push(AppRoutes.newAccount),
                    icon: const Icon(Icons.add),
                    label: Text(l10n.addAccount),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
