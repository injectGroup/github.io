/**
 * Seed timestamped ragCorpus docs (GOV.UK / NHS / credit).
 * Usage: node scripts/seedRagCorpus.js
 * Requires GOOGLE_APPLICATION_CREDENTIALS or `gcloud auth application-default login`
 * and project gudgide.
 */
const { initializeApp, applicationDefault } = require("firebase-admin/app");
const { getFirestore, FieldValue, Timestamp } = require("firebase-admin/firestore");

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
  },
  {
    id: "govuk-sponsors-workers",
    title: "Register of licensed sponsors (workers)",
    url: "https://www.gov.uk/government/publications/register-of-licensed-sponsors-workers",
    tags: ["sponsor", "visa"],
    summary: "Official register of organisations licensed to sponsor workers.",
    sourceAuthority: "gov.uk",
  },
  {
    id: "govuk-sponsors-students",
    title: "Register of student sponsors",
    url: "https://www.gov.uk/government/publications/register-of-licensed-sponsors-students",
    tags: ["sponsor", "visa"],
    summary: "Official register of licensed student sponsors.",
    sourceAuthority: "gov.uk",
  },
  {
    id: "govuk-skilled-worker",
    title: "Skilled Worker visa",
    url: "https://www.gov.uk/skilled-worker-visa",
    tags: ["visa", "sponsor"],
    summary: "GOV.UK guidance for the Skilled Worker visa route.",
    sourceAuthority: "gov.uk",
  },
  {
    id: "govuk-student-visa",
    title: "Student visa",
    url: "https://www.gov.uk/student-visa",
    tags: ["visa", "sponsor"],
    summary: "GOV.UK guidance for the Student visa route.",
    sourceAuthority: "gov.uk",
  },
  {
    id: "nhs-gp-register",
    title: "NHS: how to register with a GP",
    url: "https://www.nhs.uk/nhs-services/gps/how-to-register-with-a-gp-surgery/",
    tags: ["nhs"],
    summary: "How to register with a GP surgery in England.",
    sourceAuthority: "nhs.uk",
  },
  {
    id: "moneyhelper-credit",
    title: "Check your credit report (MoneyHelper)",
    url: "https://www.moneyhelper.org.uk/en/everyday-money/credit/how-to-check-your-credit-report",
    tags: ["credit"],
    summary: "UK guidance on checking credit reports.",
    sourceAuthority: "gov.uk",
  },
  {
    id: "govuk-biometrics",
    title: "Get your fingerprints and photo taken (biometric residence)",
    url: "https://www.gov.uk/biometric-residence-permits",
    tags: ["visa"],
    summary: "Official information about biometric residence permits and enrolment.",
    sourceAuthority: "gov.uk",
  },
];

async function main() {
  const batch = db.batch();
  for (const doc of DOCS) {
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
      },
      { merge: true }
    );
  }
  await batch.commit();
  console.log(`Seeded ${DOCS.length} ragCorpus docs (fetchedAt=now).`);
}

main().catch((e) => {
  console.error(e);
  process.exit(1);
});
