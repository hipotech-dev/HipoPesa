# HipoPesa PIN protection: zero-cost design (Firebase Spark plan)

Nothing here needs billing. It uses only Firebase Authentication, Firestore, Firestore Security Rules and Hosting, plus the free open-source `cryptography` Flutter package. There is no Cloud Functions code, no Secret Manager, no extension and no email provider.

## What a free plan can and cannot do

| Wanted | Possible at zero cost? | What is done instead |
|---|---|---|
| Four-digit PIN unlock, enforced by the server | **Yes**, by Firestore Security Rules | Rules count every guess and refuse financial data until the PIN is proven |
| Attempt limits and cooldowns | **Yes**, in the rules, using server time | 30 s after 3 wrong, 5 min after 5, 30 min after 7, disabled after 10 |
| Custom six-digit email OTP | **No.** Sending a custom email needs server code or a paid mail service, and the code would have to be generated and checked somewhere trusted | Not built. Not faked |
| Email notifications (PIN changed, new device) | **No**, same reason | Replaced by an in-app activity log in Security settings |
| Forgot PIN | **Yes**, with the password | Re-enter the account password (a fresh sign-in). The rules accept a PIN reset only within 5 minutes of a password sign-in |
| Per-device sessions you can remove | **Yes**, for data access | Each sign-in has a session record. Removing one makes the rules refuse its financial data |
| Revoking another device's Firebase login itself | **No** (needs the Admin SDK) | Removed devices keep a login but cannot read financial data. Changing the password signs every device out |
| Biometrics / passkeys | **Not safely**: WebAuthn needs server-side verification | Not built |
| Firebase's own emails (verify email, reset password) | **Yes**, free | Unchanged |

Email-link sign-in (Firebase's free built-in emailed link) could later serve as a second recovery proof. It was not built, because the password already gives a stronger proof than an emailed link.

## How the PIN is enforced without a server

Documents under `users/{uid}`:

| Document | Client can | Contents |
|---|---|---|
| `security/gate` | read | salt, KDF cost, failed counter, last attempt time, version |
| `security/pin` | **nothing** (write rules only) | PBKDF2 verifier of the PIN |
| `security/attempt` | **write only** | the latest guess, its time and sign-in |
| `pinSessions/{sid}` | read | one per sign-in. `sid` is the `auth_time` of the ID token, so the app and the rules agree on which sign-in is "this one" |
| `securityEvents/{id}` | read, create only | append-only activity log |

A guess takes two atomic writes:

1. **Record.** One batch writes the guess to `attempt` and raises `gate.failed` by exactly 1. The rules allow it only if the cooldown for the current failure count has passed (computed from `request.time`, which the client cannot fake) and fewer than 10 have failed. A guess cannot be written without being counted.
2. **Unlock.** A second batch sets `unlockedAt` on the session and resets the counter. The rules allow it only if the recorded guess equals the stored verifier, was made by this same sign-in, and is under 30 seconds old.

A wrong guess therefore costs an attempt every time and has no effect. There is no check that can be tried repeatedly for free, so there is no oracle to brute-force. Financial documents (accounts, transactions, budgets) are readable and writable only while the session is unlocked, not revoked, and inside its window (5 to 30 minutes, slid forward while the user is active). Accounts with no `gate` document are not gated, so existing users keep working until they set a PIN.

- **New device:** with a PIN set, the rules accept a new session only within 5 minutes of a password sign-in.
- **Reset PIN:** needs a password sign-in within 5 minutes, then replaces the verifier and salt, raises the version and clears the failure counter.
- **Remove a device:** needs the password again, and only marks the other session revoked. Nobody can un-revoke it.
- **Nothing can be deleted:** the gate, verifier and sessions cannot be deleted by a client, so a stolen login cannot switch the PIN off.

## Limits you should know about

1. **The PIN has 10,000 possibilities.** Anyone who can read the verifier document itself (you as project owner in the Firebase console, or Google) can recover the PIN in seconds, whatever the hashing. A server-side secret would fix that and needs paid infrastructure. The PIN protects against a thief or someone holding a stolen or copied login. It does not protect against database administrators.
2. **A stolen login can burn attempts.** Someone with a copied login but no password can use up the 10 guesses and disable the PIN. The owner then resets it with the password. No data is exposed by that.
3. **Reload and idle lock are partly client-side.** The rules enforce the unlock window and revocation. Locking on tab leave, on idle and on reload is performed by the app writing `lockedAt`. If that write fails, the unlock still ends at its window (at most 30 minutes).
4. **Clock use.** The app compares the session times with the device clock to show the right screen. The rules always use server time.
5. **Billing quotas.** The gate adds one to three document lookups to each financial read or write (billed as reads) against the 50,000 free reads a day. A few writes occur per unlock and one slide write every few minutes of activity.
6. **Not run here.** The Flutter code and the Firestore rules tests could not be run in the build environment (SDK and emulator downloads are blocked). The rules were written and desk-checked only. They have an emulator test suite (`rules-test/`) that runs in CI. **Treat the rules as unverified until it passes.**

## Rollout (no cost, no lock-out)

1. Run CI. `flutter analyze`, `flutter test` and the `rules-tests` job must all pass. Fix what they report.
2. Publish the rules: `firebase deploy --only firestore:rules` (free). Accounts without a PIN are unaffected.
3. Add `"PIN_MODE": "optional"` to `DEV_JSON` and redeploy the web app. Users are offered a PIN and can skip.
4. Later switch to `"required"`. Do not go back to `off` once users have PINs: the rules would still require the unlock.
