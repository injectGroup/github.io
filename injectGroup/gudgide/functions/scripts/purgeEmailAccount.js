#!/usr/bin/env node
/**
 * Ops: fully erase Auth + Firestore + Storage for every UID tied to an email.
 * Uses hardAnonymizeAccount (chat/journey scrub + storage wipe), then deletes
 * the users/{uid} and journeys/{uid} docs so Admin no longer lists orphans.
 *
 * Usage:
 *   node scripts/purgeEmailAccount.js <email> --confirm
 */
const { initializeApp, applicationDefault } = require("firebase-admin/app");
const { getAuth } = require("firebase-admin/auth");
const { getFirestore } = require("firebase-admin/firestore");
const { getStorage } = require("firebase-admin/storage");
const { hardAnonymizeAccount } = require("../lib/accountDeletion");

const emailArg = process.argv[2];
const confirmed = process.argv.includes("--confirm");
if (!emailArg || !confirmed) {
  console.error("Usage: node scripts/purgeEmailAccount.js <email> --confirm");
  process.exit(1);
}

const email = String(emailArg).trim().toLowerCase();
const PROJECT = process.env.GCLOUD_PROJECT || "gudgide";
const BUCKET = process.env.FIREBASE_STORAGE_BUCKET || "gudgide.firebasestorage.app";

initializeApp({
  credential: applicationDefault(),
  projectId: PROJECT,
  storageBucket: BUCKET,
});

const auth = getAuth();
const db = getFirestore();

async function collectUids() {
  const uids = new Set();

  try {
    const byEmail = await auth.getUserByEmail(email);
    uids.add(byEmail.uid);
  } catch (err) {
    if (err?.code !== "auth/user-not-found") throw err;
  }

  // Auth list (provider email edge cases) + Firestore orphans.
  let pageToken;
  do {
    const page = await auth.listUsers(1000, pageToken);
    for (const u of page.users) {
      const emails = new Set();
      if (u.email) emails.add(u.email.toLowerCase());
      for (const p of u.providerData || []) {
        if (p.email) emails.add(String(p.email).toLowerCase());
      }
      if (emails.has(email)) uids.add(u.uid);
    }
    pageToken = page.pageToken;
  } while (pageToken);

  const fsSnap = await db.collection("users").where("email", "==", email).get();
  for (const doc of fsSnap.docs) uids.add(doc.id);

  return [...uids];
}

async function listStoragePrefix(prefix) {
  const [files] = await getStorage().bucket(BUCKET).getFiles({ prefix, maxResults: 50 });
  return files.map((f) => f.name);
}

async function deleteDocTree(ref) {
  const subs = await ref.listCollections();
  for (const col of subs) {
    for (;;) {
      const snap = await col.limit(200).get();
      if (snap.empty) break;
      for (const doc of snap.docs) {
        await deleteDocTree(doc.ref);
      }
      const batch = db.batch();
      for (const doc of snap.docs) batch.delete(doc.ref);
      await batch.commit();
    }
  }
  await ref.delete().catch(() => {});
}

async function purgeUid(uid) {
  const report = { uid, anonymized: false, userDocDeleted: false, authDeleted: false, storageBefore: {}, storageAfter: {} };

  report.storageBefore.users = await listStoragePrefix(`users/${uid}/`);
  report.storageBefore.journeys = await listStoragePrefix(`journeys/${uid}/`);

  const userSnap = await db.collection("users").doc(uid).get();
  if (userSnap.exists) {
    const data = userSnap.data() || {};
    if (data.accountStatus !== "anonymized") {
      await hardAnonymizeAccount(db, userSnap, {
        fulfilledBy: "ops_purge_email",
        adminReason: `Ops purge for clean re-signup of ${email}`,
      });
      report.anonymized = true;
    } else {
      // Already anonymized: still force storage wipe + Auth delete.
      await getStorage().bucket(BUCKET).deleteFiles({ prefix: `users/${uid}/`, force: true }).catch(() => {});
      await getStorage().bucket(BUCKET).deleteFiles({ prefix: `journeys/${uid}/`, force: true }).catch(() => {});
      try {
        await auth.deleteUser(uid);
        report.authDeleted = true;
      } catch (err) {
        if (err?.code !== "auth/user-not-found") throw err;
      }
    }
  } else {
    await getStorage().bucket(BUCKET).deleteFiles({ prefix: `users/${uid}/`, force: true }).catch(() => {});
    await getStorage().bucket(BUCKET).deleteFiles({ prefix: `journeys/${uid}/`, force: true }).catch(() => {});
    try {
      await auth.deleteUser(uid);
      report.authDeleted = true;
    } catch (err) {
      if (err?.code !== "auth/user-not-found") throw err;
    }
  }

  // Complete remove (user asked for full wipe, not Former Member stubs).
  const journeyRef = db.collection("journeys").doc(uid);
  if ((await journeyRef.get()).exists) {
    await deleteDocTree(journeyRef);
  }
  const freshUser = await db.collection("users").doc(uid).get();
  if (freshUser.exists) {
    await deleteDocTree(freshUser.ref);
    report.userDocDeleted = true;
  }

  await db.collection("publicProfiles").doc(uid).delete().catch(() => {});
  await db.collection("emailOtps").doc(uid).delete().catch(() => {});
  await db.collection("identityVerification").doc(uid).delete().catch(() => {});

  // Auth may already be gone from hardAnonymize.
  try {
    await auth.getUser(uid);
    await auth.deleteUser(uid);
    report.authDeleted = true;
  } catch (err) {
    if (err?.code === "auth/user-not-found") {
      report.authDeleted = report.authDeleted || true;
    } else {
      throw err;
    }
  }

  report.storageAfter.users = await listStoragePrefix(`users/${uid}/`);
  report.storageAfter.journeys = await listStoragePrefix(`journeys/${uid}/`);
  return report;
}

async function main() {
  const uids = await collectUids();
  console.log(JSON.stringify({ email, uidCount: uids.length, uids }, null, 2));
  if (uids.length === 0) {
    console.log("Nothing to purge.");
    return;
  }

  const results = [];
  for (const uid of uids) {
    console.log(`\nPurging ${uid}…`);
    results.push(await purgeUid(uid));
  }

  // Final verification
  let authStill = null;
  try {
    authStill = await auth.getUserByEmail(email);
  } catch (err) {
    if (err?.code !== "auth/user-not-found") throw err;
  }
  const fsLeft = await db.collection("users").where("email", "==", email).get();

  console.log("\n=== PURGE REPORT ===");
  console.log(JSON.stringify({ results, authStill: authStill?.uid || null, firestoreEmailDocs: fsLeft.size }, null, 2));

  if (authStill || fsLeft.size > 0) {
    console.error("Purge incomplete");
    process.exit(2);
  }
  console.log("OK — email is free for re-signup.");
}

main().catch((err) => {
  console.error("purgeEmailAccount failed:", err?.message || err);
  process.exit(1);
});
