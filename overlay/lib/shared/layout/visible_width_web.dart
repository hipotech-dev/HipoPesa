import 'dart:js_interop';
import 'dart:math' as math;

@JS('navigator.userAgent')
external String get _userAgent;

@JS('window.screen.width')
external double get _screenWidth;

@JS('window.screen.height')
external double get _screenHeight;

/// Width of the physical screen on iPhone, or null elsewhere.
///
/// iOS web views can report a layout viewport wider than the screen, which
/// cuts off the right edge of every page.
double? visibleWidth(double canvasWidth, double canvasHeight) {
  if (!_userAgent.contains('iPhone')) return null;
  // iOS does not swap screen.width and screen.height on rotation.
  return canvasHeight >= canvasWidth
      ? math.min(_screenWidth, _screenHeight)
      : math.max(_screenWidth, _screenHeight);
}
