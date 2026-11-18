const test = require("node:test");
const assert = require("node:assert/strict");
const {
  sanitizeOnboardingState,
  normalizeOnboardingActions,
  legacyExtractToActions,
} = require("../lib/onboardingActions");

const lastNameState = sanitizeOnboardingState({
  stage: "lastName",
  collected: { firstName: "Abdulka", password: "hunter2", extra: "x" },
  editableFields: ["firstName", "lastName", "email", "password"],
  allowedActions: ["set_field", "clear_field", "none", "delete_account"],
  gotoStages: ["firstName", "email"],
});

test("sanitizeOnboardingState keeps only known keys and never a secret", () => {
  assert.deepEqual(lastNameState.collected, { firstName: "Abdulka" });
  assert.deepEqual(lastNameState.editableFields, [
    "firstName",
    "lastName",
    "email",
  ]);
  assert.deepEqual(lastNameState.allowedActions, [
    "set_field",
    "clear_field",
    "none",
  ]);
  assert.equal(JSON.stringify(lastNameState).includes("hunter2"), false);
});

test("sanitizeOnboardingState rejects non-objects", () => {
  assert.equal(sanitizeOnboardingState(null), null);
  assert.equal(sanitizeOnboardingState("stage"), null);
});

test("normalizeOnboardingActions drops unknown and disallowed types", () => {
  const actions = normalizeOnboardingActions(
    [
      { type: "set_field", field: "firstName", value: " Abdulkadir " },
      { type: "delete_account" },
      { type: "resend_otp" },
      "nonsense",
    ],
    lastNameState,
  );
  assert.deepEqual(actions, [
    { type: "set_field", field: "firstName", value: "Abdulkadir" },
  ]);
});

test("normalizeOnboardingActions caps the batch at four", () => {
  const many = Array.from({ length: 9 }, () => ({ type: "none" }));
  assert.equal(normalizeOnboardingActions(many, lastNameState).length, 4);
});

test("normalizeOnboardingActions tolerates a missing array", () => {
  assert.deepEqual(normalizeOnboardingActions(undefined, lastNameState), []);
});

test("legacyExtractToActions converts old extract fields on account stages", () => {
  assert.deepEqual(
    legacyExtractToActions({ firstName: "Ada", lastName: "Okafor" }, lastNameState),
    [
      { type: "set_field", field: "firstName", value: "Ada" },
      { type: "set_field", field: "lastName", value: "Okafor" },
    ],
  );
  const otpState = sanitizeOnboardingState({ stage: "awaitOtp" });
  assert.deepEqual(legacyExtractToActions({ firstName: "Ada" }, otpState), []);
});
