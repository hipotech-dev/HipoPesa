import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_tokens.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../shared/widgets/brand_logo.dart';
import '../../../shared/widgets/language_toggle.dart';
import '../../../shared/widgets/ui.dart';
import 'auth_brand_panel.dart';

/// Shared layout for sign-in, registration, reset and verification screens.
class AuthScaffold extends StatelessWidget {
  const AuthScaffold({super.key, required this.title, this.subtitle, this.icon, this.centered = false, required this.children});
  final String title;
  final String? subtitle;

  /// Shown above the title on focused, single-task screens.
  final IconData? icon;

  /// Centres the badge, heading and subtitle. Used by the PIN screens.
  final bool centered;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final width = MediaQuery.sizeOf(context).width;
    final desktop = width >= Breakpoints.desktop;
    final phone = width < 600;

    final header = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Align(
            alignment: Alignment.centerLeft,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const BrandLogo(size: 36),
                if (phone) ...[
                  const SizedBox(height: Space.xs),
                  Text(
                    l10n.welcomeHeadline,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w400,
                      letterSpacing: 0.1,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(width: Space.sm),
        const LanguageToggle(),
      ],
    );

    final verticalPadding = phone ? Space.lg : Space.xxl;
    final form = SafeArea(
      child: LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: EdgeInsets.symmetric(horizontal: phone ? 20 : Space.xxl, vertical: verticalPadding),
          child: ConstrainedBox(
            // The form sits in the vertical middle on every screen size. When it is
            // taller than the screen (small phone, keyboard open) it simply scrolls.
            constraints: BoxConstraints(
              minHeight: (constraints.maxHeight - verticalPadding * 2).clamp(0.0, double.infinity),
            ),
            child: Align(
              alignment: Alignment.center,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 400),
                child: FadeIn(
                  order: 1,
                  child: AutofillGroup(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        header,
                        const SizedBox(height: Space.xxl),
                        if (icon != null) ...[
                          Align(
                            alignment: centered ? Alignment.center : Alignment.centerLeft,
                            child: BrandBadge(icon: icon!),
                          ),
                          const SizedBox(height: Space.xl),
                        ],
                        Text(
                          title,
                          textAlign: centered ? TextAlign.center : TextAlign.start,
                          style: theme.textTheme.headlineMedium?.copyWith(
                            fontSize: phone ? 28 : 30,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.5,
                            height: 1.15,
                          ),
                        ),
                        if (subtitle != null) ...[
                          const SizedBox(height: Space.sm),
                          Text(
                            subtitle!,
                            textAlign: centered ? TextAlign.center : TextAlign.start,
                            style: theme.textTheme.bodyLarge?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                              height: 1.5,
                            ),
                          ),
                        ],
                        SizedBox(height: centered ? Space.xxl : Space.xl),
                        ...children,
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    if (!desktop) return Scaffold(body: form);

    return Scaffold(
      body: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Expanded(flex: 11, child: AuthBrandPanel()),
          Expanded(flex: 9, child: form),
        ],
      ),
    );
  }
}

/// Password input with its own show / hide control.
class PasswordField extends StatefulWidget {
  const PasswordField({
    super.key,
    required this.controller,
    required this.label,
    required this.validator,
    this.autofillHint = AutofillHints.password,
    this.textInputAction = TextInputAction.done,
    this.onSubmitted,
    this.onChanged,
  });

  final TextEditingController controller;
  final String label;
  final FormFieldValidator<String> validator;
  final String autofillHint;
  final TextInputAction textInputAction;
  final VoidCallback? onSubmitted;
  final ValueChanged<String>? onChanged;

  @override
  State<PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<PasswordField> {
  bool _obscure = true;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return TextFormField(
      controller: widget.controller,
      obscureText: _obscure,
      autofillHints: [widget.autofillHint],
      textInputAction: widget.textInputAction,
      onFieldSubmitted: (_) => widget.onSubmitted?.call(),
      onChanged: widget.onChanged,
      validator: widget.validator,
      decoration: InputDecoration(
        labelText: widget.label,
        prefixIcon: const Icon(Icons.lock_outline, size: Sizes.icon),
        suffixIcon: IconButton(
          tooltip: _obscure ? l10n.showPassword : l10n.hidePassword,
          onPressed: () => setState(() => _obscure = !_obscure),
          icon: AnimatedSwitcher(
            duration: Motion.fast,
            child: Icon(
              _obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined,
              key: ValueKey(_obscure),
              size: Sizes.icon,
            ),
          ),
        ),
      ),
    );
  }
}

/// A live requirement that ticks once it is met.
class RequirementRow extends StatelessWidget {
  const RequirementRow({super.key, required this.met, required this.label});
  final bool met;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = met ? theme.colorScheme.primary : theme.colorScheme.onSurfaceVariant;
    return Padding(
      padding: const EdgeInsets.only(top: Space.sm),
      child: Semantics(
        checked: met,
        child: Row(
          children: [
            AnimatedSwitcher(
              duration: Motion.fast,
              child: Icon(
                met ? Icons.check_circle : Icons.circle_outlined,
                key: ValueKey(met),
                size: 16,
                color: color,
              ),
            ),
            const SizedBox(width: Space.sm),
            Expanded(child: Text(label, style: theme.textTheme.bodySmall?.copyWith(color: color))),
          ],
        ),
      ),
    );
  }
}

class BusyLabel extends StatelessWidget {
  const BusyLabel({super.key, required this.busy, required this.label});
  final bool busy;
  final String label;

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
        duration: Motion.fast,
        child: busy
            ? const SizedBox(height: 22, width: 22, child: CircularProgressIndicator(strokeWidth: 2.5))
            : Text(label),
      );
}

class InlineMessage extends StatelessWidget {
  const InlineMessage({super.key, required this.text, this.isError = false});
  final String text;
  final bool isError;

  @override
  Widget build(BuildContext context) =>
      Semantics(liveRegion: true, child: FadeIn(child: StatusBanner(text: text, isError: isError)));
}
