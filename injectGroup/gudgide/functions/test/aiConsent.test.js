const test = require("node:test");
const assert = require("node:assert/strict");
const {
  AI_CONSENT_VERSION,
  AI_CONSENT_REQUIRED,
  decideAiConsent,
} = require("../lib/aiConsent");

const granted = { granted: true, version: AI_CONSENT_VERSION };

test("onboarding is allowed only with the current attested version", () => {
  assert.equal(
    decideAiConsent({ surface: "onboarding", attestedVersion: AI_CONSENT_VERSION, storedConsent: null }).allowed,
    true,
  );
  assert.equal(
    decideAiConsent({ surface: "onboarding", attestedVersion: undefined, storedConsent: null }).allowed,
    false,
  );
  assert.equal(
    decideAiConsent({ surface: "onboarding", attestedVersion: "2020-01-01", storedConsent: null }).allowed,
    false,
  );
});

test("signed-in surfaces need a stored grant for the current version", () => {
  for (const surface of ["community", "journey", "workspace"]) {
    assert.equal(
      decideAiConsent({ surface, attestedVersion: AI_CONSENT_VERSION, storedConsent: granted }).allowed,
      true,
      surface,
    );
  }
});

test("a client attestation alone does not allow a signed-in call", () => {
  assert.equal(
    decideAiConsent({ surface: "community", attestedVersion: AI_CONSENT_VERSION, storedConsent: null }).allowed,
    false,
  );
});

test("a stored refusal blocks the call", () => {
  assert.equal(
    decideAiConsent({
      surface: "community",
      attestedVersion: AI_CONSENT_VERSION,
      storedConsent: { granted: false, version: AI_CONSENT_VERSION },
    }).allowed,
    false,
  );
});

test("an older consent version does not carry over", () => {
  assert.equal(
    decideAiConsent({
      surface: "journey",
      attestedVersion: AI_CONSENT_VERSION,
      storedConsent: { granted: true, version: "2020-01-01" },
    }).allowed,
    false,
  );
});

test("malformed stored consent is refused", () => {
  for (const storedConsent of ["yes", 1, true, { granted: "true", version: AI_CONSENT_VERSION }]) {
    assert.equal(
      decideAiConsent({ surface: "workspace", attestedVersion: AI_CONSENT_VERSION, storedConsent }).allowed,
      false,
      JSON.stringify(storedConsent),
    );
  }
});

test("refusal error code matches the client constant", () => {
  assert.equal(AI_CONSENT_REQUIRED, "ai_consent_required");
});
