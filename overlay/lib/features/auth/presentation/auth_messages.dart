import '../../../l10n/generated/app_localizations.dart';
import '../domain/auth_models.dart';

String authErrorMessage(AppLocalizations l10n, AuthFailure failure) => switch (failure) {
      AuthFailure.invalidEmail => l10n.invalidEmail,
      AuthFailure.invalidCredentials => l10n.authInvalidCredentials,
      AuthFailure.emailInUse => l10n.authEmailInUse,
      AuthFailure.weakPassword => l10n.authWeakPassword,
      AuthFailure.tooManyRequests => l10n.authTooManyRequests,
      AuthFailure.network => l10n.authNetwork,
      AuthFailure.userDisabled => l10n.authUserDisabled,
      AuthFailure.notConfigured => l10n.authNotConfigured,
      AuthFailure.unknown => l10n.authUnknown,
    };
