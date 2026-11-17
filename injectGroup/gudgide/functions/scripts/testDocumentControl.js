/**
 * Smoke tests for ISO Document Control helpers (no Firebase required).
 * Usage: node scripts/testDocumentControl.js
 */
const assert = require("assert");
const {
  inferIsoTier,
  buildControlMetadata,
  isGroundable,
  formatIsoControlBlock,
  priceJumpRequiresHitl,
  contentHash,
  nextReviewDate,
  applyApproval,
  buildCorpusChangeReviewCopy,
} = require("../lib/documentControl");

assert.strictEqual(inferIsoTier({ tags: ["visa"] }), 1);
assert.strictEqual(inferIsoTier({ partnerId: "p1", tags: ["partner"] }), 2);
assert.strictEqual(inferIsoTier({ tags: ["evergreen"], title: "CV tips" }), 3);

const meta = buildControlMetadata(
  {
    id: "govuk-skilled-worker",
    title: "Skilled Worker visa",
    summary: "GOV.UK guidance",
    url: "https://www.gov.uk/skilled-worker-visa",
    tags: ["visa"],
    sourceAuthority: "gov.uk",
  },
  { documentId: "govuk-skilled-worker" }
);
assert.strictEqual(meta.isoTier, 1);
assert.strictEqual(meta.volatilityTtlDays, 7);
assert.ok(meta.contentHash);
assert.ok(meta.nextReviewDate);

assert.strictEqual(
  isGroundable({ status: "active", approvedBy: "system" }),
  true
);
assert.strictEqual(
  isGroundable({ status: "pending_review", approvedBy: "system" }),
  false
);
assert.strictEqual(
  isGroundable({ status: "quarantined", approvedBy: "system" }),
  false
);

const block = formatIsoControlBlock([
  {
    isoTier: 1,
    title: "Skilled Worker",
    lastVerifiedAt: "2026-11-14",
    url: "https://www.gov.uk/skilled-worker-visa",
    documentId: "govuk-skilled-worker",
    versionNumber: 2,
  },
]);
assert.ok(block.includes("ISO DOCUMENT CONTROL"));
assert.ok(block.includes("Skilled Worker"));

assert.strictEqual(priceJumpRequiresHitl(100, 120, 15), true);
assert.strictEqual(priceJumpRequiresHitl(100, 110, 15), false);
assert.ok(contentHash("a") !== contentHash("b"));
assert.ok(nextReviewDate(1) instanceof Date);

const approved = applyApproval(
  {
    id: "x",
    documentId: "x",
    isoTier: 1,
    versionNumber: 1,
    summary: "old",
    status: "pending_review",
  },
  "staff-1"
);
assert.strictEqual(approved.status, "active");
assert.strictEqual(approved.approvedBy, "staff-1");
assert.strictEqual(approved.versionNumber, 2);

const review = buildCorpusChangeReviewCopy({
  title: "Get your fingerprints and photo taken (biometric residence)",
  documentId: "govuk-biometrics",
  url: "https://www.gov.uk/biometric-residence-permits",
  oldText: "Old BRP guidance.",
  newText: "New BRP guidance with updated appointment wording for applicants.",
});
assert.ok(review.plainEnglish.includes("has changed"));
assert.ok(review.changeSummary.includes("Preview of the new page text"));
assert.ok(review.snippet.includes("Approve"));
assert.ok(review.snippet.includes("Leave for now"));

console.log("documentControl tests OK");
