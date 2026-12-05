const test = require("node:test");
const assert = require("node:assert/strict");
const {
  isImmigrationSensitiveJourneyTask,
  evaluateJourneyTaskAudit,
} = require("../lib/journeyTaskAudit");

const CREDIT_DRAFT =
  "Repayment: Automated Direct Debit configured for full statement payoff " +
  "each monthly cycle to guarantee on-time payment reporting and avoid " +
  "revolving interest. Target Credit Utilisation: Maintained strictly " +
  "under 25-30% of total card credit";

test("Stage 5 credit / career / tax tasks are not immigration-sensitive", () => {
  assert.equal(
    isImmigrationSensitiveJourneyTask({
      taskId: "s5-credit",
      title: "Credit score engine checklist",
    }),
    false
  );
  assert.equal(
    isImmigrationSensitiveJourneyTask({
      taskId: "s5-tax-code",
      title: "Workplace rights and tax code",
    }),
    false
  );
  assert.equal(
    isImmigrationSensitiveJourneyTask({
      taskId: "s5-cv",
      title: "Local CV and LinkedIn localisation",
    }),
    false
  );
  assert.equal(
    isImmigrationSensitiveJourneyTask({
      taskId: "s4-bank",
      title: "Open a UK bank account",
    }),
    false
  );
});

test("Stage 1–3 visa / TB / VAC tasks stay immigration-sensitive", () => {
  assert.equal(
    isImmigrationSensitiveJourneyTask({
      taskId: "s3-ng-visa-appointment",
      title: "Prepare for your visa biometrics appointment",
    }),
    true
  );
  assert.equal(
    isImmigrationSensitiveJourneyTask({
      taskId: "s3-tb-test",
      title: "Book your TB test",
    }),
    true
  );
});

test("credit drafts with everyday guarantee wording verify — never freeze", () => {
  const result = evaluateJourneyTaskAudit({
    taskId: "s5-credit",
    title: "Credit score engine checklist",
    kind: "submitText",
    submissionText: CREDIT_DRAFT,
  });
  assert.equal(result.verified, true);
  assert.equal(result.freeze, false);
  assert.equal(result.reason, "ok");
});

test("tax / CV completion prose verifies even if Path A would flag elsewhere", () => {
  const tax = evaluateJourneyTaskAudit({
    taskId: "s5-tax-code",
    title: "Workplace rights and tax code",
    kind: "submitText",
    submissionText:
      "Tax code 1257L on my first payslip; hours match the offer letter.",
  });
  assert.equal(tax.verified, true);
  assert.equal(tax.freeze, false);

  const cv = evaluateJourneyTaskAudit({
    taskId: "s5-cv",
    title: "Local CV and LinkedIn localisation",
    kind: "submitFile",
    submissionText: "Updated UK-format CV uploaded.",
    attachedFileUrl: "https://example.com/cv.pdf",
  });
  assert.equal(cv.verified, true);
  assert.equal(cv.freeze, false);
});

test("visa-stage personalised ask freezes with actionable resubmit copy", () => {
  const result = evaluateJourneyTaskAudit({
    taskId: "s3-visa-decision",
    title: "Visa decision and next steps",
    kind: "submitText",
    submissionText: "Will I get approved for skilled worker?",
    advisorsEnabled: false,
  });
  assert.equal(result.verified, false);
  assert.equal(result.freeze, true);
  assert.equal(result.reason, "personalised_advice");
  assert.match(result.feedback, /Submit for a check again/i);
  assert.match(result.feedback, /Rewrite as what you did/i);
  assert.doesNotMatch(result.feedback, /Automation is paused/i);
});

test("thin answers still need revision without freeze", () => {
  const result = evaluateJourneyTaskAudit({
    taskId: "s5-credit",
    title: "Credit score engine checklist",
    kind: "submitText",
    submissionText: "Done",
  });
  assert.equal(result.verified, false);
  assert.equal(result.freeze, false);
  assert.equal(result.reason, "thin");
});
