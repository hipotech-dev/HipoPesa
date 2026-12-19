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
          child: Text(label, style: theme.textTheme.headlineSmall),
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
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 120),
                      margin: const EdgeInsets.symmetric(horizontal: Space.sm),
                      width: 16,
                      height: 16,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: i < _digits.length ? scheme.primary : Colors.transparent,
                        border: Border.all(
                          color: widget.errorText != null ? scheme.error : scheme.primary,
                          width: 2,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          SizedBox(
            height: 44,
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
              padding: const EdgeInsets.symmetric(vertical: Space.xs),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [for (final d in row) key(d)],
              ),
            ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: Space.xs),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(width: _KeyButton.size + Space.md),
                key('0'),
                _KeyButton(
                  onPressed: widget.enabled ? _back : null,
                  semanticLabel: l10n.pinKeyDelete,
                  child: const Icon(Icons.backspace_outlined),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _KeyButton extends StatelessWidget {
  const _KeyButton({required this.onPressed, required this.child, this.semanticLabel});
  static const double size = 68;
  final VoidCallback? onPressed;
  final Widget child;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: Space.xs + 2),
      child: Semantics(
        button: true,
        label: semanticLabel,
        child: FilledButton.tonal(
          onPressed: onPressed,
          style: FilledButton.styleFrom(
            fixedSize: const Size(size, size),
            minimumSize: const Size(size, size),
            padding: EdgeInsets.zero,
            shape: const CircleBorder(),
          ),
          child: child,
        ),
      ),
    );
  }
}
