import 'package:material_ui/material_ui.dart';

import '../../l10n/generated/app_localizations.dart';
import '../../shared/widgets/app_page.dart';
import '../../shared/widgets/upcoming_feature_card.dart';

class ReportsPage extends StatelessWidget {
  const ReportsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AppPage(
      title: l10n.navReports,
      children: [UpcomingFeatureCard(icon: Icons.insert_chart_rounded, title: l10n.reportsComingSoon, milestone: 6)],
    );
  }
}
