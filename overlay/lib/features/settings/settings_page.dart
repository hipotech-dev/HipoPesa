import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/router/app_router.dart';
import '../../core/settings/settings_controller.dart';
import '../../core/sound/sound_service.dart';
import '../../core/theme/app_tokens.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../shared/widgets/app_shell.dart';
import '../../shared/widgets/ui.dart';
import '../finance/domain/money.dart';
import '../notifications/alert_settings.dart';
import 'profile_photo_section.dart';

class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final settings = ref.watch(settingsControllerProvider);
    final controller = ref.read(settingsControllerProvider.notifier);
    final alerts = ref.watch(alertPreferencesProvider);
    final alertController = ref.read(alertPreferencesProvider.notifier);
    final soundOn = ref.watch(soundEnabledProvider);
    final titleStyle = Theme.of(context).textTheme.titleMedium;

    return Scaffold(
      appBar: AppBar(automaticallyImplyLeading: false, leading: const HomeBackButton(), title: Text(l10n.settings)),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView(
              padding: const EdgeInsets.all(Space.xl),
              children: [
                const ProfilePhotoSection(),
                const SizedBox(height: Space.lg),
                _section(Icons.language, l10n.language, titleStyle, SegmentedButton<String>(
                  segments: [
                    ButtonSegment(value: 'en', label: Text(l10n.languageEnglish)),
                    ButtonSegment(value: 'sw', label: Text(l10n.languageSwahili)),
                  ],
                  selected: {settings.locale.languageCode},
                  onSelectionChanged: (s) => controller.setLocale(Locale(s.first)),
                )),
                const SizedBox(height: Space.lg),
                _section(Icons.contrast, l10n.appearance, titleStyle, SegmentedButton<ThemeMode>(
                  segments: [
                    ButtonSegment(value: ThemeMode.system, label: Text(l10n.themeSystem)),
                    ButtonSegment(value: ThemeMode.light, label: Text(l10n.themeLight)),
                    ButtonSegment(value: ThemeMode.dark, label: Text(l10n.themeDark)),
                  ],
                  selected: {settings.themeMode},
                  onSelectionChanged: (s) => controller.setThemeMode(s.first),
                )),
                const SizedBox(height: Space.lg),
                _section(Icons.payments_outlined, l10n.defaultCurrencySetting, titleStyle, Wrap(
                  spacing: Space.sm,
                  runSpacing: Space.sm,
                  children: [
                    for (final c in supportedCurrencies)
                      ChoiceChip(
                        label: Text(c.code),
                        selected: settings.defaultCurrency == c.code,
                        onSelected: (_) => controller.setDefaultCurrency(c.code),
                      ),
                  ],
                )),
                const SizedBox(height: Space.lg),
                _section(Icons.notifications_none_outlined, l10n.alertsSection, titleStyle, Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(l10n.alertsHint, style: Theme.of(context).textTheme.bodySmall),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(l10n.alertsBudgets),
                      value: alerts.budgets,
                      onChanged: alertController.setBudgets,
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(l10n.alertsGoals),
                      value: alerts.goals,
                      onChanged: alertController.setGoals,
                    ),
                    const SizedBox(height: Space.sm),
                    Text(l10n.alertsWarnAt, style: Theme.of(context).textTheme.labelLarge),
                    const SizedBox(height: Space.sm),
                    Wrap(
                      spacing: Space.sm,
                      runSpacing: Space.sm,
                      children: [
                        for (final p in warnPercentChoices)
                          ChoiceChip(
                            label: Text('$p%'),
                            selected: alerts.warnPercent == p,
                            onSelected: alerts.budgets ? (_) => alertController.setWarnPercent(p) : null,
                          ),
                      ],
                    ),
                  ],
                )),
                const SizedBox(height: Space.lg),
                _section(Icons.volume_up_outlined, l10n.soundsSection, titleStyle, SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(l10n.soundsEnabled),
                  subtitle: Text(l10n.soundsHint),
                  value: soundOn,
                  onChanged: ref.read(soundEnabledProvider.notifier).set,
                )),
                const SizedBox(height: Space.lg),
                SurfaceCard(
                  padding: const EdgeInsets.symmetric(horizontal: Space.xl, vertical: Space.sm),
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const IconBadge(icon: Icons.shield_outlined, size: 36),
                    title: Text(l10n.securityTitle, style: titleStyle),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => context.push(AppRoutes.security),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

Widget _section(IconData icon, String title, TextStyle? style, Widget control) => SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IconBadge(icon: icon, size: 36),
              const SizedBox(width: Space.md),
              Expanded(child: Text(title, style: style)),
            ],
          ),
          const SizedBox(height: Space.lg),
          control,
        ],
      ),
    );
