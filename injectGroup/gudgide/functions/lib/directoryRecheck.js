/**
 * Scheduled re-check of directoryListings sourceUrl pages.
 * Why: visible "Checked [date]" badges need living data for App Store 4.2 utility.
 * On content-hash change → pending_review; stable → bump verifiedAt.
 */
const crypto = require("crypto");
const { FieldValue, Timestamp } = require("firebase-admin/firestore");

const ALLOWED_HOSTS = new Set([
  "www.gov.uk",
  "gov.uk",
  "www.nhs.uk",
  "nhs.uk",
  "www.modernslaveryhelpline.org",
  "modernslaveryhelpline.org",
  "www.nationaldahelpline.org.uk",
  "nationaldahelpline.org.uk",
  "www.nigeriahc.org.uk",
  "nigeriahc.org.uk",
]);

function hostAllowed(url) {
  try {
    const host = new URL(String(url)).hostname.toLowerCase();
    return ALLOWED_HOSTS.has(host);
  } catch (_) {
    return false;
  }
}

function contentHash(body) {
  return crypto.createHash("sha256").update(String(body || "")).digest("hex");
}

async function fetchSource(url) {
  const res = await fetch(url, {
    method: "GET",
    redirect: "follow",
    headers: {
      "User-Agent": "gudgide-directory-recheck/1.0 (+https://gudgide.com)",
      Accept: "text/html,application/xhtml+xml",
    },
  });
  if (!res.ok) throw new Error(`http_${res.status}`);
  const text = await res.text();
  // Why: truncate so we hash a stable-ish slice without storing full pages.
  return text.slice(0, 200_000);
}

/**
 * @param {FirebaseFirestore.Firestore} db
 * @param {{ now?: Date, fetchImpl?: typeof fetchSource }} [opts]
 */
async function recheckDirectoryListings(db, opts = {}) {
  const now = opts.now || new Date();
  const fetchImpl = opts.fetchImpl || fetchSource;
  const snap = await db
    .collection("directoryListings")
    .where("sourceUrl", "!=", "")
    .limit(80)
    .get()
    .catch(async () => db.collection("directoryListings").limit(80).get());

  let checked = 0;
  let pending = 0;
  let skipped = 0;

  for (const doc of snap.docs) {
    const data = doc.data() || {};
    const url = String(data.sourceUrl || "").trim();
    if (!url || !hostAllowed(url)) {
      skipped += 1;
      continue;
    }
    try {
      const body = await fetchImpl(url);
      const hash = contentHash(body);
      const prev = String(data.sourceContentHash || "");
      const write = {
        lastSourceCheckAt: Timestamp.fromDate(now),
        updatedAt: FieldValue.serverTimestamp(),
      };
      if (prev && prev !== hash) {
        write.verificationStatus = "pending_review";
        write.sourceContentHash = hash;
        pending += 1;
      } else {
        write.verificationStatus = data.verificationStatus === "pending_review"
          ? "pending_review"
          : "verified";
        write.verifiedAt = Timestamp.fromDate(now);
        write.sourceContentHash = hash;
        checked += 1;
      }
      await doc.ref.set(write, { merge: true });
    } catch (err) {
      console.warn(
        "directory_recheck_failed",
        doc.id,
        err?.message || String(err),
      );
      skipped += 1;
    }
  }

  return { checked, pending, skipped, total: snap.size };
}

module.exports = {
  recheckDirectoryListings,
  hostAllowed,
  contentHash,
  ALLOWED_HOSTS,
};
