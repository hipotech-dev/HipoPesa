import 'package:material_ui/material_ui.dart';

import 'visible_width_stub.dart' if (dart.library.js_interop) 'visible_width_web.dart';

/// Keeps every route, dialog and sheet inside the visible screen.
class FitVisibleWidth extends StatelessWidget {
  const FitVisibleWidth({super.key, required this.child, this.measure = visibleWidth});

  final Widget child;
  final double? Function(double width, double height) measure;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final visible = measure(media.size.width, media.size.height);
    final width = visible != null && visible > 0 && visible < media.size.width ? visible : media.size.width;

    // Same widget tree either way, so a resize never resets the app's state.
    return Align(
      alignment: Alignment.topLeft,
      child: SizedBox(
        width: width,
        height: media.size.height,
        child: MediaQuery(
          data: media.copyWith(size: Size(width, media.size.height)),
          child: child,
        ),
      ),
    );
  }
}
