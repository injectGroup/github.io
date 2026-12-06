const test = require("node:test");
const assert = require("node:assert/strict");
const {
  clearUserNotificationsBySource,
  stableNotificationId,
} = require("../lib/notifications");

/**
 * Minimal users/{uid}/notifications + notificationMeta fake for delete/clear.
 */
function fakeInboxDb() {
  /** @type {Map<string, Record<string, unknown>>} */
  const notifs = new Map();
  let meta = { unreadCount: 0 };

  function notifDoc(id) {
    return {
      id,
      get: async () => ({
        exists: notifs.has(id),
        id,
        ref: { id, path: `notifications/${id}` },
        data: () => notifs.get(id),
      }),
      set: async (row) => {
        notifs.set(id, { ...row });
      },
    };
  }

  return {
    notifs,
    getMeta: () => meta,
    seed(id, row) {
      notifs.set(id, { ...row });
      if (row.readAt == null) meta.unreadCount += 1;
    },
    collection(name) {
      assert.equal(name, "users");
      return {
        doc() {
          return {
            collection(sub) {
              if (sub === "notifications") {
                return {
                  doc: (id) => notifDoc(id),
                  where(field, op, value) {
                    assert.equal(field, "readAt");
                    assert.equal(op, "==");
                    assert.equal(value, null);
                    return {
                      limit() {
                        return {
                          get: async () => {
                            const docs = [...notifs.entries()]
                              .filter(([, row]) => row.readAt == null)
                              .map(([id, row]) => ({
                                id,
                                data: () => row,
                              }));
                            return { docs, size: docs.length };
                          },
                        };
                      },
                    };
                  },
                };
              }
              if (sub === "notificationMeta") {
                return {
                  doc() {
                    return {
                      set: async (row, opts) => {
                        if (opts?.merge) {
                          meta = { ...meta, ...row };
                        } else {
                          meta = { ...row };
                        }
                      },
                    };
                  },
                };
              }
              throw new Error(`unexpected subcollection ${sub}`);
            },
          };
        },
      };
    },
    batch() {
      /** @type {Array<() => void>} */
      const ops = [];
      return {
        delete(ref) {
          const id = ref.id;
          ops.push(() => {
            notifs.delete(id);
          });
        },
        async commit() {
          for (const op of ops) op();
        },
      };
    },
  };
}

test("stableNotificationId is deterministic for journey revise source", () => {
  const a = stableNotificationId("journey_task", "journey_revise_s3-visa");
  const b = stableNotificationId("journey_task", "journey_revise_s3-visa");
  assert.equal(a, b);
  assert.match(a, /journey/);
});

test("clearUserNotificationsBySource deletes matching unread rows and recounts", async () => {
  const db = fakeInboxDb();
  const reviseId = stableNotificationId(
    "journey_task",
    "journey_revise_s3-visa",
  );
  const freezeId = stableNotificationId(
    "journey_task",
    "journey_freeze_s3-visa",
  );
  const otherId = stableNotificationId(
    "journey_task",
    "journey_revise_other",
  );
  db.seed(reviseId, {
    type: "journey_task",
    title: "needs revision",
    readAt: null,
    sourceId: "journey_revise_s3-visa",
  });
  db.seed(freezeId, {
    type: "journey_task",
    title: "needs adviser",
    readAt: null,
    sourceId: "journey_freeze_s3-visa",
  });
  db.seed(otherId, {
    type: "journey_task",
    title: "other task",
    readAt: null,
    sourceId: "journey_revise_other",
  });
  assert.equal(db.getMeta().unreadCount, 3);

  const result = await clearUserNotificationsBySource(db, "u1", [
    { type: "journey_task", sourceId: "journey_revise_s3-visa" },
    { type: "journey_task", sourceId: "journey_freeze_s3-visa" },
  ]);

  assert.equal(result.ok, true);
  assert.equal(result.deleted, 2);
  assert.equal(result.unreadCount, 1);
  assert.equal(db.notifs.has(reviseId), false);
  assert.equal(db.notifs.has(freezeId), false);
  assert.equal(db.notifs.has(otherId), true);
  assert.equal(db.getMeta().unreadCount, 1);
});

test("clearUserNotificationsBySource is a no-op when rows are already gone", async () => {
  const db = fakeInboxDb();
  const result = await clearUserNotificationsBySource(db, "u1", [
    { type: "journey_task", sourceId: "journey_revise_missing" },
  ]);
  assert.equal(result.ok, true);
  assert.equal(result.deleted, 0);
});
