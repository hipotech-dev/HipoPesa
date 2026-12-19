import 'package:intl/intl.dart';

import '../../l10n/generated/app_localizations.dart';
import '../budgets/budget_data.dart' show allSpending;
import '../finance/domain/default_categories.dart';
import '../finance/domain/money.dart';
import 'alert_rules.dart';
import 'app_notification.dart';

/// Title and message for an alert, in [lang]. Built from the stored type and
/// figures each time, so changing the app language changes old alerts too.
({String title, String body}) alertText(AppLocalizations l10n, AppNotification n, String lang) {
  String money(String key, String currency) => formatMinor(n.number(key) ?? 0, currency, locale: lang);
  final currency = n.text('currency') ?? 'TZS';

  String period() => switch (n.text('period')) {
        'daily' => l10n.periodDaily,
        'weekly' => l10n.periodWeekly,
        'custom' => l10n.periodCustom,
        _ => l10n.periodMonthly,
      };

  String category() {
    final id = n.text('category') ?? allSpending;
    return id == allSpending ? l10n.budgetAll : categoryById(id)?.nameFor(lang) ?? id;
  }

  String date() {
    final parsed = DateTime.tryParse(n.text('targetDate') ?? '');
    return parsed == null ? '' : DateFormat.yMMMd(lang).format(parsed);
  }

  switch (n.type) {
    case AlertType.budgetWarning:
      return (
        title: l10n.alertBudgetWarningTitle,
        body: l10n.alertBudgetWarningBody(
          category(),
          period(),
          n.number('percent') ?? 0,
          money('spentMinor', currency),
          money('limitMinor', currency),
        ),
      );
    case AlertType.budgetExceeded:
      final over = (n.number('spentMinor') ?? 0) - (n.number('limitMinor') ?? 0);
      return (
        title: l10n.alertBudgetExceededTitle,
        body: l10n.alertBudgetExceededBody(
          category(),
          period(),
          formatMinor(over < 0 ? 0 : over, currency, locale: lang),
          money('limitMinor', currency),
        ),
      );
    case AlertType.goalReached:
      return (
        title: l10n.alertGoalReachedTitle,
        body: l10n.alertGoalReachedBody(n.text('name') ?? '', money('targetMinor', currency)),
      );
    case AlertType.goalDueSoon:
      return (
        title: l10n.alertGoalDueTitle,
        body: l10n.alertGoalDueBody(
          n.text('name') ?? '',
          money('savedMinor', currency),
          money('targetMinor', currency),
          date(),
        ),
      );
    case AlertType.goalOverdue:
      return (
        title: l10n.alertGoalOverdueTitle,
        body: l10n.alertGoalOverdueBody(
          n.text('name') ?? '',
          money('savedMinor', currency),
          money('targetMinor', currency),
          date(),
        ),
      );
  }
}
