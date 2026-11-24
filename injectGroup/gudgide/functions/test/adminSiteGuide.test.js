const test = require("node:test");
const assert = require("node:assert/strict");
const {
  getAdminGuide,
  listAdminActionIds,
  normalizeAdminAppActions,
  SECTIONS,
} = require("../lib/adminSiteGuide");

test("admin action ids are unique admin.* links", () => {
  const ids = listAdminActionIds();
  assert.equal(new Set(ids).size, ids.length);
  for (const id of ids) {
    assert.match(id, /^admin\./);
  }
});

test("getAdminGuide filters by tab", () => {
  const safety = getAdminGuide("safety");
  assert.ok(safety.sections.every((s) => s.tab === "safety" || s.id.includes("safety")));
  const all = getAdminGuide("all");
  // Why: Organization hub ids stay hidden while ORGANIZATION_ENABLED is false.
  assert.ok(all.sections.every((s) => !s.requiresOrganization));
  assert.ok(all.sections.length < SECTIONS.length);
});

test("normalizeAdminAppActions filters by privilege", () => {
  const raw = [
    { target: "admin.safety.flags", label: "Flags" },
    { target: "admin.knowledge.overview", label: "Overview" },
    { target: "chat.home", label: "Chat" },
  ];
  const staff = normalizeAdminAppActions(raw, {
    privileges: ["knowledge"],
    isSuperAdmin: false,
  });
  assert.deepEqual(
    staff.map((a) => a.target),
    ["admin.knowledge.overview"]
  );

  const superAdmin = normalizeAdminAppActions(raw, {
    privileges: [],
    isSuperAdmin: true,
  });
  assert.deepEqual(
    superAdmin.map((a) => a.target),
    ["admin.safety.flags", "admin.knowledge.overview"]
  );
});

test("normalizeAdminAppActions hides Organization targets when flag off", () => {
  const raw = [
    { target: "admin.team.people", label: "People" },
    { target: "admin.team.invites", label: "Invites" },
  ];
  const off = normalizeAdminAppActions(raw, {
    privileges: ["team"],
    isSuperAdmin: true,
    organizationEnabled: false,
  });
  assert.deepEqual(
    off.map((a) => a.target),
    ["admin.team.invites"]
  );
  const on = normalizeAdminAppActions(raw, {
    privileges: ["team"],
    isSuperAdmin: true,
    organizationEnabled: true,
  });
  assert.deepEqual(
    on.map((a) => a.target),
    ["admin.team.people", "admin.team.invites"]
  );
});
