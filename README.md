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
