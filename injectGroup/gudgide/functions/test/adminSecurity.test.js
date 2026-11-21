const test = require("node:test");
const assert = require("node:assert/strict");
const { SUPER_ADMIN_MAX, STAFF_MAX, maxDevices } = require("../lib/adminSecurity");

test("device caps: super admin 1, staff 2", () => {
  assert.equal(SUPER_ADMIN_MAX, 1);
  assert.equal(STAFF_MAX, 2);
  assert.equal(maxDevices(["superAdmin"]), 1);
  assert.equal(maxDevices(["staff"]), 2);
  assert.equal(maxDevices(["staff", "superAdmin"]), 1);
});
