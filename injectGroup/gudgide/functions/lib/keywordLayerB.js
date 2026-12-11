/**
 * Keyword Layer B — batch emerging-theme discovery (not real-time).
 * Why: fixed Layer A taxonomy cannot discover new phrases; weekly job surfaces
 * high-frequency unclustered themes into emergingSignals for Admin + agent.
 *
 * MVP approach (Google-only, no Genkit): sample recent keywordHits / BQ chat
 * texts that did not match Layer A strongly; group by normalised token bigrams;
 * write themes with uniqueApprox ≥ 5 for staff review (build still needs 20).
 */
const { FieldValue } = require("firebase-admin/firestore");

function tokens(text) {
  return String(text || "")
    .toLowerCase()
    .replace(/[^a-z0-9\s]/g, " ")
    .split(/\s+/)
    .filter((w) => w.length >= 4 && w.length <= 24);
}

function bigrams(words) {
  const out = [];
  for (let i = 0; i < words.length - 1; i++) {
    out.push(`${words[i]}_${words[i + 1]}`);
  }
  return out;
}

/**
 * @param {FirebaseFirestore.Firestore} db
 * @param {{ limit?: number }} opts
 */
async function runKeywordLayerBJob(db, opts = {}) {
  const limit = Math.min(Number(opts.limit) || 400, 800);
  const hitsSnap = await db
    .collection("keywordHits")
    .orderBy("createdAt", "desc")
    .limit(limit)
    .get()
    .catch(() => null);

  // Fallback: sample recent moderation-free chat is expensive; use hits only.
  const phraseUsers = new Map(); // phrase -> Set(userId)
  const phraseQuotes = new Map();

  if (hitsSnap && !hitsSnap.empty) {
    for (const doc of hitsSnap.docs) {
      const d = doc.data() || {};
      const uid = String(d.userId || "");
      const quote = String(d.snippet || d.text || "").slice(0, 160);
      const words = tokens(quote);
      for (const bg of bigrams(words)) {
        if (!phraseUsers.has(bg)) phraseUsers.set(bg, new Set());
        if (uid) phraseUsers.get(bg).add(uid);
        if (quote) {
          const q = phraseQuotes.get(bg) || [];
          if (q.length < 3 && !q.includes(quote)) q.push(quote);
          phraseQuotes.set(bg, q);
        }
      }
    }
  }

  // Also scan recent open/closed flags snippets for novel phrases.
  const flagsSnap = await db.collection("moderationFlags").limit(100).get();
  for (const doc of flagsSnap.docs) {
    const d = doc.data() || {};
    const uid = String(d.userId || "");
    const quote = String(d.text || "").slice(0, 160);
    for (const bg of bigrams(tokens(quote))) {
      if (!phraseUsers.has(bg)) phraseUsers.set(bg, new Set());
      if (uid) phraseUsers.get(bg).add(uid);
      const q = phraseQuotes.get(bg) || [];
      if (quote && q.length < 3 && !q.includes(quote)) q.push(quote);
      phraseQuotes.set(bg, q);
    }
  }

  const ranked = [...phraseUsers.entries()]
    .map(([theme, users]) => ({
      theme: theme.replace(/_/g, " "),
      themeKey: theme,
      uniqueApprox: users.size,
      sampleQuotes: phraseQuotes.get(theme) || [],
    }))
    .filter((r) => r.uniqueApprox >= 5)
    .sort((a, b) => b.uniqueApprox - a.uniqueApprox)
    .slice(0, 40);

  let written = 0;
  for (const row of ranked) {
    const id = `b_${row.themeKey}`.slice(0, 120);
    await db.collection("emergingSignals").doc(id).set(
      {
        theme: row.theme,
        uniqueApprox: row.uniqueApprox,
        sampleQuotes: row.sampleQuotes,
        status: "emerging",
        layer: "b",
        updatedAt: FieldValue.serverTimestamp(),
        createdAt: FieldValue.serverTimestamp(),
      },
      { merge: true }
    );
    written += 1;
  }

  return {
    ok: true,
    scannedHits: hitsSnap ? hitsSnap.size : 0,
    themesWritten: written,
  };
}

module.exports = {
  runKeywordLayerBJob,
  tokens,
  bigrams,
};
