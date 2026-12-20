import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_tokens.dart';
import '../../../l10n/generated/app_localizations.dart';

/// Four dots plus a numeric keypad. Digits are never shown as text.
/// Calls [onCompleted] once all digits are entered; the parent clears the pad
/// by changing [resetToken].
class PinPad extends StatefulWidget {
  const PinPad({
    super.key,
    required this.onCompleted,
    this.enabled = true,
    this.errorText,
    this.resetToken = 0,
    this.length = 4,
  });

  final ValueChanged<String> onCompleted;
  final bool enabled;
  final String? errorText;
  final int resetToken;
  final int length;

  @override
  State<PinPad> createState() => _PinPadState();
}

class _PinPadState extends State<PinPad> {
  String _digits = '';

  @override
  void didUpdateWidget(PinPad oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.resetToken != widget.resetToken) _digits = '';
  }

  void _add(String d) {
    if (!widget.enabled || _digits.length >= widget.length) return;
    setState(() => _digits += d);
    if (_digits.length == widget.length) widget.onCompleted(_digits);
  }

  void _back() {
    if (!widget.enabled || _digits.isEmpty) return;
    setState(() => _digits = _digits.substring(0, _digits.length - 1));
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    if (event.logicalKey == LogicalKeyboardKey.backspace) {
      _back();
      return KeyEventResult.handled;
    }
    final c = event.character;
    if (c != null && c.length == 1 && c.codeUnitAt(0) >= 48 && c.codeUnitAt(0) <= 57) {
      _add(c);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    Widget key(String label) => _KeyButton(
          onPressed: widget.enabled ? () => _add(label) : null,
          child: Text(
            label,
            style: theme.textTheme.headlineSmall?.copyWith(
              fontSize: 28,
              fontWeight: FontWeight.w600,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        );

    return Focus(
      autofocus: true,
      onKeyEvent: _onKey,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Semantics(
            label: l10n.pinDigitsEntered(_digits.length, widget.length),
            liveRegion: true,
            child: ExcludeSemantics(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < widget.length; i++)
                    _PinDot(filled: i < _digits.length, error: widget.errorText != null, color: scheme),
                ],
              ),
            ),
          ),
          SizedBox(
            height: 48,
            child: Center(
              child: widget.errorText == null
                  ? null
                  : Text(
                      widget.errorText!,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium?.copyWith(color: scheme.error),
                    ),
            ),
          ),
          for (final row in const [
            ['1', '2', '3'],
            ['4', '5', '6'],
            ['7', '8', '9'],
          ])
            Padding(
              padding: const EdgeInsets.symmetric(vertical: Space.sm),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [for (final d in row) key(d)],
              ),
            ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: Space.sm),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(width: _KeyButton.size + _KeyButton.gap * 2),
                key('0'),
                _KeyButton(
                  onPressed: widget.enabled ? _back : null,
                  semanticLabel: l10n.pinKeyDelete,
                  child: const Icon(Icons.backspace_outlined, size: 24),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// One of the four indicators: a thin outline when empty, a soft filled purple disc when entered.
class _PinDot extends StatelessWidget {
  const _PinDot({required this.filled, required this.error, required this.color});
  final bool filled;
  final bool error;
  final ColorScheme color;

  @override
  Widget build(BuildContext context) {
    final tone = error ? color.error : color.primary;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: Space.md + 2),
      child: AnimatedScale(
        scale: filled ? 1.0 : 0.86,
        duration: Motion.reduced(context) ? Duration.zero : const Duration(milliseconds: 160),
        curve: Curves.easeOutBack,
        child: AnimatedContainer(
          duration: Motion.reduced(context) ? Duration.zero : const Duration(milliseconds: 160),
          curve: Motion.curve,
          width: 16,
          height: 16,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: filled ? tone : Colors.transparent,
            border: Border.all(color: filled ? tone : tone.withValues(alpha: 0.5), width: 1.5),
            boxShadow: filled ? [BoxShadow(color: tone.withValues(alpha: 0.35), blurRadius: 10, offset: const Offset(0, 2))] : null,
          ),
        ),
      ),
    );
  }
}

/// A round key: pale lavender surface, a soft shadow, a gentle press-in.
class _KeyButton extends StatefulWidget {
  const _KeyButton({required this.onPressed, required this.child, this.semanticLabel});
  static const double size = 72;
  static const double gap = 10;
  final VoidCallback? onPressed;
  final Widget child;
  final String? semanticLabel;

  @override
  State<_KeyButton> createState() => _KeyButtonState();
}

class _KeyButtonState extends State<_KeyButton> {
  bool _pressed = false;

  void _set(bool v) {
    if (_pressed != v && mounted) setState(() => _pressed = v);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final enabled = widget.onPressed != null;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: _KeyButton.gap),
      child: Semantics(
        button: true,
        label: widget.semanticLabel,
        child: Listener(
          onPointerDown: (_) => _set(true),
          onPointerUp: (_) => _set(false),
          onPointerCancel: (_) => _set(false),
          child: AnimatedScale(
            scale: _pressed ? 0.93 : 1,
            duration: const Duration(milliseconds: 90),
            curve: Curves.easeOut,
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                boxShadow: enabled && !_pressed
                    ? [
                        BoxShadow(color: scheme.primary.withValues(alpha: 0.10), blurRadius: 14, offset: const Offset(0, 5)),
                        BoxShadow(color: scheme.onSurface.withValues(alpha: 0.04), blurRadius: 2, offset: const Offset(0, 1)),
                      ]
                    : null,
              ),
              child: FilledButton.tonal(
                onPressed: enabled
                    ? () {
                        HapticFeedback.selectionClick();
                        widget.onPressed!();
                      }
                    : null,
                style: FilledButton.styleFrom(
                  fixedSize: const Size(_KeyButton.size, _KeyButton.size),
                  minimumSize: const Size(_KeyButton.size, _KeyButton.size),
                  padding: EdgeInsets.zero,
                  elevation: 0,
                  shape: const CircleBorder(),
                  backgroundColor: scheme.secondaryContainer,
                  foregroundColor: scheme.onSurface,
                  disabledBackgroundColor: scheme.secondaryContainer.withValues(alpha: 0.5),
                  overlayColor: scheme.primary,
                ),
                child: widget.child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
