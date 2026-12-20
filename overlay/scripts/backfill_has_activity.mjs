// One-off migration. Accounts that already have transactions need the `hasActivity` mark, because the
// Firestore rules use it to refuse deleting an account with history. New transactions set it
// automatically; this fills it in for older accounts. It only ADDS a field, never changes or deletes
// financial data, and is safe to run repeatedly.
//
//   npm i firebase-admin
//   GOOGLE_APPLICATION_CREDENTIALS=key.json node scripts/backfill_has_activity.mjs --project hipopesa [--dry-run]
//
// NOT yet run against a real project: try it with --dry-run first.
import {initializeApp, applicationDefault} from 'firebase-admin/app';
import {getFirestore} from 'firebase-admin/firestore';

const args = process.argv.slice(2);
const project = args[args.indexOf('--project') + 1];
const dry = args.includes('--dry-run');
if (!project) throw new Error('Pass --project <id>');
initializeApp({credential: applicationDefault(), projectId: project});
const db = getFirestore();

let marked = 0, already = 0, users = 0;
for (const user of await db.collection('users').listDocuments()) {
  users++;
  const touched = new Set();
  const txs = await user.collection('transactions').select('accountId', 'toAccountId').get();
  for (const t of txs.docs) {
    touched.add(t.get('accountId'));
    if (t.get('toAccountId')) touched.add(t.get('toAccountId'));
  }
  const goals = await user.collection('goals').select('accountId').get();
  for (const g of goals.docs) if (g.get('accountId')) touched.add(g.get('accountId'));
  for (const id of touched) {
    const ref = user.collection('accounts').doc(id);
    const snap = await ref.get();
    if (!snap.exists) continue; // an orphan reference: reported by the app's integrity check, left alone here
    if (snap.get('hasActivity') === true) { already++; continue; }
    if (!dry) await ref.update({hasActivity: true});
    marked++;
  }
}
console.log(`${dry ? '[dry run] ' : ''}users ${users}, accounts marked ${marked}, already marked ${already}`);
