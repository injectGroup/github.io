/**
 * Seed directoryListings for UK hubs + NG mirror.
 * Usage: node scripts/seedDirectory.js
 */
const { initializeApp, applicationDefault } = require("firebase-admin/app");
const { getFirestore, FieldValue, Timestamp } = require("firebase-admin/firestore");

initializeApp({
  credential: applicationDefault(),
  projectId: process.env.GCLOUD_PROJECT || "gudgide",
});
const db = getFirestore();

const verifiedAt = Timestamp.now();

const LISTINGS = [
  // London WC1
  {
    id: "uk-wc1-rccg",
    name: "RCCG parish (Bloomsbury area)",
    category: "Religious",
    area: "London WC1",
    hub: "WC1",
    corridor: "UK",
    blurb: "Sunday services and community welcome for Nigerian diaspora.",
  },
  {
    id: "uk-wc1-grocers",
    name: "African grocery (King's Cross fringe)",
    category: "Shops",
    area: "London WC1",
    hub: "WC1",
    corridor: "UK",
    blurb: "Staples, spices, and home comforts from West Africa.",
  },
  // London EC1
  {
    id: "uk-ec1-mosque",
    name: "Community mosque (Clerkenwell)",
    category: "Religious",
    area: "London EC1",
    hub: "EC1",
    corridor: "UK",
    blurb: "Open prayer times and local integration programmes.",
  },
  {
    id: "uk-ec1-legal-clinic",
    name: "Legal clinic (info sessions)",
    category: "Support",
    area: "London EC1",
    hub: "EC1",
    corridor: "UK",
    blurb: "General information sessions — not personalised legal advice.",
  },
  // Birmingham B1
  {
    id: "uk-b1-mfm",
    name: "MFM fellowship",
    category: "Religious",
    area: "Birmingham B1",
    hub: "B1",
    corridor: "UK",
    blurb: "Prayer meetings and settlement support circles.",
  },
  {
    id: "uk-b1-barber",
    name: "Afro barber & salon",
    category: "Services",
    area: "Birmingham B1",
    hub: "B1",
    corridor: "UK",
    blurb: "Afro hair specialists serving the diaspora community.",
  },
  // Manchester M1
  {
    id: "uk-m1-grocery",
    name: "African grocery",
    category: "Shops",
    area: "Manchester M1",
    hub: "M1",
    corridor: "UK",
    blurb: "Staples, spices, and home comforts from West Africa.",
  },
  {
    id: "uk-m1-community-group",
    name: "Nigerian community association",
    category: "Support",
    area: "Manchester M1",
    hub: "M1",
    corridor: "UK",
    blurb: "Settlement meet-ups, housing tips, and peer support.",
  },
  // Edinburgh EH1
  {
    id: "uk-eh1-mosque",
    name: "Community mosque",
    category: "Religious",
    area: "Edinburgh EH1",
    hub: "EH1",
    corridor: "UK",
    blurb: "Open prayer times and local integration programmes.",
  },
  {
    id: "uk-eh1-church",
    name: "Pentecostal fellowship",
    category: "Religious",
    area: "Edinburgh EH1",
    hub: "EH1",
    corridor: "UK",
    blurb: "Sunday worship and newcomer welcome for African students.",
  },
  // Cardiff CF10
  {
    id: "uk-cf10-salon",
    name: "Barber & salon",
    category: "Services",
    area: "Cardiff CF10",
    hub: "CF10",
    corridor: "UK",
    blurb: "Afro hair specialists serving the diaspora community.",
  },
  {
    id: "uk-cf10-grocery",
    name: "African grocery",
    category: "Shops",
    area: "Cardiff CF10",
    hub: "CF10",
    corridor: "UK",
    blurb: "West African staples near the city centre.",
  },
  // Nigeria mirror
  {
    id: "ng-lagos-visa-hub",
    name: "UK visa info hub",
    category: "Support",
    area: "Lagos",
    hub: "LOS",
    corridor: "NG",
    blurb: "Pre-departure briefings with GOV.UK fact sheets.",
  },
  {
    id: "ng-abuja-agency",
    name: "Travel agency partner desk",
    category: "Travel",
    area: "Abuja",
    hub: "ABV",
    corridor: "NG",
    blurb: "Flight and document pack coordination (Agency booking later).",
  },
  {
    id: "ng-ph-docs",
    name: "Document prep centre",
    category: "Services",
    area: "Port Harcourt",
    hub: "PHC",
    corridor: "NG",
    blurb: "Passport photos, certifications, and checklist support.",
  },
];

async function main() {
  const batch = db.batch();
  for (const row of LISTINGS) {
    const ref = db.collection("directoryListings").doc(row.id);
    batch.set(
      ref,
      {
        name: row.name,
        category: row.category,
        area: row.area,
        hub: row.hub,
        corridor: row.corridor,
        blurb: row.blurb,
        verifiedAt,
        updatedAt: FieldValue.serverTimestamp(),
      },
      { merge: true }
    );
  }
  await batch.commit();
  console.log(`Seeded ${LISTINGS.length} directoryListings.`);
}

main().catch((e) => {
  console.error(e);
  process.exit(1);
});
