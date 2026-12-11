/**
 * Weekly batch enrichment of thin journeyInsights (causal "because" summaries).
 * Why: real-time extractJourneyInsight stays heuristic-first; batch Vertex improves
 * a sampled subset without raising per-submit cost.
 */
const { FieldValue } = require("firebase-admin/firestore");

/**
 * @param {FirebaseFirestore.Firestore} db
 * @param {{ limit?: number, dryRun?: boolean }} opts
 */
async function runWeeklyJourneyEnrichment(db, opts = {}) {
  const limit = Math.min(Number(opts.limit) || 25, 40);
  const snap = await db
    .collection("journeyInsights")
    .orderBy("createdAt", "desc")
    .limit(120)
    .get();

  const candidates = [];
  for (const doc of snap.docs) {
    const d = doc.data() || {};
    if (d.enrichedAt) continue;
    const summary = String(d.summary || "");
    const weak =
      d.source === "heuristic" &&
      (!d.bank || !d.processingDays || summary.length < 80);
    if (weak) candidates.push({ id: doc.id, data: d });
    if (candidates.length >= limit) break;
  }

  if (!candidates.length) {
    return { ok: true, enriched: 0, skipped: snap.size, reason: "no_candidates" };
  }

  if (opts.dryRun) {
    return { ok: true, enriched: 0, candidates: candidates.length, dryRun: true };
  }

  let enriched = 0;
  let model;
  try {
    const { GoogleGenAI } = require("@google/genai");
    const project = process.env.GCLOUD_PROJECT || process.env.GCP_PROJECT;
    const location = process.env.VERTEX_LOCATION || "global";
    model = process.env.VERTEX_MODEL || "gemini-3.8-flash";
    const ai = new GoogleGenAI({ vertexai: true, project, location });

    for (const c of candidates) {
      const text = String(c.data.summary || "").slice(0, 1200);
      if (text.length < 24) continue;
      try {
        const prompt =
          "Enrich this anonymised migration timeline note as JSON only: " +
          '{"summary":string,"causalNote":string|null,"bank":string|null,' +
          '"processingDays":number|null,"processingUnit":string|null}. ' +
          "Remove names, emails, phones, passport numbers. Prefer causalNote " +
          'when the text implies "because…". Text:\n' +
          text;
        const resp = await ai.models.generateContent({
          model,
          contents: prompt,
          config: {
            temperature: 0.1,
            maxOutputTokens: 256,
            responseMimeType: "application/json",
          },
        });
        const raw = String(resp?.text || "").trim();
        const parsed = JSON.parse(raw.replace(/^```json\s*|\s*```$/g, ""));
        const summary = String(parsed.summary || c.data.summary || "").slice(0, 280);
        const causal = parsed.causalNote
          ? String(parsed.causalNote).slice(0, 280)
          : null;
        await db.collection("journeyInsights").doc(c.id).set(
          {
            summary,
            causalNote: causal,
            bank: parsed.bank || c.data.bank || null,
            processingDays:
              parsed.processingDays ?? c.data.processingDays ?? null,
            processingUnit:
              parsed.processingUnit || c.data.processingUnit || null,
            source: "vertex_batch",
            enrichedAt: FieldValue.serverTimestamp(),
          },
          { merge: true }
        );
        const wisdomText = [
          causal,
          summary,
          parsed.bank ? `Bank/provider: ${parsed.bank}` : null,
          parsed.processingDays != null
            ? `Timeline: ${parsed.processingDays} ${parsed.processingUnit || "days"}`
            : null,
        ]
          .filter(Boolean)
          .join(". ")
          .slice(0, 500);
        if (wisdomText.length > 40) {
          await db.collection("communityWisdom").add({
            text: wisdomText,
            tags: ["journey", "enriched", c.data.stageId, c.data.corridor].filter(
              Boolean
            ),
            journeyInsightId: c.id,
            status: "active",
            createdAt: FieldValue.serverTimestamp(),
          });
        }
        enriched += 1;
      } catch (err) {
        console.warn(
          "journey_enrich_one_failed",
          c.id,
          err?.message || String(err)
        );
      }
    }
  } catch (err) {
    return {
      ok: false,
      enriched,
      error: err?.message || String(err),
    };
  }

  return { ok: true, enriched, candidates: candidates.length, model };
}

module.exports = {
  runWeeklyJourneyEnrichment,
};
