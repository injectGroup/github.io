#!/usr/bin/env node
/**
 * Move Path A savings/life-plan notes into Workspace → Goals for active members.
 *
 * Why: before `add_goal` routing, Journey saved funding/savings plans as Notes.
 * Process checklists stay in Notes; plan/strategy notes become goals and are
 * archived (`migratedToGoalId` + `archivedAt`).
 *
 * Usage:
 *   node scripts/backfillWorkspaceGoalsFromNotes.js           # dry run
 *   node scripts/backfillWorkspaceGoalsFromNotes.js --write  # apply
 */
const { initializeApp, applicationDefault } = require("firebase-admin/app");
const { getFirestore } = require("firebase-admin/firestore");
const { migrateGoalLikeNote } = require("../lib/workspace");

const write = process.argv.includes("--write");
const PAGE_SIZE = 200;

initializeApp({
  credential: applicationDefault(),
  projectId: process.env.GCLOUD_PROJECT || "gudgide",
});
const db = getFirestore();

function isActiveAccount(data = {}) {
  const status = String(data.accountStatus || "");
  return status !== "anonymized" && status !== "scheduled_for_deletion";
}

async function main() {
  const counts = {
    scannedUsers: 0,
    activeUsers: 0,
    notesScanned: 0,
    wouldMigrate: 0,
    migrated: 0,
    skipped: 0,
    errors: 0,
  };
  const samples = [];
  let last = null;

  for (;;) {
    let query = db.collection("users").orderBy("__name__").limit(PAGE_SIZE);
    if (last) query = query.startAfter(last);
    const page = await query.get();
    if (page.empty) break;

    for (const userDoc of page.docs) {
      counts.scannedUsers += 1;
      if (!isActiveAccount(userDoc.data() || {})) continue;
      counts.activeUsers += 1;

      const notesSnap = await db
        .collection("users")
        .doc(userDoc.id)
        .collection("workspaceNotes")
        .limit(80)
        .get();
      for (const noteDoc of notesSnap.docs) {
        counts.notesScanned += 1;
        try {
          const result = await migrateGoalLikeNote(
            db,
            userDoc.id,
            noteDoc.id,
            noteDoc.data() || {},
            { write }
          );
          if (result.wouldMigrate) {
            counts.wouldMigrate += 1;
            samples.push({
              uid: userDoc.id,
              noteId: noteDoc.id,
              title: result.title,
              goalType: result.goalType,
              targetAmount: result.targetAmount,
              currency: result.currency,
            });
          } else if (result.migrated) {
            counts.migrated += 1;
            samples.push({
              uid: userDoc.id,
              noteId: noteDoc.id,
              goalId: result.goalId,
              title: result.title,
              goalType: result.goalType,
              duplicate: result.duplicate || false,
            });
          } else {
            counts.skipped += 1;
          }
        } catch (err) {
          counts.errors += 1;
          console.error(
            "migrate_note_failed",
            userDoc.id,
            noteDoc.id,
            err?.message || err
          );
        }
      }
    }

    last = page.docs[page.docs.length - 1];
    if (page.size < PAGE_SIZE) break;
  }

  console.log(
    JSON.stringify(
      {
        mode: write ? "write" : "dry-run",
        ...counts,
        samples: samples.slice(0, 40),
      },
      null,
      2
    )
  );
  if (!write) console.log("Re-run with --write to apply.");
}

main().catch((err) => {
  console.error(
    "backfill_workspace_goals_from_notes_failed",
    err?.message || String(err)
  );
  process.exit(1);
});
