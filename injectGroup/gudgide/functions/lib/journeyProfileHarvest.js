/**
 * Carry Journey companion answers across tasks.
 * Why: members often volunteer credential facts during an earlier step; those
 * live in companionHistory and must not be re-asked when relocationProfile is empty.
 */

const { journeyActContractFor } = require("./journeyActContracts");

/**
 * @param {FirebaseFirestore.Firestore} db
 * @param {string} uid
 * @param {string|undefined} currentTaskId
 * @returns {Promise<{ digest: string, verifiedActTaskIds: string[] }>}
 */
async function loadPriorJourneyAnswersDigest(db, uid, currentTaskId) {
  if (!uid) {
    return { digest: "", verifiedActTaskIds: [] };
  }
  const snap = await db.collection("journeys").doc(uid).collection("tasks").get();
  const lines = [];
  const verifiedActTaskIds = [];
  for (const doc of snap.docs) {
    const data = doc.data() || {};
    const status = String(data.status || "")
      .trim()
      .toLowerCase();
    if (status === "verified" && journeyActContractFor(doc.id)) {
      verifiedActTaskIds.push(doc.id);
    }
    if (currentTaskId && doc.id === currentTaskId) continue;
    const submission = String(data.submissionText || "").trim();
    if (submission) {
      lines.push(`[${doc.id}] user: ${submission.slice(0, 320)}`);
    }
    const hist = Array.isArray(data.companionHistory) ? data.companionHistory : [];
    for (const turn of hist.slice(-16)) {
      const role = String(turn?.role || "").trim() || "user";
      const text = String(turn?.text || "").trim();
      if (!text) continue;
      // Why: skip free local greeting chrome.
      if (
        role === "model" &&
        (/^Ready when you are/i.test(text) || /^Welcome to\b/i.test(text))
      ) {
        continue;
      }
      lines.push(`[${doc.id}] ${role}: ${text.slice(0, 320)}`);
    }
  }
  return {
    digest: lines.slice(-48).join("\n"),
    verifiedActTaskIds,
  };
}

/**
 * Best-effort fill for known gap keys from free text (user turns preferred).
 * @param {string} digest
 * @param {Record<string, string>} existing
 * @returns {Record<string, string>}
 */
function heuristicRelocationHints(digest, existing = {}) {
  const out = { ...existing };
  const src = String(digest || "");
  if (!src.trim()) return out;

  const setIfEmpty = (key, value) => {
    const v = String(value || "").trim().slice(0, 500);
    if (!v) return;
    if (out[key] && String(out[key]).trim()) return;
    out[key] = v;
  };

  // User lines only — avoid treating model questions as facts.
  const userBlob = src
    .split("\n")
    .filter((l) => /\]\s*user:/i.test(l))
    .map((l) => l.replace(/^\[.*?\]\s*user:\s*/i, ""))
    .join("\n");

  const job =
    userBlob.match(
      /\b(?:UI\s*\/?\s*UX|UX|UI)\s*designer\b/i
    ) ||
    userBlob.match(
      /\b(?:software engineer|nurse|doctor|teacher|data analyst|product designer)\b/i
    );
  if (job) setIfEmpty("targetJob", job[0]);
  if (job) setIfEmpty("jobTitle", job[0]);

  const years = userBlob.match(
    /\b(?:more than|over|>)?\s*(\d+)\+?\s*years?\s+(?:of\s+)?(?:experience|exp)\b/i
  ) || userBlob.match(/\b(\d+)\+?\s*years?\b/i);
  if (years) setIfEmpty("yearsExperience", `${years[1]}+`);

  const degree = userBlob.match(
    /\b(BSc|BA|MSc|MA|PhD|HND|OND|Bachelor(?:'s)?|Master(?:'s)?|top[\s-]?up)\b[^.\n]{0,80}/i
  );
  if (degree) {
    setIfEmpty("highestQualification", degree[0].trim());
    if (/top[\s-]?up/i.test(degree[0])) setIfEmpty("course", "top-up");
  }

  const uniNamed = userBlob.match(
    /\b(?:Middlesex|Imperial|UCL|King(?:'s|s)|Manchester|Birmingham|Edinburgh|Glasgow|Leeds|Sheffield|Nottingham|Warwick|Bath|Bristol|Liverpool|Southampton|York|Leicester|Coventry|Brunel|City|Queen Mary|LSE|SOAS|Goldsmiths|Kingston|Greenwich|Westminster|Roehampton|Hertfordshire|Bedfordshire|De Montfort|Northumbria|Teesside|Ulster|Cardiff|Swansea|Aberdeen|Dundee|Stirling|Strathclyde)\b(?:\s+University|\s+Uni)?/i
  );
  if (uniNamed) {
    let uni = uniNamed[0].trim().replace(/\s+/g, " ");
    if (!/university|uni\b|college|school/i.test(uni)) uni = `${uni} University`;
    setIfEmpty("institution", uni);
  }

  const uniOf = userBlob.match(
    /\bUniversity\s+of\s+([A-Z][A-Za-z]+(?:\s+[A-Z][A-Za-z]+){0,2})\b/
  );
  if (uniOf) setIfEmpty("institution", `University of ${uniOf[1].trim()}`);

  const uniSuffix = userBlob.match(
    /\b([A-Z][A-Za-z]+(?:\s+[A-Z][A-Za-z]+){0,2})\s+University\b/
  );
  if (uniSuffix) setIfEmpty("institution", `${uniSuffix[1].trim()} University`);

  const topUpAt = userBlob.match(
    /\b(?:top[\s-]?up|topup)\b[^.\n]{0,60}?\b(?:at|with|in)\s+([A-Z][A-Za-z]+(?:\s+[A-Z][A-Za-z]+){0,3})/i
  );
  if (topUpAt) {
    let uni = topUpAt[1].trim();
    if (!/university|uni\b|college|school/i.test(uni)) uni = `${uni} University`;
    setIfEmpty("institution", uni);
    setIfEmpty("course", "top-up");
  }

  const salary = userBlob.match(
    /(?:£|GBP)\s*([0-9]{2,3}(?:,[0-9]{3})?(?:k)?)\s*(?:-|to|–)\s*(?:£|GBP)?\s*([0-9]{2,3}(?:,[0-9]{3})?(?:k)?)/i
  );
  if (salary) {
    setIfEmpty("salaryAmount", `${salary[1]}-${salary[2]}`);
    setIfEmpty("salaryCurrency", "GBP");
  }

  const portfolio = userBlob.match(
    /\bhttps?:\/\/\S+|\bwww\.[a-z0-9.-]+\.[a-z]{2,}\S*/i
  );
  if (portfolio) {
    setIfEmpty(
      "otherNote",
      `Portfolio: ${portfolio[0]}${out.otherNote ? ` · ${out.otherNote}` : ""}`
    );
  }

  const timelineTight = userBlob.match(
    /\b(?:(?:only\s+)?(?:one|1)\s+month|(?:\d+)\s+weeks?|visa\s+interview|TB\s+test|biometric(?:s)?|as soon as possible|ASAP|immediate(?:ly)?)\b/i
  );
  if (timelineTight) {
    const start = Math.max(0, timelineTight.index - 40);
    const end = Math.min(
      userBlob.length,
      timelineTight.index + timelineTight[0].length + 60
    );
    setIfEmpty(
      "timelineNote",
      userBlob.slice(start, end).replace(/\s+/g, " ").trim()
    );
  }

  const timeline =
    userBlob.match(/\b(?:deadline|until|valid(?:ity)?)\s+(?:is\s+)?([A-Za-z]+ \d{4}|\d{1,2}\/\d{4})/i) ||
    userBlob.match(/\b(as soon as possible|ASAP|immediate(?:ly)?)\b/i);
  if (timeline) setIfEmpty("timelineNote", timeline[0]);

  return out;
}

module.exports = {
  loadPriorJourneyAnswersDigest,
  heuristicRelocationHints,
};
