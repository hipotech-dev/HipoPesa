import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../shared/widgets/ui.dart';

/// Desktop brand side of the auth screens. The artwork is abstract on purpose:
/// it shows no amounts, so nothing can be mistaken for the user's money.
class AuthBrandPanel extends StatelessWidget {
  const AuthBrandPanel({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);

    return ColoredBox(
      color: AppColors.navy,
      child: CustomPaint(
        painter: const _GlowPainter(),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final pad = (constraints.maxWidth * 0.09).clamp(32.0, 88.0);
            final headline = (constraints.maxWidth * 0.058).clamp(32.0, 48.0);
            return Center(
              child: SingleChildScrollView(
                padding: EdgeInsets.all(pad),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      FadeIn(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 48,
                              height: 4,
                              decoration: BoxDecoration(
                                color: AppColors.emerald,
                                borderRadius: BorderRadius.circular(2),
                              ),
                            ),
                            const SizedBox(height: Space.xl),
                            Text(
                              l10n.welcomeHeadline,
                              style: theme.textTheme.headlineMedium?.copyWith(
                                color: AppColors.white,
                                fontSize: headline,
                                height: 1.12,
                                letterSpacing: -1.2,
                              ),
                            ),
                            const SizedBox(height: Space.lg),
                            Text(
                              l10n.welcomeBody,
                              style: theme.textTheme.bodyLarge?.copyWith(
                                color: const Color(0xB3FFFFFF),
                                fontSize: 16,
                                height: 1.6,
                              ),
                            ),
                          ],
                        ),
                      ),
                      // Short windows keep the words and drop the artwork.
                      if (MediaQuery.sizeOf(context).height >= 620) ...[
                        const SizedBox(height: Space.xxl),
                        const FadeIn(
                          order: 2,
                          child: ExcludeSemantics(
                            child: AspectRatio(
                              aspectRatio: 1.9,
                              child: RepaintBoundary(child: CustomPaint(painter: _FlowPainter())),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Two soft pools of emerald and blue light.
class _GlowPainter extends CustomPainter {
  const _GlowPainter();

  @override
  void paint(Canvas canvas, Size size) {
    void glow(Offset centre, double radius, Color color) {
      final rect = Rect.fromCircle(center: centre, radius: radius);
      canvas.drawCircle(
        centre,
        radius,
        Paint()..shader = RadialGradient(colors: [color, color.withValues(alpha: 0)]).createShader(rect),
      );
    }

    canvas.clipRect(Offset.zero & size);
    glow(Offset(size.width * 0.05, size.height * 0.95), size.width * 0.8, AppColors.emerald.withValues(alpha: 0.2));
    glow(Offset(size.width * 0.95, size.height * 0.05), size.width * 0.6, AppColors.savings.withValues(alpha: 0.12));
  }

  @override
  bool shouldRepaint(_GlowPainter oldDelegate) => false;
}

/// Money flowing from several sources into one organised place.
class _FlowPainter extends CustomPainter {
  const _FlowPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 380, size.height / 200);

    RRect box(double x, double y, double w, double h, double r) =>
        RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, h), Radius.circular(r));
    void slab(RRect shape, double fill) {
      canvas.drawRRect(shape, Paint()..color = AppColors.white.withValues(alpha: fill));
      canvas.drawRRect(
        shape,
        Paint()
          ..color = AppColors.white.withValues(alpha: 0.12)
          ..style = PaintingStyle.stroke,
      );
    }

    void pill(double x, double y, double w, Color color) =>
        canvas.drawRRect(box(x, y, w, 7, 3.5), Paint()..color = color);

    const colours = [AppColors.emerald, AppColors.savings, AppColors.warning];
    for (var i = 0; i < 3; i++) {
      final y = 36.0 + i * 64;
      final flow = Path()
        ..moveTo(86, y)
        ..cubicTo(140, y, 140, 100, 196, 100);
      canvas.drawPath(
        flow,
        Paint()
          ..color = colours[i].withValues(alpha: 0.75)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..strokeCap = StrokeCap.round,
      );
      slab(box(4, y - 22, 82, 44, 12), 0.05);
      canvas.drawCircle(Offset(24, y), 8, Paint()..color = colours[i]);
      pill(40, y - 9, 34, AppColors.white.withValues(alpha: 0.35));
      pill(40, y + 3, 22, AppColors.white.withValues(alpha: 0.16));
    }

    slab(box(212, 6, 148, 170, 18), 0.03);
    slab(box(196, 22, 180, 172, 18), 0.07);
    pill(216, 44, 62, AppColors.white.withValues(alpha: 0.3));
    pill(216, 60, 108, AppColors.white.withValues(alpha: 0.75));
    const heights = [26.0, 42.0, 34.0, 58.0, 50.0, 78.0];
    for (var i = 0; i < heights.length; i++) {
      canvas.drawRRect(
        box(216 + i * 24, 174 - heights[i], 13, heights[i], 5),
        Paint()..color = AppColors.emerald.withValues(alpha: 0.35 + i * 0.13),
      );
    }
    canvas.drawCircle(const Offset(196, 100), 6, Paint()..color = AppColors.emerald);
    canvas.drawCircle(
      const Offset(196, 100),
      12,
      Paint()..color = AppColors.emerald.withValues(alpha: 0.25),
    );
  }

  @override
  bool shouldRepaint(_FlowPainter oldDelegate) => false;
}
