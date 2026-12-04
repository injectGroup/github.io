const { test } = require("node:test");
const assert = require("node:assert/strict");
const {
  defaultRemindLeadMs,
  effectiveRemindAt,
  isValidRemindAt,
} = require("../lib/workspaceEventRemind");

const now = new Date("2026-06-01T12:00:00.000Z");
const due = new Date("2026-06-10T15:00:00.000Z");

test("defaultRemindLeadMs critical is 2 days", () => {
  assert.equal(defaultRemindLeadMs(true), 2 * 24 * 60 * 60 * 1000);
});

test("effectiveRemindAt uses default lead when remindAt null", () => {
  const when = effectiveRemindAt({ dueAt: due, critical: true, now });
  assert.equal(when.toISOString(), "2026-06-08T15:00:00.000Z");
});

test("effectiveRemindAt honours override", () => {
  const prefer = new Date("2026-06-09T09:00:00.000Z");
  const when = effectiveRemindAt({
    dueAt: due,
    critical: true,
    remindAt: prefer,
    now,
  });
  assert.equal(when.toISOString(), prefer.toISOString());
});

test("isValidRemindAt rejects past and after due", () => {
  assert.equal(
    isValidRemindAt({
      dueAt: due,
      remindAt: new Date("2026-06-09T10:00:00.000Z"),
      now,
    }),
    true
  );
  assert.equal(isValidRemindAt({ dueAt: due, remindAt: due, now }), false);
  assert.equal(
    isValidRemindAt({
      dueAt: due,
      remindAt: new Date("2026-05-01T00:00:00.000Z"),
      now,
    }),
    false
  );
});
