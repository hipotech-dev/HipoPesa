import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';

abstract final class AppTheme {
  static const double radiusSmall = 14;
  static const double radiusMedium = 20;
  static const double radiusLarge = 24;

  static ThemeData light() => _build(Brightness.light);
  static ThemeData dark() => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final dark = brightness == Brightness.dark;
    final surface = dark ? AppColors.darkSurface : AppColors.white;
    final onSurface = dark ? const Color(0xFFF1F5F9) : AppColors.navy;
    final muted = dark ? AppColors.secondaryText : AppColors.secondaryTextOnLight;

    final scheme = ColorScheme.fromSeed(seedColor: AppColors.emerald, brightness: brightness).copyWith(
      primary: AppColors.emerald,
      // Navy on emerald has far better contrast than white on emerald.
      onPrimary: AppColors.navy,
      primaryContainer: dark ? const Color(0xFF12483A) : AppColors.mint,
      onPrimaryContainer: dark ? AppColors.mint : AppColors.navy,
      secondary: AppColors.savings,
      error: AppColors.expense,
      surface: surface,
      onSurface: onSurface,
      onSurfaceVariant: muted,
    );

    final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(radiusSmall));

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: dark ? AppColors.navy : AppColors.lightBackground,
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        foregroundColor: onSurface,
      ),
      cardTheme: CardThemeData(
        color: surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusMedium),
          side: BorderSide(color: dark ? const Color(0xFF22324A) : const Color(0xFFE5EAF1)),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(minimumSize: const Size(64, 52), shape: shape),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surface,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(radiusSmall)),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: surface,
        indicatorColor: scheme.primaryContainer,
        height: 68,
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: surface,
        indicatorColor: scheme.primaryContainer,
      ),
      textTheme: Typography.material2021().black.apply(bodyColor: onSurface, displayColor: onSurface),
    );
  }
}
