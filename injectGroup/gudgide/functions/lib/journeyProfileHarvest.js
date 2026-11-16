/**
 * Carry Journey companion answers across tasks.
 * Why: members often volunteer credential facts during an earlier step; those
 * live in companionHistory and must not be re-asked when relocationProfile is empty.
 */

/**
 * @param {FirebaseFirestore.Firestore} db
 * @param {string} uid
 * @param {string|undefined} currentTaskId
 * @returns {Promise<string>}
 */
async function loadPriorJourneyAnswersDigest(db, uid, currentTaskId) {
  if (!uid) return "";
  const snap = await db.collection("journeys").doc(uid).collection("tasks").get();
  const lines = [];
  for (const doc of snap.docs) {
    if (currentTaskId && doc.id === currentTaskId) continue;
    const hist = Array.isArray(doc.data()?.companionHistory)
      ? doc.data().companionHistory
      : [];
    for (const turn of hist.slice(-16)) {
      const role = String(turn?.role || "").trim() || "user";
      const text = String(turn?.text || "").trim();
      if (!text) continue;
      // Why: skip free local greeting chrome.
      if (
        role === "model" &&
        /^Ready when you are/i.test(text)
      ) {
        continue;
      }
      lines.push(`[${doc.id}] ${role}: ${text.slice(0, 320)}`);
    }
  }
  return lines.slice(-48).join("\n");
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
    /\b(BSc|BA|MSc|MA|PhD|HND|OND|Bachelor(?:'s)?|Master(?:'s)?)\b[^.\n]{0,80}/i
  );
  if (degree) setIfEmpty("highestQualification", degree[0].trim());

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
