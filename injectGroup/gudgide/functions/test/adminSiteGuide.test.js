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
  assert.equal(all.sections.length, SECTIONS.length);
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
