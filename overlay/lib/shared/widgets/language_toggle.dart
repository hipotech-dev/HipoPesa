import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/settings/settings_controller.dart';
import '../../core/theme/app_tokens.dart';
import '../../l10n/generated/app_localizations.dart';

/// Compact English / Kiswahili menu for the auth screens and the desktop top bar.
class LanguageToggle extends ConsumerWidget {
  const LanguageToggle({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final code = ref.watch(settingsControllerProvider).locale.languageCode;
    final languages = {'en': l10n.languageEnglish, 'sw': l10n.languageSwahili};

    return MenuAnchor(
      builder: (context, controller, child) {
        final scheme = Theme.of(context).colorScheme;
        return Tooltip(
          message: languages[code] ?? l10n.languageEnglish,
          child: TextButton.icon(
            onPressed: () => controller.isOpen ? controller.close() : controller.open(),
            style: TextButton.styleFrom(
              foregroundColor: scheme.onSurfaceVariant,
              minimumSize: const Size(0, 32),
              padding: const EdgeInsets.symmetric(horizontal: Space.md, vertical: Space.xs),
              tapTargetSize: MaterialTapTargetSize.padded,
              visualDensity: VisualDensity.compact,
              shape: StadiumBorder(side: BorderSide(color: scheme.outlineVariant)),
            ),
            icon: const Icon(Icons.language, size: 16),
            label: Text(
              code.toUpperCase(),
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 0.6),
            ),
          ),
        );
      },
      menuChildren: [
        for (final entry in languages.entries)
          MenuItemButton(
            trailingIcon: Icon(
              Icons.check,
              size: Sizes.icon,
              color: entry.key == code ? Theme.of(context).colorScheme.primary : Colors.transparent,
            ),
            onPressed: () => ref.read(settingsControllerProvider.notifier).setLocale(Locale(entry.key)),
            child: Text(entry.value),
          ),
      ],
    );
  }
}
