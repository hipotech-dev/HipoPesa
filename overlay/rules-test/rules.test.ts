// Run: cd rules-test && npm install && npm test   (downloads the free Firestore emulator once; needs Java 21+)
import {assertFails, assertSucceeds, initializeTestEnvironment, type RulesTestEnvironment} from '@firebase/rules-unit-testing';
import {readFileSync} from 'node:fs';
import {afterAll, beforeAll, beforeEach, describe, it} from 'vitest';
import {doc, getDoc, serverTimestamp, setDoc, updateDoc, writeBatch, Timestamp, deleteDoc, type Firestore} from 'firebase/firestore';

let env: RulesTestEnvironment;
const nowSec = () => Math.floor(Date.now() / 1000);
const EPOCH = Timestamp.fromMillisecondsSinceEpoch(0);
const HASH = 'A'.repeat(43) + '=';
const OTHER_HASH = 'B'.repeat(43) + '=';
const SALT = 'C'.repeat(22) + '==';
const SID = String(nowSec() - 60); // the signed-in session used by most tests

beforeAll(async () => {
  env = await initializeTestEnvironment({projectId: 'demo-hipopesa', firestore: {rules: readFileSync('../firestore.rules', 'utf8')}});
});
afterAll(() => env.cleanup());
beforeEach(() => env.clearFirestore());

const ctx = (uid = 'u1', authTime = nowSec() - 60, extra: Record<string, unknown> = {}): Firestore =>
  env.authenticatedContext(uid, {email_verified: true, auth_time: authTime, ...extra}).firestore() as unknown as Firestore;
const recent = (uid = 'u1') => ctx(uid, nowSec() - 5);
const stale = (uid = 'u1') => ctx(uid, nowSec() - 3600);

async function seed(opts: {pin?: boolean; failed?: number; lastAttemptAgoSec?: number; session?: Record<string, unknown> | null; sid?: string; attempt?: Record<string, unknown>} = {}) {
  await env.withSecurityRulesDisabled(async (c) => {
    const db = c.firestore() as unknown as Firestore;
    await setDoc(doc(db, 'users/u1/accounts/a1'), {name: 'Cash'});
    if (opts.pin !== false) {
      await setDoc(doc(db, 'users/u1/security/gate'), {
        salt: SALT, iter: 200000, failed: opts.failed ?? 0, v: 1,
        lastAttemptAt: opts.lastAttemptAgoSec == null ? EPOCH : Timestamp.fromMillis(Date.now() - opts.lastAttemptAgoSec * 1000),
      });
      await setDoc(doc(db, 'users/u1/security/pin'), {pinHash: HASH});
    }
    if (opts.session !== null) {
      await setDoc(doc(db, `users/u1/pinSessions/${opts.sid ?? SID}`), {
        platform: 'web', name: 'Chrome', createdAt: Timestamp.now(), lockedAt: EPOCH, unlockedAt: EPOCH, windowSec: 300, revoked: false,
        ...(opts.session ?? {}),
      });
    }
    if (opts.attempt) await setDoc(doc(db, 'users/u1/security/attempt'), opts.attempt);
  });
}
const unlockedSession = {unlockedAt: Timestamp.fromMillis(Date.now() - 1000)};
const readAccount = (db: Firestore) => getDoc(doc(db, 'users/u1/accounts/a1'));

describe('gating of financial data', () => {
  it('does not affect an account without a PIN', async () => {
    await seed({pin: false, session: null});
    await assertSucceeds(readAccount(ctx()));
  });
  it('blocks a locked session', async () => {
    await seed();
    await assertFails(readAccount(ctx()));
  });
  it('allows an unlocked session', async () => {
    await seed({session: unlockedSession});
    await assertSucceeds(readAccount(ctx()));
  });
  it('blocks once the unlock window has passed', async () => {
    await seed({session: {unlockedAt: Timestamp.fromMillis(Date.now() - 400_000), windowSec: 300}});
    await assertFails(readAccount(ctx()));
  });
  it('blocks after the session was locked again', async () => {
    await seed({session: {unlockedAt: Timestamp.fromMillis(Date.now() - 5000), lockedAt: Timestamp.fromMillis(Date.now() - 1000)}});
    await assertFails(readAccount(ctx()));
  });
  it('blocks a revoked session', async () => {
    await seed({session: {...unlockedSession, revoked: true}});
    await assertFails(readAccount(ctx()));
  });
  it('blocks a sign-in that has no session record', async () => {
    await seed({session: null});
    await assertFails(readAccount(ctx()));
  });
  it('blocks other users and unverified email', async () => {
    await seed({session: unlockedSession});
    await assertFails(readAccount(ctx('u2')));
    await assertFails(getDoc(doc(env.authenticatedContext('u1', {email_verified: false, auth_time: nowSec()}).firestore() as unknown as Firestore, 'users/u1/accounts/a1')));
  });
});

describe('secret documents', () => {
  it('nobody can read the verifier or the guess', async () => {
    await seed({session: unlockedSession, attempt: {guess: HASH, at: Timestamp.now(), sid: SID}});
    await assertFails(getDoc(doc(ctx(), 'users/u1/security/pin')));
    await assertFails(getDoc(doc(ctx(), 'users/u1/security/attempt')));
  });
  it('the owner can read the gate and sessions', async () => {
    await seed({session: unlockedSession});
    await assertSucceeds(getDoc(doc(ctx(), 'users/u1/security/gate')));
    await assertSucceeds(getDoc(doc(ctx(), `users/u1/pinSessions/${SID}`)));
    await assertFails(getDoc(doc(ctx('u2'), 'users/u1/security/gate')));
  });
  it('nothing can be deleted', async () => {
    await seed({session: unlockedSession});
    for (const p of ['users/u1/security/gate', 'users/u1/security/pin', `users/u1/pinSessions/${SID}`]) {
      await assertFails(deleteDoc(doc(ctx(), p)));
    }
  });
});

describe('PIN setup', () => {
  const setup = (db: Firestore, hash = HASH) => {
    const b = writeBatch(db);
    b.set(doc(db, 'users/u1/security/gate'), {salt: SALT, iter: 200000, failed: 0, lastAttemptAt: EPOCH, v: 1});
    b.set(doc(db, 'users/u1/security/pin'), {pinHash: hash});
    b.update(doc(db, `users/u1/pinSessions/${SID}`), {unlockedAt: serverTimestamp(), windowSec: 300});
    return b.commit();
  };
  it('creates the PIN and unlocks the session', async () => {
    await seed({pin: false});
    await assertSucceeds(setup(ctx()));
  });
  it('refuses a verifier of the wrong size', async () => {
    await seed({pin: false});
    await assertFails(setup(ctx(), 'short'));
  });
  it('cannot replace an existing PIN this way', async () => {
    await seed();
    await assertFails(setup(ctx()));
  });
});

describe('guessing', () => {
  const record = (db: Firestore, failed: number, guess = HASH, sid = SID) => {
    const b = writeBatch(db);
    b.set(doc(db, 'users/u1/security/attempt'), {guess, at: serverTimestamp(), sid});
    b.update(doc(db, 'users/u1/security/gate'), {failed: failed + 1, lastAttemptAt: serverTimestamp()});
    return b.commit();
  };
  const unlock = (db: Firestore) => {
    const b = writeBatch(db);
    b.update(doc(db, `users/u1/pinSessions/${SID}`), {unlockedAt: serverTimestamp(), windowSec: 300});
    b.update(doc(db, 'users/u1/security/gate'), {failed: 0});
    return b.commit();
  };

  it('a correct guess unlocks', async () => {
    await seed();
    await assertSucceeds(record(ctx(), 0));
    await assertSucceeds(unlock(ctx()));
    await assertSucceeds(readAccount(ctx()));
  });
  it('a wrong guess is counted but cannot unlock', async () => {
    await seed();
    await assertSucceeds(record(ctx(), 0, OTHER_HASH));
    await assertFails(unlock(ctx()));
    await assertFails(readAccount(ctx()));
  });
  it('unlocking without recording a guess first is refused', async () => {
    await seed();
    await assertFails(unlock(ctx()));
  });
  it('a guess cannot be written without counting it', async () => {
    await seed();
    await assertFails(setDoc(doc(ctx(), 'users/u1/security/attempt'), {guess: HASH, at: serverTimestamp(), sid: SID}));
    const b = writeBatch(ctx());
    b.set(doc(ctx(), 'users/u1/security/attempt'), {guess: HASH, at: serverTimestamp(), sid: SID});
    b.update(doc(ctx(), 'users/u1/security/gate'), {failed: 0, lastAttemptAt: serverTimestamp()});
    await assertFails(b.commit());
  });
  it('the counter can only go up by one', async () => {
    await seed();
    await assertFails(record(ctx(), 3));
  });
  it('enforces the cooldown after 3 failures', async () => {
    await seed({failed: 3, lastAttemptAgoSec: 5});
    await assertFails(record(ctx(), 3));
  });
  it('allows the next guess once the cooldown has passed', async () => {
    await seed({failed: 3, lastAttemptAgoSec: 40});
    await assertSucceeds(record(ctx(), 3));
  });
  it('uses the longer cooldowns later on', async () => {
    await seed({failed: 5, lastAttemptAgoSec: 100});
    await assertFails(record(ctx(), 5));
    await seed({failed: 7, lastAttemptAgoSec: 1000});
    await assertFails(record(ctx(), 7));
  });
  it('allows no guesses once 10 have failed', async () => {
    await seed({failed: 10, lastAttemptAgoSec: 100000});
    await assertFails(record(ctx(), 10));
  });
  it('a guess from another sign-in cannot be used to unlock this one', async () => {
    await seed({attempt: {guess: HASH, at: Timestamp.now(), sid: 'someone-else'}, failed: 1});
    await assertFails(unlock(ctx()));
  });
  it('an old guess cannot be replayed', async () => {
    await seed({attempt: {guess: HASH, at: Timestamp.fromMillis(Date.now() - 120_000), sid: SID}, failed: 1});
    await assertFails(unlock(ctx()));
  });
  it('the guess cannot be forged for another session id', async () => {
    await seed();
    await assertFails(record(ctx(), 0, HASH, 'another'));
  });
});

describe('locking and sliding unlock', () => {
  it('a session can lock itself', async () => {
    await seed({session: unlockedSession});
    await assertSucceeds(updateDoc(doc(ctx(), `users/u1/pinSessions/${SID}`), {lockedAt: serverTimestamp()}));
  });
  it('an unlocked session can extend itself', async () => {
    await seed({session: unlockedSession});
    await assertSucceeds(updateDoc(doc(ctx(), `users/u1/pinSessions/${SID}`), {unlockedAt: serverTimestamp(), windowSec: 900}));
  });
  it('a locked session cannot unlock itself without the PIN', async () => {
    await seed();
    await assertFails(updateDoc(doc(ctx(), `users/u1/pinSessions/${SID}`), {unlockedAt: serverTimestamp(), windowSec: 300}));
  });
  it('the window is limited to 30 minutes', async () => {
    await seed({session: unlockedSession});
    await assertFails(updateDoc(doc(ctx(), `users/u1/pinSessions/${SID}`), {unlockedAt: serverTimestamp(), windowSec: 99999}));
  });
});

describe('new sign-ins', () => {
  const create = (db: Firestore, unlocked: boolean, sid = SID) =>
    setDoc(doc(db, `users/u1/pinSessions/${sid}`), {
      platform: 'web', name: 'Chrome', createdAt: serverTimestamp(), lockedAt: EPOCH,
      unlockedAt: unlocked ? serverTimestamp() : EPOCH, windowSec: 300, revoked: false,
    });
  it('without a PIN any sign-in can register', async () => {
    await seed({pin: false, session: null});
    await assertSucceeds(create(stale(), false, String(nowSec() - 3600)));
  });
  it('with a PIN, an old sign-in cannot register (new devices must use the password)', async () => {
    await seed({session: null});
    await assertFails(create(stale(), false, String(nowSec() - 3600)));
  });
  it('with a PIN, a fresh password sign-in registers unlocked', async () => {
    await seed({session: null});
    await assertSucceeds(create(recent(), true, String(nowSec() - 5)));
  });
  it('an old sign-in cannot register itself as unlocked', async () => {
    await seed({pin: false, session: null});
    await assertFails(create(stale(), true, String(nowSec() - 3600)));
  });
  it('a session cannot be registered under another sign-in id', async () => {
    await seed({pin: false, session: null});
    await assertFails(create(ctx(), false, '12345'));
  });
});

describe('resetting the PIN and removing devices', () => {
  const reset = (db: Firestore, v = 2, hash = OTHER_HASH) => {
    const b = writeBatch(db);
    b.update(doc(db, 'users/u1/security/pin'), {pinHash: hash});
    b.update(doc(db, 'users/u1/security/gate'), {salt: SALT, iter: 200000, failed: 0, lastAttemptAt: EPOCH, v});
    return b.commit();
  };
  it('needs a recent password sign-in', async () => {
    await seed({failed: 10, session: unlockedSession});
    await assertFails(reset(stale()));
    await assertSucceeds(reset(recent()));
  });
  it('the version must move forward', async () => {
    await seed({session: unlockedSession});
    await assertFails(reset(recent(), 1));
  });
  it('re-enables a disabled PIN', async () => {
    await seed({failed: 10, session: unlockedSession});
    await assertSucceeds(reset(recent()));
  });
  it('the PIN alone cannot be changed without the gate moving too', async () => {
    await seed({session: unlockedSession});
    await assertFails(updateDoc(doc(recent(), 'users/u1/security/pin'), {pinHash: OTHER_HASH}));
  });

  const otherSid = String(nowSec() - 9999);
  it('another device can be removed with a recent sign-in', async () => {
    await seed({session: unlockedSession});
    await env.withSecurityRulesDisabled(async (c) => {
      await setDoc(doc(c.firestore() as unknown as Firestore, `users/u1/pinSessions/${otherSid}`), {platform: 'web', name: 'Old', createdAt: Timestamp.now(), lockedAt: EPOCH, unlockedAt: EPOCH, windowSec: 300, revoked: false});
    });
    await assertFails(updateDoc(doc(stale(), `users/u1/pinSessions/${otherSid}`), {revoked: true}));
    await assertSucceeds(updateDoc(doc(recent(), `users/u1/pinSessions/${otherSid}`), {revoked: true}));
    await assertFails(updateDoc(doc(recent(), `users/u1/pinSessions/${otherSid}`), {revoked: false}));
  });
  it('a session cannot revoke itself', async () => {
    await seed({session: unlockedSession});
    await assertFails(updateDoc(doc(ctx('u1', Number(SID)), `users/u1/pinSessions/${SID}`), {revoked: true}));
  });
});

describe('activity log', () => {
  it('is append-only', async () => {
    await seed({pin: false, session: null});
    const ref = doc(ctx(), 'users/u1/securityEvents/e1');
    await assertSucceeds(setDoc(ref, {eventType: 'pin_created', at: serverTimestamp()}));
    await assertFails(updateDoc(ref, {eventType: 'pin_changed'}));
    await assertFails(deleteDoc(ref));
    await assertFails(setDoc(doc(ctx(), 'users/u1/securityEvents/e2'), {eventType: 'hacked', at: serverTimestamp()}));
  });
});
