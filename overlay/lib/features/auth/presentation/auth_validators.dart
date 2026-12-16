import '../../../l10n/generated/app_localizations.dart';

final _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

String? validateRequired(AppLocalizations l10n, String? value) =>
    (value == null || value.trim().isEmpty) ? l10n.fieldRequired : null;

String? validateEmail(AppLocalizations l10n, String? value) {
  final v = value?.trim() ?? '';
  if (v.isEmpty) return l10n.fieldRequired;
  if (!_emailPattern.hasMatch(v)) return l10n.invalidEmail;
  return null;
}

String? validateNewPassword(AppLocalizations l10n, String? value) {
  final v = value ?? '';
  if (v.isEmpty) return l10n.fieldRequired;
  if (v.length < 8) return l10n.passwordTooShort;
  return null;
}
