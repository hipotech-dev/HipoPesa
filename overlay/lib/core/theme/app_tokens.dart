import 'package:material_ui/material_ui.dart';

/// Spacing, radius, size, breakpoint and motion tokens used across the app.
abstract final class Space {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double xxl = 32;
}

abstract final class Radii {
  static const double sm = 10;
  static const double md = 14;
  static const double lg = 18;
  static const double xl = 24;
  static const double pill = 999;
}

abstract final class Sizes {
  static const double icon = 20;
  static const double control = 48;
  static const double sidebar = 256;
  static const double sidebarCollapsed = 76;
  static const double topBar = 64;

  /// Minimum comfortable touch target.
  static const double touch = 44;
}

abstract final class Breakpoints {
  /// Sidebar replaces the bottom bar from this width.
  static const double desktop = 900;

  /// The sidebar starts expanded and the dashboard uses two columns.
  static const double wide = 1200;

  static bool isDesktop(BuildContext context) => MediaQuery.sizeOf(context).width >= desktop;
}

abstract final class Motion {
  static const fast = Duration(milliseconds: 150);
  static const medium = Duration(milliseconds: 250);
  static const slow = Duration(milliseconds: 420);
  static const curve = Curves.easeOutCubic;

  static bool reduced(BuildContext context) => MediaQuery.disableAnimationsOf(context);
}
