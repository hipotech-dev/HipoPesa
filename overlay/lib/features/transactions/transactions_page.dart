import 'package:material_ui/material_ui.dart';

import '../../l10n/generated/app_localizations.dart';
import '../../shared/widgets/app_page.dart';
import '../../shared/widgets/upcoming_feature_card.dart';

class TransactionsPage extends StatelessWidget {
  const TransactionsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AppPage(
      title: l10n.navTransactions,
      children: [UpcomingFeatureCard(icon: Icons.swap_horiz_rounded, title: l10n.transactionsComingSoon, milestone: 3)],
    );
  }
}
