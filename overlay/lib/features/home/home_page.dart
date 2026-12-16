import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/firebase/firebase_bootstrap.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../shared/widgets/app_page.dart';
import '../../shared/widgets/upcoming_feature_card.dart';

class HomePage extends ConsumerWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final firebaseReady = ref.watch(firebaseReadyProvider);

    return AppPage(
      title: l10n.navHome,
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l10n.welcomeHeadline, style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                Text(l10n.welcomeBody, style: theme.textTheme.bodyLarge?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
              ],
            ),
          ),
        ),
        UpcomingFeatureCard(icon: Icons.account_balance_wallet_outlined, title: l10n.dashboardComingSoon, milestone: 3),
        Card(
          child: ListTile(
            leading: Icon(firebaseReady ? Icons.cloud_done_outlined : Icons.cloud_off_outlined),
            title: Text(firebaseReady ? l10n.firebaseConnected : l10n.firebaseNotConfigured),
          ),
        ),
      ],
    );
  }
}
