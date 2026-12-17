import 'package:material_ui/material_ui.dart';

abstract final class AppColors {
  // Brand
  static const navy = Color(0xFF0B1526);
  static const emerald = Color(0xFF16A879);
  static const emeraldDeep = Color(0xFF0B7A58);
  static const mint = Color(0xFFD5F5E6);
  static const white = Color(0xFFFFFFFF);

  // Light theme
  static const lightBackground = Color(0xFFF6F8FB);
  static const lightSurface = white;
  static const lightSurfaceAlt = Color(0xFFEEF2F7);
  static const lightBorder = Color(0xFFE3E8F0);
  static const lightText = Color(0xFF0F1B2D);
  static const lightTextSecondary = Color(0xFF55637A);

  // Dark theme
  static const darkBackground = navy;
  static const darkSurface = Color(0xFF131F34);
  static const darkSurfaceAlt = Color(0xFF1B2942);
  static const darkBorder = Color(0xFF25344F);
  static const darkText = Color(0xFFEDF2F8);
  static const darkTextSecondary = Color(0xFF9AA8BC);

  // Semantic
  static const income = Color(0xFF2CC28F);
  static const expense = Color(0xFFEE7880);
  static const savings = Color(0xFF6D9BEB);
  static const warning = Color(0xFFE9A23B);

  /// Text-safe variants: the bright colours are too light on white.
  static Color incomeText(Brightness b) => b == Brightness.dark ? income : emeraldDeep;
  static Color expenseText(Brightness b) => b == Brightness.dark ? expense : const Color(0xFFB3363E);
}
