const test = require("node:test");
const assert = require("node:assert/strict");
const {
  DELETION_REASONS,
  DETAIL_MAX_LENGTH,
  normalizePhone,
  phoneTail,
  parseDeletionSurvey,
} = require("../lib/deletionSurvey");

test("phone survey uses the number typed in the app", () => {
  const { survey } = parseDeletionSurvey(
    {
      reasonCode: "too_expensive",
      contactPreference: "phone",
      phone: "+44 7700 900-123",
    },
    {}
  );
  assert.equal(survey.contactPreference, "phone");
  assert.equal(survey.phone, "+447700900123");
  assert.equal(survey.reasonLabel, DELETION_REASONS.too_expensive);
});

test("phone survey falls back to the number already on the profile", () => {
  const { survey } = parseDeletionSurvey(
    { reasonCode: "other", contactPreference: "phone" },
    { phone: "", phoneUk: "not a number", phoneNg: "+2348031234567" }
  );
  assert.equal(survey.phone, "+2348031234567");
});

test("phone survey with no usable number is refused so the team can still call", () => {
  const result = parseDeletionSurvey(
    { reasonCode: "other", contactPreference: "phone", phone: "12" },
    { phone: "" }
  );
  assert.deepEqual(result, { error: "phone_required" });
});

test("email preference never needs, nor keeps, a phone number", () => {
  const { survey } = parseDeletionSurvey(
    { reasonCode: "privacy", contactPreference: "email", phone: "+447700900123" },
    { phone: "+447700900123" }
  );
  assert.equal(survey.contactPreference, "email");
  assert.equal(survey.phone, "");
});

test("a client that predates the survey is not blocked and gets email contact", () => {
  const { survey } = parseDeletionSurvey({}, {});
  assert.equal(survey.contactPreference, "email");
  assert.equal(survey.reasonCode, "not_given");
  assert.equal(survey.reasonLabel, "Not given");
});

test("an unknown reason code is recorded as not given, never trusted", () => {
  const { survey } = parseDeletionSurvey(
    { reasonCode: "__proto__", contactPreference: "email" },
    {}
  );
  assert.equal(survey.reasonCode, "not_given");
});

test("free-text detail is trimmed and capped", () => {
  const { survey } = parseDeletionSurvey(
    {
      reasonCode: "other",
      contactPreference: "email",
      reasonDetail: `  ${"x".repeat(DETAIL_MAX_LENGTH + 50)}  `,
    },
    {}
  );
  assert.equal(survey.reasonDetail.length, DETAIL_MAX_LENGTH);
});

test("normalizePhone and phoneTail", () => {
  assert.equal(normalizePhone("(0770) 090-0123"), "07700900123");
  assert.equal(normalizePhone("call me"), "");
  assert.equal(phoneTail("+44 7700 900123"), "123");
  assert.equal(phoneTail(""), "");
});
