const test = require("node:test");
const assert = require("node:assert/strict");
const {
  partnerSlug,
  normalizeUrl,
  normalizeHost,
  normalizePartnerInput,
  mergePartnerEdit,
} = require("../lib/partners");

const valid = {
  name: "  Gateway Immigration  ",
  category: "immigration_adviser",
  relationship: "partner",
};

test("partnerSlug makes a safe, bounded id", () => {
  assert.equal(partnerSlug("Acme Law!"), "acme-law");
  assert.equal(partnerSlug("  --Gateway & Co.--  "), "gateway-co");
  assert.equal(partnerSlug("x".repeat(80)).length, 40);
  assert.equal(partnerSlug("???"), "");
});

test("normalizeUrl accepts only credential-free http(s) addresses", () => {
  assert.equal(normalizeUrl("https://example.org/a"), "https://example.org/a");
  assert.equal(normalizeUrl("javascript:alert(1)"), null);
  assert.equal(normalizeUrl("https://user:pw@example.org"), null);
  assert.equal(normalizeUrl("not a url"), null);
  assert.equal(normalizeUrl(""), null);
});

test("normalizeHost accepts bare hostnames and rejects IPs, ports and paths", () => {
  assert.equal(normalizeHost("API.Partner.example"), "api.partner.example");
  assert.equal(normalizeHost("127.0.0.1"), null);
  assert.equal(normalizeHost("169.254.169.254"), null);
  assert.equal(normalizeHost("partner.example:8080"), null);
  assert.equal(normalizeHost("partner.example/path"), null);
  assert.equal(normalizeHost("localhost"), null);
});

test("create requires a name, category and relationship and defaults corridor", () => {
  const ok = normalizePartnerInput(valid, { create: true });
  assert.equal(ok.ok, true);
  assert.equal(ok.value.name, "Gateway Immigration");
  assert.equal(ok.value.corridor, "BOTH");

  const bad = normalizePartnerInput({}, { create: true });
  assert.equal(bad.ok, false);
  assert.equal(bad.errors.length, 3);
});

test("an edit returns only the fields it was given", () => {
  const result = normalizePartnerInput({ nextAction: "Call Monday" });
  assert.deepEqual(result.value, { nextAction: "Call Monday" });
});

test("server-owned fields are never accepted from the client", () => {
  const result = normalizePartnerInput({
    ...valid,
    status: "active",
    dataVerified: true,
    compliance: { verifiedAt: "2026-01-01", verifiedBy: "me", regulator: "OISC" },
    integration: { apiStatus: "live", lastCheckAt: "2026-01-01", mode: "api" },
  });
  assert.equal("status" in result.value, false);
  assert.equal("dataVerified" in result.value, false);
  assert.deepEqual(result.value.compliance, { regulator: "OISC" });
  assert.deepEqual(result.value.integration, { mode: "api" });
});

test("contacts are trimmed and bad emails are reported", () => {
  const good = normalizePartnerInput({
    contacts: [{ name: " Ada ", email: " ADA@Example.org " }, { name: "", email: "" }],
  });
  assert.deepEqual(good.value.contacts, [
    { name: "Ada", role: "", email: "ada@example.org", phone: "" },
  ]);
  const bad = normalizePartnerInput({ contacts: [{ name: "Bo", email: "nope" }] });
  assert.equal(bad.ok, false);
});

test("links must be http(s) and get a default label and kind", () => {
  const result = normalizePartnerInput({
    links: [{ url: "https://partner.example/docs" }],
  });
  assert.deepEqual(result.value.links, [
    { label: "partner.example", url: "https://partner.example/docs", kind: "other" },
  ]);
  assert.equal(normalizePartnerInput({ links: [{ url: "ftp://x.example" }] }).ok, false);
});

test("API hosts must be real hostnames and are de-duplicated", () => {
  const ok = normalizePartnerInput({
    integration: { apiHosts: ["API.partner.example", "api.partner.example"] },
  });
  assert.deepEqual(ok.value.integration.apiHosts, ["api.partner.example"]);
  const bad = normalizePartnerInput({ integration: { apiHosts: ["10.0.0.1"] } });
  assert.equal(bad.ok, false);
});

test("secretRef must look like a Secret Manager name, never a secret value", () => {
  assert.equal(
    normalizePartnerInput({ integration: { secretRef: "partner-acme-webhook" } }).ok,
    true
  );
  assert.equal(
    normalizePartnerInput({ integration: { secretRef: "sk live key with spaces!" } }).ok,
    false
  );
});

test("secretRef outside the partner- namespace is refused so other secrets cannot be sent out", () => {
  assert.equal(normalizePartnerInput({ integration: { secretRef: "MAIL_PASS" } }).ok, false);
  assert.equal(normalizePartnerInput({ integration: { secretRef: "" } }).ok, true);
});

test("healthUrl must be https", () => {
  const ok = normalizePartnerInput({ integration: { healthUrl: "https://api.partner.example/health" } });
  assert.equal(ok.value.integration.healthUrl, "https://api.partner.example/health");
  assert.equal(normalizePartnerInput({ integration: { healthUrl: "http://api.partner.example/" } }).ok, false);
  assert.equal(normalizePartnerInput({ integration: { healthUrl: "ftp://x.example" } }).ok, false);
  assert.equal(normalizePartnerInput({ integration: { healthUrl: "" } }).ok, true);
});

test("unknown enum values are rejected", () => {
  assert.equal(normalizePartnerInput({ category: "banana" }).ok, false);
  assert.equal(normalizePartnerInput({ agreement: { type: "handshake" } }).ok, false);
});

test("dates are normalised and bad dates reported", () => {
  const ok = normalizePartnerInput({ agreement: { signedAt: "2026-11-01" } });
  assert.equal(ok.value.agreement.signedAt, "2026-11-01T00:00:00.000Z");
  assert.equal(normalizePartnerInput({ nextActionAt: "someday" }).ok, false);
});

test("mergePartnerEdit keeps server-owned nested fields", () => {
  const existing = {
    name: "Acme",
    integration: { mode: "none", apiStatus: "live", lastCheckAt: "2026-11-01T00:00:00.000Z" },
    compliance: { verifiedAt: "2026-11-02T00:00:00.000Z", regulator: "OISC" },
  };
  const merged = mergePartnerEdit(existing, {
    integration: { mode: "api" },
    compliance: { regulatorNumber: "F1" },
  });
  assert.equal(merged.integration.mode, "api");
  assert.equal(merged.integration.apiStatus, "live");
  assert.equal(merged.compliance.verifiedAt, "2026-11-02T00:00:00.000Z");
  assert.equal(merged.compliance.regulatorNumber, "F1");
  assert.equal(merged.name, "Acme");
});
