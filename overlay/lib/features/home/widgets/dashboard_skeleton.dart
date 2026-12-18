import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_tokens.dart';
import '../../../shared/widgets/ui.dart';

/// Placeholder blocks with the real cards' heights, so content arriving does not shift the layout.
class DashboardSkeleton extends StatelessWidget {
  const DashboardSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.surfaceContainerHighest;
    Widget block(double height, [double radius = Radii.lg]) => Container(
          height: height,
          margin: const EdgeInsets.only(bottom: Space.lg),
          decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(radius)),
        );
    return FadeIn(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [block(170, Radii.xl), block(64, Radii.md), block(44, Radii.pill), block(110), block(260)],
      ),
    );
  }
}
