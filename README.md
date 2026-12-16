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
