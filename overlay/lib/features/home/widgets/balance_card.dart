import 'package:intl/intl.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../finance/application/finance_providers.dart';
import '../../finance/domain/finance_calculator.dart';
import '../../finance/domain/money.dart';
import '../../finance/presentation/format_helpers.dart';
import '../balance_visibility.dart';
import '../dashboard_metrics.dart';

/// The dashboard's centrepiece: total balance in the selected currency.
/// Amounts come from [FinanceData] (the existing calculations); other
/// currencies are listed, never added in.
class BalanceCard extends ConsumerWidget {
  const BalanceCard({super.key, required this.data, required this.currency});
  final FinanceData data;
  final String currency;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final lang = languageCodeOf(context);
    final hidden = ref.watch(balanceHiddenProvider);
    final inCurrency = data.accounts.where((a) => a.currency == currency).toList();
    final others = data.accounts.where((a) => a.currency != currency).toList();
    final change = balanceChangeSinceMonthStart(
      accounts: data.accounts,
      balances: data.balances,
      transactions: data.transactions,
      currency: currency,
      now: DateTime.now(),
    );

    // The headline is always the selected currency, so the amount never disappears
    // when the currency changes (it reads zero until an account in it exists).
    final headline = formatMinor(totalBalance(inCurrency, data.balances, currency), currency, locale: lang);
    final masked = hidden;
    final otherTotals = <String, int>{};
    for (final a in others) {
      otherTotals[a.currency] = (otherTotals[a.currency] ?? 0) + (data.balances[a.id] ?? 0);
    }
    final otherText = otherTotals.entries
        .map((e) => hidden ? e.key : formatMinor(e.value, e.key, locale: lang))
        .join(' \u00B7 ');

    const faded = Color(0xDBFFFFFF);
    final wide = MediaQuery.sizeOf(context).width >= Breakpoints.desktop;

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        gradient: AppColors.balanceGradient,
        borderRadius: BorderRadius.circular(Radii.xl),
        boxShadow: [
          BoxShadow(color: AppColors.violet.withValues(alpha: 0.28), blurRadius: 24, offset: const Offset(0, 10)),
        ],
      ),
      child: Stack(
        children: [
          // Restrained highlight, top right.
          Positioned(
            top: -70,
            right: -50,
            child: Container(
              width: 220,
              height: 220,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(colors: [Colors.white.withValues(alpha: 0.16), Colors.white.withValues(alpha: 0)]),
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(wide ? Space.xl : Space.lg, Space.md + 2, wide ? Space.xl : Space.lg, Space.md + 2),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final illustration = constraints.maxWidth >= 420 ? 132.0 : (constraints.maxWidth >= 330 ? 96.0 : 0.0);
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  l10n.totalBalance,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(color: faded, fontWeight: FontWeight.w500, fontSize: 14),
                                ),
                              ),
                              const BalanceVisibilityControl(color: faded),
                            ],
                          ),
                          AnimatedSwitcher(
                            duration: Motion.reduced(context) ? Duration.zero : Motion.medium,
                            child: FittedBox(
                              key: ValueKey(masked),
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(
                                masked ? maskedAmount : headline,
                                semanticsLabel: masked ? '' : null,
                                style: const TextStyle(
                                  color: AppColors.white,
                                  fontSize: 32,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -1,
                                  fontFeatures: [FontFeature.tabularFigures()],
                                ),
                              ),
                            ),
                          ),
                          if (change != null && !hidden) ...[
                            const SizedBox(height: Space.sm),
                            _Change(percent: change, lang: lang),
                          ],
                          if (inCurrency.isEmpty) ...[
                            const SizedBox(height: Space.sm),
                            Text(
                              l10n.noAccountsInCurrency(currency),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(color: faded, fontSize: 12.5),
                            ),
                          ],
                          if (others.isNotEmpty) ...[
                            const SizedBox(height: Space.sm),
                            Text(
                              '${l10n.otherCurrencies}: $otherText',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(color: faded, fontSize: 12.5),
                            ),
                          ],
                          const SizedBox(height: Space.sm),
                          Text(
                            l10n.manualBalanceNote,
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: Color(0xB3FFFFFF), fontSize: 11.5, height: 1.3),
                          ),
                        ],
                      ),
                    ),
                    if (illustration > 0) ...[
                      const SizedBox(width: Space.md),
                      ExcludeSemantics(child: _CardIllustration(width: illustration)),
                    ],
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _Change extends StatelessWidget {
  const _Change({required this.percent, required this.lang});
  final double percent;
  final String lang;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final up = percent >= 0;
    final abs = percent.abs();
    final text = abs >= 1000 ? '999+%' : '${NumberFormat('0.0', lang).format(abs)}%';
    final color = up ? const Color(0xFFA7F3D0) : const Color(0xFFFFC9CC);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(up ? Icons.north_east : Icons.south_east, size: 14, color: color),
        const SizedBox(width: Space.xs),
        Flexible(
          child: Text(
            l10n.balanceChangeThisMonth(text),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: color, fontSize: 12.5, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
  }
}

/// A quiet, generic payment-card shape. No brand marks or card numbers.
class _CardIllustration extends StatelessWidget {
  const _CardIllustration({required this.width});
  final double width;

  @override
  Widget build(BuildContext context) {
    final height = width * 0.63;
    return SizedBox(
      width: width,
      height: height + 16,
      child: Center(
        child: Transform.rotate(
          angle: -0.2,
          child: Container(
            width: width,
            height: height,
            padding: EdgeInsets.all(width * 0.1),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(width * 0.1),
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF3A2C9A), Color(0xFF1C1650)],
              ),
              border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
              boxShadow: const [BoxShadow(color: Color(0x40000000), blurRadius: 14, offset: Offset(0, 8))],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: width * 0.2,
                  height: width * 0.15,
                  decoration: BoxDecoration(
                    color: const Color(0xFFD9CCFF),
                    borderRadius: BorderRadius.circular(width * 0.03),
                  ),
                ),
                const Spacer(),
                Row(
                  children: [
                    for (var i = 0; i < 4; i++)
                      Padding(
                        padding: EdgeInsets.only(right: width * 0.04),
                        child: Container(
                          width: width * 0.05,
                          height: width * 0.05,
                          decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white.withValues(alpha: 0.7)),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
