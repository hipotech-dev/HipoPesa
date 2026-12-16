import 'package:material_ui/material_ui.dart';

import '../../l10n/generated/app_localizations.dart';

/// Honest empty state for features scheduled in a later milestone.
/// It shows no data and has no controls, so nothing here can be mistaken for real figures.
class UpcomingFeatureCard extends StatelessWidget {
  const UpcomingFeatureCard({super.key, required this.icon, required this.title, required this.milestone});
  final IconData icon;
  final String title;
  final int milestone;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Row(
          children: [
            CircleAvatar(
              radius: 24,
              backgroundColor: theme.colorScheme.primaryContainer,
              child: Icon(icon, color: theme.colorScheme.onPrimaryContainer),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  Text(
                    AppLocalizations.of(context).comingInMilestone(milestone),
                    style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
