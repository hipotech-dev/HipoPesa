import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
    return SettingsState(
      themeMode: ThemeMode.values.firstWhere((m) => m.name == themeName, orElse: () => ThemeMode.system),
      locale: Locale(localeCode == 'sw' ? 'sw' : 'en'),
      defaultCurrency: prefs.getString(_currencyKey) ?? 'TZS',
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

  /// Only changes what new accounts default to and which currency the dashboard
  /// totals. It never converts existing amounts.
  Future<void> setDefaultCurrency(String currency) async {
    state = state.copyWith(defaultCurrency: currency);
    await _prefs.setString(_currencyKey, currency);
  }
}

final settingsControllerProvider =
    NotifierProvider<SettingsController, SettingsState>(SettingsController.new);
