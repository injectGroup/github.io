/**
 * Keyword analytics Layer A — phrase match + problemClusters upsert.
 * Keep phrase lists aligned with lib/services/keyword_taxonomy.dart.
 */

const { FieldValue } = require("firebase-admin/firestore");
const { createAdminNotification } = require("./adminNotifications");

const BUILD_SOLUTION_THRESHOLD = 20;
const ROLLING_WINDOW_MS = 30 * 24 * 60 * 60 * 1000;

/** Compact taxonomy mirror (safety + problem + service gaps). */
const SUBCATEGORIES = [
  {
    id: "problem.immigration",
    bucket: "problem",
    label: "Immigration & Legal",
    buildSolutionEligible: true,
    phrases: [
      "visa delay",
      "biometric appointment",
      "brp",
      "residency renewal",
      "sponsorship",
      "deportation",
      "immigration lawyer",
      "appeal",
    ],
  },
  {
    id: "problem.housing",
    bucket: "problem",
    label: "Housing",
    buildSolutionEligible: true,
    phrases: [
      "deposit",
      "right to rent",
      "landlord",
      "council housing",
      "guarantor",
      "flat share",
      "renting",
    ],
  },
  {
    id: "problem.jobs",
    bucket: "problem",
    label: "Jobs & Work",
    buildSolutionEligible: true,
    phrases: [
      "job search",
      "cv",
      "right to work",
      "sponsorship job",
      "underemployed",
      "ni number",
    ],
  },
  {
    id: "problem.banking",
    bucket: "problem",
    label: "Banking & Finance",
    buildSolutionEligible: true,
    phrases: [
      "proof of address",
      "open a bank",
      "credit history",
      "sort code",
      "cannot bank",
    ],
  },
  {
    id: "opportunity.partner_gap",
    bucket: "opportunity",
    label: "Partner service gaps",
    buildSolutionEligible: false,
    phrases: [
      "no lawyer near",
      "need an agent",
      "who can help with",
      "recommend a solicitor",
    ],
  },
  {
    id: "safety.scam_finance",
    bucket: "safety",
    label: "Financial & Remittance Scams",
    immediateAlert: true,
    phrases: [
      "black market rate",
      "send via zelle",
      "cashapp",
      "crypto investment",
      "double your money",
      "urgent loan",
    ],
  },
  {
    id: "safety.scam_immigration",
    bucket: "safety",
    label: "Immigration & Document Fraud",
    immediateAlert: true,
    phrases: [
      "fake documents",
      "buy visa",
      "guaranteed job letter",
      "under the table",
      "agent who knows someone",
    ],
  },
  {
    id: "safety.scam_housing_job",
    bucket: "safety",
    label: "Housing & Job Scams",
    immediateAlert: true,
    phrases: [
      "pay deposit before viewing",
      "western union landlord",
      "data entry work from home",
      "passport scan upfront",
    ],
  },
  {
    id: "health.harassment",
    bucket: "health",
    label: "Harassment & Discrimination",
    immediateAlert: true,
    phrases: ["tribalism", "xenophobia", "go back to"],
  },
  {
    id: "health.spam",
    bucket: "health",
    label: "Spam & Unauthorized Promo",
    immediateAlert: true,
    phrases: [
      "join my whatsapp group",
      "dm me for rates",
      "link in bio",
      "buy my course",
    ],
  },
];

function clusterIdFor(subCategoryId, matchedPhrase) {
  const key = String(matchedPhrase || "")
    .toLowerCase()
    .replace(/[^a-z0-9]+/g, "-")
    .replace(/^-|-$/g, "");
  return `${subCategoryId}:${key}`;
}

function matchText(text) {
  const lower = String(text || "").toLowerCase();
  if (!lower.trim()) return [];
  const hits = [];
  for (const sub of SUBCATEGORIES) {
    for (const phrase of sub.phrases) {
      if (lower.includes(phrase.toLowerCase())) {
        hits.push({
          subCategoryId: sub.id,
          bucket: sub.bucket,
          matchedPhrase: phrase,
          label: sub.label,
          buildSolutionEligible: !!sub.buildSolutionEligible,
          immediateAlert: !!sub.immediateAlert,
        });
        break;
      }
    }
  }
  return hits;
}

function anonymiseQuote(text) {
  return String(text || "")
    .replace(/[A-Z0-9._%+-]+@[A-Z0-9.-]+\.[A-Z]{2,}/gi, "[email]")
    .replace(/\+?\d[\d\s().-]{7,}\d/g, "[phone]")
    .slice(0, 180);
}

/**
 * Persist Layer A hits for one chat message and upsert problem clusters.
 * @returns {{ hits: number, safetyFlags: number, readyAlerts: number }}
 */
async function enrichMessage(db, {
  messageId,
  roomId,
  userId,
  text,
  corridor,
  lifecycleStage,
}) {
  const hits = matchText(text);
  if (!hits.length) {
    return { hits: 0, safetyFlags: 0, readyAlerts: 0 };
  }

  let safetyFlags = 0;
  let readyAlerts = 0;
  const batch = db.batch();
  const now = FieldValue.serverTimestamp();
  const quote = anonymiseQuote(text);
  // Why: collect flag ids so Admin Alerts can deep-link after the batch commits.
  const safetyFlagNotices = [];

  for (const hit of hits) {
    const clusterId = clusterIdFor(hit.subCategoryId, hit.matchedPhrase);
    const hitRef = db.collection("keywordHits").doc();
    batch.set(hitRef, {
      messageId: messageId || null,
      userId: userId || null,
      roomId: roomId || null,
      bucket: hit.bucket,
      subCategory: hit.subCategoryId,
      clusterId,
      layer: "a",
      corridor: corridor || null,
      lifecycleStage: lifecycleStage || null,
      matchedPhrase: hit.matchedPhrase,
      createdAt: now,
    });

    if (hit.immediateAlert && userId) {
      const flagRef = db.collection("moderationFlags").doc();
      batch.set(flagRef, {
        userId,
        roomId: roomId || "community",
        text: String(text || "").slice(0, 500),
        reason: hit.subCategoryId,
        createdAt: now,
        status: "open",
        needsStaffReview: true,
        source: "keyword_layer_a",
      });
      safetyFlags += 1;
      safetyFlagNotices.push({
        flagId: flagRef.id,
        reason: hit.subCategoryId,
        label: hit.label,
        phrase: hit.matchedPhrase,
      });
    }
  }
  await batch.commit();

  for (const notice of safetyFlagNotices) {
    await createAdminNotification(db, {
      type: "moderation_flag",
      title: "Keyword safety flag",
      body: `${notice.label || notice.reason}: ${String(notice.phrase || "").slice(0, 100)}`,
      deepLink: "admin.safety.flags",
      sourceId: `flag_${notice.flagId}`,
    }).catch(() => {});
  }

  // Cluster upserts need reads — do serially after hit writes.
  for (const hit of hits) {
    if (hit.bucket !== "problem" && hit.bucket !== "opportunity") continue;
    const clusterId = clusterIdFor(hit.subCategoryId, hit.matchedPhrase);
    const ref = db.collection("problemClusters").doc(clusterId);
    let justReady = false;
    await db.runTransaction(async (tx) => {
      const snap = await tx.get(ref);
      const data = snap.exists ? snap.data() || {} : {};
      const users = new Set(Array.isArray(data.uniqueUserIds) ? data.uniqueUserIds : []);
      if (userId) users.add(userId);
      const uniqueCount = users.size;
      const quotes = Array.isArray(data.sampleQuotes) ? data.sampleQuotes.slice(0, 4) : [];
      if (quote && !quotes.includes(quote)) quotes.unshift(quote);
      const corridorBreakdown = {
        ...(data.corridorBreakdown && typeof data.corridorBreakdown === "object"
          ? data.corridorBreakdown
          : {}),
      };
      if (corridor) {
        corridorBreakdown[corridor] = (Number(corridorBreakdown[corridor]) || 0) + 1;
      }
      let status = data.status || "monitoring";
      if (
        hit.buildSolutionEligible &&
        uniqueCount >= BUILD_SOLUTION_THRESHOLD &&
        status === "monitoring"
      ) {
        status = "ready_to_build";
      }
      const windowStart =
        data.windowStart ||
        TimestampFromMs(Date.now() - ROLLING_WINDOW_MS);
      tx.set(
        ref,
        {
          title: `${hit.label}: ${hit.matchedPhrase}`,
          subCategory: hit.subCategoryId,
          uniqueUserIds: Array.from(users).slice(0, 500),
          uniqueCount,
          windowStart,
          status,
          sampleQuotes: quotes.slice(0, 5),
          corridorBreakdown,
          updatedAt: FieldValue.serverTimestamp(),
        },
        { merge: true }
      );
      if (status === "ready_to_build" && data.status !== "ready_to_build") {
        justReady = true;
        readyAlerts += 1;
        const alertRef = db.collection("buildSolutionAlerts").doc();
        tx.set(alertRef, {
          clusterId,
          uniqueCount,
          firedAt: FieldValue.serverTimestamp(),
        });
      }
    });
    if (justReady) {
      await createAdminNotification(db, {
        type: "build_solution",
        title: "Build Solution ready",
        body: `${hit.label}: ${hit.matchedPhrase} hit the unique-user threshold`,
        deepLink: "admin.insights.keywords",
        sourceId: `cluster_${clusterId}`,
      }).catch(() => {});
    }
  }

  return { hits: hits.length, safetyFlags, readyAlerts };
}

function TimestampFromMs(ms) {
  const { Timestamp } = require("firebase-admin/firestore");
  return Timestamp.fromMillis(ms);
}

module.exports = {
  BUILD_SOLUTION_THRESHOLD,
  SUBCATEGORIES,
  matchText,
  clusterIdFor,
  enrichMessage,
  anonymiseQuote,
};
