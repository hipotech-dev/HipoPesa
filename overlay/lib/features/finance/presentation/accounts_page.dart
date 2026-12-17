import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/router/app_router.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../shared/widgets/async_body.dart';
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
      appBar: AppBar(title: Text(l10n.accounts)),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                AsyncBody(
                  value: ref.watch(financeProvider),
                  builder: (context, data) {
                    if (data.accounts.isEmpty) {
                      return Card(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(l10n.noAccountsTitle, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                              const SizedBox(height: 8),
                              Text(l10n.noAccountsBody),
                            ],
                          ),
                        ),
                      );
                    }
                    return Card(
                      child: Column(
                        children: [
                          for (final a in data.accounts)
                            ListTile(
                              onTap: () => context.push(AppRoutes.account(a.id)),
                              leading: CircleAvatar(
                                backgroundColor: theme.colorScheme.primaryContainer,
                                child: Icon(accountTypeIcon(a.type), color: theme.colorScheme.onPrimaryContainer),
                              ),
                              title: Text(a.name),
                              subtitle: Text(accountTypeLabel(l10n, a.type)),
                              trailing: Text(
                                formatMinor(data.balances[a.id] ?? 0, a.currency, locale: lang),
                                style: const TextStyle(fontWeight: FontWeight.w700),
                              ),
                            ),
                        ],
                      ),
                    );
                  },
                ),
                const SizedBox(height: 12),
                Text(l10n.manualBalanceNote, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
                const SizedBox(height: 20),
                FilledButton.icon(
                  onPressed: () => context.push(AppRoutes.newAccount),
                  icon: const Icon(Icons.add),
                  label: Text(l10n.addAccount),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
