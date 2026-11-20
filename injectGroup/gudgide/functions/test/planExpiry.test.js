const test = require("node:test");
const assert = require("node:assert/strict");
const { Timestamp } = require("firebase-admin/firestore");
const {
  REMINDER_LEAD_MS,
  reminderDue,
  reminderSourceId,
  toMillis,
  expireLapsedPasses,
  remindExpiringPasses,
} = require("../lib/planExpiry");

const NOW = Date.parse("2026-11-19T10:00:00Z");
const DAY = 24 * 60 * 60 * 1000;

test("reminder is due for a Plus pass ending inside the 3-day window", () => {
  assert.equal(
    reminderDue({
      planTier: "plus",
      planExpiresAt: Timestamp.fromMillis(NOW + 2 * DAY),
      nowMs: NOW,
      lastReminderForMs: null,
    }),
    true
  );
});

test("no reminder for open-ended Plus, Free, or passes outside the window", () => {
  const base = { nowMs: NOW, lastReminderForMs: null };
  assert.equal(
    reminderDue({ ...base, planTier: "plus", planExpiresAt: null }),
    false
  );
  assert.equal(
    reminderDue({
      ...base,
      planTier: "free",
      planExpiresAt: Timestamp.fromMillis(NOW + DAY),
    }),
    false
  );
  assert.equal(
    reminderDue({
      ...base,
      planTier: "plus",
      planExpiresAt: Timestamp.fromMillis(NOW + REMINDER_LEAD_MS + DAY),
    }),
    false
  );
  assert.equal(
    reminderDue({
      ...base,
      planTier: "plus",
      planExpiresAt: Timestamp.fromMillis(NOW - DAY),
    }),
    false
  );
});

test("one reminder per pass; a renewed expiry re-arms the reminder", () => {
  const expiresMs = NOW + DAY;
  assert.equal(
    reminderDue({
      planTier: "plus",
      planExpiresAt: Timestamp.fromMillis(expiresMs),
      nowMs: NOW,
      lastReminderForMs: expiresMs,
    }),
    false
  );
  const renewedMs = NOW + 2 * DAY;
  assert.equal(
    reminderDue({
      planTier: "plus",
      planExpiresAt: Timestamp.fromMillis(renewedMs),
      nowMs: NOW,
      lastReminderForMs: expiresMs,
    }),
    true
  );
});

test("toMillis accepts Timestamp, Date, and epoch millis only", () => {
  assert.equal(toMillis(Timestamp.fromMillis(NOW)), NOW);
  assert.equal(toMillis(new Date(NOW)), NOW);
  assert.equal(toMillis(NOW), NOW);
  assert.equal(toMillis("2026-11-19"), null);
  assert.equal(toMillis(null), null);
});

test("reminder source id is stable per expiry", () => {
  assert.equal(reminderSourceId(NOW), `plan_expiring_${NOW}`);
});

/** Minimal Firestore stand-in: one query returns the given user docs. */
function fakeUsersDb(docs) {
  const updates = [];
  const query = {
    where() {
      return query;
    },
    limit() {
      return query;
    },
    async get() {
      return {
        size: docs.length,
        docs: docs.map((d) => ({
          id: d.id,
          data: () => d.data,
          ref: {
            update: async (patch) => {
              if (d.failUpdate) throw new Error("boom");
              updates.push({ uid: d.id, patch });
            },
          },
        })),
      };
    },
  };
  return {
    updates,
    db: { collection: () => query },
  };
}

test("expiry drops lapsed passes to Free and clears planExpiresAt", async () => {
  const { db, updates } = fakeUsersDb([
    { id: "u1", data: { planTier: "plus" } },
    { id: "u2", data: { planTier: "plus" } },
  ]);
  const result = await expireLapsedPasses(db, { now: new Date(NOW) });
  assert.deepEqual(result, { scanned: 2, expired: 2, failed: 0 });
  assert.equal(updates[0].uid, "u1");
  assert.equal(updates[0].patch.planTier, "free");
  assert.notEqual(updates[0].patch.planExpiresAt, undefined);
});

test("expiry keeps going when one member fails", async () => {
  const { db, updates } = fakeUsersDb([
    { id: "bad", data: { planTier: "plus" }, failUpdate: true },
    { id: "good", data: { planTier: "plus" } },
  ]);
  const result = await expireLapsedPasses(db, { now: new Date(NOW) });
  assert.deepEqual(result, { scanned: 2, expired: 1, failed: 1 });
  assert.equal(updates.length, 1);
  assert.equal(updates[0].uid, "good");
});
