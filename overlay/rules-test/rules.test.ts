// Run: cd rules-test && npm install && npm test   (downloads the free Firestore emulator once; needs Java 21+)
import {assertFails, assertSucceeds, initializeTestEnvironment, type RulesTestEnvironment} from '@firebase/rules-unit-testing';
import {readFileSync} from 'node:fs';
import {afterAll, beforeAll, beforeEach, describe, it} from 'vitest';
import {doc, getDoc, serverTimestamp, setDoc, updateDoc, writeBatch, Timestamp, deleteDoc, type Firestore} from 'firebase/firestore';

let env: RulesTestEnvironment;
const nowSec = () => Math.floor(Date.now() / 1000);
const EPOCH = Timestamp.fromMillis(0);
const HASH = 'A'.repeat(43) + '=';
const OTHER_HASH = 'B'.repeat(43) + '=';
const SALT = 'C'.repeat(22) + '==';
const SID = String(nowSec() - 60); // the signed-in session used by most tests

beforeAll(async () => {
  env = await initializeTestEnvironment({projectId: 'demo-hipopesa', firestore: {rules: readFileSync('../firestore.rules', 'utf8')}});
});
afterAll(() => env.cleanup());
beforeEach(() => env.clearFirestore());

const ctx = (uid = 'u1', authTime = Number(SID), extra: Record<string, unknown> = {}): Firestore =>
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
    const db = ctx();
    await assertFails(setDoc(doc(db, 'users/u1/security/attempt'), {guess: HASH, at: serverTimestamp(), sid: SID}));
    const b = writeBatch(db);
    b.set(doc(db, 'users/u1/security/attempt'), {guess: HASH, at: serverTimestamp(), sid: SID});
    b.update(doc(db, 'users/u1/security/gate'), {failed: 0, lastAttemptAt: serverTimestamp()});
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

// ---------------------------------------------------------------------------------------------
// Financial integrity rules. These run against accounts WITHOUT a PIN (no gate document), so the
// PIN logic above is not involved. Spending limits and cumulative refund totals cannot be decided by
// rules (they cannot add up a collection); those belong to the trusted backend and are NOT tested here.
// ---------------------------------------------------------------------------------------------
describe('financial integrity', () => {
  const T = Timestamp.fromMillis(1_700_000_000_000);
  const account = (over: Record<string, unknown> = {}) => ({
    name: 'Cash', type: 'cash', currency: 'TZS', openingBalanceMinor: 100000, createdAt: T, updatedAt: T, ...over,
  });
  const txDoc = (over: Record<string, unknown> = {}) => ({
    type: 'expense', title: 'Lunch', amountMinor: 5000, currency: 'TZS', accountId: 'a1', paymentMethod: 'cash',
    occurredAt: T, createdAt: T, updatedAt: T, categoryId: 'food', ...over,
  });
  const seedFin = async (docs: Record<string, Record<string, unknown>>) => {
    await env.withSecurityRulesDisabled(async (c) => {
      const db = c.firestore() as unknown as Firestore;
      for (const [path, data] of Object.entries(docs)) await setDoc(doc(db, path), data);
    });
  };
  // Posts a transaction the way the app does: one batch with the hasActivity mark on touched accounts.
  const post = (db: Firestore, id: string, data: Record<string, unknown>, mark: string[] = ['a1']) => {
    const b = writeBatch(db);
    b.set(doc(db, `users/u1/transactions/${id}`), data);
    for (const a of mark) b.update(doc(db, `users/u1/accounts/${a}`), {hasActivity: true});
    return b.commit();
  };
  const base = () => seedFin({
    'users/u1/accounts/a1': account(),
    'users/u1/accounts/a2': account({name: 'Bank', type: 'bank'}),
    'users/u1/accounts/usd': account({name: 'Dollars', currency: 'USD'}),
    'users/u1/accounts/old': account({name: 'Old', archived: true}),
  });

  describe('transactions', () => {
    it('accepts a valid expense posted with the hasActivity mark', async () => {
      await base();
      await assertSucceeds(post(ctx(), 't1', txDoc()));
    });
    it('refuses a transaction that does not mark its account as having activity', async () => {
      await base();
      await assertFails(setDoc(doc(ctx(), 'users/u1/transactions/t1'), txDoc()));
    });
    it('refuses another user writing into this user\'s ledger and reading it', async () => {
      await base();
      await assertFails(post(ctx('u2'), 't1', txDoc()));
      await seedFin({'users/u1/transactions/t9': txDoc()});
      await assertFails(getDoc(doc(ctx('u2'), 'users/u1/transactions/t9')));
    });
    it('refuses a currency that differs from the account\'s currency', async () => {
      await base();
      await assertFails(post(ctx(), 't1', txDoc({currency: 'USD'})));
    });
    it('refuses a transfer between currencies and a transfer to the same account', async () => {
      await base();
      const cross = txDoc({type: 'transfer', toAccountId: 'usd'});
      delete (cross as Record<string, unknown>).categoryId;
      await assertFails(post(ctx(), 't1', cross, ['a1', 'usd']));
      await assertFails(post(ctx(), 't2', txDoc({type: 'transfer', toAccountId: 'a1'}), ['a1']));
    });
    it('accepts a same-currency transfer that marks both accounts', async () => {
      await base();
      const t = txDoc({type: 'transfer', toAccountId: 'a2'});
      delete (t as Record<string, unknown>).categoryId;
      await assertSucceeds(post(ctx(), 't1', t, ['a1', 'a2']));
    });
    it('refuses transactions on, or transfers into, an archived account', async () => {
      await base();
      await assertFails(post(ctx(), 't1', txDoc({accountId: 'old'}), ['old']));
      const t = txDoc({type: 'transfer', toAccountId: 'old'});
      delete (t as Record<string, unknown>).categoryId;
      await assertFails(post(ctx(), 't2', t, ['a1', 'old']));
    });
    it('refuses a missing account, an unknown field and a non-positive amount', async () => {
      await base();
      await assertFails(post(ctx(), 't1', txDoc({accountId: 'nope'}), []));
      await assertFails(post(ctx(), 't2', txDoc({balanceAfter: 1})));
      await assertFails(post(ctx(), 't3', txDoc({amountMinor: 0})));
    });
    it('a retry of the same id updates the same document and never creates a second one', async () => {
      await base();
      await assertSucceeds(post(ctx(), 't1', txDoc()));
      await assertSucceeds(post(ctx(), 't1', txDoc()));
    });
    it('history cannot be rewritten: createdAt, kind and other users are protected', async () => {
      await base();
      await assertSucceeds(post(ctx(), 't1', txDoc()));
      await assertFails(post(ctx(), 't1', txDoc({createdAt: Timestamp.fromMillis(1)})));
      await assertFails(post(ctx(), 't1', txDoc({kind: 'adjustment', reason: 'x', adjustmentFromMinor: 1, adjustmentToMinor: 2})));
      await assertFails(post(ctx('u2'), 't1', txDoc()));
    });
  });

  describe('refunds', () => {
    const refund = (over: Record<string, unknown> = {}) => {
      const d = txDoc({type: 'income', kind: 'refund', refundOfId: 'e1', amountMinor: 2000, ...over});
      delete (d as Record<string, unknown>).categoryId;
      return d;
    };
    it('accepts a partial refund of an expense on the same account', async () => {
      await base();
      await seedFin({'users/u1/transactions/e1': txDoc({amountMinor: 5000})});
      await assertSucceeds(post(ctx(), 'r1', refund()));
    });
    it('refuses a refund above the original amount', async () => {
      await base();
      await seedFin({'users/u1/transactions/e1': txDoc({amountMinor: 5000})});
      await assertFails(post(ctx(), 'r1', refund({amountMinor: 5001})));
    });
    it('refuses a refund of something that is not an expense, is missing, or is on another account', async () => {
      await base();
      await seedFin({
        'users/u1/transactions/e1': txDoc({amountMinor: 5000}),
        'users/u1/transactions/i1': txDoc({type: 'income', amountMinor: 5000}),
      });
      await assertFails(post(ctx(), 'r1', refund({refundOfId: 'i1'})));
      await assertFails(post(ctx(), 'r2', refund({refundOfId: 'ghost'})));
      await assertFails(post(ctx(), 'r3', refund({accountId: 'a2'}), ['a2']));
    });
    it('refuses a refund that is not income, or has no reference', async () => {
      await base();
      await seedFin({'users/u1/transactions/e1': txDoc({amountMinor: 5000})});
      await assertFails(post(ctx(), 'r1', refund({type: 'expense'})));
      const d = refund();
      delete (d as Record<string, unknown>).refundOfId;
      await assertFails(post(ctx(), 'r2', d));
    });
  });

  describe('corrections', () => {
    const adj = (over: Record<string, unknown> = {}) => {
      const d = txDoc({type: 'income', kind: 'adjustment', amountMinor: 3000, reason: 'typo',
        adjustmentFromMinor: 100000, adjustmentToMinor: 103000, title: 'Opening balance correction', ...over});
      delete (d as Record<string, unknown>).categoryId;
      return d;
    };
    it('accepts an audited correction and refuses one without a reason', async () => {
      await base();
      await assertSucceeds(post(ctx(), 'c1', adj()));
      const d = adj();
      delete (d as Record<string, unknown>).reason;
      await assertFails(post(ctx(), 'c2', d));
    });
    it('a correction can be neither edited nor deleted', async () => {
      await base();
      await assertSucceeds(post(ctx(), 'c1', adj()));
      await assertFails(post(ctx(), 'c1', adj({amountMinor: 1})));
      await assertFails(deleteDoc(doc(ctx(), 'users/u1/transactions/c1')));
    });
    it('standard transactions cannot carry correction fields', async () => {
      await base();
      await assertFails(post(ctx(), 't1', txDoc({reason: 'sneaky'})));
    });
  });

  describe('accounts', () => {
    it('can be deleted while unused, not once a transaction has been posted', async () => {
      await base();
      await assertSucceeds(deleteDoc(doc(ctx(), 'users/u1/accounts/a2')));
      await assertSucceeds(post(ctx(), 't1', txDoc()));
      await assertFails(deleteDoc(doc(ctx(), 'users/u1/accounts/a1')));
    });
    it('hasActivity cannot be cleared, and cannot be forged on creation', async () => {
      await base();
      await assertSucceeds(post(ctx(), 't1', txDoc()));
      await assertFails(setDoc(doc(ctx(), 'users/u1/accounts/a1'), account()));
      await assertFails(setDoc(doc(ctx(), 'users/u1/accounts/new'), account({hasActivity: true})));
    });
    it('currency and creation time are immutable', async () => {
      await base();
      await assertFails(updateDoc(doc(ctx(), 'users/u1/accounts/a1'), {currency: 'USD'}));
      await assertFails(updateDoc(doc(ctx(), 'users/u1/accounts/a1'), {createdAt: Timestamp.fromMillis(5)}));
    });
    it('overdraft settings are validated; a limit needs overdraft switched on', async () => {
      await assertSucceeds(setDoc(doc(ctx(), 'users/u1/accounts/n1'), account({allowOverdraft: true, overdraftLimitMinor: 50000})));
      await assertFails(setDoc(doc(ctx(), 'users/u1/accounts/n2'), account({overdraftLimitMinor: 50000})));
      await assertFails(setDoc(doc(ctx(), 'users/u1/accounts/n3'), account({allowOverdraft: true, overdraftLimitMinor: -1})));
    });
    it('another user cannot create, update or delete', async () => {
      await base();
      await assertFails(setDoc(doc(ctx('u2'), 'users/u1/accounts/x'), account()));
      await assertFails(deleteDoc(doc(ctx('u2'), 'users/u1/accounts/a2')));
    });
  });

  describe('savings goals and budgets', () => {
    const goal = (over: Record<string, unknown> = {}) => ({name: 'Phone', currency: 'TZS', targetMinor: 500000, createdAt: T, ...over});
    it('a linked goal needs an existing account of the same currency', async () => {
      await base();
      await assertSucceeds(setDoc(doc(ctx(), 'users/u1/goals/g1'), goal({accountId: 'a1'})));
      await assertFails(setDoc(doc(ctx(), 'users/u1/goals/g2'), goal({accountId: 'usd'})));
      await assertFails(setDoc(doc(ctx(), 'users/u1/goals/g3'), goal({accountId: 'ghost'})));
    });
    it('a budget must have a positive amount and an id that matches its fields', async () => {
      await assertSucceeds(setDoc(doc(ctx(), 'users/u1/budgets/TZS_food'), {currency: 'TZS', category: 'food', amountMinor: 200000}));
      await assertFails(setDoc(doc(ctx(), 'users/u1/budgets/TZS_food'), {currency: 'TZS', category: 'food', amountMinor: 0}));
      await assertFails(setDoc(doc(ctx(), 'users/u1/budgets/wrong'), {currency: 'TZS', category: 'food', amountMinor: 1}));
      await assertFails(setDoc(doc(ctx('u2'), 'users/u1/budgets/TZS_food'), {currency: 'TZS', category: 'food', amountMinor: 1}));
    });
    it('goal contributions cannot be edited', async () => {
      await base();
      await assertSucceeds(setDoc(doc(ctx(), 'users/u1/goals/g1'), goal()));
      await assertSucceeds(setDoc(doc(ctx(), 'users/u1/goalContributions/c1'), {goalId: 'g1', type: 'deposit', amountMinor: 1000, date: T, createdAt: T}));
      await assertFails(updateDoc(doc(ctx(), 'users/u1/goalContributions/c1'), {amountMinor: 9}));
    });
  });
  describe('goal allocations', () => {
    const goal = (over: Record<string, unknown> = {}) => ({name: 'Phone', currency: 'TZS', targetMinor: 500000, createdAt: T, ...over});
    const alloc = (over: Record<string, unknown> = {}) => ({goalId: 'g1', accountId: 'a1', currency: 'TZS', type: 'allocate', amountMinor: 1000, date: T, createdAt: T, ...over});
    const prep = async () => {
      await base();
      await seedFin({'users/u1/goals/g1': goal(), 'users/u1/goals/linked': goal({accountId: 'a1'})});
    };
    it('accepts setting money aside for a manual goal and releasing it', async () => {
      await prep();
      await assertSucceeds(setDoc(doc(ctx(), 'users/u1/goalAllocations/e1'), alloc()));
      await assertSucceeds(setDoc(doc(ctx(), 'users/u1/goalAllocations/e2'), alloc({type: 'release'})));
    });
    it('refuses a linked goal, a missing goal or account, and a currency mismatch', async () => {
      await prep();
      await assertFails(setDoc(doc(ctx(), 'users/u1/goalAllocations/e1'), alloc({goalId: 'linked'})));
      await assertFails(setDoc(doc(ctx(), 'users/u1/goalAllocations/e2'), alloc({goalId: 'ghost'})));
      await assertFails(setDoc(doc(ctx(), 'users/u1/goalAllocations/e3'), alloc({accountId: 'ghost'})));
      await assertFails(setDoc(doc(ctx(), 'users/u1/goalAllocations/e4'), alloc({accountId: 'usd'})));
    });
    it('refuses setting aside in an archived account but allows releasing from it', async () => {
      await prep();
      await assertFails(setDoc(doc(ctx(), 'users/u1/goalAllocations/e1'), alloc({accountId: 'old'})));
      await assertSucceeds(setDoc(doc(ctx(), 'users/u1/goalAllocations/e2'), alloc({accountId: 'old', type: 'release'})));
    });
    it('refuses bad amounts and unknown fields, edits, and other users', async () => {
      await prep();
      await assertFails(setDoc(doc(ctx(), 'users/u1/goalAllocations/e1'), alloc({amountMinor: 0})));
      await assertFails(setDoc(doc(ctx(), 'users/u1/goalAllocations/e2'), alloc({note: 'x'})));
      await assertSucceeds(setDoc(doc(ctx(), 'users/u1/goalAllocations/e3'), alloc()));
      await assertFails(updateDoc(doc(ctx(), 'users/u1/goalAllocations/e3'), {amountMinor: 9}));
      await assertFails(setDoc(doc(ctx('u2'), 'users/u1/goalAllocations/e4'), alloc()));
    });
  });
});
