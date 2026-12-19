# HipoPesa - Milestone 1 (Foundation)

## Setup (needs Flutter stable on PATH)
    ./setup.sh                      # creates project, adds current packages, generates l10n, analyzes, tests
    cd hipopesa
    # env/dev.json is already filled in for the hipopesa Firebase project
    flutter run -d chrome --dart-define-from-file=env/dev.json

Without Firebase values the app still runs and says cloud sync is not configured.
Emulators: set "USE_EMULATORS": true (Auth 9099, Firestore 8080).

## Notifications policy (applies to Milestone 5)
Text-only, quiet notifications. No sounds, sirens, repeated ringing, full-screen popups or
aggressive animation. Cloud Functions generate notification records in Firestore even when
the app is closed; external push is opt-in by the user.

## Placeholder note
Home, Transactions, Budgets, Reports and Profile show an explicit "arrives in Milestone N"
card with no data or controls. Add Transaction and the notification bell are intentionally
not shown until their milestones so no button is a dead end.

## Milestone 2 - Authentication
Email/password sign-in with Firebase Auth: register (with email verification), sign in, sign out,
password reset, display-name editing, and route protection. Unverified users can only see the
verification screen. Requires Email/Password to be enabled in Firebase Console > Authentication.
Sessions persist (Firebase web default). All strings are in English and Kiswahili.

## Milestone 3 - Financial core
Accounts, income, expenses and transfers saved in Firestore under users/{uid}/accounts and
users/{uid}/transactions. Balances are never stored: they are calculated from opening balance and
transactions (see lib/features/finance/domain/finance_calculator.dart). Money is integer minor
units (TZS/UGX/RWF have 0 decimals, USD/EUR/GBP/KES/ZAR have 2). A transfer is a single record,
so it is atomic and never counts as income or expense. Transfers need the same currency on both
accounts; there is no currency conversion.

### Required: publish the Firestore security rules
Firestore starts locked, so nothing saves until rules are published.
1. Firebase Console > Firestore Database > Rules.
2. Paste the contents of firestore.rules and click Publish.
(Or with the Firebase CLI: `firebase deploy --only firestore:rules`.)
The rules have not been run against the emulator yet; that test is part of Milestone 7.

### Not in Milestone 3 yet
Custom categories (the built-in English/Kiswahili categories are used), recurring transactions,
receipts, refunds/adjustments, pagination, and offline persistence settings.

## Milestone 6 - Reports and statements
Reports tab: pick a period (today, yesterday, last 7/30 days, this/last week, this/last month,
this/last year, or any custom start and end date), a currency and one account or all accounts.
The summary, on-screen preview, PDF and CSV are all built from one `Statement` object
(`lib/features/reports/domain/statement.dart`), so the figures cannot disagree. Statements use
only saved accounts and transactions.

- Opening = account opening balances + all transactions before the period. Closing = opening +
  income - expenses + net transfers. Net cash flow = income - expenses.
- With all accounts selected, transfers net to zero and never count as income or expenses. With
  one account selected they appear as a separate transfer column.
- Time rules: device local time, midnight boundaries, both end dates included, weeks Monday-Sunday,
  "last 7/30 days" include today.
- Budget performance appears only for a range inside one month with all accounts selected (budgets
  are monthly limits). Savings summary lists accounts of type Savings.
- Exports: PDF (A4, page numbers, repeating table header), CSV (table only) and Excel CSV (UTF-8
  BOM, `sep=,` hint and a summary block). CSV amounts are plain numbers; text cells starting with
  `= + - @` are prefixed with an apostrophe so spreadsheets do not run them as formulas.
- Share uses the browser share sheet where it supports files, otherwise the file downloads.
  Print opens the browser print dialog for the PDF.
- Statements show one currency at a time and never convert between currencies.

Run `./setup.sh` again to add the `pdf`, `printing` and `web` packages, then `flutter gen-l10n`.
Not covered yet: refunds/adjustments, savings goals (Milestone 5), and a scheduled monthly report.

## Dashboard redesign
Active source is `overlay/lib` (setup.sh copies it over the generated project; the root `lib/` is the
old Milestone 1 skeleton and is not used). The Home dashboard is composed from widgets in
`overlay/lib/features/home/widgets/`. Balance visibility is stored under `settings.balanceHidden`.
The dashboard search opens `/transactions?q=...`.

## Milestone 4 - Budgets and savings goals
Budgets page has two tabs: Budgets and Savings goals.

**Budgets.** Daily, weekly, monthly and custom-period budgets, each for one category or all spending, one
currency. Spending is always calculated from saved expense transactions (transfers and income never count; other
currencies are never mixed in). Rules: device local time, midnight boundaries, weeks Monday-Sunday, a custom
budget includes both its start and end day. Logic lives in `lib/features/budgets/budget_period.dart`.
- Daily/weekly/monthly budgets repeat: the same limit applies to every day/week/month. The arrows move back
  and forward through history, and past periods are recalculated from the transactions of that period. A change
  to the limit applies to all periods, past ones included (limits are not versioned).
- Custom budgets have fixed dates; they cannot be re-dated after saving (delete and create a new one).
- The "per day left" hint divides what is left over the remaining days, today included.
- The dashboard card shows the MONTHLY budgets only.
- Budgets saved before this milestone have no `period` field and load as monthly; their ids are unchanged.

**Savings goals.** Name, target, optional target date. Progress is never stored, always calculated:
- Linked goal: the current balance of a chosen account (same currency).
- Manual goal: deposits minus withdrawals the user records. These do not move money between accounts.
- "Save X a month" is the remaining amount divided by calendar months left, rounded up.
Deleting a goal also deletes its manual history. Deposits/withdrawals can be deleted, not edited.

Firestore: `users/{uid}/budgets`, `users/{uid}/goals`, `users/{uid}/goalContributions`. **Republish
`firestore.rules`** (budget ids and fields changed; goals are new). Rules are not yet tested in the emulator (Milestone 7).
Run `./setup.sh` again to regenerate localisation. Not covered: goal contribution editing, a dashboard goals card,
budget alerts (Milestone 5).

## Milestone 5 - Quiet alerts
A bell (dashboard header on phones, top bar on desktop) opens the notification list. A small dot, no number, no
sound and no pop-up, shows when something is unread. Policy as above: text only and quiet.

**Alerts created** (rules in `lib/features/notifications/alert_rules.dart`, pure and unit-tested):
- Budget warning: spending reaches the warning level (70, 80 or 90 percent, default 80) of the limit.
- Over budget: spending is strictly above the limit.
- Only the current window is judged (today, this week, this month, or a custom budget while it runs). Each new
  period can alert again; the same period never alerts twice.
- Savings goal reached (once per goal), target date within 7 days, and target date passed.
- Goals whose linked account is missing are skipped.

**How it works.** Alerts are saved in `users/{uid}/notifications` by the app while it is open, with an id worked
out from what the alert is about, so two devices cannot create duplicates. Only the type and the figures are
stored; the words are built when shown, so alerts follow the app language. Dismissing hides an alert but keeps it,
so it is not created again. Settings has switches for budget and goal alerts and the warning level (kept on the device).

**Not in this milestone:** Cloud Functions that create alerts while the app is closed, and opt-in external push.
Alerts appear the next time the app is opened. A goal that is reached, reduced and reached again does not alert twice.
**Republish `firestore.rules`** (new `notifications` collection).
