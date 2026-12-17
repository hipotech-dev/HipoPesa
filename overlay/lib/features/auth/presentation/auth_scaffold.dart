import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../shared/widgets/brand_logo.dart';
import '../../../shared/widgets/ui.dart';
import '../../../shared/widgets/language_toggle.dart';

/// Shared layout for sign-in, registration, reset and verification screens.
class AuthScaffold extends StatelessWidget {
  const AuthScaffold({super.key, required this.title, this.subtitle, required this.children});
  final String title;
  final String? subtitle;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final desktop = Breakpoints.isDesktop(context);

    final form = SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(Space.xl),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: FadeIn(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: desktop
                            ? const SizedBox.shrink()
                            : const Align(alignment: Alignment.centerLeft, child: BrandLogo(size: 36)),
                      ),
                      const LanguageToggle(),
                    ],
                  ),
                  const SizedBox(height: Space.xxl),
                  Text(title, style: theme.textTheme.headlineMedium),
                  if (subtitle != null) ...[
                    const SizedBox(height: Space.sm),
                    Text(subtitle!, style: theme.textTheme.bodyLarge?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
                  ],
                  const SizedBox(height: Space.xl),
                  ...children,
                ],
              ),
            ),
          ),
        ),
      ),
    );

    if (!desktop) return Scaffold(body: form);

    return Scaffold(
      body: Row(
        children: [
          Expanded(
            child: Container(
              color: AppColors.navy,
              padding: const EdgeInsets.all(56),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const BrandLogo(size: 44, onDark: true),
                  const Spacer(),
                  Text(
                    l10n.welcomeHeadline,
                    style: theme.textTheme.headlineMedium?.copyWith(color: AppColors.white, fontSize: 40, height: 1.15),
                  ),
                  const SizedBox(height: Space.lg),
                  Text(
                    l10n.welcomeBody,
                    style: theme.textTheme.bodyLarge?.copyWith(color: const Color(0xB3FFFFFF)),
                  ),
                  const Spacer(),
                ],
              ),
            ),
          ),
          Expanded(child: form),
        ],
      ),
    );
  }
}

class BusyLabel extends StatelessWidget {
  const BusyLabel({super.key, required this.busy, required this.label});
  final bool busy;
  final String label;

  @override
  Widget build(BuildContext context) => busy
      ? const SizedBox(height: 22, width: 22, child: CircularProgressIndicator(strokeWidth: 2.5))
      : Text(label);
}

class InlineMessage extends StatelessWidget {
  const InlineMessage({super.key, required this.text, this.isError = false});
  final String text;
  final bool isError;

  @override
  Widget build(BuildContext context) => StatusBanner(text: text, isError: isError);
}
