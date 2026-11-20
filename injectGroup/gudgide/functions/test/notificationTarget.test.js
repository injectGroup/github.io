const test = require("node:test");
const assert = require("node:assert/strict");
const { sanitizeNotificationTarget } = require("../lib/notifications");

test("keeps a well-formed room and message target", () => {
  assert.deepEqual(
    sanitizeNotificationTarget({ roomId: " uk_launchpad ", messageId: "m1" }),
    { roomId: "uk_launchpad", messageId: "m1" }
  );
});

test("drops missing, empty or path-like targets", () => {
  assert.equal(sanitizeNotificationTarget(undefined), null);
  assert.equal(sanitizeNotificationTarget("uk_launchpad"), null);
  assert.equal(sanitizeNotificationTarget({ roomId: "uk_launchpad" }), null);
  assert.equal(sanitizeNotificationTarget({ roomId: "a/b", messageId: "m1" }), null);
  assert.equal(
    sanitizeNotificationTarget({ roomId: "r", messageId: "x".repeat(121) }),
    null
  );
});
