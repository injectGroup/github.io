const test = require("node:test");
const assert = require("node:assert/strict");
const {
  normalizeCode,
  formatCode,
  hashCode,
  mintPlainCodes,
  backupSummary,
  CODE_COUNT,
} = require("../lib/mfaBackupCodes");

test("mintPlainCodes returns CODE_COUNT xxxx-xxxx codes", () => {
  const codes = mintPlainCodes();
  assert.equal(codes.length, CODE_COUNT);
  for (const c of codes) {
    assert.match(c, /^[A-F0-9]{4}-[A-F0-9]{4}$/);
  }
});

test("normalizeCode strips separators and lowercases to upper", () => {
  assert.equal(normalizeCode("ab12-cd34"), "AB12CD34");
  assert.equal(formatCode("ab12cd34"), "AB12-CD34");
});

test("hashCode is stable for same inputs", () => {
  const a = hashCode("uid1", "salt", "AB12-CD34");
  const b = hashCode("uid1", "salt", "ab12cd34");
  assert.equal(a, b);
  assert.notEqual(a, hashCode("uid1", "other", "AB12-CD34"));
});

test("backupSummary counts unused codes", () => {
  const summary = backupSummary({
    codes: [
      { hash: "a", salt: "1", usedAt: null },
      { hash: "b", salt: "2", usedAt: "2026-01-01" },
      { hash: "c", salt: "3" },
    ],
    issuedAt: "x",
  });
  assert.equal(summary.remaining, 2);
  assert.equal(summary.total, 3);
});
