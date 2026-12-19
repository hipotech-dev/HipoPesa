import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hipopesa/app.dart';
import 'package:hipopesa/core/router/app_router.dart';
import 'package:hipopesa/features/notifications/alert_rules.dart';
import 'package:hipopesa/features/notifications/alert_settings.dart';
import 'package:hipopesa/features/notifications/alert_text.dart';
import 'package:hipopesa/features/notifications/app_notification.dart';
import 'package:hipopesa/l10n/generated/app_localizations.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'support/test_app.dart';

AppNotification _note(AlertType type, Map<String, Object?> data) =>
    AppNotification(id: 'n', type: type, createdAt: DateTime(2026, 12, 18), data: data);

void main() {
  group('alert text', () {
    // The app loads date formats through its localisation delegates; a plain
    // unit test has to do it itself.
    setUpAll(() async {
      await initializeDateFormatting('en');
      await initializeDateFormatting('sw');
    });

    test('budget warning in English and Kiswahili', () async {
      final en = await AppLocalizations.delegate.load(const Locale('en'));
      final sw = await AppLocalizations.delegate.load(const Locale('sw'));
      final n = _note(AlertType.budgetWarning, {
        'category': 'food',
        'currency': 'TZS',
        'period': 'weekly',
        'limitMinor': 100000,
        'spentMinor': 85000,
        'percent': 85,
      });

      final english = alertText(en, n, 'en');
      expect(english.title, 'Budget nearly used');
      expect(english.body, 'Food (Weekly): 85% used, TSh 85,000 of TSh 100,000.');

      final swahili = alertText(sw, n, 'sw');
      expect(swahili.title, 'Bajeti inakaribia kuisha');
      expect(swahili.body, contains('Chakula'));
      expect(swahili.body, contains('85%'));
    });

    test('over budget shows how far over', () async {
      final en = await AppLocalizations.delegate.load(const Locale('en'));
      final n = _note(AlertType.budgetExceeded, {
        'category': 'all',
        'currency': 'TZS',
        'period': 'monthly',
        'limitMinor': 100000,
        'spentMinor': 112500,
      });
      final text = alertText(en, n, 'en');
      expect(text.title, 'Over budget');
      expect(text.body, 'All spending (Monthly): TSh 12,500 over the TSh 100,000 limit.');
    });

    test('goal alerts carry the name, amounts and date', () async {
      final en = await AppLocalizations.delegate.load(const Locale('en'));
      final due = alertText(
        en,
        _note(AlertType.goalDueSoon, {
          'name': 'Laptop',
          'currency': 'TZS',
          'targetMinor': 1000000,
          'savedMinor': 400000,
          'targetDate': '2026-12-24',
        }),
        'en',
      );
      expect(due.body, 'Laptop: TSh 400,000 of TSh 1,000,000 saved. Target date Dec 24, 2026.');

      final done = alertText(
        en,
        _note(AlertType.goalReached, {'name': 'Laptop', 'currency': 'TZS', 'targetMinor': 1000000, 'savedMinor': 1000000}),
        'en',
      );
      expect(done.title, 'Savings goal reached');
      expect(done.body, 'Laptop: you saved TSh 1,000,000. Well done.');
    });

    test('a category that no longer exists shows its id instead of failing', () async {
      final en = await AppLocalizations.delegate.load(const Locale('en'));
      final text = alertText(
        en,
        _note(AlertType.budgetWarning, {
          'category': 'old_category',
          'currency': 'TZS',
          'period': 'daily',
          'limitMinor': 100,
          'spentMinor': 90,
          'percent': 90,
        }),
        'en',
      );
      expect(text.body, startsWith('old_category (Daily)'));
    });
  });

  group('in the app', () {
    testApp('the bell opens a quiet, empty notification list', (tester) async {
      await pumpApp(tester);
      expect(find.byTooltip('Notifications'), findsOneWidget);

      await tapAndSettle(tester, find.byTooltip('Notifications'));
      expect(find.text('No alerts'), findsOneWidget);
      expect(find.textContaining('Quiet alerts about your budgets'), findsOneWidget);
    });

    testApp('settings can switch alerts off and change the warning level', (tester) async {
      await pumpApp(tester, size: const Size(800, 2600));
      final container = ProviderScope.containerOf(tester.element(find.byType(HipoPesaApp)));
      container.read(routerProvider).go(AppRoutes.settings);
      await tester.pumpAndSettle();

      expect(container.read(alertPreferencesProvider).budgets, isTrue);
      expect(container.read(alertPreferencesProvider).warnPercent, 80);

      await tapAndSettle(tester, find.text('90%'));
      expect(container.read(alertPreferencesProvider).warnPercent, 90);

      await tapAndSettle(tester, find.text('Budget alerts'));
      expect(container.read(alertPreferencesProvider).budgets, isFalse);
      expect(container.read(alertPreferencesProvider).goals, isTrue);
    });
  });
}
