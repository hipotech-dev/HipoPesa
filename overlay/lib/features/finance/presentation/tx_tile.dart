import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../shared/widgets/ui.dart';
import '../domain/default_categories.dart';
import '../domain/finance_models.dart';
import '../domain/money.dart';
import 'format_helpers.dart';

class TxTile extends StatelessWidget {
  const TxTile({super.key, required this.tx, required this.accountName, this.toAccountName, required this.onTap, this.showDate = true});
  final bool showDate;
  final MoneyTransaction tx;
  final String accountName;
  final String? toAccountName;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final lang = languageCodeOf(context);
    final category = categoryById(tx.categoryId);
    final title = tx.title.isNotEmpty ? tx.title : (category?.nameFor(lang) ?? txTypeLabel(l10n, tx.type));
    final amount = formatMinor(tx.amountMinor, tx.currency, locale: lang);

    final (String sign, Color color, IconData typeIcon) = switch (tx.type) {
      TxType.income => ('+', AppColors.incomeText(theme.brightness), Icons.south_west),
      TxType.expense => ('-', AppColors.expenseText(theme.brightness), Icons.north_east),
      TxType.transfer => ('', theme.colorScheme.onSurface, Icons.swap_horiz),
    };

    final subtitle = tx.type == TxType.transfer
        ? '$accountName \u2192 ${toAccountName ?? ''}'
        : (showDate ? '$accountName \u00B7 ${formatDate(context, tx.occurredAt)}' : accountName);

    return ListTile(
      onTap: onTap,
      leading: IconBadge(icon: category?.icon ?? typeIcon, color: color),
      title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis),
      trailing: Text(
        '$sign$amount',
        style: TextStyle(color: color, fontWeight: FontWeight.w700, fontFeatures: const [FontFeature.tabularFigures()]),
      ),
    );
  }
}
