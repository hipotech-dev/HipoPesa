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

## Financial integrity upgrade (in progress)
Status of the engineering brief, honestly split. Details of the rules live in
`lib/features/finance/domain/ledger_policy.dart` (pure, unit-tested) and `firestore.rules`.

**Implemented**
- Accounts: archive/restore, optional overdraft with a limit, available balance, case-insensitive unique names,
  delete blocked when the account has history or linked goals (offers archive instead).
- Opening balance is protected once an account has transactions; changing it records an audited adjustment
  (before, after, difference, reason, date). The recorded opening balance and old transactions are never rewritten.
- Posting rules before saving: positive amount, account exists and is open, currency matches, transfers need two
  different open accounts of one currency, spending and transfers cannot exceed available funds (entries dated before
  today are treated as history and skip only the funds rule).
- Refund / adjustment model (`TxKind`): refunds point at an expense, cannot exceed it cumulatively, and reduce the
  spending of the original expense's day and category in budgets (`spendingEntries`, shared by budgets).
- Savings allocation rules (`savings_allocation.dart`): allocations never create money, the same money cannot be
  earmarked twice, releases cannot exceed what is allocated. Domain only; see below.
- Integrity check (`integrity_check.dart`): reports orphan references, currency mismatches, over-refunds and balance
  mismatches. It never changes data.
- Firestore rules: currency of a transaction must equal its account's, no activity on archived accounts, refund and
  adjustment validation, corrections cannot be edited or deleted, kind/refund link/createdAt immutable, linked goal
  currency, accounts with posted transactions cannot be deleted (`hasActivity`, set in the same batch as the transaction).
- Rules tests for all of the above in `rules-test/rules.test.ts`.

**Also implemented (screens):** Record a refund (button when editing an expense), set aside / release money for a
manual savings goal (new `goalAllocations` collection, history on the goal card, goal delete blocked while money is
set aside), archive and overdraft controls and opening-balance correction on the account form.

**Not done yet** (do not treat as complete)
- Trusted backend (Cloud Functions) for atomic posting, server-side available-funds and cumulative-refund checks,
  idempotency keys and concurrent-spend protection. Rules cannot add up a collection, so until then two devices can
  both pass the funds check on stale data.
- Dashboard "available / allocated" figures, reconciliation screen, account-scoped and versioned budgets, recurring transactions, receipts, FX exchange operation, pagination,
  offline pending-state UI, notifications for the new cases.
- Statements now show a refund as negative spending in its category (not income). Opening-balance adjustments still
  appear in the income/expense lines; they need their own column in the on-screen, PDF and CSV statement.
- No paid services are used or needed: there is no Cloud Functions backend. Funds checks and cumulative refund totals
  are enforced in the app, and the rules cover everything they can without adding up a collection.

**Migration.** Run `scripts/backfill_has_activity.mjs --dry-run` once, then without it, so older accounts that already
have transactions are protected from deletion by the rules. It only adds a field. Republish `firestore.rules`.
