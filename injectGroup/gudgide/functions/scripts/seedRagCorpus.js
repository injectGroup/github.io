/**
 * Seed timestamped ragCorpus + sample verifiedRules with ISO Document Control fields.
 * Usage: node scripts/seedRagCorpus.js
 * Requires GOOGLE_APPLICATION_CREDENTIALS or `gcloud auth application-default login`
 * and project gudgide.
 */
const { initializeApp, applicationDefault } = require("firebase-admin/app");
const { getFirestore, FieldValue, Timestamp } = require("firebase-admin/firestore");
const {
  buildControlMetadata,
  contentHash,
  inferIsoTier,
} = require("../lib/documentControl");

initializeApp({
  credential: applicationDefault(),
  projectId: process.env.GCLOUD_PROJECT || "gudgide",
});
const db = getFirestore();

const now = Timestamp.now();

const DOCS = [
  {
    id: "govuk-visas-browse",
    title: "UK visas and immigration",
    url: "https://www.gov.uk/browse/visas-immigration",
    tags: ["visa"],
    summary:
      "Official GOV.UK browse for UK visas and immigration routes, applications, and guidance.",
    sourceAuthority: "gov.uk",
    isoTier: 1,
  },
  {
    id: "govuk-sponsors-workers",
    title: "Register of licensed sponsors (workers)",
    url: "https://www.gov.uk/government/publications/register-of-licensed-sponsors-workers",
    tags: ["sponsor", "visa"],
    summary: "Official register of organisations licensed to sponsor workers.",
    sourceAuthority: "gov.uk",
    isoTier: 1,
  },
  {
    id: "govuk-sponsors-students",
    title: "Register of student sponsors",
    url: "https://www.gov.uk/government/publications/register-of-licensed-sponsors-students",
    tags: ["sponsor", "visa"],
    summary: "Official register of licensed student sponsors.",
    sourceAuthority: "gov.uk",
    isoTier: 1,
  },
  {
    id: "govuk-skilled-worker",
    title: "Skilled Worker visa",
    url: "https://www.gov.uk/skilled-worker-visa",
    tags: ["visa", "sponsor"],
    summary: "GOV.UK guidance for the Skilled Worker visa route.",
    sourceAuthority: "gov.uk",
    isoTier: 1,
  },
  {
    id: "govuk-student-visa",
    title: "Student visa",
    url: "https://www.gov.uk/student-visa",
    tags: ["visa", "sponsor"],
    summary: "GOV.UK guidance for the Student visa route.",
    sourceAuthority: "gov.uk",
    isoTier: 1,
  },
  {
    id: "nhs-gp-register",
    title: "NHS: how to register with a GP",
    url: "https://www.nhs.uk/nhs-services/gps/how-to-register-with-a-gp-surgery/",
    tags: ["nhs"],
    summary: "How to register with a GP surgery in England.",
    sourceAuthority: "nhs.uk",
    isoTier: 3,
  },
  {
    id: "moneyhelper-credit",
    title: "Check your credit report (MoneyHelper)",
    url: "https://www.moneyhelper.org.uk/en/everyday-money/credit/how-to-check-your-credit-report",
    tags: ["credit"],
    summary: "UK guidance on checking credit reports.",
    sourceAuthority: "gov.uk",
    isoTier: 3,
  },
  {
    id: "govuk-biometrics",
    title: "Get your fingerprints and photo taken (biometric residence)",
    url: "https://www.gov.uk/biometric-residence-permits",
    tags: ["visa"],
    summary: "Official information about biometric residence permits and enrolment.",
    sourceAuthority: "gov.uk",
    isoTier: 1,
  },
  {
    id: "evergreen-cv-tips",
    title: "CV basics for UK applications",
    url: "https://www.gov.uk/national-careers-service",
    tags: ["evergreen", "career"],
    summary:
      "Evergreen tips: keep CVs to two pages, lead with outcomes, match keywords to the role advert.",
    sourceAuthority: "gov.uk",
    isoTier: 3,
  },
];

const RULES = [
  {
    id: "uk-skilled-worker-overview",
    country: "UK",
    topic: "visa",
    ruleKey: "skilled_worker_route",
    value: "See GOV.UK Skilled Worker visa for current eligibility and fees",
    summary: "Skilled Worker visa — official route facts on GOV.UK",
    sourceUrl: "https://www.gov.uk/skilled-worker-visa",
    sourceDomain: "gov.uk",
    isoTier: 1,
  },
  {
    id: "uk-student-pof-28-day",
    country: "UK",
    topic: "student_visa",
    ruleKey: "proof_of_funds_28_day",
    value: "Funds usually need to be held for 28 consecutive days before applying",
    summary: "Deposit Proof of Funds (28-day holding rule) before student visa apply",
    sourceUrl: "https://www.gov.uk/student-visa/money",
    sourceDomain: "gov.uk",
    isoTier: 1,
    leadTimeDays: 56,
    anchor: "arrival",
    critical: true,
    appliesToPathways: ["students"],
  },
  {
    id: "uk-ielts-before-cas",
    country: "UK",
    topic: "student_visa",
    ruleKey: "english_test_booking",
    value: "Book English language test with time for results before CAS / visa",
    summary: "Latest practical date to book IELTS / English test",
    sourceUrl: "https://www.gov.uk/student-visa",
    sourceDomain: "gov.uk",
    isoTier: 1,
    leadTimeDays: 90,
    anchor: "arrival",
    critical: true,
    appliesToPathways: ["students"],
  },
  {
    id: "uk-visa-submit-buffer",
    country: "UK",
    topic: "visa",
    ruleKey: "visa_submit_latest",
    value: "Allow processing time before intended travel / course start",
    summary: "Latest date to submit visa application before target arrival",
    sourceUrl: "https://www.gov.uk/student-visa",
    sourceDomain: "gov.uk",
    isoTier: 1,
    leadTimeDays: 42,
    anchor: "arrival",
    critical: true,
  },
  // Path A logistics ranges — not personalised advice; booking sites decide actual slots.
  {
    id: "ng-uk-tb-test-booking-range",
    country: "NG",
    topic: "tb_test",
    ruleKey: "tb_clinic_booking_lead_range",
    value:
      "UK visa TB tests for applicants in Nigeria must use an approved clinic; appointment availability varies — often days to several weeks. Book early and check the official clinic list; do not treat a personal one-month window as guaranteed.",
    summary: "Nigeria TB test booking — availability varies; use approved clinic list",
    sourceUrl: "https://www.gov.uk/tb-test-visa",
    sourceDomain: "gov.uk",
    isoTier: 1,
    leadTimeDays: 28,
    anchor: "arrival",
    critical: true,
  },
  {
    id: "ng-uk-vac-biometrics-booking-range",
    country: "NG",
    topic: "biometrics",
    ruleKey: "vac_biometrics_booking_lead_range",
    value:
      "UK visa biometric appointments in Nigeria (VAC) are availability-dependent; slots can open in days or be scarce for weeks. Book via the official VFS/UKVI booking channel for Nigeria; never invent exact wait times.",
    summary: "Nigeria VAC biometrics — slot availability varies; use official booking",
    sourceUrl: "https://www.gov.uk/find-a-visa-application-centre",
    sourceDomain: "gov.uk",
    isoTier: 1,
    leadTimeDays: 21,
    anchor: "arrival",
    critical: true,
  },
  {
    id: "uk-student-visa-decision-buffer",
    country: "UK",
    topic: "student_visa",
    ruleKey: "student_visa_decision_buffer",
    value:
      "After biometrics, published student visa decision times vary by location and season. Build contingency before course start; check current GOV.UK processing times — do not invent a fixed number of weeks.",
    summary: "Student visa decision buffer — check current GOV.UK processing times",
    sourceUrl: "https://www.gov.uk/guidance/visa-processing-times-applications-outside-the-uk",
    sourceDomain: "gov.uk",
    isoTier: 1,
    leadTimeDays: 42,
    anchor: "arrival",
    critical: true,
    appliesToPathways: ["students"],
  },
];

async function main() {
  const batch = db.batch();
  for (const doc of DOCS) {
    const control = buildControlMetadata(doc, {
      documentId: doc.id,
      ownerId: "system:corpus-seed",
      approvedBy: "system",
      lastVerifiedAt: now.toDate(),
      contentHash: contentHash(doc.summary),
      status: "active",
    });
    const ref = db.collection("ragCorpus").doc(doc.id);
    batch.set(
      ref,
      {
        title: doc.title,
        url: doc.url,
        tags: doc.tags,
        summary: doc.summary,
        sourceAuthority: doc.sourceAuthority,
        fetchedAt: now,
        updatedAt: FieldValue.serverTimestamp(),
        ...control,
        isoTier: doc.isoTier || inferIsoTier(doc),
      },
      { merge: true }
    );
  }
  for (const rule of RULES) {
    const control = buildControlMetadata(rule, {
      documentId: rule.id,
      ownerId: "system:corpus-seed",
      approvedBy: "system",
      lastVerifiedAt: now.toDate(),
      contentHash: contentHash(`${rule.ruleKey}|${rule.value}`),
      status: "active",
    });
    const ref = db.collection("verifiedRules").doc(rule.id);
    batch.set(
      ref,
      {
        country: rule.country,
        topic: rule.topic,
        ruleKey: rule.ruleKey,
        value: rule.value,
        summary: rule.summary,
        sourceUrl: rule.sourceUrl,
        sourceDomain: rule.sourceDomain,
        fetchedAt: now,
        updatedAt: FieldValue.serverTimestamp(),
        ...control,
        isoTier: rule.isoTier || 1,
        ...(rule.leadTimeDays != null
          ? {
              leadTimeDays: rule.leadTimeDays,
              anchor: rule.anchor || "arrival",
              critical: rule.critical === true,
              appliesToPathways: rule.appliesToPathways || [],
            }
          : {}),
      },
      { merge: true }
    );
  }
  await batch.commit();
  console.log(
    `Seeded ${DOCS.length} ragCorpus + ${RULES.length} verifiedRules with ISO control fields.`
  );
}

main().catch((e) => {
  console.error(e);
  process.exit(1);
});
