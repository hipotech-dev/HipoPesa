import 'package:material_ui/material_ui.dart';

abstract final class AppColors {
  // Brand
  static const navy = Color(0xFF0B1526);
  static const emerald = Color(0xFF16A879);
  static const emeraldDeep = Color(0xFF0B7A58);
  static const mint = Color(0xFFD5F5E6);
  static const white = Color(0xFFFFFFFF);

  // Light theme: cool off-white canvas, white cards, deep-navy text.
  static const lightBackground = Color(0xFFF6F4FB);
  static const lightSurface = white;
  static const lightSurfaceAlt = Color(0xFFEFECF8);
  static const lightBorder = Color(0xFFE6E2F2);
  static const lightText = Color(0xFF0B1526);
  static const lightTextSecondary = Color(0xFF5C6580);

  // Dark theme: near-black navy canvas with three clearly separated surface levels.
  static const darkBackground = Color(0xFF090D1A);
  static const darkSurface = Color(0xFF111829);
  static const darkSurfaceAlt = Color(0xFF1A2338);
  static const darkBorder = Color(0xFF222C44);
  static const darkText = Color(0xFFEEF2FA);
  static const darkTextSecondary = Color(0xFF98A4BC);

  // Semantic
  static const income = Color(0xFF2CC28F);
  static const expense = Color(0xFFEE7880);
  static const savings = Color(0xFF6D9BEB);
  static const warning = Color(0xFFE9A23B);

  // Violet accent: the balance card, navigation selection and budget progress.
  static const violet = Color(0xFF7C4DEB);
  static const violetDeep = Color(0xFF5B2FD0);
  static const violetSoft = Color(0xFFB79BFF);

  /// Balance card gradient. White text stays above 4.5:1 across the whole card.
  static const balanceGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF8553F2), Color(0xFF6C3BE4), Color(0xFF4B2BB8)],
    stops: [0, 0.55, 1],
  );

  /// Text-safe variants: the bright colours are too light on white.
  static Color incomeText(Brightness b) => b == Brightness.dark ? income : emeraldDeep;
  static Color expenseText(Brightness b) => b == Brightness.dark ? expense : const Color(0xFFB3363E);

  /// Violet for text and icons on the current surface.
  static Color accent(Brightness b) => b == Brightness.dark ? violetSoft : violetDeep;

  /// Soft violet wash behind a selected item.
  static Color accentSoft(Brightness b) => violet.withValues(alpha: b == Brightness.dark ? 0.22 : 0.11);
}
