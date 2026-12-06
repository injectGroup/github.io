const test = require("node:test");
const assert = require("node:assert/strict");
const {
  decideTicketReplyPost,
  rolesIncludeStaffClearance,
  staffPlusPlanFields,
} = require("../lib/staffTicketReply");

test("decideTicketReplyPost requires member + non-empty reply", () => {
  assert.equal(decideTicketReplyPost({}).post, false);
  assert.equal(
    decideTicketReplyPost({ memberUid: "u1", replyText: "  " }).reason,
    "empty_reply",
  );
  assert.deepEqual(
    decideTicketReplyPost({
      memberUid: "u1",
      replyText: "We reviewed your case.",
    }),
    { post: true, uid: "u1", text: "We reviewed your case." },
  );
});

test("rolesIncludeStaffClearance covers staff and superAdmin only", () => {
  assert.equal(rolesIncludeStaffClearance(["staff"]), true);
  assert.equal(rolesIncludeStaffClearance(["superAdmin"]), true);
  assert.equal(rolesIncludeStaffClearance(["partner"]), false);
  assert.equal(rolesIncludeStaffClearance([]), false);
});

test("staffPlusPlanFields stamps open-ended Plus", () => {
  const patch = staffPlusPlanFields("admin1");
  assert.equal(patch.planTier, "plus");
  assert.equal(patch.planGrantedByUid, "admin1");
  assert.ok(patch.planExpiresAt);
  assert.ok(patch.planUpdatedAt);
});
