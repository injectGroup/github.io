const assert = require("node:assert/strict");
const test = require("node:test");
const {
  interestDocId,
  isDestinationLaunched,
  normalizeCountry,
  DEFAULT_LAUNCHED,
} = require("../lib/destinationLaunch");
const { buildCountryLaunchEmail } = require("../lib/brandedEmail");

test("normalizeCountry uppercases ISO", () => {
  assert.equal(normalizeCountry(" gb "), "GB");
});

test("isDestinationLaunched only matches listed ISO", () => {
  assert.equal(isDestinationLaunched(DEFAULT_LAUNCHED, "GB"), true);
  assert.equal(isDestinationLaunched(DEFAULT_LAUNCHED, "gb"), true);
  assert.equal(isDestinationLaunched(DEFAULT_LAUNCHED, "NG"), true);
  assert.equal(isDestinationLaunched(DEFAULT_LAUNCHED, "ng"), true);
  assert.equal(isDestinationLaunched(DEFAULT_LAUNCHED, "CA"), false);
  assert.ok(DEFAULT_LAUNCHED.includes("GB"));
  assert.ok(DEFAULT_LAUNCHED.includes("NG"));
});

test("interestDocId is stable for email+country", () => {
  const a = interestDocId("Ada@Example.com", "ca");
  const b = interestDocId("ada@example.com", "CA");
  assert.equal(a, b);
  assert.match(a, /^di_[a-f0-9]{32}$/);
});

test("buildCountryLaunchEmail includes destination and CTA", () => {
  const mail = buildCountryLaunchEmail({
    email: "wait@example.com",
    destinationCountry: "CA",
    waitlist: true,
  });
  assert.match(mail.subject, /CA/);
  assert.match(mail.text, /wait@example.com/);
  assert.match(mail.text, /launched/i);
  assert.ok(mail.html.includes("CA"));
});
