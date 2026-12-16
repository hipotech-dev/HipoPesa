import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/settings/settings_controller.dart';
import '../../l10n/generated/app_localizations.dart';

/// Compact English / Kiswahili switch for screens shown before sign-in.
class LanguageToggle extends ConsumerWidget {
  const LanguageToggle({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final isEnglish = ref.watch(settingsControllerProvider).locale.languageCode == 'en';
    return TextButton.icon(
      onPressed: () => ref.read(settingsControllerProvider.notifier).setLocale(Locale(isEnglish ? 'sw' : 'en')),
      icon: const Icon(Icons.language),
      label: Text(isEnglish ? l10n.languageSwahili : l10n.languageEnglish),
    );
  }
}
