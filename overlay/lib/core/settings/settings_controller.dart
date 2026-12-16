import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Must be overridden in main() (and in tests) with a loaded instance.
final sharedPreferencesProvider = Provider<SharedPreferences>(
  (ref) => throw UnimplementedError('Override sharedPreferencesProvider.'),
);

class SettingsState {
  const SettingsState({required this.themeMode, required this.locale});
  final ThemeMode themeMode;
  final Locale locale;

  SettingsState copyWith({ThemeMode? themeMode, Locale? locale}) =>
      SettingsState(themeMode: themeMode ?? this.themeMode, locale: locale ?? this.locale);
}

class SettingsController extends Notifier<SettingsState> {
  static const _themeKey = 'settings.themeMode';
  static const _localeKey = 'settings.locale';

  SharedPreferences get _prefs => ref.read(sharedPreferencesProvider);

  @override
  SettingsState build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    final themeName = prefs.getString(_themeKey);
    final localeCode = prefs.getString(_localeKey);
    return SettingsState(
      themeMode: ThemeMode.values.firstWhere((m) => m.name == themeName, orElse: () => ThemeMode.system),
      locale: Locale(localeCode == 'sw' ? 'sw' : 'en'),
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
}

final settingsControllerProvider =
    NotifierProvider<SettingsController, SettingsState>(SettingsController.new);
