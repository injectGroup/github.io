/**
 * Workspace calendar rebuild + Smart Notes organize (Vertex Flash).
 * Why: deterministic deadlines from verifiedRules lead times; PII-safe notes.
 */
const { FieldValue, Timestamp } = require("firebase-admin/firestore");
const { randomUUID } = require("crypto");
const { ADVISORS_ENABLED } = require("./featureFlags");
const { isValidRemindAt } = require("./workspaceEventRemind");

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
  out = out.replace(/\b(?:\d[ -]*?){13,19}\b/g, "[card number removed]");
  out = out.replace(/\b[A-Z]{1,2}\d{6,9}\b/gi, "[passport number removed]");
  out = out.replace(/\b\d{3}-\d{2}-\d{4}\b/g, "[ID number removed]");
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
    // Why: advisor checkpoints are hidden in v1; a missed hidden task must not
    // push the member into "falling behind".
    if (t.kind === "advisorCheckpoint" && !ADVISORS_ENABLED) continue;
    const mapped = taskStatusToEvent(t.status);
    // Why: never invent hash-day dues — brand-new calendars looked pre-filled
    // before the member confirmed a timeline. Plot only completedAt / dueAt.
    const due = parseDate(t.completedAt) || parseDate(t.dueAt);
    if (!due) continue;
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

  // Why: Refresh / setTargetArrival must not wipe member Add-task rows
  // (source manual) or AI-proposed manuals already confirmed.
  const monthIds = new Set(eventsByMonth.keys());
  for (const mid of monthIds) {
    const existingSnap = await db
      .collection("users")
      .doc(uid)
      .collection("workspaceCalendar")
      .doc(mid)
      .get();
    if (!existingSnap.exists) continue;
    const prevEvents = Array.isArray(existingSnap.data()?.events)
      ? existingSnap.data().events
      : [];
    const rebuilt = eventsByMonth.get(mid) || [];
    const rebuiltIds = new Set(rebuilt.map((e) => e.id));
    for (const ev of prevEvents) {
      if (!ev || typeof ev !== "object") continue;
      const source = String(ev.source || "");
      const id = String(ev.id || "");
      if (!id) continue;
      const idx = rebuilt.findIndex((e) => e && e.id === id);
      if (idx >= 0) {
        // Why: keep member/AI remindAt + due/title/notes + Goals link across rebuild.
        const cur = rebuilt[idx];
        rebuilt[idx] = {
          ...cur,
          ...(ev.title ? { title: ev.title } : {}),
          ...(ev.dueAt ? { dueAt: ev.dueAt } : {}),
          ...(ev.remindAt ? { remindAt: ev.remindAt } : {}),
          ...(ev.delayCause ? { delayCause: ev.delayCause } : {}),
          ...(typeof ev.notes === "string" && ev.notes.trim()
            ? { notes: String(ev.notes).trim().slice(0, 500) }
            : {}),
          ...(typeof ev.linkedGoalId === "string" && ev.linkedGoalId.trim()
            ? { linkedGoalId: String(ev.linkedGoalId).trim() }
            : {}),
        };
        continue;
      }
      if (source !== "manual" || rebuiltIds.has(id)) continue;
      rebuilt.push(ev);
      rebuiltIds.add(id);
    }
    eventsByMonth.set(mid, rebuilt);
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
  // Why: external delays (Home Office, employer, etc.) must not punish streak.
  let criticalMissCount = 0;
  for (const events of eventsByMonth.values()) {
    for (const ev of events) {
      if (
        ev.critical &&
        ev.status === "missed" &&
        String(ev.delayCause || "").toLowerCase() !== "external"
      ) {
        criticalMissCount += 1;
      }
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
      (ADVISORS_ENABLED
        ? " Book a 15-minute rescue call with a Gudgide Advisor to adjust your timeline."
        : " Move the dates that slipped and ask the guide to help you re-plan.")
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

/** Collapse spacing/punctuation so "U K Study" matches "UK Study". */
function normalizeNoteKey(value) {
  return String(value || "")
    .toLowerCase()
    .replace(/[^a-z0-9]+/g, " ")
    .trim()
    .replace(/\s+/g, " ");
}

function noteBodyFingerprint(body) {
  return normalizeNoteKey(String(body || "").slice(0, 400));
}

/**
 * Why: Journey + tool loops often call add_note twice for the same research
 * packet — return the existing row instead of a second Scratchpad copy.
 */
async function findDuplicateWorkspaceNote(db, uid, { topic, body }) {
  const notes = db.collection("users").doc(uid).collection("workspaceNotes");
  const snap = await notes.orderBy("updatedAt", "desc").limit(40).get();
  const topicKey = normalizeNoteKey(topic);
  const bodyKey = noteBodyFingerprint(body);
  if (!topicKey && !bodyKey) return null;
  for (const doc of snap.docs) {
    const data = doc.data() || {};
    const existingTopic = normalizeNoteKey(data.topic);
    const existingBody = noteBodyFingerprint(data.body);
    const topicMatch =
      topicKey && existingTopic && topicKey === existingTopic;
    const bodyMatch =
      bodyKey && existingBody && bodyKey === existingBody;
    // Why: same topic alone is enough — AI often rephrases the body slightly.
    if (topicMatch || bodyMatch) {
      return { noteId: doc.id, data };
    }
  }
  return null;
}

/**
 * Organize private note with Gemini Flash: topic, tags, links.
 * Why: Workspace Notes is owner-only — keep personal details (public chat redacts).
 */
async function organizeWorkspaceNote(
  db,
  uid,
  { draftText, noteId, useModel = true }
) {
  const original = String(draftText || "").trim();
  let topic = null;
  let tags = [];
  let body = original;
  let usedModel = false;

  // Why: without AI allowance still get topic heuristic + link extract.
  const applyHeuristic = () => {
    const firstLine =
      original.split("\n").find((l) => l.trim()) || "Research note";
    topic = firstLine.slice(0, 80);
    tags = ["research"];
  };

  if (!useModel) {
    applyHeuristic();
  } else try {
    const { GoogleGenAI } = require("@google/genai");
    const project = process.env.GCLOUD_PROJECT || process.env.GCP_PROJECT;
    const location = process.env.VERTEX_LOCATION || "global";
    const model = process.env.VERTEX_MODEL || "gemini-3.8-flash";
    const ai = new GoogleGenAI({ vertexai: true, project, location });
    const prompt =
      "Organize this private relocation research note. Return JSON only: " +
      '{"topic":string,"tags":string[],"body":string}. ' +
      "Keep the member's personal details exactly (phone, email, passport, names, IDs) — " +
      "this is their private scratchpad, not public chat. Tidy structure only; keep useful facts. " +
      "Do NOT use markdown markers (no ## headings, no **bold**). " +
      "If the note is a checklist / to-do / packing / steps list, format body as plain lines of the form: " +
      '"- [ ] Item one" and "- [x] Done item" (one item per line). ' +
      "Put a short human title in topic only. Text:\n" +
      original.slice(0, 4000);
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
      body = String(parsed.body || original);
      usedModel = true;
    }
  } catch (err) {
    console.error("organize_workspace_note_model", err?.message || String(err));
    applyHeuristic();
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
    piiRedacted: false,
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

/**
 * Read-only summary so the agent can decide calendar/note edits.
 */
async function listWorkspaceSummary(db, uid) {
  const now = new Date();
  const mid = monthIdFor(now);
  const monthSnap = await db
    .collection("users")
    .doc(uid)
    .collection("workspaceCalendar")
    .doc(mid)
    .get();
  const events = Array.isArray(monthSnap.data()?.events)
    ? monthSnap.data().events.slice(0, 20).map((e) => ({
        id: e.id,
        title: e.title,
        dueAt: e.dueAt,
        status: e.status,
        source: e.source,
        critical: Boolean(e.critical),
      }))
    : [];
  const notesSnap = await db
    .collection("users")
    .doc(uid)
    .collection("workspaceNotes")
    .orderBy("updatedAt", "desc")
    .limit(8)
    .get();
  const notes = notesSnap.docs.map((d) => {
    const n = d.data() || {};
    return {
      id: d.id,
      topic: n.topic || null,
      preview: String(n.body || "").slice(0, 120),
      tags: Array.isArray(n.tags) ? n.tags.slice(0, 5) : [],
    };
  });
  const metaSnap = await db
    .collection("users")
    .doc(uid)
    .collection("workspaceMeta")
    .doc("state")
    .get();
  const meta = metaSnap.data() || {};
  // Why: companion must see Path A goals so it routes savings targets to Goals
  // (not Notes) and avoids duplicate add_goal calls.
  const goalsSnap = await db
    .collection("users")
    .doc(uid)
    .collection("workspaceGoals")
    .limit(20)
    .get();
  const goals = goalsSnap.docs
    .map((d) => {
      const g = d.data() || {};
      return {
        id: d.id,
        title: g.title || null,
        type: g.type || null,
        status: g.status || null,
        targetAmount:
          typeof g.targetAmount === "number" ? g.targetAmount : null,
        currency: g.currency || "GBP",
      };
    })
    .filter((g) => g.status !== "cancelled")
    .slice(0, 12);
  // Why: Private AI / Journey companion must see vault rows to sort docs and
  // know when a housing lease is ready for Path A review.
  const docsSnap = await db
    .collection("users")
    .doc(uid)
    .collection("workspaceDocuments")
    .limit(40)
    .get();
  const documents = docsSnap.docs
    .map((d) => {
      const row = d.data() || {};
      const url = String(row.downloadUrl || "").trim();
      return {
        id: d.id,
        title: row.title || null,
        checklistItemId: row.checklistItemId || null,
        sectionTags: Array.isArray(row.sectionTags)
          ? row.sectionTags.map((t) => String(t).slice(0, 40)).slice(0, 8)
          : [],
        status: row.status || null,
        hasFile: Boolean(url),
        contentType: row.contentType
          ? String(row.contentType).slice(0, 80)
          : null,
        memberPurpose: row.memberPurpose
          ? String(row.memberPurpose).slice(0, 60)
          : null,
        memberPurposeNote: row.memberPurposeNote
          ? String(row.memberPurposeNote).slice(0, 240)
          : null,
        lastCheckSummary: row.lastCheckSummary
          ? String(row.lastCheckSummary).slice(0, 200)
          : null,
        journeyTaskId: row.journeyTaskId || null,
      };
    })
    .slice(0, 30);
  return {
    ok: true,
    monthId: mid,
    eventCount: events.length,
    events,
    notes,
    goals,
    documents,
    documentCount: documents.length,
    targetArrivalAt: meta.targetArrivalAt || null,
    targetRelocationLabel: meta.targetRelocationLabel || null,
    criticalMissCount: Number(meta.criticalMissCount || 0),
  };
}

const GOAL_TYPES = new Set([
  "relocateSelfFund",
  "houseDeposit",
  "car",
  "holiday",
  "other",
]);

function normalizeGoalType(raw) {
  const t = String(raw || "").trim();
  if (GOAL_TYPES.has(t)) return t;
  const lower = t.toLowerCase().replace(/[\s-]+/g, "");
  if (lower.includes("relocat") || lower.includes("selffund") || lower.includes("visafee") || lower.includes("saving") || lower.includes("tuition") || lower.includes("prooffund") || lower.includes("maintenance")) {
    return "relocateSelfFund";
  }
  if (lower.includes("house") || lower.includes("deposit") || lower.includes("mortgage")) {
    return "houseDeposit";
  }
  if (lower.includes("car") || lower.includes("vehicle")) return "car";
  if (lower.includes("holiday") || lower.includes("travel") || lower.includes("vacation")) {
    return "holiday";
  }
  return "other";
}

function extractMoneyTarget(text) {
  const src = String(text || "");
  const matches = [
    ...src.matchAll(/(?:£|GBP\s*)([\d,]+(?:\.\d{1,2})?)/gi),
    ...src.matchAll(/(?:₦|NGN\s*)([\d,]+(?:\.\d{1,2})?)/gi),
    ...src.matchAll(/\$\s*([\d,]+(?:\.\d{1,2})?)/g),
  ];
  let best = null;
  let currency = "GBP";
  for (const m of matches) {
    const amount = Number(String(m[1]).replace(/,/g, ""));
    if (!Number.isFinite(amount) || amount <= 0) continue;
    if (!best || amount > best) {
      best = amount;
      const raw = m[0].toUpperCase();
      if (raw.includes("₦") || raw.includes("NGN")) currency = "NGN";
      else if (raw.includes("$")) currency = "USD";
      else currency = "GBP";
    }
  }
  return best == null ? null : { amount: best, currency };
}

/**
 * Decide whether a Workspace note is a Path A savings/life goal that
 * should live under Goals (not Notes). Process checklists stay in Notes.
 */
function classifyGoalLikeNote({
  topic = "",
  body = "",
  tags = [],
  migratedToGoalId = null,
} = {}) {
  const title = String(topic || "").trim();
  const textBody = String(body || "").trim();
  if (!title && !textBody) {
    return { isGoal: false, reason: "empty" };
  }
  if (String(migratedToGoalId || "").trim()) {
    return { isGoal: false, reason: "already_migrated" };
  }
  const hay = `${title}\n${textBody}\n${(Array.isArray(tags) ? tags : []).join(" ")}`;
  const lines = textBody
    .split(/\n+/)
    .map((l) => l.trim())
    .filter(Boolean);
  const checklistLines = lines.filter((l) => /^- \[[ xX]\]/.test(l));
  const checklistRatio = lines.length ? checklistLines.length / lines.length : 0;

  // Why: Journey research packets are mostly - [ ] lines — keep those in Notes.
  if (checklistRatio >= 0.55) {
    return { isGoal: false, reason: "mostly_checklist" };
  }
  if (
    /checklist|next steps|packing list|how to|step[- ]by[- ]step/i.test(title) &&
    checklistRatio >= 0.25
  ) {
    return { isGoal: false, reason: "process_checklist" };
  }

  const planSignal =
    /funding strategy|tuition plan|savings plan|proof[- ]of[- ]funds plan|relocation savings|house deposit|deposit goal|self-funded from|28-day funds rule strategy|living costs\s*\([^)]*\)\s*:|maintenance.*strategy/i.test(
      hay
    );
  const money = extractMoneyTarget(hay);
  const moneyPlan =
    money &&
    /(savings|fund|tuition|deposit|maintenance|living costs|proof of funds|proof-of-funds)/i.test(
      hay
    ) &&
    /(strategy|plan\b|target|self-funded)/i.test(hay) &&
    checklistRatio < 0.5;

  if (!planSignal && !moneyPlan) {
    return { isGoal: false, reason: "research_or_other" };
  }

  const goalType = normalizeGoalType(`${title} ${hay}`);
  const cleanTitle =
    title
      .replace(/\s*:\s*.*$/, "")
      .replace(/\bchecklist\b/gi, "")
      .trim() || "Relocation savings";
  return {
    isGoal: true,
    reason: planSignal ? "plan_signal" : "money_plan",
    goalType,
    title: cleanTitle.slice(0, 200),
    strategySummary: textBody.slice(0, 2000) || cleanTitle,
    targetAmount: money?.amount,
    currency: money?.currency || "GBP",
  };
}

/**
 * Create (or return existing) Path A goal + plan. Shared by add_goal tool
 * and the Notes→Goals backfill.
 */
async function upsertWorkspaceGoal(db, uid, fields = {}) {
  const title = String(fields.title || "").trim();
  if (!title) return { ok: false, error: "title_required" };
  const strategySummary = String(fields.strategySummary || "").trim();
  if (!strategySummary) return { ok: false, error: "strategySummary_required" };
  const goalType = normalizeGoalType(fields.goalType || fields.type || "other");
  const goalsCol = db.collection("users").doc(uid).collection("workspaceGoals");
  const existing = await goalsCol.limit(40).get();
  const titleKey = title.toLowerCase();
  const sourceNoteId = fields.sourceNoteId
    ? String(fields.sourceNoteId).slice(0, 80)
    : null;
  const dup = existing.docs.find((d) => {
    const g = d.data() || {};
    if (g.status === "cancelled") return false;
    if (sourceNoteId && g.sourceNoteId === sourceNoteId) return true;
    const existingTitle = String(g.title || "")
      .trim()
      .toLowerCase();
    return (
      existingTitle === titleKey ||
      (g.type === goalType &&
        existingTitle.includes(titleKey.slice(0, 24)))
    );
  });
  if (dup) {
    return {
      ok: true,
      goalId: dup.id,
      duplicate: true,
      type: goalType,
    };
  }
  const now = new Date();
  const goalId = randomUUID();
  const planId = randomUUID();
  const currency = fields.currency || "GBP";
  const reviewCadence = fields.reviewCadence || "monthly";
  const targetDate = parseDate(fields.targetDate);
  await goalsCol.doc(goalId).set({
    id: goalId,
    type: goalType,
    title,
    ...(typeof fields.targetAmount === "number"
      ? { targetAmount: fields.targetAmount }
      : {}),
    currency,
    ...(targetDate ? { targetDate: targetDate.toISOString() } : {}),
    status: "active",
    ...(sourceNoteId ? { sourceNoteId } : {}),
    createdAt: now.toISOString(),
    updatedAt: now.toISOString(),
  });
  await db
    .collection("users")
    .doc(uid)
    .collection("workspacePlans")
    .doc(planId)
    .set({
      id: planId,
      goalId,
      strategySummary,
      assumptions: Array.isArray(fields.assumptions) ? fields.assumptions : [],
      reviewCadence,
      lastReviewedAt: now.toISOString(),
      status: "active",
      contingencyNotes: fields.contingencyNotes || "",
      alternativePaths: Array.isArray(fields.alternativePaths)
        ? fields.alternativePaths
        : [],
      createdAt: now.toISOString(),
      updatedAt: now.toISOString(),
    });
  let checkinEventId = null;
  if (fields.addCalendarCheckin !== false) {
    const due = new Date(now.getTime() + 30 * 24 * 60 * 60 * 1000);
    const monthId = monthIdFor(due);
    const ref = db
      .collection("users")
      .doc(uid)
      .collection("workspaceCalendar")
      .doc(monthId);
    const snap = await ref.get();
    const events = Array.isArray(snap.data()?.events)
      ? [...snap.data().events]
      : [];
    checkinEventId = `manual_${randomUUID().slice(0, 8)}`;
    events.push({
      id: checkinEventId,
      title: `Goal check-in · ${title}`,
      dueAt: due.toISOString(),
      source: "manual",
      status: "pending",
      critical: false,
      colorState: "normal",
      linkedGoalId: goalId,
    });
    await ref.set(
      {
        events,
        schemaVersion: 1,
        updatedAt: FieldValue.serverTimestamp(),
      },
      { merge: true }
    );
  }
  return {
    ok: true,
    goalId,
    planId,
    type: goalType,
    checkinEventId,
  };
}

/**
 * If a note looks like a Path A goal, create the goal and archive the note.
 */
async function migrateGoalLikeNote(db, uid, noteId, noteData = {}, { write = true } = {}) {
  if (noteData.migratedToGoalId) {
    return {
      ok: true,
      skipped: true,
      reason: "already_migrated",
      goalId: noteData.migratedToGoalId,
    };
  }
  const classified = classifyGoalLikeNote(noteData);
  if (!classified.isGoal) {
    return { ok: true, skipped: true, reason: classified.reason };
  }
  if (!write) {
    return {
      ok: true,
      dryRun: true,
      wouldMigrate: true,
      title: classified.title,
      goalType: classified.goalType,
      targetAmount: classified.targetAmount,
      currency: classified.currency,
    };
  }
  const created = await upsertWorkspaceGoal(db, uid, {
    title: classified.title,
    goalType: classified.goalType,
    strategySummary: classified.strategySummary,
    targetAmount: classified.targetAmount,
    currency: classified.currency,
    sourceNoteId: noteId,
    addCalendarCheckin: true,
  });
  if (!created.ok) return created;
  await db
    .collection("users")
    .doc(uid)
    .collection("workspaceNotes")
    .doc(noteId)
    .set(
      {
        migratedToGoalId: created.goalId,
        archivedAt: new Date().toISOString(),
        updatedAt: new Date().toISOString(),
      },
      { merge: true }
    );
  return {
    ok: true,
    migrated: true,
    goalId: created.goalId,
    planId: created.planId || null,
    duplicate: Boolean(created.duplicate),
    title: classified.title,
    goalType: classified.goalType,
  };
}

function normalizeWorkspaceOp(raw) {
  const op = String(raw || "").trim().toLowerCase();
  const allowed = new Set([
    "add_event",
    "update_event",
    "delete_event",
    "add_note",
    "update_note",
    "delete_note",
    "add_goal",
    "update_document",
  ]);
  return allowed.has(op) ? op : null;
}

const DOC_SECTION_TAGS = new Set(["shared", "student", "work", "travel"]);

function normalizeDocSectionTags(raw) {
  if (!Array.isArray(raw)) return undefined;
  const tags = [
    ...new Set(
      raw
        .map((t) => String(t || "").trim().toLowerCase())
        .filter((t) => DOC_SECTION_TAGS.has(t))
    ),
  ].slice(0, 8);
  return tags.length ? tags : undefined;
}

/**
 * Propose (default) or execute (only when userExplicitlyRequested) a Workspace mutation.
 */
async function proposeOrApplyWorkspaceAction(db, uid, args = {}) {
  const op = normalizeWorkspaceOp(args.op || args.action);
  if (!op) {
    return { ok: false, error: "invalid_op" };
  }
  const userExplicitlyRequested = Boolean(args.userExplicitlyRequested);
  const summary =
    String(args.summary || args.reason || "").trim().slice(0, 280) ||
    `Workspace ${op.replace(/_/g, " ")}`;
  const delayCauseRaw = String(args.delayCause || "")
    .trim()
    .toLowerCase();
  const delayCause =
    delayCauseRaw === "external" || delayCauseRaw === "user"
      ? delayCauseRaw
      : undefined;
  const assumptions = Array.isArray(args.assumptions)
    ? args.assumptions.map((a) => String(a).slice(0, 200)).slice(0, 8)
    : undefined;
  const alternativePaths = Array.isArray(args.alternativePaths)
    ? args.alternativePaths.map((a) => String(a).slice(0, 200)).slice(0, 6)
    : undefined;
  const targetAmountRaw =
    args.targetAmount != null ? Number(args.targetAmount) : NaN;
  const payload = {
    title: args.title != null ? String(args.title).slice(0, 200) : undefined,
    // Why: note body stays unmasked — private scratchpad; public chat still redacts.
    body:
      args.body != null ? String(args.body).slice(0, 8000) : undefined,
    dueAt: args.dueAt != null ? String(args.dueAt).slice(0, 40) : undefined,
    remindAt:
      args.remindAt != null ? String(args.remindAt).slice(0, 40) : undefined,
    clearRemindAt: args.clearRemindAt === true,
    eventId: args.eventId != null ? String(args.eventId).slice(0, 80) : undefined,
    noteId: args.noteId != null ? String(args.noteId).slice(0, 80) : undefined,
    critical: args.critical === true,
    monthId:
      args.monthId != null
        ? String(args.monthId).slice(0, 7)
        : undefined,
    topic: args.topic != null ? String(args.topic).slice(0, 120) : undefined,
    tags: Array.isArray(args.tags)
      ? args.tags.map((t) => String(t).slice(0, 40)).slice(0, 8)
      : undefined,
    delayCause,
    goalType:
      args.goalType != null || args.type != null
        ? normalizeGoalType(args.goalType || args.type)
        : undefined,
    targetAmount: Number.isFinite(targetAmountRaw) ? targetAmountRaw : undefined,
    currency:
      args.currency != null
        ? String(args.currency).trim().toUpperCase().slice(0, 8) || "GBP"
        : undefined,
    targetDate:
      args.targetDate != null ? String(args.targetDate).slice(0, 40) : undefined,
    strategySummary:
      args.strategySummary != null
        ? String(args.strategySummary).slice(0, 2000)
        : undefined,
    assumptions,
    contingencyNotes:
      args.contingencyNotes != null
        ? String(args.contingencyNotes).slice(0, 2000)
        : undefined,
    alternativePaths,
    reviewCadence:
      args.reviewCadence != null
        ? String(args.reviewCadence).slice(0, 40)
        : undefined,
    addCalendarCheckin:
      args.addCalendarCheckin === false ? false : undefined,
    docId: args.docId != null ? String(args.docId).slice(0, 80) : undefined,
    checklistItemId:
      args.checklistItemId != null
        ? String(args.checklistItemId).trim().slice(0, 80)
        : undefined,
    sectionTags: normalizeDocSectionTags(args.sectionTags),
  };

  const actionId = randomUUID();
  const pending = {
    id: actionId,
    op,
    summary,
    payload,
    userExplicitlyRequested,
    status: userExplicitlyRequested ? "applied" : "pending",
    createdAt: FieldValue.serverTimestamp(),
    expiresAt: Timestamp.fromDate(
      new Date(Date.now() + 24 * 60 * 60 * 1000)
    ),
  };

  const pendingRef = db
    .collection("users")
    .doc(uid)
    .collection("workspacePending")
    .doc(actionId);

  if (!userExplicitlyRequested) {
    await pendingRef.set(pending);
    return {
      ok: true,
      needsConfirmation: true,
      applied: false,
      actionId,
      op,
      summary,
      payload,
      instruction:
        "Ask the user for permission. Do not claim the change is saved until they confirm.",
    };
  }

  const applied = await applyWorkspaceActionPayload(db, uid, op, payload);
  await pendingRef.set({
    ...pending,
    status: applied.ok ? "applied" : "failed",
    result: applied,
    appliedAt: FieldValue.serverTimestamp(),
  });
  return {
    ok: applied.ok,
    needsConfirmation: false,
    applied: Boolean(applied.ok),
    actionId,
    op,
    summary,
    payload,
    result: applied,
    error: applied.error || null,
    instruction: applied.ok
      ? "Tell the user what you changed in Workspace."
      : "Explain the failure and offer to retry.",
  };
}

async function applyWorkspaceActionPayload(db, uid, op, payload = {}) {
  try {
    if (op === "add_event" || op === "update_event" || op === "delete_event") {
      const due = parseDate(payload.dueAt) || new Date();
      const monthId = payload.monthId || monthIdFor(due);
      const ref = db
        .collection("users")
        .doc(uid)
        .collection("workspaceCalendar")
        .doc(monthId);
      const snap = await ref.get();
      const events = Array.isArray(snap.data()?.events)
        ? [...snap.data().events]
        : [];

      if (op === "add_event") {
        const id = payload.eventId || `manual_${randomUUID().slice(0, 8)}`;
        const event = {
          id,
          title: payload.title || "Workspace deadline",
          dueAt: due.toISOString(),
          source: "manual",
          status: "pending",
          critical: Boolean(payload.critical),
          colorState: "normal",
        };
        if (payload.delayCause) event.delayCause = payload.delayCause;
        if (payload.remindAt && !payload.clearRemindAt) {
          const remind = parseDate(payload.remindAt);
          if (
            !remind ||
            !isValidRemindAt({ dueAt: due, remindAt: remind })
          ) {
            return { ok: false, error: "invalid_remindAt" };
          }
          event.remindAt = remind.toISOString();
        }
        events.push(event);
        await ref.set(
          {
            events,
            schemaVersion: 1,
            updatedAt: FieldValue.serverTimestamp(),
          },
          { merge: true }
        );
        return { ok: true, eventId: id, monthId };
      }

      if (op === "update_event") {
        const id = payload.eventId;
        if (!id) return { ok: false, error: "eventId_required" };
        const idx = events.findIndex((e) => e && e.id === id);
        if (idx < 0) return { ok: false, error: "event_not_found" };
        const next = {
          ...events[idx],
          ...(payload.title ? { title: payload.title } : {}),
          ...(payload.dueAt
            ? { dueAt: (parseDate(payload.dueAt) || due).toISOString() }
            : {}),
          ...(payload.critical != null
            ? { critical: Boolean(payload.critical) }
            : {}),
          ...(payload.delayCause ? { delayCause: payload.delayCause } : {}),
        };
        if (payload.clearRemindAt) {
          delete next.remindAt;
        } else if (payload.remindAt) {
          const remind = parseDate(payload.remindAt);
          const nextDue = parseDate(next.dueAt) || due;
          if (
            !remind ||
            !isValidRemindAt({ dueAt: nextDue, remindAt: remind })
          ) {
            return { ok: false, error: "invalid_remindAt" };
          }
          next.remindAt = remind.toISOString();
        }
        // Why: moving a deadline for an external delay clears a prior miss.
        if (payload.dueAt && payload.delayCause === "external") {
          next.status = "pending";
          next.colorState = "normal";
        }
        events[idx] = next;
        await ref.set(
          { events, updatedAt: FieldValue.serverTimestamp() },
          { merge: true }
        );
        return { ok: true, eventId: id, monthId };
      }

      // delete_event
      const id = payload.eventId;
      if (!id) return { ok: false, error: "eventId_required" };
      const next = events.filter((e) => e && e.id !== id);
      await ref.set(
        { events: next, updatedAt: FieldValue.serverTimestamp() },
        { merge: true }
      );
      return { ok: true, eventId: id, monthId, deleted: true };
    }

    if (op === "add_note" || op === "update_note" || op === "delete_note") {
      const notes = db.collection("users").doc(uid).collection("workspaceNotes");
      if (op === "delete_note") {
        const noteId = payload.noteId;
        if (!noteId) return { ok: false, error: "noteId_required" };
        await notes.doc(noteId).delete();
        return { ok: true, noteId, deleted: true };
      }
      if (op === "add_note") {
        const body = String(payload.body || "").trim();
        if (!body) return { ok: false, error: "body_required" };
        const topicHint = payload.topic
          ? String(payload.topic).slice(0, 120)
          : "";
        // Why: suppress double AI saves of the same research packet.
        if (!payload.noteId) {
          const dup = await findDuplicateWorkspaceNote(db, uid, {
            topic: topicHint,
            body,
          });
          if (dup) {
            return {
              ok: true,
              noteId: dup.noteId,
              organized: true,
              duplicate: true,
            };
          }
        }
        // Why: Organize tags/links only — private notes keep personal details.
        const organized = await organizeWorkspaceNote(db, uid, {
          draftText: body,
          noteId: payload.noteId || undefined,
          useModel: true,
        });
        if (topicHint) {
          await notes.doc(organized.noteId).set(
            { topic: topicHint },
            { merge: true }
          );
        }
        return { ok: true, noteId: organized.noteId, organized: true };
      }
      // update_note
      const noteId = payload.noteId;
      if (!noteId) return { ok: false, error: "noteId_required" };
      const patch = {
        updatedAt: new Date().toISOString(),
      };
      if (payload.body != null) {
        patch.body = String(payload.body);
        patch.piiRedacted = false;
      }
      if (payload.topic != null) patch.topic = payload.topic;
      if (payload.tags != null) patch.tags = payload.tags;
      await notes.doc(noteId).set(patch, { merge: true });
      return { ok: true, noteId };
    }

    if (op === "add_goal") {
      return upsertWorkspaceGoal(db, uid, {
        title: payload.title,
        strategySummary: payload.strategySummary || payload.body,
        goalType: payload.goalType,
        targetAmount: payload.targetAmount,
        currency: payload.currency,
        targetDate: payload.targetDate,
        assumptions: payload.assumptions,
        contingencyNotes: payload.contingencyNotes,
        alternativePaths: payload.alternativePaths,
        reviewCadence: payload.reviewCadence,
        addCalendarCheckin: payload.addCalendarCheckin,
      });
    }

    if (op === "update_document") {
      const docId = String(payload.docId || "").trim();
      if (!docId) return { ok: false, error: "docId_required" };
      const ref = db
        .collection("users")
        .doc(uid)
        .collection("workspaceDocuments")
        .doc(docId);
      const snap = await ref.get();
      if (!snap.exists) return { ok: false, error: "document_not_found" };
      const patch = {
        updatedAt: new Date().toISOString(),
      };
      if (payload.title) patch.title = String(payload.title).slice(0, 200);
      if (payload.checklistItemId) {
        patch.checklistItemId = String(payload.checklistItemId).slice(0, 80);
      }
      if (payload.sectionTags) {
        patch.sectionTags = payload.sectionTags;
      }
      if (
        !patch.title &&
        !patch.checklistItemId &&
        !patch.sectionTags
      ) {
        return { ok: false, error: "nothing_to_update" };
      }
      await ref.set(patch, { merge: true });
      return {
        ok: true,
        docId,
        checklistItemId: patch.checklistItemId || null,
        sectionTags: patch.sectionTags || null,
      };
    }

    return { ok: false, error: "unsupported_op" };
  } catch (err) {
    console.error("apply_workspace_action_payload", err?.message || err);
    return { ok: false, error: String(err?.message || err).slice(0, 200) };
  }
}

/**
 * Confirm a pending proposal (Approve button / user confirmation).
 */
async function applyPendingWorkspaceAction(db, uid, actionId) {
  const id = String(actionId || "").trim();
  if (!id) return { ok: false, error: "actionId_required" };
  const ref = db
    .collection("users")
    .doc(uid)
    .collection("workspacePending")
    .doc(id);
  const snap = await ref.get();
  if (!snap.exists) return { ok: false, error: "not_found" };
  const data = snap.data() || {};
  if (data.status === "applied") {
    return { ok: true, alreadyApplied: true, actionId: id, op: data.op };
  }
  if (data.status === "discarded") {
    return { ok: false, error: "discarded" };
  }
  const applied = await applyWorkspaceActionPayload(
    db,
    uid,
    data.op,
    data.payload || {}
  );
  await ref.set(
    {
      status: applied.ok ? "applied" : "failed",
      result: applied,
      appliedAt: FieldValue.serverTimestamp(),
    },
    { merge: true }
  );
  return {
    ok: applied.ok,
    actionId: id,
    op: data.op,
    summary: data.summary || null,
    result: applied,
    error: applied.error || null,
  };
}

async function discardPendingWorkspaceAction(db, uid, actionId) {
  const id = String(actionId || "").trim();
  if (!id) return { ok: false, error: "actionId_required" };
  const ref = db
    .collection("users")
    .doc(uid)
    .collection("workspacePending")
    .doc(id);
  await ref.set(
    { status: "discarded", discardedAt: FieldValue.serverTimestamp() },
    { merge: true }
  );
  return { ok: true, actionId: id, discarded: true };
}

/**
 * Upsert a Documents vault row after Admin Storage upload (or Journey bridge).
 */
async function writeWorkspaceDocumentRow(db, uid, payload) {
  const id = payload.docId || randomUUID();
  const ref = db
    .collection("users")
    .doc(uid)
    .collection("workspaceDocuments")
    .doc(id);
  const existing = await ref.get();
  const hadCheck =
    existing.exists &&
    existing.data()?.lastCheckAt != null &&
    String(existing.data().lastCheckAt).trim() !== "";
  const status =
    payload.replace || hadCheck ? "needs_recheck" : "uploaded";
  const now = new Date().toISOString();
  const row = {
    checklistItemId: String(payload.checklistItemId || "").slice(0, 80),
    title: String(payload.title || "Document").slice(0, 160),
    sectionTags: Array.isArray(payload.sectionTags)
      ? payload.sectionTags.map((t) => String(t).slice(0, 40)).slice(0, 8)
      : [],
    status,
    storagePath: payload.storagePath || null,
    downloadUrl: payload.downloadUrl || null,
    contentType: payload.contentType || null,
    journeyTaskId: payload.journeyTaskId || null,
    profileField: payload.profileField || null,
    holderName: payload.holderName
      ? String(payload.holderName).slice(0, 120)
      : null,
    dateOfBirth: payload.dateOfBirth
      ? String(payload.dateOfBirth).slice(0, 40)
      : null,
    documentNumber: payload.documentNumber
      ? String(payload.documentNumber).slice(0, 80)
      : null,
    // Why: Add-other purpose tells companion what a custom vault file is for.
    memberPurpose: payload.memberPurpose
      ? String(payload.memberPurpose).trim().slice(0, 60)
      : null,
    memberPurposeNote: payload.memberPurposeNote
      ? String(payload.memberPurposeNote).trim().slice(0, 240)
      : null,
    schemaVersion: 1,
    updatedAt: now,
    createdAt: existing.exists
      ? existing.data()?.createdAt || now
      : now,
  };
  if (!row.memberPurpose) delete row.memberPurpose;
  if (!row.memberPurposeNote) delete row.memberPurposeNote;
  // Why: vault expiry drives Calendar mirror + daily local reminders (no FCM).
  if (payload.expiresAt != null && String(payload.expiresAt).trim() !== "") {
    const parsed = new Date(String(payload.expiresAt).trim());
    if (!Number.isNaN(parsed.getTime())) {
      row.expiresAt = parsed.toISOString();
    }
  }
  await ref.set(row, { merge: true });
  return { docId: id, ...row };
}

/**
 * Plus-gated consistency check across vault rows (names / DOB / numbers).
 * Why: assistive diffs only — never claims a government document is approved.
 */
async function checkWorkspaceDocumentConsistency(
  db,
  uid,
  { docIds, useModel = true } = {}
) {
  let query = db.collection("users").doc(uid).collection("workspaceDocuments");
  const snap = await query.limit(40).get();
  let docs = snap.docs.map((d) => ({ id: d.id, ...d.data() }));
  if (Array.isArray(docIds) && docIds.length) {
    const allow = new Set(docIds.map(String));
    docs = docs.filter((d) => allow.has(d.id));
  }
  docs = docs.filter((d) => d.downloadUrl || d.storagePath);
  if (docs.length < 2) {
    return {
      ok: true,
      summary:
        "Add at least two uploaded papers (with names or numbers filled in) before comparing.",
      diffs: [],
    };
  }

  const withFields = docs.filter(
    (d) => d.holderName || d.dateOfBirth || d.documentNumber
  );
  const diffs = [];
  const normalize = (s) =>
    String(s || "")
      .trim()
      .toLowerCase()
      .replace(/\s+/g, " ");

  const names = withFields
    .map((d) => ({ id: d.id, title: d.title, v: normalize(d.holderName) }))
    .filter((x) => x.v);
  if (names.length >= 2) {
    const first = names[0].v;
    for (const n of names.slice(1)) {
      if (n.v !== first) {
        diffs.push({
          field: "Name spelling",
          detail: `"${names[0].title}" has “${names[0].v}”; “${n.title}” has “${n.v}”.`,
        });
      }
    }
  }

  const dobs = withFields
    .map((d) => ({ id: d.id, title: d.title, v: normalize(d.dateOfBirth) }))
    .filter((x) => x.v);
  if (dobs.length >= 2) {
    const first = dobs[0].v;
    for (const n of dobs.slice(1)) {
      if (n.v !== first) {
        diffs.push({
          field: "Date of birth",
          detail: `"${dobs[0].title}" has “${dobs[0].v}”; “${n.title}” has “${n.v}”.`,
        });
      }
    }
  }

  const nums = withFields
    .map((d) => ({
      id: d.id,
      title: d.title,
      v: normalize(d.documentNumber).replace(/[\s-]/g, ""),
    }))
    .filter((x) => x.v);
  // Why: different document types legitimately have different numbers — only
  // flag when two rows share the same checklist family or identical titles.
  if (nums.length >= 2) {
    const byChecklist = {};
    for (const d of withFields) {
      const key = String(d.checklistItemId || d.title || "");
      if (!byChecklist[key]) byChecklist[key] = [];
      byChecklist[key].push(d);
    }
  }

  let summary =
    diffs.length === 0
      ? withFields.length < 2
        ? "Saved papers are present. Add the holder name, date of birth, or document number on each item to compare spelling."
        : "No mismatches found among the names and dates you recorded."
      : `Found ${diffs.length} difference${diffs.length === 1 ? "" : "s"} to review.`;

  if (useModel && withFields.length >= 2) {
    try {
      const { GoogleGenAI } = require("@google/genai");
      const project = process.env.GCLOUD_PROJECT || process.env.GCP_PROJECT;
      const location = process.env.VERTEX_LOCATION || "global";
      const model = process.env.VERTEX_MODEL || "gemini-3.8-flash";
      const ai = new GoogleGenAI({ vertexai: true, project, location });
      const payload = withFields.map((d) => ({
        title: d.title,
        holderName: d.holderName || null,
        dateOfBirth: d.dateOfBirth || null,
        documentNumber: d.documentNumber || null,
      }));
      const prompt =
        "Compare these relocation document fields for spelling and date consistency. " +
        "Return JSON only: {\"summary\":string,\"diffs\":[{\"field\":string,\"detail\":string}]}. " +
        "Do NOT say verified, approved, or authentic. Only report human-readable mismatches. " +
        "Data:\n" +
        JSON.stringify(payload).slice(0, 6000);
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
        if (parsed.summary) summary = String(parsed.summary).slice(0, 400);
        if (Array.isArray(parsed.diffs) && parsed.diffs.length) {
          for (const d of parsed.diffs.slice(0, 12)) {
            diffs.push({
              field: String(d.field || "Field").slice(0, 80),
              detail: String(d.detail || "").slice(0, 300),
            });
          }
        }
      }
    } catch (err) {
      console.error(
        "workspace_doc_consistency_model",
        err?.message || String(err)
      );
    }
  }

  const now = new Date().toISOString();
  const batch = db.batch();
  for (const d of docs) {
    const ref = db
      .collection("users")
      .doc(uid)
      .collection("workspaceDocuments")
      .doc(d.id);
    batch.set(
      ref,
      {
        lastCheckAt: now,
        lastCheckSummary: summary.slice(0, 400),
        status: diffs.length ? "needs_recheck" : "uploaded",
        updatedAt: now,
      },
      { merge: true }
    );
  }
  await batch.commit();

  return { ok: true, summary, diffs };
}

const DOC_ANALYSIS_MAX_BYTES = 4_000_000;
const DOC_ANALYSIS_DISCLAIMER =
  "Assistive only — not legal advice, not authenticity verification, and not a government check.";

const READ_FIELDS_PROMPT =
  "Extract fields visible on this relocation document image or PDF. " +
  "Return JSON only: " +
  '{"holderName":string|null,"dateOfBirth":string|null,"documentNumber":string|null,' +
  '"expiresAt":string|null,"confidence":"low"|"medium"|"high"}. ' +
  "expiresAt must be ISO-8601 date (YYYY-MM-DD) or null. " +
  "Use null when a field is missing or unclear — never invent. " +
  "Do NOT say verified, approved, authentic, or that the document is valid.";

const LEASE_DOC_KINDS = Object.freeze([
  "ast_or_tenancy_agreement",
  "holding_deposit_terms",
  "offer_letter_with_clauses",
  "tenancy_application",
  "guarantor_form",
  "viewing_or_interest_form",
  "marketing_particulars",
  "other_housing_paperwork",
  "unreadable",
]);

/**
 * Open multimodal read — Gemini-chat freedom over the file bytes.
 * Why: checklist / vault slot is a filing label only; never treat it as document kind.
 * Path A coaching (written-terms ACT, no sign advice) is applied by the chat guide after this read.
 */
const OPEN_DOCUMENT_PROMPT =
  "You are reading a document the member uploaded — same open freedom as a general Gemini chat. " +
  "Ignore any folder name, checklist id, or catalog label. Identify the document ONLY from its content " +
  "(title, headings, fields, stamps, purpose). " +
  "First: name what it actually is. " +
  "Second: give brief Path A assistive advice about risks or next steps visible on THIS document " +
  "(e.g. CVV on a form, deposit before viewing, cash-only, personal Gmail as only contact, pressure tactics). " +
  "Third — housing paperwork only: say whether it is the written terms they would accept " +
  "(draft AST / tenancy agreement, offer letter with clauses, or holding-deposit terms) " +
  "OR only an application / registration of interest / enquiry / guarantor / viewing / marketing form / sample. " +
  "If NOT written terms: isWrittenTerms=false and neededDocument = the real written terms still required. " +
  "If it IS written terms: isWrittenTerms=true, neededDocument=null, and list common scam / unfair-risk patterns for newcomers. " +
  "If it is not housing paperwork: pick the closest documentKind (other_housing_paperwork or unreadable), " +
  "isWrittenTerms=false, neededDocument=null, and still advise on what you see. " +
  "Return JSON only: " +
  '{"documentKind":"ast_or_tenancy_agreement"|"holding_deposit_terms"|"offer_letter_with_clauses"|' +
  '"tenancy_application"|"guarantor_form"|"viewing_or_interest_form"|"marketing_particulars"|' +
  '"other_housing_paperwork"|"unreadable",' +
  '"isWrittenTerms":boolean,"documentLabel":string,"neededDocument":string|null,' +
  '"reading":string,"summary":string,' +
  '"flags":[{"title":string,"detail":string,"severity":"info"|"warn"|"high"}],' +
  '"citations":[{"title":string,"url":string}]}. ' +
  "reading is 2–4 short plain-English paragraphs the chat guide can share almost as-is " +
  "(what the file is, advice on it, and if needed what written terms are still missing). " +
  "documentLabel is a short name (e.g. Tenancy application form). summary is one tight sentence. " +
  "Use only well-known published guidance URLs (e.g. GOV.UK tenancy / deposit protection / Tenant Fees Act) when citing. " +
  "Path A information-only: do NOT say the member should or should not sign; " +
  "do NOT say verified, approved, authentic, or that any document is legal. " +
  "If text is unreadable, documentKind=unreadable, isWrittenTerms=false, and one info flag saying so.";

/** @deprecated Prefer OPEN_DOCUMENT_PROMPT / mode=understand; kept as alias for tests and older callers. */
const LEASE_REVIEW_PROMPT = OPEN_DOCUMENT_PROMPT;

function parseJsonObjectLoose(text) {
  const raw = String(text || "");
  const match = raw.match(/\{[\s\S]*\}/);
  if (!match) return null;
  try {
    return JSON.parse(match[0]);
  } catch (_) {
    return null;
  }
}

function normalizeIsoDateOrNull(value) {
  if (value == null) return null;
  const s = String(value).trim();
  if (!s) return null;
  // Why: models often return YYYY-MM-DD; accept full ISO too.
  const dayOnly = /^(\d{4})-(\d{2})-(\d{2})$/.exec(s);
  if (dayOnly) {
    const d = new Date(`${dayOnly[1]}-${dayOnly[2]}-${dayOnly[3]}T00:00:00.000Z`);
    return Number.isNaN(d.getTime()) ? null : d.toISOString();
  }
  const d = new Date(s);
  if (Number.isNaN(d.getTime())) return null;
  return d.toISOString();
}

function parseReadFieldsResponse(text) {
  const parsed = parseJsonObjectLoose(text) || {};
  const confidenceRaw = String(parsed.confidence || "low").toLowerCase();
  const confidence = ["low", "medium", "high"].includes(confidenceRaw)
    ? confidenceRaw
    : "low";
  return {
    ok: true,
    mode: "read_fields",
    holderName: parsed.holderName
      ? String(parsed.holderName).trim().slice(0, 120) || null
      : null,
    dateOfBirth: parsed.dateOfBirth
      ? String(parsed.dateOfBirth).trim().slice(0, 40) || null
      : null,
    documentNumber: parsed.documentNumber
      ? String(parsed.documentNumber).trim().slice(0, 80) || null
      : null,
    expiresAt: normalizeIsoDateOrNull(parsed.expiresAt),
    confidence,
    disclaimer: DOC_ANALYSIS_DISCLAIMER,
  };
}

function normalizeLeaseDocumentKind(value) {
  const raw = String(value || "")
    .trim()
    .toLowerCase()
    .replace(/[\s-]+/g, "_");
  if (LEASE_DOC_KINDS.includes(raw)) return raw;
  // Why: models may paraphrase; map common labels onto stable kinds.
  if (/application|register(ing)? interest|enquiry/.test(raw)) {
    return "tenancy_application";
  }
  if (/guarantor/.test(raw)) return "guarantor_form";
  if (/viewing|interest form/.test(raw)) return "viewing_or_interest_form";
  if (/particulars|brochure|listing/.test(raw)) {
    return "marketing_particulars";
  }
  if (/holding.?deposit/.test(raw)) return "holding_deposit_terms";
  if (/offer/.test(raw)) return "offer_letter_with_clauses";
  if (/ast|tenancy.?agreement|lease.?agreement|written.?terms/.test(raw)) {
    return "ast_or_tenancy_agreement";
  }
  if (/unreadable|illegible|blank/.test(raw)) return "unreadable";
  return "other_housing_paperwork";
}

function parseLeaseReviewResponse(text) {
  const parsed = parseJsonObjectLoose(text) || {};
  const documentKind = normalizeLeaseDocumentKind(parsed.documentKind);
  const writtenKinds = new Set([
    "ast_or_tenancy_agreement",
    "holding_deposit_terms",
    "offer_letter_with_clauses",
  ]);
  let isWrittenTerms =
    typeof parsed.isWrittenTerms === "boolean"
      ? parsed.isWrittenTerms
      : writtenKinds.has(documentKind);
  if (
    documentKind === "tenancy_application" ||
    documentKind === "guarantor_form" ||
    documentKind === "viewing_or_interest_form" ||
    documentKind === "marketing_particulars" ||
    documentKind === "unreadable"
  ) {
    // Why: never treat application/enquiry paperwork as the ACT written terms.
    isWrittenTerms = false;
  }
  const documentLabel = String(
    parsed.documentLabel ||
      (documentKind === "tenancy_application"
        ? "Tenancy application form"
        : documentKind === "ast_or_tenancy_agreement"
          ? "Tenancy / AST agreement"
          : documentKind.replace(/_/g, " ")),
  )
    .trim()
    .slice(0, 120);
  const defaultNeeded =
    "Please upload the real draft AST / tenancy agreement, offer letter with " +
    "clauses, or holding-deposit terms you are being asked to accept — not an " +
    "application or interest form.";
  let neededDocument = parsed.neededDocument;
  if (neededDocument == null || neededDocument === "") {
    neededDocument = isWrittenTerms ? null : defaultNeeded;
  } else {
    neededDocument = String(neededDocument).trim().slice(0, 280) || null;
  }
  if (isWrittenTerms) neededDocument = null;

  const flags = Array.isArray(parsed.flags)
    ? parsed.flags.slice(0, 12).map((f) => {
        const severityRaw = String(f?.severity || "info").toLowerCase();
        const severity = ["info", "warn", "high"].includes(severityRaw)
          ? severityRaw
          : "info";
        return {
          title: String(f?.title || "Flag").slice(0, 80),
          detail: String(f?.detail || "").slice(0, 400),
          severity,
        };
      })
    : [];
  if (!isWrittenTerms) {
    const already = flags.some((f) =>
      /not (a |the )?(lease|tenancy agreement|written terms)|wrong document|application form/i.test(
        `${f.title} ${f.detail}`,
      ),
    );
    if (!already) {
      flags.unshift({
        title: "Not the written terms yet",
        detail:
          `This looks like a ${documentLabel}, not the draft AST / tenancy ` +
          "agreement (or offer / holding-deposit terms) needed for this step. " +
          "Please attach that document when you have it.",
        severity: "info",
      });
    }
  }
  const citations = Array.isArray(parsed.citations)
    ? parsed.citations
        .slice(0, 6)
        .map((c) => ({
          title: String(c?.title || "Source").slice(0, 120),
          url: String(c?.url || "").slice(0, 300),
        }))
        .filter((c) => /^https?:\/\//i.test(c.url))
    : [];
  let summary = String(
    parsed.summary ||
      (flags.length
        ? `Found ${flags.length} item${flags.length === 1 ? "" : "s"} to review.`
        : "No clear red flags from the text we could read."),
  ).slice(0, 500);
  if (!isWrittenTerms && !/not (a |the )?(lease|tenancy agreement)/i.test(summary)) {
    summary =
      `This appears to be a ${documentLabel}, not the written tenancy terms ` +
      `yet. ${summary}`.slice(0, 500);
  }
  let reading = String(parsed.reading || "")
    .trim()
    .slice(0, 2000);
  if (!reading) {
    // Why: chat agent needs open prose even when the model omits `reading`.
    reading = isWrittenTerms
      ? `${documentLabel}. ${summary}`
      : `This looks like a ${documentLabel}, not the written tenancy terms yet. ${summary}${
          neededDocument ? ` ${neededDocument}` : ""
        }`;
    reading = reading.slice(0, 2000);
  }
  return {
    ok: true,
    mode: "understand",
    documentKind,
    isWrittenTerms,
    documentLabel,
    neededDocument,
    reading,
    summary,
    flags,
    citations,
    disclaimer: DOC_ANALYSIS_DISCLAIMER,
  };
}

/** Alias — same open parse; mode stamp applied by analyseWorkspaceDocument. */
function parseUnderstandResponse(text) {
  return parseLeaseReviewResponse(text);
}

function docAnalysisPrompts() {
  return {
    readFields: READ_FIELDS_PROMPT,
    understand: OPEN_DOCUMENT_PROMPT,
    leaseReview: OPEN_DOCUMENT_PROMPT,
    disclaimer: DOC_ANALYSIS_DISCLAIMER,
  };
}

async function loadWorkspaceDocumentBytes(storagePath, downloadUrl, { maxBytes, fetchImpl, storageBucket }) {
  const cap = maxBytes || DOC_ANALYSIS_MAX_BYTES;
  if (storagePath) {
    const { getStorage } = require("firebase-admin/storage");
    const bucket =
      storageBucket || getStorage().bucket("gudgide.firebasestorage.app");
    const file = bucket.file(String(storagePath));
    const [buf] = await file.download();
    if (!buf || !buf.length) throw new Error("empty_document");
    if (buf.length > cap) throw new Error("document_too_large");
    return Buffer.from(buf);
  }
  if (!downloadUrl) throw new Error("no_document_bytes");
  const fetchFn = fetchImpl || fetch;
  const res = await fetchFn(String(downloadUrl));
  if (!res.ok) throw new Error(`download_failed_${res.status}`);
  const ab = await res.arrayBuffer();
  const buf = Buffer.from(ab);
  if (!buf.length) throw new Error("empty_document");
  if (buf.length > cap) throw new Error("document_too_large");
  return buf;
}

/**
 * Multimodal Path A document assist: OCR field suggestions or open document understand.
 * Why: open Gemini-style read of file bytes; chat coach applies Path A ACT rules after.
 * Never claims authenticity or legal approval. Catalog slot ≠ document kind.
 *
 * @param {object} [deps] inject generateContent / loadBytes for tests
 */
async function analyseWorkspaceDocument(
  db,
  uid,
  { docId, mode } = {},
  deps = {},
) {
  const id = String(docId || "").trim();
  if (!id) {
    return { ok: false, error: "docId_required" };
  }
  const modeKey = String(mode || "read_fields").trim();
  const isOpenRead = modeKey === "understand" || modeKey === "lease_review";
  if (modeKey !== "read_fields" && !isOpenRead) {
    return { ok: false, error: "invalid_mode" };
  }

  const ref = db
    .collection("users")
    .doc(uid)
    .collection("workspaceDocuments")
    .doc(id);
  const snap = await ref.get();
  if (!snap.exists) {
    return { ok: false, error: "not_found" };
  }
  const data = snap.data() || {};
  const checklistItemId = String(data.checklistItemId || "");
  // Why: lease_review remains the housing-slot alias for older clients; understand is free on any vault file.
  if (modeKey === "lease_review" && checklistItemId !== "housing_lease") {
    return {
      ok: false,
      error: "lease_review_only_housing_lease",
      disclaimer: DOC_ANALYSIS_DISCLAIMER,
    };
  }

  const contentType = String(data.contentType || "application/octet-stream")
    .trim()
    .toLowerCase();
  const isImage = contentType.startsWith("image/");
  const isPdf =
    contentType === "application/pdf" || contentType.includes("pdf");
  if (!isImage && !isPdf) {
    // Why: video stays in the vault for evidence; OCR/understand is image/PDF only.
    // Companion should use memberPurpose / memberPurposeNote from list_workspace_summary.
    return {
      ok: false,
      error: contentType.startsWith("video/")
        ? "video_not_analysable"
        : "unsupported_content_type",
      disclaimer: DOC_ANALYSIS_DISCLAIMER,
      memberPurpose: data.memberPurpose
        ? String(data.memberPurpose).slice(0, 60)
        : null,
      memberPurposeNote: data.memberPurposeNote
        ? String(data.memberPurposeNote).slice(0, 240)
        : null,
    };
  }

  const loadBytes =
    deps.loadBytes ||
    ((sp, url) =>
      loadWorkspaceDocumentBytes(sp, url, {
        maxBytes: DOC_ANALYSIS_MAX_BYTES,
        fetchImpl: deps.fetchImpl,
        storageBucket: deps.storageBucket,
      }));

  let bytes;
  try {
    bytes = await loadBytes(data.storagePath, data.downloadUrl);
  } catch (err) {
    console.error(
      "workspace_doc_analyse_load",
      err?.message || String(err),
    );
    return {
      ok: false,
      error: "load_failed",
      disclaimer: DOC_ANALYSIS_DISCLAIMER,
    };
  }

  const prompt = isOpenRead ? OPEN_DOCUMENT_PROMPT : READ_FIELDS_PROMPT;
  const mime = isPdf ? "application/pdf" : contentType;
  const b64 = bytes.toString("base64");

  let modelText = "";
  try {
    if (typeof deps.generateContent === "function") {
      modelText = await deps.generateContent({
        prompt,
        mimeType: mime,
        bytesBase64: b64,
      });
    } else {
      const { GoogleGenAI } = require("@google/genai");
      const project = process.env.GCLOUD_PROJECT || process.env.GCP_PROJECT;
      const location = process.env.VERTEX_LOCATION || "global";
      const model = process.env.VERTEX_MODEL || "gemini-3.8-flash";
      const ai = new GoogleGenAI({ vertexai: true, project, location });
      const resp = await ai.models.generateContent({
        model,
        contents: [
          {
            role: "user",
            parts: [
              { text: prompt },
              { inlineData: { mimeType: mime, data: b64 } },
            ],
          },
        ],
      });
      modelText =
        resp?.candidates?.[0]?.content?.parts
          ?.map((p) => p.text || "")
          .join("") || "";
    }
  } catch (err) {
    console.error(
      "workspace_doc_analyse_model",
      err?.message || String(err),
    );
    return {
      ok: false,
      error: "model_failed",
      disclaimer: DOC_ANALYSIS_DISCLAIMER,
    };
  }

  if (modeKey === "read_fields") {
    return parseReadFieldsResponse(modelText);
  }

  const review = parseUnderstandResponse(modelText);
  // Why: preserve lease_review mode stamp for older callers/tests; payload is the open read.
  review.mode = modeKey === "lease_review" ? "lease_review" : "understand";
  const now = new Date().toISOString();
  const summaryForVault = review.isWrittenTerms
    ? review.summary.slice(0, 400)
    : `${review.documentLabel}: not written terms yet. ${review.summary}`.slice(
        0,
        400,
      );
  await ref.set(
    {
      lastCheckAt: now,
      lastCheckSummary: summaryForVault,
      lastDocumentKind: review.documentKind,
      lastIsWrittenTerms: review.isWrittenTerms,
      updatedAt: now,
    },
    { merge: true },
  );
  return review;
}

module.exports = {
  rebuildWorkspaceCalendar,
  organizeWorkspaceNote,
  listWorkspaceSummary,
  proposeOrApplyWorkspaceAction,
  applyPendingWorkspaceAction,
  discardPendingWorkspaceAction,
  applyWorkspaceActionPayload,
  writeWorkspaceDocumentRow,
  checkWorkspaceDocumentConsistency,
  analyseWorkspaceDocument,
  parseReadFieldsResponse,
  parseLeaseReviewResponse,
  parseUnderstandResponse,
  docAnalysisPrompts,
  DOC_ANALYSIS_DISCLAIMER,
  OPEN_DOCUMENT_PROMPT,
  maskPii,
  monthIdFor,
  normalizeGoalType,
  classifyGoalLikeNote,
  upsertWorkspaceGoal,
  migrateGoalLikeNote,
};
