import 'package:material_ui/material_ui.dart';

abstract final class AppColors {
  static const navy = Color(0xFF101827);
  static const darkSurface = Color(0xFF182438);
  static const lightBackground = Color(0xFFF5F7FA);
  static const white = Color(0xFFFFFFFF);

  static const emerald = Color(0xFF16A879);
  static const mint = Color(0xFFB8F0D5);

  static const income = Color(0xFF20B486);
  static const expense = Color(0xFFE46B72);
  static const savings = Color(0xFF6695E8);
  static const warning = Color(0xFFE9A23B);

  /// Brand secondary text. Fine on dark surfaces; too light for body text on white.
  static const secondaryText = Color(0xFF8B98A9);
  /// Darker variant used on light surfaces to keep WCAG AA contrast.
  static const secondaryTextOnLight = Color(0xFF5B6878);

  /// Text-safe variants of income/expense colours (the brand colours are too light on white).
  static Color incomeText(Brightness b) => b == Brightness.dark ? income : const Color(0xFF0B7A58);
  static Color expenseText(Brightness b) => b == Brightness.dark ? expense : const Color(0xFFB3363E);
}
