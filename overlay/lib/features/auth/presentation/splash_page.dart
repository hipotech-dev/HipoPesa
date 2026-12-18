import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../shared/widgets/brand_logo.dart';

/// Shown while the app works out who is signed in.
///
/// Mirrors the loading screen in web/index.html (same mark, wordmark, spacing and
/// colours) so the hand-off from the page to the app is invisible.
class SplashPage extends StatefulWidget {
  const SplashPage({super.key});

  @override
  State<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState extends State<SplashPage> with SingleTickerProviderStateMixin {
  late final AnimationController _controller =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 2600));

  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (!Motion.reduced(context)) _controller.repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final l10n = AppLocalizations.of(context);

    return Scaffold(
      body: Center(
        child: Semantics(
          label: l10n.appName,
          liveRegion: true,
          child: ExcludeSemantics(
            child: AnimatedBuilder(
              animation: _controller,
              builder: (context, _) {
                // One slow breath per cycle; the bar sweeps across at its own pace.
                final t = _controller.value;
                final breath = 1 + 0.045 * (0.5 - 0.5 * math.cos(t * 2 * math.pi));
                final sweep = (t * 2) % 1.0;
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: 72,
                      height: 72,
                      child: Stack(
                        clipBehavior: Clip.none,
                        alignment: Alignment.center,
                        children: [
                          Positioned(
                            left: -94,
                            top: -94,
                            child: Container(
                              width: 260,
                              height: 260,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: RadialGradient(
                                  colors: [
                                    AppColors.violet.withValues(alpha: dark ? 0.34 : 0.16),
                                    AppColors.violet.withValues(alpha: 0),
                                  ],
                                  stops: const [0, 0.68],
                                ),
                              ),
                            ),
                          ),
                          Transform.scale(
                            scale: breath,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(18),
                                boxShadow: [
                                  BoxShadow(
                                    color: AppColors.violet.withValues(alpha: 0.45),
                                    blurRadius: 28,
                                    offset: const Offset(0, 12),
                                  ),
                                ],
                              ),
                              child: const BrandMark(size: 72),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 22),
                    Text(
                      l10n.appName,
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.5,
                        color: theme.colorScheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 34),
                    _SweepBar(progress: sweep, dark: dark),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

/// A thin track with a violet gradient that sweeps left to right.
class _SweepBar extends StatelessWidget {
  const _SweepBar({required this.progress, required this.dark});
  final double progress;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    const width = 120.0;
    const segment = width * 0.45;
    final track = (dark ? AppColors.violetSoft : AppColors.violet).withValues(alpha: dark ? 0.16 : 0.14);
    final reduced = Motion.reduced(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(3),
      child: SizedBox(
        width: width,
        height: 3,
        child: Stack(
          children: [
            Positioned.fill(child: ColoredBox(color: track)),
            Positioned(
              left: reduced ? 0 : -segment + (width + segment) * progress,
              width: reduced ? width : segment,
              top: 0,
              bottom: 0,
              child: const DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.all(Radius.circular(3)),
                  gradient: LinearGradient(colors: [Color(0xFF8553F2), AppColors.violetSoft]),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
