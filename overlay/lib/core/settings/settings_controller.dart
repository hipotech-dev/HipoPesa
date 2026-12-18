import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../features/finance/application/finance_providers.dart';
import '../../features/profile/profile_cloud.dart';

/// Must be overridden in main() (and in tests) with a loaded instance.
final sharedPreferencesProvider = Provider<SharedPreferences>(
  (ref) => throw UnimplementedError('Override sharedPreferencesProvider.'),
);

class SettingsState {
  const SettingsState({required this.themeMode, required this.locale, required this.defaultCurrency});
  final ThemeMode themeMode;
  final Locale locale;
  final String defaultCurrency;

  SettingsState copyWith({ThemeMode? themeMode, Locale? locale, String? defaultCurrency}) => SettingsState(
        themeMode: themeMode ?? this.themeMode,
        locale: locale ?? this.locale,
        defaultCurrency: defaultCurrency ?? this.defaultCurrency,
      );
}

class SettingsController extends Notifier<SettingsState> {
  static const _themeKey = 'settings.themeMode';
  static const _localeKey = 'settings.locale';
  static const _currencyKey = 'settings.currency';

  SharedPreferences get _prefs => ref.read(sharedPreferencesProvider);

  @override
  SettingsState build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    final themeName = prefs.getString(_themeKey);
    final localeCode = prefs.getString(_localeKey);

    // The currency follows the account, so every device shows the same one.
    // The cloud value wins; a device that has a currency the cloud lacks publishes it once.
    final cloudState = ref.watch(cloudProfileProvider);
    final uid = ref.watch(currentUidProvider);
    final localCurrency = prefs.getString(_currencyKey);
    final cloudCurrency = cloudState.value?.currency;
    if (cloudState.hasValue && cloudCurrency == null && localCurrency != null && uid != null) {
      final repo = ref.watch(profileCloudRepositoryProvider);
      Future.microtask(() async {
        try {
          await repo.save(uid, currency: localCurrency);
        } catch (_) {}
      });
    }
    if (cloudCurrency != null && cloudCurrency != localCurrency) {
      Future.microtask(() => prefs.setString(_currencyKey, cloudCurrency));
    }

    return SettingsState(
      themeMode: ThemeMode.values.firstWhere((m) => m.name == themeName, orElse: () => ThemeMode.system),
      locale: Locale(localeCode == 'sw' ? 'sw' : 'en'),
      defaultCurrency: cloudCurrency ?? localCurrency ?? 'TZS',
    );
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    state = state.copyWith(themeMode: mode);
    await _prefs.setString(_themeKey, mode.name);
  }

  /// Changing locale rebuilds MaterialApp but keeps router state, so the
  /// current screen and any entered form data are preserved.
  Future<void> setLocale(Locale locale) async {
    state = state.copyWith(locale: locale);
    await _prefs.setString(_localeKey, locale.languageCode);
  }

  /// Only changes what new accounts default to and which currency the dashboard,
  /// budgets and reports total. It never converts existing amounts.
  Future<void> setDefaultCurrency(String currency) async {
    state = state.copyWith(defaultCurrency: currency);
    await _prefs.setString(_currencyKey, currency);
    final uid = ref.read(currentUidProvider);
    if (uid == null) return;
    try {
      await ref.read(profileCloudRepositoryProvider).save(uid, currency: currency);
    } catch (_) {
      // Offline: this device keeps the choice and publishes it later.
    }
  }
}

final settingsControllerProvider =
    NotifierProvider<SettingsController, SettingsState>(SettingsController.new);
