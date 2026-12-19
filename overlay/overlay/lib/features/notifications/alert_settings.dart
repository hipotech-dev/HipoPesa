import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/firebase/firebase_bootstrap.dart';
import '../../core/settings/settings_controller.dart';
import '../budgets/budget_data.dart';
import '../finance/application/finance_providers.dart';
import '../savings/savings_data.dart';
import '../savings/savings_goal.dart';
import 'alert_rules.dart';
import 'app_notification.dart';
import 'notification_data.dart';

/// Warning levels offered in Settings, in whole percent of a budget limit.
const warnPercentChoices = [70, 80, 90];

/// Which alerts to create. Kept on this device, like the theme.
class AlertPreferencesController extends Notifier<AlertPreferences> {
  static const _budgetsKey = 'alerts.budgets';
  static const _goalsKey = 'alerts.goals';
  static const _warnKey = 'alerts.warnPercent';

  @override
  AlertPreferences build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    final warn = prefs.getInt(_warnKey);
    return AlertPreferences(
      budgets: prefs.getBool(_budgetsKey) ?? true,
      goals: prefs.getBool(_goalsKey) ?? true,
      warnPercent: warn != null && warnPercentChoices.contains(warn) ? warn : 80,
    );
  }

  Future<void> setBudgets(bool value) async {
    state = AlertPreferences(budgets: value, goals: state.goals, warnPercent: state.warnPercent);
    await ref.read(sharedPreferencesProvider).setBool(_budgetsKey, value);
  }

  Future<void> setGoals(bool value) async {
    state = AlertPreferences(budgets: state.budgets, goals: value, warnPercent: state.warnPercent);
    await ref.read(sharedPreferencesProvider).setBool(_goalsKey, value);
  }

  Future<void> setWarnPercent(int value) async {
    state = AlertPreferences(budgets: state.budgets, goals: state.goals, warnPercent: value);
    await ref.read(sharedPreferencesProvider).setInt(_warnKey, value);
  }
}

final alertPreferencesProvider =
    NotifierProvider<AlertPreferencesController, AlertPreferences>(AlertPreferencesController.new);

/// Saves new alerts while the app is open. Watched once, by the app shell.
///
/// It waits until everything it needs has loaded, so a half-loaded list can
/// never create a wrong alert. It does nothing without a signed-in user and a
/// working Firebase connection. A failed save is ignored and tried again the
/// next time the data changes.
final alertSyncProvider = Provider<void>((ref) {
  final writer = ref.watch(notificationWriterProvider);
  if (writer == null || !ref.watch(firebaseReadyProvider)) return;

  final existing = ref.watch(notificationsProvider).value;
  final finance = ref.watch(financeProvider).value;
  final budgets = ref.watch(budgetsProvider).value;
  final goals = ref.watch(goalsProvider).value;
  final contributions = ref.watch(goalContributionsProvider).value;
  final preferences = ref.watch(alertPreferencesProvider);
  if (existing == null || finance == null || budgets == null || goals == null || contributions == null) return;

  final progress = [
    for (final goal in goals)
      progressFor(goal, contributions: contributions, accounts: finance.accounts, balances: finance.balances),
  ];
  final candidates = computeAlerts(
    budgets: budgets,
    transactions: finance.transactions,
    goals: progress,
    now: DateTime.now(),
    preferences: preferences,
  );
  final fresh = newCandidates(candidates, existing);
  if (fresh.isEmpty) return;
  writer.create(fresh).catchError((Object _) {});
});
