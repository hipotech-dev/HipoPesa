import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_tokens.dart';

/// Card with the standard inner padding.
class SurfaceCard extends StatelessWidget {
  const SurfaceCard({super.key, required this.child, this.padding = const EdgeInsets.all(Space.xl)});
  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => Card(child: Padding(padding: padding, child: child));
}

class SectionHeader extends StatelessWidget {
  const SectionHeader({super.key, required this.title, this.action});
  final String title;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Row(
        children: [
          Expanded(child: Text(title, style: Theme.of(context).textTheme.titleMedium)),
          ?action,
        ],
      );
}

/// Tinted square holding an icon.
class IconBadge extends StatelessWidget {
  const IconBadge({super.key, required this.icon, this.color, this.size = 42});
  final IconData icon;
  final Color? color;
  final double size;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tint = color ?? scheme.primary;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: tint.withValues(alpha: 0.13),
        borderRadius: BorderRadius.circular(Radii.md),
      ),
      child: Icon(icon, size: Sizes.icon, color: tint),
    );
  }
}

/// A refined round badge for a focused screen: a soft lavender disc, a thin ring and a gentle glow.
/// Used above the heading of the PIN and sign-in screens.
class BrandBadge extends StatelessWidget {
  const BrandBadge({super.key, required this.icon, this.size = 72});
  final IconData icon;
  final double size;

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: primary.withValues(alpha: 0.09),
        border: Border.all(color: primary.withValues(alpha: 0.16)),
        boxShadow: [BoxShadow(color: primary.withValues(alpha: 0.12), blurRadius: 24, offset: const Offset(0, 8))],
      ),
      child: Icon(icon, size: size * 0.4, color: primary),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon, required this.title, this.body, this.action, this.headline});
  final IconData icon;
  final String? headline;
  final String title;
  final String? body;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SurfaceCard(
      padding: const EdgeInsets.all(Space.xxl),
      child: SizedBox(
        width: double.infinity,
        child: Column(
          children: [
            IconBadge(icon: icon, size: 56),
            const SizedBox(height: Space.lg),
            if (headline != null) ...[
              Text(headline!, textAlign: TextAlign.center, style: theme.textTheme.headlineSmall),
              const SizedBox(height: Space.md),
            ],
            Text(title, textAlign: TextAlign.center, style: theme.textTheme.titleMedium),
            if (body != null) ...[
              const SizedBox(height: Space.sm),
              Text(
                body!,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
              ),
            ],
            if (action != null) ...[const SizedBox(height: Space.xl), action!],
          ],
        ),
      ),
    );
  }
}

/// Inline error or success banner.
class StatusBanner extends StatelessWidget {
  const StatusBanner({super.key, required this.text, this.isError = true});
  final String text;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = isError ? scheme.error : scheme.primary;
    return Container(
      margin: const EdgeInsets.only(bottom: Space.lg),
      padding: const EdgeInsets.all(Space.md),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(Radii.md),
      ),
      child: Row(
        children: [
          Icon(isError ? Icons.error_outline : Icons.check_circle_outline, size: Sizes.icon, color: color),
          const SizedBox(width: Space.md),
          Expanded(child: Text(text, style: TextStyle(color: color, fontWeight: FontWeight.w600))),
        ],
      ),
    );
  }
}

/// Fades and lifts its child into place once. [order] staggers siblings.
class FadeIn extends StatefulWidget {
  const FadeIn({super.key, required this.child, this.order = 0});
  final Widget child;
  final int order;

  @override
  State<FadeIn> createState() => _FadeInState();
}

class _FadeInState extends State<FadeIn> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final CurvedAnimation _curve;

  @override
  void initState() {
    super.initState();
    final delay = 60 * widget.order;
    final total = Motion.slow.inMilliseconds + delay;
    _controller = AnimationController(vsync: this, duration: Duration(milliseconds: total));
    _curve = CurvedAnimation(parent: _controller, curve: Interval(delay / total, 1, curve: Motion.curve));
    _controller.forward();
  }

  @override
  void dispose() {
    _curve.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (Motion.reduced(context)) return widget.child;
    return FadeTransition(
      opacity: _curve,
      child: SlideTransition(
        position: Tween(begin: const Offset(0, 0.03), end: Offset.zero).animate(_curve),
        child: widget.child,
      ),
    );
  }
}

/// Static placeholder blocks shown while data loads.
class SkeletonList extends StatelessWidget {
  const SkeletonList({super.key});

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.surfaceContainerHighest;
    Widget block(double height) => Container(
          height: height,
          margin: const EdgeInsets.only(bottom: Space.lg),
          decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(Radii.lg)),
        );
    return FadeIn(child: Column(children: [block(132), block(88), block(88)]));
  }
}

/// Asks the user to confirm a destructive action.
Future<bool> confirmDelete(
  BuildContext context, {
  required String title,
  required String cancelLabel,
  required String deleteLabel,
}) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) {
      final scheme = Theme.of(dialogContext).colorScheme;
      return AlertDialog(
        icon: Icon(Icons.delete_outline, color: scheme.error),
        title: Text(title),
        actions: [
          TextButton(onPressed: () => Navigator.of(dialogContext).pop(false), child: Text(cancelLabel)),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: scheme.error, foregroundColor: scheme.onError),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(deleteLabel),
          ),
        ],
      );
    },
  );
  return confirmed ?? false;
}
