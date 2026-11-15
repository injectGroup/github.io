/**
 * Workspace calendar rebuild + Smart Notes organize (Vertex Flash).
 * Why: deterministic deadlines from verifiedRules lead times; PII-safe notes.
 */
const { FieldValue, Timestamp } = require("firebase-admin/firestore");
const { randomUUID } = require("crypto");

function monthIdFor(date) {
  const y = date.getUTCFullYear();
  const m = String(date.getUTCMonth() + 1).padStart(2, "0");
  return `${y}-${m}`;
}

function parseDate(value) {
  if (!value) return null;
  if (value instanceof Date) return value;
  if (typeof value?.toDate === "function") return value.toDate();
  if (typeof value === "string") {
    const d = new Date(value);
    return Number.isNaN(d.getTime()) ? null : d;
  }
  return null;
}

function maskPii(text) {
  let out = String(text || "");
  out = out.replace(/\b(?:\d[ -]*?){13,19}\b/g, "[REDACTED_CARD]");
  out = out.replace(/\b[A-Z]{1,2}\d{6,9}\b/gi, "[REDACTED_PASSPORT]");
  out = out.replace(/\b\d{3}-\d{2}-\d{4}\b/g, "[REDACTED_SSN]");
  return out;
}

function extractUrls(text) {
  const re = /https?:\/\/[^\s<>"')]+/gi;
  const found = text.match(re) || [];
  const uniq = [...new Set(found.map((u) => u.replace(/[),.;]+$/, "")))];
  return uniq.slice(0, 8).map((url) => {
    let title = url;
    try {
      title = new URL(url).hostname;
    } catch (_) {
      /* keep url */
    }
    return { url, title, previewStatus: "ready" };
  });
}

function taskStatusToEvent(status) {
  if (status === "verified") return { status: "done", colorState: "done" };
  if (status === "needs_revision" || status === "needsRevision") {
    return { status: "missed", colorState: "missed" };
  }
  return { status: "pending", colorState: "normal" };
}

/**
 * Rebuild month calendar docs from Journey tasks + verifiedRules lead times.
 */
async function rebuildWorkspaceCalendar(db, uid) {
  const journeyRef = db.collection("journeys").doc(uid);
  const journeySnap = await journeyRef.get();
  const journey = journeySnap.exists ? journeySnap.data() || {} : {};
  const targetArrival =
    parseDate(journey.targetArrivalAt) ||
    parseDate(
      (await db
        .collection("users")
        .doc(uid)
        .collection("workspaceMeta")
        .doc("state")
        .get()).data()?.targetArrivalAt
    );

  const tasksSnap = await journeyRef.collection("tasks").get();
  const activeStageId = journey.activeStageId || "stage-1";
  const pathway = String(journey.pathway || "");

  const eventsByMonth = new Map();

  const pushEvent = (ev) => {
    const due = parseDate(ev.dueAt);
    if (!due) return;
    const mid = monthIdFor(due);
    if (!eventsByMonth.has(mid)) eventsByMonth.set(mid, []);
    eventsByMonth.get(mid).push({
      ...ev,
      dueAt: due.toISOString(),
    });
  };

  const now = new Date();
  for (const doc of tasksSnap.docs) {
    const t = doc.data() || {};
    if (t.stageId && t.stageId !== activeStageId) continue;
    const mapped = taskStatusToEvent(t.status);
    let due = parseDate(t.completedAt) || parseDate(t.dueAt);
    if (!due) {
      const day = (Math.abs(hashCode(doc.id)) % 27) + 1;
      due = new Date(
        Date.UTC(now.getUTCFullYear(), now.getUTCMonth(), day, 12)
      );
      if (due < now && mapped.status === "pending") {
        due = new Date(now.getTime() + 3 * 86400000);
      }
    }
    if (mapped.status === "pending" && due < now) {
      mapped.status = "missed";
      mapped.colorState = "missed";
    }
    pushEvent({
      id: `journey_${doc.id}`,
      title: t.title || "Journey task",
      dueAt: due,
      source: "journey",
      journeyTaskId: doc.id,
      critical:
        t.kind === "advisorCheckpoint" ||
        t.kind === "submitFile" ||
        t.critical === true,
      ...mapped,
    });
  }

  if (targetArrival) {
    // Why: avoid composite-index requirement; filter status + leadTime in memory.
    const rulesSnap = await db.collection("verifiedRules").limit(80).get();
    for (const doc of rulesSnap.docs) {
      const rule = doc.data() || {};
      if (rule.status && rule.status !== "active") continue;
      const lead = Number(rule.leadTimeDays);
      if (!Number.isFinite(lead) || lead <= 0) continue;
      const applies = rule.appliesToPathways;
      if (Array.isArray(applies) && applies.length && pathway) {
        if (!applies.includes(pathway)) continue;
      }
      const due = new Date(targetArrival.getTime() - lead * 86400000);
      let status = "pending";
      let colorState = "normal";
      if (due < now) {
        status = "missed";
        colorState = "missed";
      }
      pushEvent({
        id: `rule_${doc.id}`,
        title:
          rule.summary ||
          rule.ruleKey ||
          `Deadline (${lead} days before arrival)`,
        dueAt: due,
        source: "ai_rule",
        ruleKey: rule.ruleKey || doc.id,
        critical: rule.critical === true,
        status,
        colorState,
      });
    }
  }

  // Ensure current month doc exists even if empty.
  const currentMonth = monthIdFor(now);
  if (!eventsByMonth.has(currentMonth)) {
    eventsByMonth.set(currentMonth, []);
  }

  const batch = db.batch();
  let written = 0;
  for (const [mid, events] of eventsByMonth.entries()) {
    events.sort((a, b) => String(a.dueAt).localeCompare(String(b.dueAt)));
    const ref = db
      .collection("users")
      .doc(uid)
      .collection("workspaceCalendar")
      .doc(mid);
    batch.set(
      ref,
      {
        events,
        schemaVersion: 1,
        updatedAt: FieldValue.serverTimestamp(),
      },
      { merge: true }
    );
    written += 1;
  }

  // Momentum: critical misses + streak pause + falling behind.
  let criticalMissCount = 0;
  for (const events of eventsByMonth.values()) {
    for (const ev of events) {
      if (ev.critical && ev.status === "missed") criticalMissCount += 1;
    }
  }
  const metaRef = db
    .collection("users")
    .doc(uid)
    .collection("workspaceMeta")
    .doc("state");
  const metaSnap = await metaRef.get();
  const prev = metaSnap.exists ? metaSnap.data() || {} : {};
  const prevStreak = Number(prev.consistencyStreak || 0);
  const streakPaused = criticalMissCount > 0;
  const fallingBehind = criticalMissCount >= 2;
  const rescueCopy = fallingBehind
    ? `You are behind on ${criticalMissCount} critical deadlines` +
      (targetArrival
        ? ` for your ${journey.targetRelocationLabel || "relocation"} target.`
        : ".") +
      " Book a 15-minute rescue call with a Gudgide Advisor to adjust your timeline."
    : null;

  // Streak: increment only when no critical misses and notes activity within 7d.
  let consistencyStreak = prevStreak;
  if (streakPaused) {
    /* keep value but paused */
  } else {
    const lastNotes = parseDate(prev.lastNotesActivityAt);
    const notesFresh =
      lastNotes && now.getTime() - lastNotes.getTime() < 7 * 86400000;
    const lastBump = parseDate(prev.streakUpdatedAt);
    const bumpedToday =
      lastBump &&
      lastBump.toISOString().slice(0, 10) === now.toISOString().slice(0, 10);
    if (notesFresh && !bumpedToday) {
      consistencyStreak = prevStreak + 1;
    }
  }

  batch.set(
    metaRef,
    {
      ...(targetArrival
        ? { targetArrivalAt: Timestamp.fromDate(targetArrival) }
        : {}),
      ...(journey.targetRelocationLabel
        ? { targetRelocationLabel: journey.targetRelocationLabel }
        : {}),
      consistencyStreak,
      streakPaused,
      criticalMissCount,
      fallingBehindAt: fallingBehind
        ? prev.fallingBehindAt || Timestamp.now()
        : null,
      rescueCopy,
      streakUpdatedAt: Timestamp.now(),
      updatedAt: FieldValue.serverTimestamp(),
    },
    { merge: true }
  );

  await batch.commit();
  return {
    ok: true,
    monthsWritten: written,
    criticalMissCount,
    streakPaused,
    consistencyStreak,
    fallingBehind,
  };
}

function hashCode(str) {
  let h = 0;
  for (let i = 0; i < str.length; i += 1) {
    h = (Math.imul(31, h) + str.charCodeAt(i)) | 0;
  }
  return h;
}

/**
 * Organize note with Gemini Flash: topic, tags, PII redact, links.
 */
async function organizeWorkspaceNote(db, uid, { draftText, noteId }) {
  const masked = maskPii(draftText);
  let topic = null;
  let tags = [];
  let body = masked;
  let usedModel = false;

  try {
    const { GoogleGenAI } = require("@google/genai");
    const project = process.env.GCLOUD_PROJECT || process.env.GCP_PROJECT;
    const location = process.env.VERTEX_LOCATION || "global";
    const model = process.env.VERTEX_MODEL || "gemini-3.8-flash";
    const ai = new GoogleGenAI({ vertexai: true, project, location });
    const prompt =
      "Organize this relocation research note. Return JSON only: " +
      '{"topic":string,"tags":string[],"body":string}. ' +
      "Redact any remaining PII (passport, card, phone, email, national ID) as [REDACTED]. " +
      "Keep useful facts. Text:\n" +
      masked.slice(0, 4000);
    const resp = await ai.models.generateContent({
      model,
      contents: [{ role: "user", parts: [{ text: prompt }] }],
    });
    const text =
      resp?.candidates?.[0]?.content?.parts?.map((p) => p.text || "").join("") ||
      "";
    const jsonMatch = text.match(/\{[\s\S]*\}/);
    if (jsonMatch) {
      const parsed = JSON.parse(jsonMatch[0]);
      topic = parsed.topic ? String(parsed.topic).slice(0, 120) : null;
      tags = Array.isArray(parsed.tags)
        ? parsed.tags.map((t) => String(t).slice(0, 40)).slice(0, 8)
        : [];
      body = maskPii(String(parsed.body || masked));
      usedModel = true;
    }
  } catch (err) {
    console.error("organize_workspace_note_model", err?.message || String(err));
    // Heuristic fallback
    const firstLine = masked.split("\n").find((l) => l.trim()) || "Research note";
    topic = firstLine.slice(0, 80);
    tags = ["research"];
  }

  const links = extractUrls(body);
  if (!topic) {
    topic = (body.split("\n").find((l) => l.trim()) || "Research note").slice(
      0,
      80
    );
  }
  if (!tags.length) tags = ["research"];

  const id = noteId || randomUUID();
  const ref = db
    .collection("users")
    .doc(uid)
    .collection("workspaceNotes")
    .doc(id);
  const payload = {
    body,
    topic,
    tags,
    links,
    piiRedacted: true,
    organizedAt: new Date().toISOString(),
    updatedAt: new Date().toISOString(),
    createdAt: new Date().toISOString(),
  };
  const existing = await ref.get();
  if (existing.exists) {
    delete payload.createdAt;
    await ref.set(payload, { merge: true });
  } else {
    await ref.set(payload);
  }

  await db
    .collection("users")
    .doc(uid)
    .collection("workspaceMeta")
    .doc("state")
    .set(
      {
        lastNotesActivityAt: FieldValue.serverTimestamp(),
        updatedAt: FieldValue.serverTimestamp(),
      },
      { merge: true }
    );

  return {
    ok: true,
    noteId: id,
    body,
    topic,
    tags,
    links,
    usedModel,
  };
}

module.exports = {
  rebuildWorkspaceCalendar,
  organizeWorkspaceNote,
  maskPii,
  monthIdFor,
};
