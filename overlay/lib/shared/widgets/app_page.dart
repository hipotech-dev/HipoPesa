import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_tokens.dart';
import 'ui.dart';

/// Standard scrolling page with safe-area handling and a responsive max width.
class AppPage extends StatelessWidget {
  const AppPage({
    super.key,
    required this.title,
    required this.children,
    this.subtitle,
    this.leading,
    this.maxWidth = 1200,
  });

  final String title;
  final String? subtitle;
  final Widget? leading;
  final double maxWidth;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final gutter = Breakpoints.isDesktop(context) ? Space.xxl : Space.lg;
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(gutter, Space.xl, gutter, Space.xxl),
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxWidth),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    if (leading != null) ...[leading!, const SizedBox(width: Space.md)],
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(title, style: theme.textTheme.headlineMedium),
                          if (subtitle != null)
                            Text(
                              subtitle!,
                              style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: Space.xl),
                for (var i = 0; i < children.length; i++) ...[
                  FadeIn(order: i, child: children[i]),
                  const SizedBox(height: Space.lg),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
