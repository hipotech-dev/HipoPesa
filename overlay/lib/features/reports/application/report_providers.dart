import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/settings/settings_controller.dart';
import '../../auth/application/auth_controller.dart';
import '../../budgets/budget_data.dart';
import '../../finance/application/finance_providers.dart';
import '../domain/report_period.dart';
import '../domain/statement.dart';

/// The current time. Overridden in tests.
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

class ReportSelection {
  const ReportSelection({
    this.preset = ReportPreset.thisMonth,
    this.customStart,
    this.customEnd,
    this.currency,
    this.accountId,
  });

  final ReportPreset preset;
  final DateTime? customStart;
  final DateTime? customEnd;

  /// Null means the user's default currency.
  final String? currency;

  /// Null means all accounts in the currency.
  final String? accountId;
}

class ReportSelectionController extends Notifier<ReportSelection> {
  @override
  ReportSelection build() {
    // A currency picked on the reports screen must not outlive a change of the
    // default currency, otherwise reports keep showing the previous one.
    ref.listen(settingsControllerProvider.select((s) => s.defaultCurrency), (previous, next) {
      if (previous != null && previous != next) {
        state = ReportSelection(
          preset: state.preset,
          customStart: state.customStart,
          customEnd: state.customEnd,
        );
      }
    });
    return const ReportSelection();
  }

  void setPreset(ReportPreset preset) => state = ReportSelection(
        preset: preset,
        customStart: state.customStart,
        customEnd: state.customEnd,
        currency: state.currency,
        accountId: state.accountId,
      );

  void setCustomRange(DateTime start, DateTime end) => state = ReportSelection(
        preset: ReportPreset.custom,
        customStart: start,
        customEnd: end,
        currency: state.currency,
        accountId: state.accountId,
      );

  /// Changing currency clears the account, which belongs to one currency.
  void setCurrency(String currency) => state = ReportSelection(
        preset: state.preset,
        customStart: state.customStart,
        customEnd: state.customEnd,
        currency: currency,
      );

  void setAccount(String? accountId) => state = ReportSelection(
        preset: state.preset,
        customStart: state.customStart,
        customEnd: state.customEnd,
        currency: state.currency,
        accountId: accountId,
      );
}

final reportSelectionProvider =
    NotifierProvider<ReportSelectionController, ReportSelection>(ReportSelectionController.new);

final reportCurrencyProvider = Provider<String>((ref) {
  final chosen = ref.watch(reportSelectionProvider.select((s) => s.currency));
  return chosen ?? ref.watch(settingsControllerProvider.select((s) => s.defaultCurrency));
});

final reportRangeProvider = Provider<ReportRange?>((ref) {
  final selection = ref.watch(reportSelectionProvider);
  return resolveRange(
    selection.preset,
    ref.watch(clockProvider)(),
    customStart: selection.customStart,
    customEnd: selection.customEnd,
  );
});

/// The statement for the current selection, built from stored data. Null while a
/// custom range is incomplete. Never has data until accounts AND transactions load.
final statementProvider = Provider<AsyncValue<Statement?>>((ref) {
  final range = ref.watch(reportRangeProvider);
  final finance = ref.watch(financeProvider);
  final data = finance.value;
  if (data == null) {
    return finance.hasError ? AsyncValue.error(finance.error!, finance.stackTrace ?? StackTrace.current) : const AsyncValue.loading();
  }
  if (range == null) return const AsyncValue.data(null);

  final selection = ref.watch(reportSelectionProvider);
  final currency = ref.watch(reportCurrencyProvider);
  final accountId = data.accountById(selection.accountId)?.currency == currency ? selection.accountId : null;
  return AsyncValue.data(buildStatement(
    accounts: data.accounts,
    transactions: data.transactions,
    budgets: ref.watch(budgetsProvider).value ?? const <Budget>[],
    currency: currency,
    range: range,
    accountId: accountId,
    userName: ref.watch(authControllerProvider.select((s) => s.user?.displayName)),
    generatedAt: ref.watch(clockProvider)(),
  ));
});
