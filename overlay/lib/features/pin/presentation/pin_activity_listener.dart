import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../application/pin_gate_controller.dart';

/// Tells the PIN gate the user is active, so the inactivity timer restarts and the
/// server-side unlock slides forward. Does nothing visible.
class PinActivityListener extends ConsumerWidget {
  const PinActivityListener({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    void touch() => ref.read(pinGateProvider.notifier).noteActivity();
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) => touch(),
      onPointerMove: (_) => touch(),
      child: child,
    );
  }
}
