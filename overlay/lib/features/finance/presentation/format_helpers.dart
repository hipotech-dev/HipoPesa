import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/generated/app_localizations.dart';
import '../domain/finance_models.dart';

String languageCodeOf(BuildContext context) => Localizations.localeOf(context).languageCode;

String formatDate(BuildContext context, DateTime date) =>
    DateFormat.yMMMd(languageCodeOf(context)).format(date);

String accountTypeLabel(AppLocalizations l10n, AccountType t) => switch (t) {
      AccountType.cash => l10n.typeCash,
      AccountType.bank => l10n.typeBank,
      AccountType.mobileMoney => l10n.typeMobileMoney,
      AccountType.savings => l10n.typeSavings,
      AccountType.other => l10n.typeOther,
    };

String paymentMethodLabel(AppLocalizations l10n, PaymentMethod m) => switch (m) {
      PaymentMethod.cash => l10n.payCash,
      PaymentMethod.bank => l10n.payBank,
      PaymentMethod.mobileMoney => l10n.payMobile,
      PaymentMethod.card => l10n.payCard,
      PaymentMethod.other => l10n.payOther,
    };

String txTypeLabel(AppLocalizations l10n, TxType t) => switch (t) {
      TxType.income => l10n.income,
      TxType.expense => l10n.expense,
      TxType.transfer => l10n.transfer,
    };

IconData accountTypeIcon(AccountType t) => switch (t) {
      AccountType.cash => Icons.payments,
      AccountType.bank => Icons.account_balance,
      AccountType.mobileMoney => Icons.smartphone,
      AccountType.savings => Icons.savings,
      AccountType.other => Icons.account_balance_wallet,
    };
