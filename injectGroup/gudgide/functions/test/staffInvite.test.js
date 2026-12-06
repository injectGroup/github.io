const test = require("node:test");
const assert = require("node:assert/strict");
const { Timestamp } = require("firebase-admin/firestore");

function memoryDb(seed = {}) {
  const store = { ...seed };
  return {
    store,
    collection(name) {
      return {
        doc(id) {
          const path = `${name}/${id}`;
          return {
            async get() {
              const data = store[path];
              return {
                exists: data != null,
                id,
                data: () => (data ? { ...data } : undefined),
              };
            },
            async set(data, opts) {
              if (opts?.merge && store[path]) {
                store[path] = { ...store[path], ...data };
              } else {
                store[path] = { ...data };
              }
            },
          };
        },
        async add(data) {
          const id = `auto_${Object.keys(store).length}`;
          store[`${name}/${id}`] = { ...data };
          return { id };
        },
      };
    },
  };
}

test("inviteStaff snapshots pack and emails", async () => {
  const adminOps = require("../lib/adminOps");
  const db = memoryDb({
    "users/super1": { roles: ["superAdmin"], email: "owner@gudgide.com" },
  });
  let mailed = null;
  const result = await adminOps.inviteStaff(
    db,
    "super1",
    {
      email: "Staff@gudgide.com",
      departmentId: "trust_safety",
      teamId: "ts_flags",
    },
    {
      sendMailFn: async (payload) => {
        mailed = payload;
        return { messageId: "1" };
      },
    }
  );
  assert.equal(result.ok, true);
  assert.equal(result.suggestedPrivilegePackId, "safety");
  assert.equal(result.emailed, true);
  assert.equal(mailed.to, "staff@gudgide.com");
  assert.match(mailed.subject, /invited/i);
  const invite = db.store["adminInvites/staff@gudgide.com"];
  assert.equal(invite.status, "pending");
  assert.equal(invite.suggestedPrivilegePackId, "safety");
  assert.ok(invite.expiresAt);
});

test("acceptStaffInvite applies safety pack", async () => {
  const adminOps = require("../lib/adminOps");
  const expiresAt = Timestamp.fromMillis(Date.now() + 86400000);
  const db = memoryDb({
    "users/u3": { email: "staff@gudgide.com", roles: [] },
    "adminInvites/staff@gudgide.com": {
      email: "staff@gudgide.com",
      role: "staff",
      departmentId: "trust_safety",
      teamId: "ts_flags",
      suggestedPrivilegePackId: "safety",
      status: "pending",
      expiresAt,
    },
  });
  const result = await adminOps.acceptStaffInvite(db, "u3", {
    email: "staff@gudgide.com",
  });
  assert.equal(result.ok, true);
  assert.deepEqual(result.privileges.sort(), ["dashboard", "safety"]);
  const user = db.store["users/u3"];
  assert.ok(user.roles.includes("staff"));
  assert.equal(user.planTier, "plus");
  assert.equal(user.staffDepartmentId, "trust_safety");
  assert.deepEqual(user.adminPrivileges.sort(), ["dashboard", "safety"]);
  const audit = Object.values(db.store).find(
    (d) => d && d.action === "privilege_auto_grant"
  );
  assert.ok(audit);
  assert.equal(audit.payload.packId, "safety");
});

test("acceptStaffInvite rejects expired invite", async () => {
  const adminOps = require("../lib/adminOps");
  const expiresAt = Timestamp.fromMillis(Date.now() - 1000);
  const db = memoryDb({
    "users/u3": { email: "staff@gudgide.com", roles: [] },
    "adminInvites/staff@gudgide.com": {
      email: "staff@gudgide.com",
      role: "staff",
      departmentId: "platform",
      status: "pending",
      expiresAt,
    },
  });
  await assert.rejects(
    () =>
      adminOps.acceptStaffInvite(db, "u3", { email: "staff@gudgide.com" }),
    /expired/i
  );
});
