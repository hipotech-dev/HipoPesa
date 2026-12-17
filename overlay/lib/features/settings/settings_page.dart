import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/settings/settings_controller.dart';
import '../../l10n/generated/app_localizations.dart';
import '../finance/domain/money.dart';

class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final settings = ref.watch(settingsControllerProvider);
    final controller = ref.read(settingsControllerProvider.notifier);
    final titleStyle = Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.settings)),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Text(l10n.language, style: titleStyle),
                const SizedBox(height: 12),
                SegmentedButton<String>(
                  segments: [
                    ButtonSegment(value: 'en', label: Text(l10n.languageEnglish)),
                    ButtonSegment(value: 'sw', label: Text(l10n.languageSwahili)),
                  ],
                  selected: {settings.locale.languageCode},
                  onSelectionChanged: (s) => controller.setLocale(Locale(s.first)),
                ),
                const SizedBox(height: 32),
                Text(l10n.appearance, style: titleStyle),
                const SizedBox(height: 12),
                SegmentedButton<ThemeMode>(
                  segments: [
                    ButtonSegment(value: ThemeMode.system, label: Text(l10n.themeSystem)),
                    ButtonSegment(value: ThemeMode.light, label: Text(l10n.themeLight)),
                    ButtonSegment(value: ThemeMode.dark, label: Text(l10n.themeDark)),
                  ],
                  selected: {settings.themeMode},
                  onSelectionChanged: (s) => controller.setThemeMode(s.first),
                ),
                const SizedBox(height: 32),
                Text(l10n.defaultCurrencySetting, style: titleStyle),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final c in supportedCurrencies)
                      ChoiceChip(
                        label: Text(c.code),
                        selected: settings.defaultCurrency == c.code,
                        onSelected: (_) => controller.setDefaultCurrency(c.code),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
