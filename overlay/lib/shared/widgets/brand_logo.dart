import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../l10n/generated/app_localizations.dart';

/// The HipoPesa "HP" monogram, drawn as vectors. Matches web/brand/symbol.svg.
class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 36});
  final double size;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: const _MarkPainter());
}

/// Symbol plus wordmark. Set [onDark] when it sits on a navy background.
class BrandLogo extends StatelessWidget {
  const BrandLogo({super.key, this.size = 36, this.onDark = false});
  final double size;
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    final color = onDark ? AppColors.white : Theme.of(context).colorScheme.onSurface;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(size * 0.25),
            boxShadow: onDark
                ? null
                : [BoxShadow(color: AppColors.violet.withValues(alpha: 0.28), blurRadius: size * 0.4, offset: Offset(0, size * 0.1))],
          ),
          child: BrandMark(size: size),
        ),
        SizedBox(width: size * 0.3),
        Flexible(
          child: Text(
            AppLocalizations.of(context).appName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: size * 0.56,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.6,
              height: 1.1,
              color: color,
            ),
          ),
        ),
      ],
    );
  }
}

class _MarkPainter extends CustomPainter {
  const _MarkPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 48);
    canvas.drawRRect(
      RRect.fromRectAndRadius(const Rect.fromLTWH(0, 0, 48, 48), const Radius.circular(12)),
      Paint()..color = AppColors.violet,
    );
    Paint stroke(Color color) => Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final bowl = Path()
      ..moveTo(25, 13)
      ..lineTo(29.5, 13)
      ..arcToPoint(const Offset(29.5, 24), radius: const Radius.circular(5.5))
      ..lineTo(25, 24);
    final stems = Path()
      ..moveTo(14, 13)
      ..lineTo(14, 35)
      ..moveTo(25, 13)
      ..lineTo(25, 35)
      ..moveTo(14, 24)
      ..lineTo(25, 24);
    canvas.drawPath(bowl, stroke(AppColors.navy));
    canvas.drawPath(stems, stroke(AppColors.white));
  }

  @override
  bool shouldRepaint(_MarkPainter oldDelegate) => false;
}
