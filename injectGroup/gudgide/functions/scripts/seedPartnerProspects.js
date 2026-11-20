/**
 * Load the researched UK–Nigeria ecosystem organisations into the partner CRM
 * as unverified prospects.
 *
 * Why: the admin Partners panel starts empty. These are the organisations from
 * the November 2026 research list. None is a gudgide partner yet, so every one
 * is created as a `prospect` with `dataVerified: false`; competitors and policy
 * context are stored for reference and can never be activated. Staff verify
 * each record against an official source before it can go live.
 *
 * Only facts from the research list are stored: no websites, emails or people
 * were added beyond what it contained (website addresses come from domains the
 * list named). This script does NOT load the 15 placeholder directory listings.
 *
 * Usage (dry run, writes nothing):  node scripts/seedPartnerProspects.js
 *       (write):                    node scripts/seedPartnerProspects.js --apply
 * Safe to re-run: organisations that already exist are skipped, never changed.
 * Requires application-default credentials for project gudgide.
 */
const { upsertPartner, addPartnerNote, PartnerError } = require("../lib/partnerCrm");
const { partnerSlug } = require("../lib/partners");

const SEED_ACTOR = Object.freeze({ uid: "seed:partner-prospects", isSuperAdmin: false });
const SEED_NOTE =
  "Added from the November 2026 ecosystem research list. Details are unverified: check them against an official source before relying on them.";

const PROSPECTS = Object.freeze([
  {
    name: "Immigration Advice Service (IAS)",
    category: "immigration_adviser",
    relationship: "partner",
    corridor: "NG",
    description:
      "Operates in Nigeria. Handles Skilled Worker, Student, Global Talent and family visas, sponsor licence applications, appeals and fast-track services.",
    contacts: [{ name: "Nigeria office", phone: "+234 201 330 6361" }],
  },
  {
    name: "Gateway Immigration Services",
    category: "immigration_adviser",
    relationship: "partner",
    corridor: "NG",
    description:
      "Also known as UK Visa Gateway. Lagos office at 13 Ezekiel Street, Ikeja. Specialises in spouse and partner visas, self-sponsorship, Skilled Worker, Student and visit visas, refusal assistance, and sponsor licence applications for UK employers recruiting from Nigeria.",
    nextAction: "Verify details and regulator registration, then send a partnership request",
  },
  {
    name: "RVS Solicitors",
    category: "legal",
    relationship: "partner",
    corridor: "UK",
    description:
      "UK solicitors with experience of Nigerian applicants, including complex partner visa financial requirements and visit visa refusals.",
  },
  {
    name: "Mojatu Legal Centre",
    category: "legal",
    relationship: "partner",
    corridor: "BOTH",
    description:
      "UK-based legal centre led by a solicitor of England and Wales and a Barrister of the Supreme Court of Nigeria. Relevant for cross-border legal questions.",
  },
  {
    name: "Modern Slavery Helpline (Unseen UK)",
    category: "migrant_support",
    relationship: "listed_resource",
    corridor: "UK",
    description: "Free, confidential, 24-hour helpline. A safety-net resource rather than an immigration adviser.",
    contacts: [{ name: "Helpline", phone: "08000 121 700" }],
  },
  {
    name: "Migrant Help",
    category: "migrant_support",
    relationship: "listed_resource",
    corridor: "UK",
    description: "Support for migrants in the UK. A safety-net resource rather than an immigration adviser.",
    contacts: [{ name: "Helpline", phone: "0808 8010 503" }],
    links: [{ label: "Website", url: "https://migranthelpuk.org", kind: "website" }],
  },
  {
    name: "Kalayaan",
    category: "migrant_support",
    relationship: "listed_resource",
    corridor: "UK",
    description: "Specialist in migrant worker cases, with strong experience of African workers.",
  },
  {
    name: "Awo-Idemili Community UK",
    category: "community_hub",
    relationship: "partner",
    corridor: "UK",
    description:
      "Launched the Awo-Idemili Immigration Educational Forum UK, giving Nigerians accurate information on UK immigration procedures.",
  },
  {
    name: "OIS Services",
    category: "other",
    relationship: "partner",
    corridor: "BOTH",
    description:
      "Visa and passport application advice and support, in partnership with the Nigeria High Commission worldwide. Relevant for document preparation and application support.",
    nextAction: "Verify the High Commission link, then send a partnership request",
  },
  {
    name: "UK–Nigeria Migration Partnership MoU",
    category: "government",
    relationship: "context",
    corridor: "BOTH",
    description:
      "Government-to-government framework signed March 2026 for safe, orderly and regulated migration. Covers organised immigration crime, border security and a statement of intent on expanding business visas. Policy context only; not a partner.",
  },
  {
    name: "Trusted Sponsor Corridor pilot",
    category: "government",
    relationship: "context",
    corridor: "BOTH",
    description:
      "Legal pathways initiative for skilled workers and students mentioned in UK–Nigeria migration dialogue. Policy context only; not a partner.",
  },
  {
    name: "ImmigrationBrief",
    category: "tech",
    relationship: "competitor",
    corridor: "BOTH",
    description:
      "Founded by a Nigerian migrant. Experience-based guidance for Global South users on UK Skilled Worker and Schengen routes. Tracked as a competitor or possible collaborator.",
  },
  {
    name: "Veesa",
    category: "tech",
    relationship: "competitor",
    corridor: "BOTH",
    description:
      "Connects users with verified UK immigration lawyers, education partners and specialists, a model similar to what gudgide could build. Tracked as a competitor or possible collaborator.",
  },
  {
    name: "CGM Partners",
    category: "tech",
    relationship: "competitor",
    corridor: "BOTH",
    description:
      "Immigration app focused on corporate global mobility and sponsorship licences. Tracked as a competitor or possible collaborator.",
  },
]);

/**
 * Create the prospects that do not exist yet.
 * @param {import("firebase-admin/firestore").Firestore} db
 * @param {{ apply: boolean, log?: (line: string) => void }} opts
 * @returns {Promise<{ created: string[], skipped: string[], failed: string[] }>}
 */
async function seedProspects(db, { apply, log = () => {} }) {
  const result = { created: [], skipped: [], failed: [] };
  for (const prospect of PROSPECTS) {
    const id = partnerSlug(prospect.name);
    const existing = await db.collection("partners").doc(id).get();
    if (existing.exists) {
      result.skipped.push(id);
      log(`skip (already exists): ${id}`);
      continue;
    }
    if (!apply) {
      result.created.push(id);
      log(`would create: ${id} (${prospect.relationship}, ${prospect.category})`);
      continue;
    }
    try {
      const out = await upsertPartner(db, SEED_ACTOR, { fields: prospect });
      await addPartnerNote(db, SEED_ACTOR, { partnerId: out.partnerId, text: SEED_NOTE });
      result.created.push(out.partnerId);
      log(`created: ${out.partnerId}`);
    } catch (e) {
      result.failed.push(id);
      log(`FAILED ${id}: ${e instanceof PartnerError ? e.message : e?.message || e}`);
    }
  }
  return result;
}

async function main() {
  const { initializeApp, applicationDefault } = require("firebase-admin/app");
  const { getFirestore } = require("firebase-admin/firestore");
  const apply = process.argv.includes("--apply");
  initializeApp({
    credential: applicationDefault(),
    projectId: process.env.GCLOUD_PROJECT || "gudgide",
  });
  const result = await seedProspects(getFirestore(), { apply, log: console.log });
  console.log(
    `${apply ? "Created" : "Dry run: would create"} ${result.created.length}, skipped ${result.skipped.length}, failed ${result.failed.length} of ${PROSPECTS.length}.`
  );
  if (!apply && result.created.length > 0) console.log("Re-run with --apply to write.");
  if (result.failed.length > 0) process.exitCode = 1;
}

if (require.main === module) {
  main().catch((e) => {
    console.error(e);
    process.exit(1);
  });
}

module.exports = { PROSPECTS, seedProspects };
