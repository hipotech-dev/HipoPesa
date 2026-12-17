import 'package:material_ui/material_ui.dart';

import '../../l10n/generated/app_localizations.dart';
import 'ui.dart';

/// Honest empty state for features scheduled in a later milestone.
/// It shows no data and has no controls, so nothing here can be mistaken for real figures.
class UpcomingFeatureCard extends StatelessWidget {
  const UpcomingFeatureCard({super.key, required this.icon, required this.title, required this.milestone});
  final IconData icon;
  final String title;
  final int milestone;

  @override
  Widget build(BuildContext context) => EmptyState(
        icon: icon,
        title: title,
        body: AppLocalizations.of(context).comingInMilestone(milestone),
      );
}
