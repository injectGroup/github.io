const test = require("node:test");
const assert = require("node:assert/strict");
const { tokenDocId } = require("../lib/fcmPush");

test("tokenDocId is stable and short enough for a Firestore doc id", () => {
  const a = tokenDocId("abc.fcm.token");
  const b = tokenDocId("abc.fcm.token");
  assert.equal(a, b);
  assert.equal(a.length, 40);
  assert.notEqual(tokenDocId("other"), a);
});
