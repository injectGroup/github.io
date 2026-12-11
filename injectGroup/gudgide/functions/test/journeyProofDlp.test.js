const { describe, it } = require("node:test");
const assert = require("node:assert/strict");
const {
  scrubJourneySubmissionText,
  evaluateVaultUploadMeta,
  looksLikeAirlineBookingRef,
  resolveProofTier,
  classifyRevisionSeverity,
} = require("../lib/journeyProofDlp");

describe("journeyProofDlp", () => {
  it("scrubs passport-like tokens", () => {
    const { clean, hits } = scrubJourneySubmissionText(
      "My passport is AB1234567 and I booked TB."
    );
    assert.ok(clean.includes("[redacted_id]"));
    assert.ok(hits.includes("id"));
  });

  it("blocks executable uploads", () => {
    const bad = evaluateVaultUploadMeta({
      contentType: "application/x-msdownload",
      fileName: "payload.exe",
      byteLength: 100,
    });
    assert.equal(bad.ok, false);
    assert.equal(bad.reason, "blocked_type");
  });

  it("allows pdf and resolves tier2", () => {
    const ok = evaluateVaultUploadMeta({
      contentType: "application/pdf",
      fileName: "scan.pdf",
      byteLength: 2048,
    });
    assert.equal(ok.ok, true);
    assert.equal(looksLikeAirlineBookingRef("ABCDE1"), true);
    assert.equal(
      resolveProofTier({
        kind: "submitText",
        externalConfirmationRef: "ABCDE1",
        tier2Enabled: true,
      }),
      "tier2"
    );
    assert.equal(resolveProofTier({ kind: "learn" }), "tier0");
  });

  it("classifies revision severity", () => {
    assert.equal(classifyRevisionSeverity({ freeze: true }), "corrective");
    assert.equal(classifyRevisionSeverity({ reason: "thin" }), "cosmetic");
    assert.equal(classifyRevisionSeverity({ verified: false }), "substantive");
    assert.equal(classifyRevisionSeverity({ verified: true }), null);
  });
});
