const test = require("node:test");
const assert = require("node:assert/strict");
const {
  planExpiringNotificationCopy,
  planExpiringEmailCopy,
} = require("../lib/planExpiryCopy");

test("inbox copy is finish-through, not a threat feature list", () => {
  const notice = planExpiringNotificationCopy();
  assert.match(notice.title, /finish what you started/i);
  assert.match(notice.body, /history and medals stay yours/i);
  assert.match(notice.body, /Stage 1 and Private AI stay open/i);
  assert.doesNotMatch(notice.title, /ends soon/i);
  assert.doesNotMatch(notice.body, /Renew to keep Stages/);
});

test("email copy states the honest split and soft exit", () => {
  const copy = planExpiringEmailCopy({
    expiresLabel: "on 11 December 2026 (UTC)",
  });
  assert.match(copy.subject, /3 days left on Plus/i);
  assert.match(copy.lead, /honest split/i);
  assert.match(copy.stays, /Journey history and medals/i);
  assert.match(copy.pauses, /Stages 2–7/i);
  assert.match(copy.softExit, /whenever you.?re ready/i);
  assert.match(copy.highlightHint, /Your past is yours/i);
  assert.equal(copy.ctaLabel, "Renew Plus");
});
