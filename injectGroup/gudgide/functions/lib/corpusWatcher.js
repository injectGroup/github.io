/**
 * Tier 1 / near-TTL corpus watcher.
 * Why: ISO Document Control requires daily re-verify of regulatory sources;
 * material Tier 1 changes must not silently overwrite — open HITL instead.
 *
 * Design: docs/design/iso-document-control.md
 */
const {
  contentHash,
  inferIsoTier,
  nextReviewDate,
  archiveKnowledgeVersion,
  priceJumpRequiresHitl,
  buildCorpusChangeReviewCopy,
  ISO_TIERS,
} = require("./documentControl");
const { createAdminNotification } = require("./adminNotifications");

/** Admin Alerts for corpus HITL when writeEscalation is not wired. */
async function notifyCorpusHitl(db, { type, title, body, sourceId, documentId }) {
  try {
    await createAdminNotification(db, {
      type,
      title,
      body,
      deepLink: "admin.knowledge.reviews",
      sourceId,
      // Why: client marks this alert read when staff open the same page in Reviews.
      documentId,
    });
  } catch (err) {
    console.warn("admin_notif_corpus_hitl_failed", err?.message || String(err));
  }
}

/**
 * Narrow a page to its main content before text extraction.
 * Why: staff approve this text and it then grounds chat answers, so cookie
 * banners and site navigation (GOV.UK puts both before `<main>`) must not be
 * in it. Limitation: regex cannot match nested non-semantic banners; pages
 * without `<main>` fall back to dropping nav/header/footer/aside blocks.
 */
function mainContentHtml(html) {
  const source = String(html || "");
  const main = source.match(/<main\b[^>]*>([\s\S]*?)<\/main>/i);
  if (main && main[1].trim()) return main[1];
  return source
    .replace(/<(nav|header|footer|aside)\b[\s\S]*?<\/\1>/gi, " ")
    .replace(/<form\b[\s\S]*?<\/form>/gi, " ");
}

/**
 * Minimal text extract from HTML for hash compare (no full browser).
 */
function stripHtml(html) {
  return mainContentHtml(html)
    .replace(/<script[\s\S]*?<\/script>/gi, " ")
    .replace(/<style[\s\S]*?<\/style>/gi, " ")
    .replace(/<!--[\s\S]*?-->/g, " ")
    .replace(/<[^>]+>/g, " ")
    .replace(/&nbsp;/gi, " ")
    .replace(/&#39;|&apos;/gi, "'")
    .replace(/&quot;/gi, '"')
    .replace(/&amp;/gi, "&")
    .replace(/\s+/g, " ")
    .trim()
    .slice(0, 12000);
}

async function fetchSourceText(url, timeoutMs = 12000) {
  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), timeoutMs);
  try {
    const res = await fetch(url, {
      signal: controller.signal,
      headers: {
        "User-Agent": "gudgide-corpus-watcher/1.0 (+https://gudgide.app)",
        Accept: "text/html,application/xhtml+xml,text/plain",
      },
      redirect: "follow",
    });
    if (!res.ok) {
      return { ok: false, error: `http_${res.status}`, text: "" };
    }
    const raw = await res.text();
    return { ok: true, text: stripHtml(raw), error: null };
  } catch (e) {
    return { ok: false, error: String(e?.message || e).slice(0, 200), text: "" };
  } finally {
    clearTimeout(timer);
  }
}

/**
 * @param {FirebaseFirestore.Firestore} db
 * @param {{ writeEscalation?: Function, mailPass?: string, limit?: number }} opts
 */
async function runCorpusWatcher(db, opts = {}) {
  const limit = Math.min(Number(opts.limit) || 40, 80);
  const results = {
    scanned: 0,
    bumped: 0,
    pendingReview: 0,
    errors: 0,
    skipped: 0,
  };

  const snap = await db.collection("ragCorpus").limit(limit).get();
  const now = new Date();

  for (const doc of snap.docs) {
    results.scanned += 1;
    const data = { id: doc.id, ...doc.data() };
    const url = String(data.url || data.sourceUrl || "").trim();
    if (!url || !/^https?:\/\//i.test(url)) {
      results.skipped += 1;
      continue;
    }

    const isoTier = inferIsoTier(data);
    const fetched = await fetchSourceText(url);
    if (!fetched.ok) {
      results.errors += 1;
      console.warn("corpus_watcher_fetch_failed", doc.id, fetched.error);
      continue;
    }

    const newHash = contentHash(fetched.text || data.summary || "");
    const oldHash = String(data.contentHash || "");
    const materialChange = oldHash && newHash && oldHash !== newHash;

    if (!materialChange) {
      // Cheap bump — content unchanged.
      await doc.ref.set(
        {
          lastVerifiedAt: now,
          // Why: without this the review date stayed at its seed value and
          // Admin showed every verified source as overdue.
          nextReviewDate: nextReviewDate(isoTier, now),
          contentHash: newHash || oldHash,
          updatedAt: now,
        },
        { merge: true }
      );
      results.bumped += 1;
      continue;
    }

    if (isoTier === 1 || ISO_TIERS[1].hitlOnChange) {
      // Why: the same unapproved change was already raised on an earlier run;
      // do not archive a version and open another escalation every day. This
      // also heals documents the old watcher left on status pending_review.
      const alreadyRaised =
        (data.reviewState === "pending" || data.status === "pending_review") &&
        data.pendingContentHash === newHash;
      if (alreadyRaised) {
        if (data.status === "pending_review") {
          await doc.ref.set(
            { status: "active", reviewState: "pending", updatedAt: now },
            { merge: true }
          );
        }
        results.skipped += 1;
        continue;
      }
      // Why: Tier 1 overwrite requires Compliance Officer approval.
      const review = buildCorpusChangeReviewCopy({
        title: data.title || doc.id,
        url,
        documentId: doc.id,
        oldText: data.summary || "",
        newText: fetched.text || "",
      });
      await archiveKnowledgeVersion(db, {
        collection: "ragCorpus",
        documentId: doc.id,
        prior: data,
        reason: "tier1_material_change_pending",
        changedBy: "system:watcher",
      });
      // Why: status stays "active" so chat keeps grounding on the last approved
      // text (only active documents ground answers); the open review is
      // tracked in reviewState. A conflict still quarantines elsewhere.
      await doc.ref.set(
        {
          status: data.status === "quarantined" ? "quarantined" : "active",
          reviewState: "pending",
          pendingContentHash: newHash,
          pendingFetchedAt: now,
          pendingSummary: String(fetched.text || "").slice(0, 4000),
          pendingChangeSummary: review.changeSummary,
          pendingPlainEnglish: review.plainEnglish,
          updatedAt: now,
        },
        { merge: true }
      );
      const escalationExtra = {
        documentId: doc.id,
        collection: "ragCorpus",
        title: review.title,
        sourceUrl: url,
        plainEnglish: review.plainEnglish,
        changeSummary: review.changeSummary,
        whatYouCanDo: review.whatYouCanDo,
      };
      if (typeof opts.writeEscalation === "function") {
        await opts.writeEscalation(
          null,
          "corpus_change_tier1",
          review.snippet,
          opts.mailPass,
          escalationExtra
        );
      } else {
        const escRef = await db.collection("escalations").add({
          userId: null,
          reason: "corpus_change_tier1",
          transcriptSnippet: review.snippet.slice(0, 1500),
          ...escalationExtra,
          status: "open",
          createdAt: now,
        });
        // Why: scheduled path uses writeEscalation (which notifies); tests/fallback must too.
        await notifyCorpusHitl(db, {
          type: "knowledge_review",
          title: "Knowledge change needs review",
          body: `${review.title || doc.id} · Tier 1 material change`,
          sourceId: `esc_${escRef.id}`,
          documentId: doc.id,
        });
      }
      results.pendingReview += 1;
      continue;
    }

    if (isoTier === 2) {
      const jump = priceJumpRequiresHitl(
        data.numericValue,
        data.pendingNumericValue,
        ISO_TIERS[2].priceJumpHitlPct
      );
      if (jump) {
        await doc.ref.set(
          {
            status: "pending_review",
            pendingContentHash: newHash,
            updatedAt: now,
          },
          { merge: true }
        );
        const escRef = await db.collection("escalations").add({
          userId: null,
          reason: "partner_price_jump",
          snippet: `Tier 2 price jump >15%: ${doc.id}`,
          documentId: doc.id,
          status: "open",
          createdAt: now,
        });
        await notifyCorpusHitl(db, {
          type: "partner_price_jump",
          title: "Corpus price jump needs review",
          body: `Tier 2 price jump >15%: ${doc.id}`,
          sourceId: `esc_${escRef.id}`,
          documentId: doc.id,
        });
        results.pendingReview += 1;
        continue;
      }
    }

    // Tier 2/3 non-HITL: archive prior then apply new hash + bump version.
    await archiveKnowledgeVersion(db, {
      collection: "ragCorpus",
      documentId: doc.id,
      prior: data,
      reason: "watcher_overwrite",
      changedBy: "system:watcher",
    });
    await doc.ref.set(
      {
        contentHash: newHash,
        lastVerifiedAt: now,
        nextReviewDate: nextReviewDate(isoTier, now),
        versionNumber: Math.max(1, Number(data.versionNumber || 1)) + 1,
        approvedBy: "system:watcher",
        status: "active",
        updatedAt: now,
      },
      { merge: true }
    );
    results.bumped += 1;
  }

  return results;
}

module.exports = {
  runCorpusWatcher,
  fetchSourceText,
  stripHtml,
  mainContentHtml,
};
