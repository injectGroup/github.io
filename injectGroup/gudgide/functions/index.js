/**
 * gudgide Cloud Functions
 * Why: Vertex Gemini agent grounded on GOV.UK/NHS corpus; HITL for personalised advice.
 */
const { onCall, onRequest, HttpsError } = require("firebase-functions/v2/https");
const { onDocumentCreated, onDocumentWritten } = require("firebase-functions/v2/firestore");
const { onSchedule } = require("firebase-functions/v2/scheduler");
const { defineSecret } = require("firebase-functions/params");
const { initializeApp } = require("firebase-admin/app");
const { getAuth } = require("firebase-admin/auth");
const { getFirestore, FieldValue, Timestamp } = require("firebase-admin/firestore");
const { getStorage } = require("firebase-admin/storage");
const { randomUUID } = require("crypto");
const { companionHintForMessage } = require("./lib/companionRouter");
const { AI_CONSENT_REQUIRED, decideAiConsent, memberAllowsAi } = require("./lib/aiConsent");
const {
  MEMBER_REPORT_RULES,
  memberReportRoomLabel,
  parseMemberReport,
  checkReportable,
  buildMemberReportCase,
} = require("./lib/memberReports");
const { parseAiReplyReport, buildAiReplyReportCase } = require("./lib/aiReplyReports");
const {
  AI_REVIEW_TIMEOUT_MS,
  buildMemberReviewPrompt,
  parseMemberReviewReply,
  isMemberReportForAiReview,
  parseStaffOutcome,
  withTimeout,
} = require("./lib/memberReviewDecisions");
const {
  ADVISORS_ENABLED,
  ADMIN_ASK_INSIGHTS_ENABLED,
} = require("./lib/featureFlags");
const staffInsightsTools = require("./lib/staffInsightsTools");
const { logAdminAgentTurn } = require("./lib/adminAgentAnalytics");
const { insertChatMessageRow } = require("./lib/chatBqStream");
const { runKeywordLayerBJob } = require("./lib/keywordLayerB");
const { runRelocationGapAggJob } = require("./lib/relocationGapAgg");
const { runWeeklyJourneyEnrichment } = require("./lib/journeyEnrichment");
const journeyRd = require("./lib/journeyRd");
const {
  PLUS_PRODUCT_ID,
  verifyAppleReceipt,
} = require("./lib/appleIap");
const {
  consumeAiAllowance,
  consumeOnboardingTurn,
  consumeSetupTurn,
  planAccessTier,
  peekAiAllowance,
  quotaMessage,
  recordGroundedUse,
  refundAiAllowance,
  refundSetupTurn,
} = require("./lib/aiQuota");
const { applyProfileEdit, buildSetupStatus } = require("./lib/profileEdit");
const {
  computeIdentityLevel,
  syncIdentityLevelForUid,
} = require("./lib/identityLevel");
const {
  retrieveSources,
  retrieveCommunityWisdom,
  lookupDirectory,
  loadAllowlist,
  filterCitations,
  filterSourcesByPathway,
  pathwayFallbackCitations,
  harvestReplyCitations,
} = require("./lib/corpus");
const {
  runVertexAgent,
  offlineAgentReply,
  LOCATION,
  MODEL,
  PROJECT,
} = require("./lib/vertexAgent");
const { GoogleGenAI } = require("@google/genai");
const { sanitizeOnboardingState } = require("./lib/onboardingActions");
const {
  loadPriorJourneyAnswersDigest,
  heuristicRelocationHints,
} = require("./lib/journeyProfileHarvest");
const {
  sanitizeRelocationMilestones,
  mergeRelocationMilestones,
  heuristicMilestonesFromText,
  closeMilestonesForVerifiedActTasks,
  scrubClosedLogisticsReminders,
} = require("./lib/relocationMilestones");
const {
  memberStatedActBooking,
  applyJourneyActCompletionGate,
  journeyActContractFor,
} = require("./lib/journeyActContracts");
const { runCorpusWatcher } = require("./lib/corpusWatcher");
const {
  COLLECTION: TOPIC_RESEARCH_COLLECTION,
  MANUAL_REFRESH_COOLDOWN_MS,
  findTopic,
  researchTopic,
  runDueTopicResearch,
} = require("./lib/topicResearch");
const diasporaBriefs = require("./lib/diasporaBriefs");
const {
  runDiasporaBriefWatch,
  MANUAL_WATCH_COOLDOWN_MS,
} = require("./lib/diasporaBriefWatch");
const {
  applyApproval,
  archiveKnowledgeVersion,
  buildControlMetadata,
} = require("./lib/documentControl");
const {
  insertKnowledgeVersionRow,
  exportKnowledgeVersionsToGcs,
} = require("./lib/knowledgeArchive");
const { upsertDocEmbedding } = require("./lib/embeddings");
const { upsertPartnerRule } = require("./lib/partnerRules");
const partnerCrm = require("./lib/partnerCrm");
const { sendPartnerRequest } = require("./lib/partnerOutreach");
const { testConnection: testPartnerConnection } = require("./lib/partnerConnection");
const { handlePartnerWebhook } = require("./lib/partnerWebhook");
const {
  applyDelta,
  emptySnapshot,
  PEER_POINTS,
  AI_ACCURATE_POINTS,
  AI_CONFLICT_POINTS,
  GOLD,
} = require("./lib/reputation");
const { planPublicProfileSync, nametagFromUser } = require("./lib/publicProfile");
const { reactionDocId, legacyReactionMatches } = require("./lib/chatReactions");
const { getAppGuide, normalizeAppActions } = require("./lib/siteGuide");
const {
  getAdminGuide,
  normalizeAdminAppActions,
} = require("./lib/adminSiteGuide");
const {
  autocompleteAddress,
  reverseGeocodeAddress,
} = require("./lib/places");
const {
  REPORTING_EMAIL,
  sendMail,
  verifySmtp,
} = require("./lib/mail");
const {
  buildRegistrationConfirmationEmail,
  buildLoginConfirmationEmail,
} = require("./lib/registrationEmailHtml");
const {
  buildSignupWelcomeEmail,
  buildOtpOpsReportEmail,
  buildSignupOpsReportEmail,
  buildPaymentOpsReportEmail,
  buildPaymentEmail,
  buildAlertEmail,
  buildMemberReportEmail,
  buildFeedbackOpsReportEmail,
  buildAccountDeletionCoolingOffEmail,
  buildAccountDeletionOpsReportEmail,
  buildPlanExpiryReminderEmail,
  buildMfaBackupCodesEmail,
} = require("./lib/brandedEmail");
const destinationLaunch = require("./lib/destinationLaunch");
const { parseDeletionSurvey } = require("./lib/deletionSurvey");
const { parseFeedbackCategory } = require("./lib/feedbackCategory");
const { resolvePathwayCopy } = require("./lib/registrationEmailHtml");
const {
  isRecentLogin,
  normalizeEmail,
  sendBrandedEmailChange,
  sendBrandedPasswordReset,
} = require("./lib/accountSecurityMail");
const { lookupEmailRegistered } = require("./lib/emailLookup");
const {
  assessVpnRisk,
  clientIpFromRequest,
} = require("./lib/vpnRisk");
const {
  rebuildWorkspaceCalendar,
  organizeWorkspaceNote,
  listWorkspaceSummary,
  proposeOrApplyWorkspaceAction,
  applyPendingWorkspaceAction,
  discardPendingWorkspaceAction,
  writeWorkspaceDocumentRow,
  checkWorkspaceDocumentConsistency,
  analyseWorkspaceDocument,
} = require("./lib/workspace");
const {
  createUserNotification,
  markNotificationsRead,
  deleteNotifications,
  clearUserNotificationsBySource,
} = require("./lib/notifications");
const {
  applyStrike,
  staffAlertReasonFor,
} = require("./lib/strikes");
const adminOps = require("./lib/adminOps");
const { enrichMessage: enrichKeywordLayerA } = require("./lib/keywordLayerA");
const { createAdminNotification } = require("./lib/adminNotifications");
const {
  resolveOpsEmailCategory,
  resolveOpsEmailRecipients,
} = require("./lib/opsEmailAlerts");
const {
  buildReplyNotification,
  decideReplyNotification,
  replyTargetId,
  threadRootIdForCount,
} = require("./lib/chatReply");
const {
  decideStaffPrivateAiNotification,
  buildStaffPrivateAiNotification,
  decideMemberPrivateAiAdminNotification,
  buildMemberPrivateAiAdminNotification,
  privateAiOwnerUid: privateAiOwnerUidFromNotify,
} = require("./lib/staffPrivateAiNotify");
const {
  buildMentionNotification,
  decideMentionNotifications,
} = require("./lib/chatMention");
const { expireLapsedPasses, remindExpiringPasses } = require("./lib/planExpiry");
const {
  scheduleAccountDeletion,
  cancelAccountDeletion,
  processScheduledAccountDeletions,
  adminEraseAccountNow,
  GRACE_DAYS,
} = require("./lib/accountDeletion");
const accountRights = require("./lib/accountRights");

initializeApp();
const db = getFirestore();

// Why: human advisors are hidden in v1 (see lib/featureFlags.js). Until they
// exist the AI must not promise one; copy lives here so both modes stay in one place.
const HUMAN_HANDOFF = ADVISORS_ENABLED
  ? {
      adviceText:
        "I am an AI and cannot give personalised immigration advice. Connecting you to a human adviser. Meanwhile, review official GOV.UK guidance using the citations below.",
      adviceChecklist: [
        "Use GOV.UK for general route facts only",
        "A human adviser will review your request",
      ],
      gapText:
        "I do not have a verified internal document for that regulatory question, " +
        "and I could not confirm it on an allowlisted official source. " +
        "An adviser is reviewing your case — please wait for a human follow-up. " +
        "Meanwhile, check GOV.UK visas guidance directly.",
      notifyTitle: "Advisor support opened",
      notifyBody:
        "We opened a human support ticket for your request. An adviser will follow up.",
    }
  : {
      adviceText:
        "I am an AI and cannot give personalised immigration advice. Please use the official GOV.UK guidance below. For your own circumstances, speak to an adviser regulated by the Immigration Advice Authority. Our support team has been notified of your question.",
      adviceChecklist: [
        "Use GOV.UK for general route facts only",
        "For your own case, use an adviser regulated by the Immigration Advice Authority",
      ],
      gapText:
        "I do not have a verified internal document for that regulatory question, " +
        "and I could not confirm it on an allowlisted official source. " +
        "Please check the official GOV.UK visas guidance directly, and use an " +
        "adviser regulated by the Immigration Advice Authority for your own case.",
      notifyTitle: "Support request opened",
      notifyBody:
        "We opened a support ticket for your request. Our team has been notified.",
    };

function quotaError(reason, creditsLeft = 0) {
  return new HttpsError("resource-exhausted", quotaMessage(reason), {
    reason,
    creditsLeft,
  });
}

/** Gmail App Password for team@gudgide.com (smtp.gmail.com). Never commit the value. */
const mailPass = defineSecret("MAIL_PASS");

/**
 * App Store Connect App-Specific Shared Secret for Plus receipt verify.
 * Why: never commit; set with `firebase functions:secrets:set APPLE_IAP_SHARED_SECRET`.
 */
const appleIapSharedSecret = defineSecret("APPLE_IAP_SHARED_SECRET");

/** Soft-fail mail so chat/payment flows never break on SMTP blips. */
async function safeSendMail(mailPassValue, payload) {
  try {
    return await sendMail({ mailPass: mailPassValue, ...payload });
  } catch (err) {
    console.error("branded_mail_failed", err?.message || String(err));
    return null;
  }
}

/**
 * Fan-out an ops report to admins who enabled that category on Staff settings.
 * Why: personal inboxes are the To list; team@ is SMTP identity + empty fallback.
 *
 * @returns {Promise<{ sent: boolean, recipients: string[] }>}
 */
async function deliverOpsEmail(mailPassValue, opts, branded, mailExtras = {}) {
  if (!mailPassValue || !branded) {
    return { sent: false, recipients: [] };
  }
  const category = resolveOpsEmailCategory(opts);
  const recipients = await resolveOpsEmailRecipients(db, opts);
  if (!recipients.length) {
    console.log(
      "ops_email_skipped",
      JSON.stringify({ category, reason: "no_recipients" })
    );
    return { sent: false, recipients: [] };
  }
  let anyOk = false;
  for (const to of recipients) {
    const meta = await safeSendMail(mailPassValue, {
      to,
      subject: branded.subject,
      text: branded.text,
      html: branded.html,
      attachments: branded.attachments,
      bccReporting: false,
      ...mailExtras,
    });
    if (meta) anyOk = true;
  }
  return { sent: anyOk, recipients };
}

async function notifyImportantAlert(mailPassValue, opts) {
  if (!mailPassValue) return null;
  const branded = buildAlertEmail(opts);
  const result = await deliverOpsEmail(mailPassValue, opts, branded);
  return result.sent ? result : null;
}

/**
 * Name and email for a member, read from their user doc. Staff mail only.
 * Why: the team must know who reported and who wrote the message. A failed
 * read logs a code and the report still goes out, using the email from the
 * sign-in token where we have it.
 */
async function loadMemberContact(uid, fallbackEmail = "") {
  const fallback = String(fallbackEmail || "").trim().toLowerCase();
  if (!uid) {
    return { uid: "", fullName: "", email: fallback, chatName: "Member" };
  }
  try {
    const snap = await db.collection("users").doc(uid).get();
    const data = snap.exists ? snap.data() || {} : {};
    const fullName = String(data.fullLegalName || "").trim();
    const email = String(data.email || fallback).trim().toLowerCase();
    // Why: same rule the chat uses for a member's name (community_chat_service.dart).
    const chatName = fullName || email.split("@")[0] || "Member";
    return { uid, fullName, email, chatName };
  } catch (err) {
    console.warn(
      "member_report_contact_read_failed",
      JSON.stringify({ uid, code: err?.code || "unknown" })
    );
    return { uid, fullName: "", email: fallback, chatName: fallback.split("@")[0] || "Member" };
  }
}

async function notifyMemberReport(mailPassValue, opts) {
  if (!mailPassValue) return null;
  const branded = buildMemberReportEmail(opts);
  const result = await deliverOpsEmail(
    mailPassValue,
    { kind: "member_report" },
    branded
  );
  return result.sent ? result : null;
}

const CONTACT_LEAK =
  /\b(\+?\d{10,}|\w+@\w+\.\w+|whatsapp|telegram|dm me)\b/i;
const {
  classifyPathAIntent,
  buildPathAGateResponse,
} = require("./lib/pathAIntentGate");
const { evaluateJourneyTaskAudit } = require("./lib/journeyTaskAudit");
const journeyFinalize = require("./lib/journeyFinalize");
const {
  evaluateVaultUploadMeta,
} = require("./lib/journeyProofDlp");
const {
  queryJourneyFunnelStuck,
} = require("./lib/journeyFunnelBq");

async function writeEscalation(uid, reason, snippet, mailPassValue, extra = {}) {
  const safeExtra =
    extra && typeof extra === "object" && !Array.isArray(extra) ? extra : {};
  const {
    documentId,
    collection,
    title,
    sourceUrl,
    plainEnglish,
    changeSummary,
    whatYouCanDo,
  } = safeExtra;
  // Why: denormalise ops (+ contact) so Safety can brief before opening CRM.
  let userSnapshot = null;
  const memberUid = uid && uid !== "anonymous" ? String(uid) : "";
  if (memberUid) {
    try {
      const customerSafe = require("./lib/customerSafe");
      const userSnap = await db.collection("users").doc(memberUid).get();
      if (userSnap.exists) {
        userSnapshot = customerSafe.buildTicketUserSnapshot(
          memberUid,
          userSnap.data() || {}
        );
      }
    } catch (err) {
      console.warn(
        "escalation_user_snapshot_failed",
        err?.message || String(err)
      );
    }
  }
  const ref = await db.collection("escalations").add({
    userId: uid || "anonymous",
    reason,
    transcriptSnippet: String(snippet || "").slice(0, 1500),
    status: "open",
    createdAt: FieldValue.serverTimestamp(),
    ...(userSnapshot ? { user: userSnapshot } : {}),
    ...(documentId ? { documentId: String(documentId) } : {}),
    ...(collection ? { collection: String(collection) } : {}),
    ...(title ? { title: String(title).slice(0, 300) } : {}),
    ...(sourceUrl ? { sourceUrl: String(sourceUrl).slice(0, 500) } : {}),
    ...(plainEnglish
      ? { plainEnglish: String(plainEnglish).slice(0, 1000) }
      : {}),
    ...(changeSummary
      ? { changeSummary: String(changeSummary).slice(0, 1500) }
      : {}),
    ...(whatYouCanDo
      ? { whatYouCanDo: String(whatYouCanDo).slice(0, 500) }
      : {}),
  });
  await notifyImportantAlert(mailPassValue, {
    kind: "escalation",
    reason,
    uid,
    snippet,
    escalationId: ref.id,
    documentId,
    title,
    sourceUrl,
    plainEnglish,
    changeSummary,
    whatYouCanDo,
  });
  await createAdminNotification(db, {
    type: "escalation",
    title: documentId ? "Knowledge / HITL escalation" : "HITL escalation",
    body: `${reason} · ${String(snippet || "").slice(0, 120)}`,
    deepLink: documentId
      ? "admin.knowledge.reviews"
      : "admin.safety.escalations",
    sourceId: `esc_${ref.id}`,
    // Why: Knowledge Reviews open marks this alert read by documentId.
    ...(documentId ? { documentId: String(documentId) } : {}),
  }).catch((err) =>
    console.warn("admin_notif_escalation_failed", err?.message || String(err))
  );
  // Why: member sees HITL open in-app; staff still get ops email above.
  if (uid && uid !== "anonymous") {
    await createUserNotification(db, {
      uid,
      type: "hitl_status",
      title: HUMAN_HANDOFF.notifyTitle,
      body: HUMAN_HANDOFF.notifyBody,
      // Why: team replies land in Private AI — open Chat, not Help FAQ.
      deepLink: "chat.home",
      sourceId: `escalation_${ref.id}`,
    }).catch((err) =>
      console.warn("notif_hitl_failed", err?.message || String(err))
    );
  }
  return ref.id;
}

async function closeOpenEscalationsForDocument(documentId, resolution, staffUid) {
  const id = String(documentId || "").trim();
  if (!id) return 0;
  // Why: filter status in memory to avoid a composite index on documentId+status.
  const snap = await db.collection("escalations").where("documentId", "==", id).get();
  const openDocs = snap.docs.filter((d) => {
    const status = String(d.data()?.status || "open");
    return status === "open" || status === "deferred";
  });
  if (!openDocs.length) return 0;
  const batch = db.batch();
  const now = FieldValue.serverTimestamp();
  for (const doc of openDocs) {
    batch.set(
      doc.ref,
      {
        status: resolution,
        resolvedAt: now,
        resolvedBy: staffUid || null,
        updatedAt: now,
      },
      { merge: true }
    );
  }
  await batch.commit();
  return openDocs.length;
}

async function requireStaffUid(request) {
  if (!request.auth?.uid) {
    throw new HttpsError("unauthenticated", "Sign in required");
  }
  const uid = request.auth.uid;
  const userSnap = await db.collection("users").doc(uid).get();
  const roles = userSnap.data()?.roles || [];
  const isStaff =
    roles.includes("staff") ||
    roles.includes("superAdmin") ||
    userSnap.data()?.isStaff === true;
  if (!isStaff) {
    throw new HttpsError("permission-denied", "Staff only");
  }
  return uid;
}

/** Staff gate for the partner CRM that also reports whether the caller is a super admin. */
async function requirePartnerAdmin(request) {
  const uid = await requireStaffUid(request);
  const userSnap = await db.collection("users").doc(uid).get();
  const roles = userSnap.data()?.roles || [];
  return { uid, isSuperAdmin: roles.includes("superAdmin") };
}

/** Run a partnerCrm operation and turn its PartnerError into the callable error the client sees. */
async function runPartnerCrm(operation, request) {
  const actor = await requirePartnerAdmin(request);
  try {
    return await operation(db, actor, request.data || {});
  } catch (e) {
    if (e instanceof partnerCrm.PartnerError) {
      throw new HttpsError(e.code, e.message, e.details);
    }
    console.error("partner_crm_failed", { operation: operation.name, message: e?.message || e });
    throw new HttpsError("internal", "Partner update failed");
  }
}

async function writeModerationFlag(uid, reason, text) {
  const ref = await db.collection("moderationFlags").add({
    userId: uid || "anonymous",
    roomId: "community",
    text: String(text || "").slice(0, 500),
    reason: reason || "contact_exfiltration",
    createdAt: FieldValue.serverTimestamp(),
    status: "open",
  });
  await createAdminNotification(db, {
    type: "moderation_flag",
    title: "New moderation flag",
    body: `${reason || "flag"} · ${String(text || "").slice(0, 120)}`,
    deepLink: "admin.safety.flags",
    sourceId: `flag_${ref.id}`,
  }).catch((err) =>
    console.warn("admin_notif_flag_failed", err?.message || String(err))
  );
  return ref.id;
}

/** Live rooms — keep in sync with Flutter `kDefaultChatRooms`. */
const ALLOWED_CHAT_ROOMS = new Set([
  "uk_general",
  "uk_launchpad",
  "uk_arrival",
  "uk_wealth",
  "ng_general",
  "ng_launchpad",
  "ng_arrival",
  "ng_wealth",
]);

/** Per-member Private AI — `pai_{uid}` (Flutter `privateAiRoomIdFor`). */
const PRIVATE_AI_ROOM_RE = /^pai_[A-Za-z0-9]+$/;

function isPrivateAiRoomId(roomId) {
  return PRIVATE_AI_ROOM_RE.test(String(roomId || ""));
}

function privateAiOwnerUid(roomId) {
  const id = String(roomId || "");
  if (!isPrivateAiRoomId(id)) return "";
  return id.slice(4);
}

function isAllowedChatRoomId(roomId) {
  const id = String(roomId || "");
  return ALLOWED_CHAT_ROOMS.has(id) || isPrivateAiRoomId(id);
}

/** Private AI welcome — keep in sync with Flutter `kPrivateAiIntroText`. */
const PRIVATE_AI_INTRO_TEXT =
  "This is your private chat with me — only you see it. " +
  "Nothing here is posted to the Community Lounge. " +
  "Like every gudgide AI guide, I can help with everything you can do in " +
  "the app — Journey, Discover, Workspace, Profile, membership, and more. " +
  "Prefer documents for leases so Stage 3 written-terms AI can review them " +
  "in Journey chat. Turn AI app help off in Settings any time. Ask for " +
  "anything you are trying to do.";

/** Community Lounge room ids — Plus required to write (mirrors firestore.rules). */
const LOUNGE_CHAT_ROOMS = new Set(["uk_general", "ng_general"]);

/** Soft-disabled legacy topic rooms (Lounge ids are live again). */
const LEGACY_CHAT_ROOMS = ["uk_visas", "uk_housing", "uk_healthcare"];

const ROOM_META = {
  uk_general: {
    corridor: "UK",
    topic: "general",
    macroPhase: "general",
    stageMin: 1,
    stageMax: 7,
    kind: "lounge",
  },
  uk_launchpad: {
    corridor: "UK",
    topic: "launchpad",
    macroPhase: "launchpad",
    stageMin: 1,
    stageMax: 3,
    kind: "journey",
  },
  uk_arrival: {
    corridor: "UK",
    topic: "arrival",
    macroPhase: "arrival",
    stageMin: 4,
    stageMax: 5,
    kind: "journey",
  },
  uk_wealth: {
    corridor: "UK",
    topic: "wealth",
    macroPhase: "wealth",
    stageMin: 6,
    stageMax: 7,
    educationOnly: true,
    kind: "journey",
  },
  ng_general: {
    corridor: "NG",
    topic: "general",
    macroPhase: "general",
    stageMin: 1,
    stageMax: 7,
    kind: "lounge",
  },
  ng_launchpad: {
    corridor: "NG",
    topic: "launchpad",
    macroPhase: "launchpad",
    stageMin: 1,
    stageMax: 3,
    kind: "journey",
  },
  ng_arrival: {
    corridor: "NG",
    topic: "arrival",
    macroPhase: "arrival",
    stageMin: 4,
    stageMax: 5,
    kind: "journey",
  },
  ng_wealth: {
    corridor: "NG",
    topic: "wealth",
    macroPhase: "wealth",
    stageMin: 6,
    stageMax: 7,
    educationOnly: true,
    kind: "journey",
  },
};

function stageNumberFromId(stageId) {
  const raw = String(stageId || "stage-1");
  const match = raw.match(/(\d+)/);
  if (!match) return 1;
  const n = Number(match[1]);
  if (!Number.isFinite(n) || n < 1) return 1;
  if (n > 7) return 7;
  return n;
}

/** Write if member stage ≥ room stageMin (home + mentor; not aspirational). */
async function assertCanWriteChatRoom(uid, roomId) {
  if (!isAllowedChatRoomId(roomId)) {
    throw new HttpsError("failed-precondition", "Chat room unavailable");
  }
  if (isPrivateAiRoomId(roomId)) {
    const owner = privateAiOwnerUid(roomId);
    if (owner === uid) {
      return { userStage: 1, meta: { kind: "private_ai", topic: "private_ai" } };
    }
    const staff = await authorIsStaff(uid);
    if (staff) {
      return { userStage: 1, meta: { kind: "private_ai", topic: "private_ai" } };
    }
    throw new HttpsError("permission-denied", "Private AI is for that member only");
  }
  const isLounge = LOUNGE_CHAT_ROOMS.has(roomId);
  // Why: Free interacts in Private AI only — Lounge + Journey need Plus
  // (firestore.rules mirrors this). Staff dual-hat does not gift community
  // chat without IAP. AI still burns starter/monthly credits.
  const planUserSnap = await db.collection("users").doc(uid).get();
  if (planAccessTier(planUserSnap.data() || {}, new Date()) !== "plus") {
    throw new HttpsError(
      "permission-denied",
      isLounge
        ? "Community Lounge is for gudgide Plus members"
        : "Journey chat rooms are for gudgide Plus members"
    );
  }
  const meta = ROOM_META[roomId] || {};
  const stageMin = Number(meta.stageMin || 1);
  let userStage = 1;
  try {
    const snap = await db.collection("journeys").doc(uid).get();
    if (snap.exists) {
      const data = snap.data() || {};
      userStage = stageNumberFromId(
        data.activeStageId || data.entryStageId || "stage-1"
      );
    } else {
      const userSnap = await db.collection("users").doc(uid).get();
      if (userSnap.exists) {
        userStage = stageNumberFromId(
          userSnap.data()?.journeyEntryStageId || "stage-1"
        );
      }
    }
  } catch (_) {
    userStage = 1;
  }
  if (userStage < stageMin) {
    throw new HttpsError(
      "permission-denied",
      `Available when you reach Stage ${stageMin}`
    );
  }
  return { userStage, meta };
}

/**
 * Why: clients cannot create `authorId: gudgide_ai` (rules require authorId == uid).
 * AI-first community replies must be written with Admin SDK.
 */
function normalizeCitations(raw) {
  if (!Array.isArray(raw)) return [];
  const out = [];
  for (const c of raw) {
    if (!c || typeof c !== "object") continue;
    const title = String(c.title || "Source").trim();
    const url = String(c.url || "").trim();
    if (!url) continue;
    out.push({
      title: title || "Source",
      url,
      stale: Boolean(c.stale),
    });
  }
  return out.slice(0, 8);
}

async function publishAiRoomMessage({
  roomId,
  text,
  corridor,
  topic,
  companion,
  citations,
  appActions,
  clientId,
  messageKind,
  contentId,
}) {
  if (!isAllowedChatRoomId(roomId)) return null;
  const body = String(text || "").trim();
  if (!body) return null;
  const meta = isPrivateAiRoomId(roomId)
    ? { corridor: corridor || "UK", topic: "private_ai", kind: "private_ai" }
    : ROOM_META[roomId] || {};
  const expireAt = Timestamp.fromDate(
    new Date(Date.now() + 30 * 24 * 60 * 60 * 1000)
  );
  const safeClientId =
    String(clientId || "").trim() ||
    `ai-reply-${Date.now()}-${Math.random().toString(36).slice(2, 8)}`;
  const cites = normalizeCitations(citations);
  const actions = normalizeAppActions(appActions);
  const kind = String(messageKind || "").trim();
  const briefId = String(contentId || "").trim();
  // Why: briefs reuse the same clientId per room so scheduler retries stay idempotent.
  if (kind && safeClientId) {
    const existing = await db
      .collection("chatRooms")
      .doc(roomId)
      .collection("messages")
      .where("clientId", "==", safeClientId)
      .limit(1)
      .get();
    if (!existing.empty) {
      const doc = existing.docs[0];
      if (doc.data()?.status === "active") {
        return { id: doc.id, clientId: safeClientId, reused: true };
      }
    }
  }
  const ref = await db
    .collection("chatRooms")
    .doc(roomId)
    .collection("messages")
    .add({
      authorId: "gudgide_ai",
      text: body,
      createdAt: FieldValue.serverTimestamp(),
      expireAt,
      status: "active",
      clientId: safeClientId,
      corridor: corridor || meta.corridor || null,
      topic: topic || meta.topic || null,
      fromAi: true,
      isSystem: false,
      skipAiAudit: true,
      helpfulCount: 0,
      verifiedCount: 0,
      citations: cites,
      appActions: actions,
      ...(kind ? { messageKind: kind } : {}),
      ...(briefId ? { contentId: briefId } : {}),
      authorNametag: {
        displayName: companion === "agency" ? "Agency Guide" : "gudgide AI",
        level: 0,
        tier: "member",
        trustScore: 99,
        topBadge: "Guide",
        photoUrl: "",
      },
    });
  return { id: ref.id, clientId: safeClientId };
}

async function withOptionalRoomPublish(
  roomId,
  payload,
  { corridor, topic, replyClientId } = {}
) {
  if (!roomId || !payload?.text) return payload;
  try {
    const published = await publishAiRoomMessage({
      roomId,
      text: payload.text,
      corridor,
      topic,
      companion: payload.companion,
      citations: payload.citations,
      appActions: payload.appActions,
      clientId: replyClientId,
    });
    if (published?.id) {
      return {
        ...payload,
        roomMessageId: published.id,
        replyClientId: published.clientId,
      };
    }
  } catch (e) {
    console.error("publish_ai_room_failed", e?.message || e);
  }
  return payload;
}

/**
 * Single Vertex Gemini agent for community + onboarding free-text.
 * Personas: general | agency (keyword hint required; model may override with reason).
 * Onboarding: stage machine stays on the client — LLM returns reply + extract only.
 */
exports.ragChat = onCall(
  {
    timeoutSeconds: 120,
    memory: "512MiB",
    secrets: [mailPass],
  },
  async (request) => {
    const surface = String(request.data?.surface || "community").toLowerCase();
    const isOnboarding = surface === "onboarding";
    // Why: the setup assistant is a private 1:1 helper — it never reads or
    // writes community rooms, and it is metered separately from starter credits.
    const isSetup = surface === "setup";
    // Why: Staff AI Guide knows Admin menus — never available to members.
    const isStaffOps = surface === "staff_ops";
    // Why: Ask Insights analyst — Insights privilege only; not the menu guide.
    const isStaffInsights = surface === "staff_insights";

    // Why: account fields are collected before Auth exists; community requires sign-in.
    if (!request.auth && !isOnboarding) {
      throw new HttpsError("unauthenticated", "Sign in required");
    }

    let staffOpsPrivileges = [];
    let staffOpsIsSuper = false;
    let insightsFilters = null;
    let adminAgentSessionId = null;
    if (isStaffOps || isStaffInsights) {
      const staffUid = await requireStaffUid(request);
      const staffDoc = (await db.collection("users").doc(staffUid).get()).data() || {};
      const roles = Array.isArray(staffDoc.roles) ? staffDoc.roles.map(String) : [];
      staffOpsIsSuper = roles.includes("superAdmin");
      staffOpsPrivileges = Array.isArray(staffDoc.adminPrivileges)
        ? staffDoc.adminPrivileges.map(String)
        : [
            "dashboard",
            "customers",
            "deletions",
            "feedback",
            "safety",
            "knowledge",
            "partners",
            "insights",
            "team",
          ];
      if (isStaffInsights) {
        if (!ADMIN_ASK_INSIGHTS_ENABLED) {
          throw new HttpsError(
            "failed-precondition",
            "Ask Insights is disabled"
          );
        }
        if (!staffOpsIsSuper && !staffOpsPrivileges.includes("insights")) {
          throw new HttpsError(
            "permission-denied",
            "Insights privilege required"
          );
        }
        const rawFilters = request.data?.insightsFilters;
        if (rawFilters && typeof rawFilters === "object") {
          insightsFilters = {
            corridor: rawFilters.corridor
              ? String(rawFilters.corridor).slice(0, 16)
              : null,
            lifecycle: rawFilters.lifecycle
              ? String(rawFilters.lifecycle).slice(0, 32)
              : null,
            timeframe: rawFilters.timeframe
              ? String(rawFilters.timeframe).slice(0, 8)
              : null,
          };
        }
        adminAgentSessionId = String(
          request.data?.adminAgentSessionId || `insights_${staffUid}`
        ).slice(0, 120);
      }
    }

    const message = String(request.data?.message || "").trim();
    if (!message) {
      throw new HttpsError("invalid-argument", "message required");
    }
    // Why: no AI call without the member's consent (Apple 5.1.2(i)). Checked
    // before the onboarding quota is spent or any Vertex cost is incurred.
    const consentUid = request.auth?.uid || null;
    let memberUserDoc = null;
    if (consentUid && !isOnboarding) {
      memberUserDoc =
        (await db.collection("users").doc(consentUid).get()).data() || null;
    }
    const storedConsent = memberUserDoc?.aiConsent ?? null;
    // Why: missing field defaults on — every persona may act until Settings off.
    const allowAppAgency = memberUserDoc?.aiAppAgencyEnabled !== false;
    const aiConsent = decideAiConsent({
      surface,
      attestedVersion: request.data?.aiConsentVersion,
      storedConsent,
    });
    if (!aiConsent.allowed) {
      throw new HttpsError("failed-precondition", AI_CONSENT_REQUIRED);
    }
    // Why: onboarding runs before sign-in, so anyone can call it. Cap it per
    // session and per IP before any Vertex cost is incurred.
    if (isOnboarding) {
      const gate = await consumeOnboardingTurn(db, {
        message,
        sessionId: String(request.data?.sessionId || "").slice(0, 80),
        rawRequest: request.rawRequest,
      });
      if (!gate.allowed) throw quotaError(gate.reason);
    }
    const roomIdRaw = String(request.data?.roomId || "").trim();
    const roomId =
      !isSetup && isAllowedChatRoomId(roomIdRaw) ? roomIdRaw : "";
    const stage = request.data?.stage
      ? String(request.data.stage)
      : undefined;
    const corridor = request.data?.corridor
      ? String(request.data.corridor)
      : undefined;
    const privateAiCorridor =
      String(corridor || "UK").toUpperCase() === "NG" ? "NG" : "UK";
    const roomMeta = roomId
      ? isPrivateAiRoomId(roomId)
        ? {
            corridor: privateAiCorridor,
            topic: "private_ai",
            macroPhase: "private_ai",
            stageMin: 1,
            stageMax: 7,
            kind: "private_ai",
          }
        : ROOM_META[roomId] || {}
      : {};
    const isPrivateAiThread = isPrivateAiRoomId(roomId);
    const replyClientId = String(request.data?.replyClientId || "").trim();
    const roomPublishOpts = { ...roomMeta, replyClientId };
    // Why: aspirational (future) macro rooms are read-only — no AI publish either.
    // Why: HITL/distress alerts must copy team@gudgide.com without failing chat.
    let mailPassValue = null;
    try {
      mailPassValue = mailPass.value();
    } catch (_) {
      mailPassValue = null;
    }
    const pathway = request.data?.pathway
      ? String(request.data.pathway)
      : undefined;
    const readinessStage = request.data?.readinessStage
      ? String(request.data.readinessStage)
      : undefined;
    const journeyEntryStageId = request.data?.journeyEntryStageId
      ? String(request.data.journeyEntryStageId)
      : undefined;
    const passportNationality = request.data?.passportNationality
      ? String(request.data.passportNationality)
      : undefined;
    const nationalities = Array.isArray(request.data?.nationalities)
      ? request.data.nationalities.map((c) => String(c)).filter(Boolean)
      : undefined;
    const travelPassportNationality = request.data?.travelPassportNationality
      ? String(request.data.travelPassportNationality)
      : passportNationality;
    const travelPassportNationalities = Array.isArray(
      request.data?.travelPassportNationalities,
    )
      ? request.data.travelPassportNationalities
          .map((c) => String(c))
          .filter(Boolean)
      : undefined;
    const currentResidenceCountry = request.data?.currentResidenceCountry
      ? String(request.data.currentResidenceCountry)
      : undefined;
    const destinationCountry = request.data?.destinationCountry
      ? String(request.data.destinationCountry)
      : undefined;
    const householdStatus = request.data?.householdStatus
      ? String(request.data.householdStatus)
      : undefined;
    const futureFamilySponsorship = request.data?.futureFamilySponsorship
      ? String(request.data.futureFamilySponsorship)
      : undefined;
    const locationContextNote = request.data?.locationContextNote
      ? String(request.data.locationContextNote)
      : undefined;
    const journeyTaskTitle = request.data?.journeyTaskTitle
      ? String(request.data.journeyTaskTitle)
      : undefined;
    const journeyTaskId = request.data?.journeyTaskId
      ? String(request.data.journeyTaskId)
      : undefined;
    const journeyTaskLearnBody = request.data?.journeyTaskLearnBody
      ? String(request.data.journeyTaskLearnBody).slice(0, 2000)
      : undefined;
    const journeyTaskKind = request.data?.journeyTaskKind
      ? String(request.data.journeyTaskKind).slice(0, 64)
      : undefined;
    const journeyPrimaryAction = request.data?.journeyPrimaryAction
      ? String(request.data.journeyPrimaryAction).slice(0, 80)
      : undefined;
    // Why: companion must see live Your answer / Notes (not chat Reply here).
    const journeyFormDraft =
      request.data?.journeyFormDraft != null
        ? String(request.data.journeyFormDraft).slice(0, 5000)
        : undefined;
    const journeyProcessMap = request.data?.journeyProcessMap
      ? String(request.data.journeyProcessMap).slice(0, 4000)
      : null;
    const journeyOpeningAskHint = request.data?.journeyOpeningAskHint
      ? String(request.data.journeyOpeningAskHint).slice(0, 400)
      : null;
    const journeyImpactAdvisory = request.data?.journeyImpactAdvisory
      ? String(request.data.journeyImpactAdvisory).slice(0, 2000)
      : null;
    const globalRelocationKeys = new Set([
      "highestQualification",
      "institution",
      "course",
      "grade",
      "jobTitle",
      "yearsExperience",
      "salaryAmount",
      "salaryCurrency",
      "targetJob",
      "englishScore",
      "professionalBody",
      "fundingSource",
      "openToOtherDestinations",
      "timelineNote",
      "otherNote",
    ]);
    // Why: hard-scope extract to this task so overview cannot persist salary/etc.
    const journeyCollectFields = Array.isArray(request.data?.journeyCollectFields)
      ? [
          ...new Set(
            request.data.journeyCollectFields
              .map((k) => String(k))
              .filter((k) => globalRelocationKeys.has(k))
          ),
        ]
      : [];
    const history = Array.isArray(request.data?.history)
      ? request.data.history
      : [];
    const authEvent =
      request.data?.authEvent && typeof request.data.authEvent === "object"
        ? Object.fromEntries(
            Object.entries(request.data.authEvent).map(([k, v]) => [
              String(k),
              String(v ?? ""),
            ])
          )
        : null;
    const onboardingState =
      surface === "onboarding"
        ? sanitizeOnboardingState(request.data?.onboardingState)
        : null;
    const uid = request.auth?.uid;

    let relocationProfile = null;
    let relocationMilestones = null;
    let priorJourneyAnswers = "";
    // Why: Journey + community + workspace all need known gaps so they never re-interview.
    if (uid && (surface === "journey" || surface === "community" || surface === "workspace")) {
      try {
        const userSnap = await db.collection("users").doc(uid).get();
        const userData = userSnap.exists ? userSnap.data() : null;
        const raw = userData?.relocationProfile || null;
        relocationProfile = {};
        if (raw && typeof raw === "object") {
          for (const [k, v] of Object.entries(raw)) {
            if (!globalRelocationKeys.has(k)) continue;
            const s = String(v ?? "").trim().slice(0, 500);
            if (s) relocationProfile[k] = s;
          }
        }
        relocationMilestones = sanitizeRelocationMilestones(
          userData?.relocationMilestones
        );
        if (surface === "journey") {
          const priorCtx = await loadPriorJourneyAnswersDigest(
            db,
            uid,
            journeyTaskId
          );
          priorJourneyAnswers = priorCtx.digest || "";
          // Why: fill empty profile keys from earlier task chats (e.g. overview career talk).
          relocationProfile = heuristicRelocationHints(
            priorJourneyAnswers,
            relocationProfile
          );
          const backfillMap = {};
          for (const [k, v] of Object.entries(relocationProfile)) {
            if (!globalRelocationKeys.has(k)) continue;
            const already =
              raw && typeof raw === "object" && String(raw[k] || "").trim();
            if (already) continue;
            const s = String(v ?? "").trim().slice(0, 500);
            if (s) backfillMap[k] = s;
          }
          // Why: provisional TB/VAC/interview windows from prior chat — Path A logistics only.
          // Skip keys whose act Journey steps are already verified (digest still mentions TB).
          const harvestedMilestones = heuristicMilestonesFromText(
            priorJourneyAnswers,
            relocationMilestones,
            { verifiedActTaskIds: priorCtx.verifiedActTaskIds || [] }
          );
          const milestoneBackfill = {};
          for (const [id, item] of Object.entries(harvestedMilestones)) {
            if (relocationMilestones[id]) continue;
            milestoneBackfill[id] = item;
          }
          // Why: verified TB/visa (and other act) steps must close milestones so
          // later cold-opens stop re-reminding sorted appointments.
          const closedFromVerified = closeMilestonesForVerifiedActTasks(
            {
              ...relocationMilestones,
              ...milestoneBackfill,
            },
            priorCtx.verifiedActTaskIds || []
          );
          // Always feed the closed map into the prompt (even when unchanged).
          relocationMilestones = closedFromVerified.milestones;
          const userPatch = {};
          if (Object.keys(backfillMap).length) {
            userPatch.relocationProfile = {
              ...backfillMap,
              updatedAt: FieldValue.serverTimestamp(),
            };
          }
          if (
            Object.keys(milestoneBackfill).length ||
            closedFromVerified.changed
          ) {
            userPatch.relocationMilestones = {
              ...closedFromVerified.milestones,
              updatedAt: FieldValue.serverTimestamp(),
            };
          }
          if (Object.keys(userPatch).length) {
            await db.collection("users").doc(uid).set(userPatch, { merge: true });
          }
        }
        if (!Object.keys(relocationProfile).length) relocationProfile = null;
        if (
          !relocationMilestones ||
          !Object.keys(relocationMilestones).length
        ) {
          relocationMilestones = null;
        }
      } catch (err) {
        console.error(
          "relocationProfile_read_failed",
          String(err?.message || err).slice(0, 300)
        );
      }
    }

    if (roomId && !isOnboarding && uid) {
      await assertCanWriteChatRoom(uid, roomId);
    }

    // Why: phone numbers and addresses are exactly what a member types to finish
    // setup; the exfiltration check protects shared rooms, which setup never uses.
    if (CONTACT_LEAK.test(message) && !isOnboarding && !isSetup) {
      // Why: contact leak is a strike trigger — applyStrike owns the flag row.
      let strikePlan = null;
      try {
        strikePlan = await applyStrike(db, uid, {
          reason: "contact_exfiltration",
          roomId: roomId || "community",
          text: message,
        });
      } catch (err) {
        console.error("applyStrike_ragChat_failed", err?.message || err);
        await writeModerationFlag(uid, "contact_exfiltration", message);
      }
      if (strikePlan?.counted) {
        const alertReason = staffAlertReasonFor(strikePlan.stage);
        if (alertReason) {
          await notifyImportantAlert(mailPassValue, {
            kind: "moderation",
            reason: alertReason,
            uid,
            snippet: message,
          }).catch(() => {});
        }
        await createUserNotification(db, {
          uid,
          type: "moderation",
          title: `Community strike ${strikePlan.strikeCount} of 3`,
          body: strikePlan.notice,
          deepLink: "chat.home",
          sourceId: `strike_${uid}_${strikePlan.strikeCount}`,
        }).catch((err) =>
          console.warn("notif_strike_failed", err?.message || String(err))
        );
      }
      return withOptionalRoomPublish(
        roomId,
        {
          mode: "moderation",
          companion: "general",
          hitl: false,
          text:
            strikePlan?.notice ||
            "Sharing contact details or moving conversations off-platform is not allowed. This has been flagged for review.",
          // Why: moderation replies are not immigration Q&A — no forced refs.
          citations: [],
          checklist: [],
          extract: null,
          toolsUsed: ["flag_moderation"],
          strike: strikePlan
            ? {
                counted: strikePlan.counted,
                strikeCount: strikePlan.strikeCount,
                stage: strikePlan.stage,
                banned: strikePlan.banned,
                trustScore: strikePlan.trustScore,
              }
            : null,
        },
        roomPublishOpts
      );
    }

    const pathA = classifyPathAIntent(message);
    if (pathA.kind) {
      const reason = pathA.kind;
      const escalationId = await writeEscalation(
        uid,
        reason,
        message,
        mailPassValue
      );
      return withOptionalRoomPublish(
        roomId,
        buildPathAGateResponse(HUMAN_HANDOFF, {
          reason,
          escalationId,
          // Why: Path A refusal already adds IAA; add pathway-scoped official
          // pages only when relevant — never the mixed worker+student pack.
          citations: pathwayFallbackCitations(pathway, message, { limit: 2 }),
        }),
        roomPublishOpts
      );
    }

    // Why: meter after the free early exits above (moderation, escalation) and
    // before retrieval + generation, which is where the cost is.
    let allowance = null;
    let setupTurnCounted = false;
    if (uid && isSetup) {
      const setupTurn = await consumeSetupTurn(db, uid, { message });
      if (!setupTurn.allowed) throw quotaError(setupTurn.reason);
      setupTurnCounted = true;
    } else if (uid && (isStaffOps || isStaffInsights)) {
      // Why: staff Guide / Ask Insights are ops tools — do not burn member AI credits.
      allowance = null;
    } else if (uid && !isOnboarding) {
      // Why: Journey companion is Stage 1 only for Free members (aiQuota.js).
      const journeyGate =
        surface === "journey" ? { taskId: journeyTaskId || null } : undefined;
      allowance = await consumeAiAllowance(db, uid, { journey: journeyGate });
      if (!allowance.allowed) {
        throw quotaError(allowance.reason, allowance.creditsLeft);
      }
    }

    const companionHint = companionHintForMessage(message);
    // Why: setup answers come from the member's own setup status, not the
    // regulatory corpus — skip retrieval (embedding + Firestore reads) entirely.
    // Staff Insights/Guide pull evidence via tools instead of preflight RAG.
    const retrieved =
      isSetup || isStaffOps || isStaffInsights
        ? {
            chunks: [],
            needsLiveVerify: false,
            hasFreshHit: false,
            anyStale: false,
            hasTier1: false,
            freshnessDays: null,
            isoControlBlock: "",
          }
        : await retrieveSources(db, { query: message, pathway });
    let seedChunks = retrieved.chunks;
    // Why: two-speed — live Search only on miss / expired volatility TTL.
    // Journey used to always enable Search; with JSON mime that often hit
    // MAX_TOKENS and returned an empty companion reply.
    // Why: live Search is about 7x a normal turn. Only Plus members with
    // grounding allowance left get it; onboarding and Free never do (they answer
    // from the verified corpus and flag anything stale as possibly outdated).
    const enableGoogleSearch =
      Boolean(allowance?.allowGrounding) && Boolean(retrieved.needsLiveVerify);
    if (enableGoogleSearch) {
      await recordGroundedUse(db, uid).catch((err) =>
        console.warn("record_grounded_use_failed", err?.message || String(err))
      );
    }
    // Why: merge harvested Journey wisdom for community + journey companion (cheap).
    if (surface === "community" || surface === "journey") {
      try {
        const wisdom = await retrieveCommunityWisdom(db, {
          query: message,
          limit: 4,
        });
        if (wisdom.length) {
          seedChunks = [...wisdom, ...seedChunks].slice(0, 8);
        }
      } catch (_) {
        /* non-fatal */
      }
    }

    const handlers = {
      retrieve_sources: async (args) => {
        const base = await retrieveSources(db, {
          ...(args || {}),
          pathway: (args && args.pathway) || pathway,
        });
        if (surface === "community" || surface === "journey") {
          const wisdom = await retrieveCommunityWisdom(db, {
            query: args?.query || message,
            limit: 3,
          });
          return {
            ...base,
            chunks: [...wisdom, ...(base.chunks || [])].slice(0, 8),
          };
        }
        return base;
      },
      lookup_directory: async (args) => ({
        listings: await lookupDirectory(db, args || {}),
      }),
      get_app_guide: async (args) => getAppGuide(args?.topic),
      get_admin_guide: async (args) => {
        if (!isStaffOps && !isStaffInsights) {
          return { ok: false, error: "unavailable" };
        }
        return getAdminGuide(args?.topic);
      },
      read_problem_clusters: async (args) => {
        if (!isStaffInsights) return { ok: false, error: "unavailable" };
        return staffInsightsTools.readProblemClusters(db, {
          ...(args || {}),
          corridor: args?.corridor || insightsFilters?.corridor,
        });
      },
      read_safety_flags: async (args) => {
        if (!isStaffInsights) return { ok: false, error: "unavailable" };
        return staffInsightsTools.readSafetyFlags(db, args || {});
      },
      read_journey_insights: async (args) => {
        if (!isStaffInsights) return { ok: false, error: "unavailable" };
        return staffInsightsTools.readJourneyInsights(db, {
          ...(args || {}),
          corridor: args?.corridor || insightsFilters?.corridor,
        });
      },
      read_journey_rd: async () => {
        if (!isStaffInsights) return { ok: false, error: "unavailable" };
        return staffInsightsTools.readJourneyRd(db);
      },
      read_journey_funnel: async (args) => {
        if (!isStaffInsights) return { ok: false, error: "unavailable" };
        return staffInsightsTools.readJourneyFunnel(args || {});
      },
      list_emerging_signals: async (args) => {
        if (!isStaffInsights) return { ok: false, error: "unavailable" };
        return staffInsightsTools.listEmergingSignals(db, args || {});
      },
      get_relocation_gap_aggregate: async (args) => {
        if (!isStaffInsights) return { ok: false, error: "unavailable" };
        return staffInsightsTools.getRelocationGapAggregate(db, args || {});
      },
      query_analytics_verified: async (args) => {
        if (!isStaffInsights) return { ok: false, error: "unavailable" };
        return staffInsightsTools.queryAnalyticsVerified(db, args || {});
      },
      propose_build_spec: async (args) => {
        if (!isStaffInsights) return { ok: false, error: "unavailable" };
        return staffInsightsTools.proposeBuildSpec(args || {});
      },
      propose_knowledge_review: async (args) => {
        if (!isStaffInsights) return { ok: false, error: "unavailable" };
        return staffInsightsTools.proposeKnowledgeReview(args || {});
      },
      create_escalation: async (args) => {
        const id = await writeEscalation(
          uid,
          args?.reason || "agent_escalation",
          args?.snippet || message,
          mailPassValue
        );
        return { escalationId: id };
      },
      flag_moderation: async (args) => {
        const id = await writeModerationFlag(
          uid,
          args?.reason || "contact_exfiltration",
          message
        );
        return { flagId: id };
      },
      propose_field_update: async (args) => {
        const field = String(args?.field || "").trim();
        const value = String(args?.value || "").trim();
        if (!field || !value) return { ok: false };
        return { ok: true, field, value };
      },
      list_workspace_summary: async () => {
        if (isOnboarding || !uid) {
          return { ok: false, error: "unavailable" };
        }
        return listWorkspaceSummary(db, uid);
      },
      analyse_workspace_document: async (args) => {
        if (isOnboarding || !uid) {
          return { ok: false, error: "unavailable" };
        }
        const docId = String(args?.docId || "").trim();
        const mode = String(args?.mode || "").trim();
        if (!docId || !mode) {
          return { ok: false, error: "docId_and_mode_required" };
        }
        try {
          const aiAllowed = await memberAllowsAi(db, uid, "workspace");
          const docAllowance = aiAllowed
            ? await consumeAiAllowance(db, uid)
            : { allowed: false, reason: "ai_consent_or_plan" };
          if (!docAllowance.allowed) {
            return {
              ok: false,
              error: docAllowance.reason || "ai_consent_or_plan",
            };
          }
          return await analyseWorkspaceDocument(db, uid, { docId, mode });
        } catch (err) {
          return {
            ok: false,
            error: String(err?.message || err || "analyse_failed").slice(0, 200),
          };
        }
      },
      propose_workspace_action: async (args) => {
        if (isOnboarding || !uid) {
          return { ok: false, error: "unavailable" };
        }
        // Why: Settings → AI app help off = advise only (no Workspace mutations).
        if (!isSetup && !allowAppAgency) {
          return {
            ok: false,
            error: "ai_app_agency_off",
            hint: "Member turned off AI app help in Settings — advise and deep-link only.",
          };
        }
        return proposeOrApplyWorkspaceAction(db, uid, args || {});
      },
    };

    // Why: setup status is read once per turn and never contains stored values.
    let setupStatus = null;
    if (isSetup && uid) {
      const userDoc =
        memberUserDoc ||
        (await db.collection("users").doc(uid).get()).data() ||
        {};
      setupStatus = buildSetupStatus(userDoc, {
        emailVerified:
          request.auth?.token?.email_verified === true ||
          userDoc.emailVerified === true,
      });
    }
    const profileChanges = [];
    // Why: setup always edits profile; other surfaces need AI app help on.
    const allowProfileEdit = Boolean(
      uid &&
        (isSetup ||
          (!isOnboarding &&
            !isStaffOps &&
            !isStaffInsights &&
            allowAppAgency))
    );
    handlers.update_profile_field = async (args) => {
      if (!allowProfileEdit) {
        return {
          ok: false,
          error: allowAppAgency ? "unavailable" : "ai_app_agency_off",
          hint: allowAppAgency
            ? null
            : "Member turned off AI app help in Settings — advise and deep-link only.",
        };
      }
      const result = await applyProfileEdit(db, uid, args || {});
      if (result.ok && result.applied) {
        profileChanges.push({ field: result.field, applied: true });
      }
      return result;
    };

    let agent;
    try {
      agent = await runVertexAgent(
        {
          message,
          surface,
          stage,
          companionHint,
          corridor,
          pathway,
          readinessStage,
          journeyEntryStageId,
          passportNationality: travelPassportNationality || passportNationality,
          nationalities,
          travelPassportNationality,
          travelPassportNationalities,
          currentResidenceCountry,
          destinationCountry,
          householdStatus,
          futureFamilySponsorship,
          locationContextNote,
          roomId,
          allowAppAgency:
            !isOnboarding &&
            !isStaffOps &&
            !isStaffInsights &&
            allowAppAgency,
          allowProfileEdit,
          roomContext: roomId
            ? [
                `room=${roomId}`,
                isPrivateAiThread
                  ? "PRIVATE AI thread (owner + staff) — same full-app agency as other personas when AI app help is on"
                  : null,
                allowAppAgency
                  ? "AI APP HELP ON — full in-app co-pilot for this member"
                  : "AI APP HELP OFF — advise + deep-link only; no profile/Workspace mutations",
                `phase=${roomMeta.macroPhase || roomMeta.topic || "unknown"}`,
                `stages=${roomMeta.stageMin || "?"}-${roomMeta.stageMax || "?"}`,
                roomMeta.educationOnly
                  ? "EDUCATION ONLY — no remittance products, marketplace pitches, or investment solicitation; general education on cross-border life and wealth only."
                  : null,
              ]
                .filter(Boolean)
                .join("; ")
            : null,
          history,
          seedChunks,
          authEvent,
          onboardingState,
          journeyTaskId,
          journeyTaskTitle,
          journeyTaskLearnBody,
          journeyTaskKind,
          journeyPrimaryAction,
          journeyFormDraft,
          journeyCollectFields,
          journeyProcessMap,
          journeyOpeningAskHint,
          journeyImpactAdvisory,
          relocationProfile,
          relocationMilestones,
          priorJourneyAnswers,
          enableGoogleSearch: isStaffInsights ? false : enableGoogleSearch,
          isoControlBlock: retrieved.isoControlBlock || "",
          hasFreshHit: Boolean(retrieved.hasFreshHit),
          setupStatus,
          insightsFilters,
        },
        handlers
      );
    } catch (err) {
      // Why: offline fallback hides Vertex outages — log full detail for ops.
      const vertexError = String(err?.message || err).slice(0, 500);
      console.error("vertex_agent_failed", vertexError);
      // Why: a failed generation must not cost the member a credit.
      if (allowance?.allowed) {
        await refundAiAllowance(db, uid).catch((refundErr) =>
          console.warn("ai_refund_failed", refundErr?.message || String(refundErr))
        );
      }
      if (setupTurnCounted) {
        await refundSetupTurn(db, uid).catch((refundErr) =>
          console.warn("setup_refund_failed", refundErr?.message || String(refundErr))
        );
      }
      agent = offlineAgentReply({
        message,
        companionHint,
        seedChunks,
        surface,
        authEvent,
        pathway,
      });
      // Why: onboarding must not fake the guide — the client shows Retry on
      // `unavailable` and keeps the user's input unsaved.
      if (!agent) {
        throw new HttpsError("unavailable", "onboarding_guide_unavailable");
      }
      agent.vertexError = vertexError;
    }

    // Why: do NOT dump every seedChunk. DO harvest links the reply actually
    // uses (model citations, URLs in prose, matching pathway-relevant seeds).

    if (retrieved.anyStale && agent.text && !/outdated|stale|refresh/i.test(agent.text)) {
      agent.text +=
        " Some indexed sources may be outdated — open the live GOV.UK / NHS links to confirm.";
    }

    const allowlist = await loadAllowlist(db);
    let citations = harvestReplyCitations({
      text: agent.text,
      existing: filterSourcesByPathway(
        filterCitations(agent.citations || [], allowlist),
        pathway,
        message
      ),
      seedChunks,
      pathway,
      query: message,
      allowlist,
      limit: 8,
    });

    // Why: ISO hallucination guardrail — KB miss + no allowlisted citations → HITL.
    const highStakes =
      retrieved.hasTier1 ||
      /\b(visa|fee|threshold|immigration|ukvi|salary|skilled worker)\b/i.test(
        message
      );
    const doubleMiss =
      !isOnboarding &&
      !isSetup &&
      highStakes &&
      !retrieved.hasFreshHit &&
      !citations.length &&
      !agent.hitl;
    if (doubleMiss) {
      const escalationId = await writeEscalation(
        uid,
        "knowledge_gap",
        message,
        mailPassValue
      );
      agent.hitl = true;
      agent.escalationId = escalationId;
      agent.text = HUMAN_HANDOFF.gapText;
      citations = pathwayFallbackCitations(pathway, message, { limit: 2 });
    }

    const controlDoc = seedChunks.find((c) => Number(c.isoTier) === 1) ||
      seedChunks[0] ||
      null;
    const documentControl = controlDoc
      ? {
          documentId: controlDoc.documentId || controlDoc.id || null,
          isoTier: controlDoc.isoTier || null,
          versionNumber: controlDoc.versionNumber || null,
          lastVerifiedAt: controlDoc.lastVerifiedAt || null,
          sourceUrl: controlDoc.url || controlDoc.sourceUrl || null,
          approvedBy: controlDoc.approvedBy || null,
        }
      : null;

    const verifiedBadge = retrieved.hasFreshHit
      ? {
          label: "Verified against internal KB",
          verifiedAt:
            seedChunks.find((c) => c.lastVerifiedAt)?.lastVerifiedAt || null,
          liveSearch: Boolean(enableGoogleSearch),
          isoTier: documentControl?.isoTier || null,
        }
      : {
          label: enableGoogleSearch
            ? "Live-verified (scoped search)"
            : "Corpus answer",
          verifiedAt: null,
          liveSearch: Boolean(enableGoogleSearch),
          isoTier: null,
        };

    // Why: only Journey may persist gap extracts; community/workspace stay read-only on profile.
    if (
      agent.extract &&
      typeof agent.extract === "object" &&
      (surface === "community" || surface === "workspace")
    ) {
      if (agent.extract.relocationProfile) {
        agent.extract = { ...agent.extract, relocationProfile: null };
      }
      if (agent.extract.relocationMilestones) {
        agent.extract = { ...agent.extract, relocationMilestones: null };
      }
    }

    // Why: Journey may persist any global gap key (volunteered early still carries forward).
    // Asking stays task-scoped via the prompt; persistence is what stops re-asks later.
    if (
      uid &&
      surface === "journey" &&
      agent.extract &&
      typeof agent.extract === "object" &&
      agent.extract.relocationProfile &&
      typeof agent.extract.relocationProfile === "object"
    ) {
      try {
        const patchMap = {};
        for (const [k, v] of Object.entries(agent.extract.relocationProfile)) {
          if (!globalRelocationKeys.has(k)) continue;
          const s = String(v ?? "").trim().slice(0, 500);
          if (s) patchMap[k] = s;
        }
        if (Object.keys(patchMap).length) {
          await db.collection("users").doc(uid).set(
            {
              relocationProfile: {
                ...patchMap,
                updatedAt: FieldValue.serverTimestamp(),
              },
            },
            { merge: true }
          );
        } else if (
          agent.extract.relocationProfile &&
          Object.keys(agent.extract.relocationProfile).length
        ) {
          agent.extract = { ...agent.extract, relocationProfile: null };
        }
      } catch (err) {
        console.error(
          "relocationProfile_merge_failed",
          String(err?.message || err).slice(0, 300)
        );
      }
    }

    // Why: Path A logistics milestones — invent booked only when the member
    // clearly stated a booking date/ref (or TB not-required) on an act step.
    if (
      uid &&
      surface === "journey" &&
      agent.extract &&
      typeof agent.extract === "object" &&
      agent.extract.relocationMilestones &&
      typeof agent.extract.relocationMilestones === "object"
    ) {
      try {
        const existing = sanitizeRelocationMilestones(relocationMilestones);
        const allowInventBooked = memberStatedActBooking(
          message,
          journeyTaskId
        );
        const merged = mergeRelocationMilestones(
          existing,
          agent.extract.relocationMilestones,
          { allowInventBooked }
        );
        const changed = JSON.stringify(existing) !== JSON.stringify(merged);
        if (changed && Object.keys(merged).length) {
          relocationMilestones = merged;
          await db.collection("users").doc(uid).set(
            {
              relocationMilestones: {
                ...merged,
                updatedAt: FieldValue.serverTimestamp(),
              },
            },
            { merge: true }
          );
        } else if (
          agent.extract.relocationMilestones &&
          Object.keys(agent.extract.relocationMilestones).length &&
          !changed
        ) {
          // Keep extract for client visibility even when no write.
        }
      } catch (err) {
        console.error(
          "relocationMilestones_merge_failed",
          String(err?.message || err).slice(0, 300)
        );
      }
    }

    // Why: act-contract steps cannot complete on citations alone.
    let stageCompleteOut = Boolean(agent.stageComplete);
    if (surface === "journey" && journeyActContractFor(journeyTaskId)) {
      const gated = applyJourneyActCompletionGate(agent, {
        taskId: journeyTaskId,
        milestones: relocationMilestones,
      });
      stageCompleteOut = gated.stageComplete;
      if (gated.gated) {
        console.info("journey_act_gate_blocked", {
          taskId: journeyTaskId,
        });
      }
    }

    // Why: model still invents IOM/TB bridges on FX after tb_test is CLOSED —
    // strip those sentences before the client persists companionHistory.
    let companionText = agent.text;
    if (surface === "journey" && companionText) {
      companionText = scrubClosedLogisticsReminders(companionText, {
        milestones: relocationMilestones,
        journeyTaskId,
      });
    }

    let adminSessionMeta = null;
    if (isStaffInsights && uid) {
      try {
        adminSessionMeta = await logAdminAgentTurn(db, {
          sessionId: adminAgentSessionId,
          adminUid: uid,
          surface: "staff_insights",
          prompt: message,
          responseSummary: companionText,
          toolsUsed: agent.toolsUsed || [],
          citations,
          filters: insightsFilters,
          model: agent.model || null,
        });
      } catch (err) {
        console.warn(
          "staff_insights_log_failed",
          err?.message || String(err)
        );
      }
    }

    return withOptionalRoomPublish(
      roomId,
      {
        mode: agent.hitl ? "hitl" : agent.offline ? "offline" : "rag",
        companion: agent.companion || companionHint,
        companionOverrideReason: agent.companionOverrideReason || null,
        text: companionText,
        checklist: agent.checklist || [],
        citations,
        appActions:
          isStaffOps || isStaffInsights
            ? normalizeAdminAppActions(agent.appActions, {
                privileges: staffOpsPrivileges,
                isSuperAdmin: staffOpsIsSuper,
              })
            : normalizeAppActions(agent.appActions),
        verifiedBadge,
        documentControl,
        hitl: Boolean(agent.hitl),
        stageComplete: stageCompleteOut,
        reopenBriefing: Boolean(agent.reopenBriefing),
        escalationId: agent.escalationId || null,
        extract: agent.extract || null,
        onboardingActions: Array.isArray(agent.onboardingActions)
          ? agent.onboardingActions
          : [],
        toolsUsed: agent.toolsUsed || [],
        proposals: Array.isArray(agent.proposals) ? agent.proposals : [],
        workspaceActions: Array.isArray(agent.workspaceActions)
          ? agent.workspaceActions
          : [],
        // Why: tells the client which fields the setup assistant just saved so
        // it reloads the profile and recomputes the identity percentage.
        profileChanges,
        freshness: {
          days: retrieved.freshnessDays,
          anyStale: retrieved.anyStale,
          hasTier1: Boolean(retrieved.hasTier1),
        },
        model: agent.model || null,
        // Why: surfaced only when Vertex fails so ops can see SERVICE_DISABLED / NOT_FOUND without log diving.
        vertexError: agent.vertexError || null,
        adminAgentSessionId: adminSessionMeta?.sessionId || null,
        adminAgentTurnId: adminSessionMeta?.turnId || null,
      },
      roomPublishOpts
    );
  }
);

/**
 * Strict onboarding VPN / proxy check (IP intel + optional GPS country mismatch).
 * Callable may be invoked before sign-in — auth is optional.
 */
exports.assessVpnRisk = onCall(
  {
    timeoutSeconds: 20,
    invoker: "public",
  },
  async (request) => {
    const gpsCountryIso = String(request.data?.gpsCountryIso || "")
      .trim()
      .toUpperCase();
    const clientIp = clientIpFromRequest(request);
    try {
      const result = await assessVpnRisk({
        clientIp,
        gpsCountryIso: gpsCountryIso || null,
      });
      return {
        vpnSuspected: result.vpnSuspected,
        reasons: result.reasons,
        ipCountry: result.ipCountry || null,
        gpsCountryIso: result.gpsCountryIso,
        lookupOk: result.lookupOk,
        // Why: never return raw client IP to the app — keep ops-only.
      };
    } catch (err) {
      console.error("assessVpnRisk_failed", err?.message || err);
      // Fail closed so attestation alone cannot bypass a broken check.
      return {
        vpnSuspected: true,
        reasons: ["lookup_error"],
        ipCountry: null,
        gpsCountryIso: gpsCountryIso || null,
        lookupOk: false,
      };
    }
  }
);

exports.moderateMessage = onCall(
  { secrets: [mailPass] },
  async (request) => {
    if (!request.auth) {
      throw new HttpsError("unauthenticated", "Sign in required");
    }
    const text = String(request.data?.text || "");
    const roomId = String(request.data?.roomId || "community");
    const flagged = CONTACT_LEAK.test(text);
    if (!flagged) {
      return { allowed: true, caution: null, strike: null };
    }
    const uid = request.auth.uid;
    let strikePlan;
    try {
      strikePlan = await applyStrike(db, uid, {
        reason: "contact_exfiltration",
        roomId,
        text,
      });
    } catch (err) {
      console.error("applyStrike_moderateMessage_failed", err?.message || err);
      await writeModerationFlag(uid, "contact_exfiltration", text);
      strikePlan = null;
    }
    let pass = null;
    try {
      pass = mailPass.value();
    } catch (_) {
      pass = null;
    }
    const alertReason =
      strikePlan?.counted
        ? staffAlertReasonFor(strikePlan.stage) || "contact_exfiltration"
        : "contact_exfiltration";
    if (!strikePlan?.counted || staffAlertReasonFor(strikePlan.stage)) {
      await notifyImportantAlert(pass, {
        kind: "moderation",
        reason: alertReason,
        uid,
        snippet: text,
      });
    }
    const notice =
      strikePlan?.notice ||
      "Sharing contact details off-platform is not allowed. This has been flagged for review.";
    await createUserNotification(db, {
      uid,
      type: "moderation",
      title: strikePlan?.counted
        ? `Community strike ${strikePlan.strikeCount} of 3`
        : "Message flagged for review",
      body: notice,
      deepLink: "chat.home",
      sourceId: `moderation_contact_${roomId}_${uid}`,
    }).catch((err) =>
      console.warn("notif_moderation_failed", err?.message || String(err))
    );
    if (strikePlan?.counted) {
      await createAdminNotification(db, {
        type: "moderation_strike",
        title: `Strike ${strikePlan.strikeCount} of 3`,
        body: notice.slice(0, 200),
        deepLink: "admin.safety.flags",
        sourceId: `strike_${uid}_${strikePlan.strikeCount}_${roomId}`,
      }).catch((err) =>
        console.warn("admin_notif_strike_failed", err?.message || String(err))
      );
    }
    return {
      allowed: false,
      caution: notice,
      strike: strikePlan
        ? {
            counted: strikePlan.counted,
            skipped: strikePlan.skipped,
            strikeCount: strikePlan.strikeCount,
            stage: strikePlan.stage,
            banned: strikePlan.banned,
            trustScore: strikePlan.trustScore,
          }
        : null,
    };
  }
);

/**
 * Member report on a chat message. Creates a case in the staff queue
 * (`escalations`) and emails team@gudgide.com. R7 (severe) also hides the
 * message for everyone and sends an urgent alert.
 */
exports.reportChatMessage = onCall({ secrets: [mailPass] }, async (request) => {
  if (!request.auth?.uid) {
    throw new HttpsError("unauthenticated", "Sign in required");
  }
  const parsed = parseMemberReport({
    data: request.data,
    reporterUid: request.auth.uid,
    allowedRooms: ALLOWED_CHAT_ROOMS,
  });
  if (!parsed.ok) {
    throw new HttpsError("invalid-argument", parsed.error);
  }
  const report = parsed.value;
  const messageRef = db
    .collection("chatRooms")
    .doc(report.roomId)
    .collection("messages")
    .doc(report.messageId);
  const messageSnap = await messageRef.get();
  const reportable = checkReportable({
    target: messageSnap.exists ? messageSnap.data() : undefined,
    reporterUid: report.reporterUid,
  });
  if (!reportable.ok) {
    throw new HttpsError("failed-precondition", reportable.error);
  }

  const targetAuthorId = String(messageSnap.data()?.authorId || "");
  const caseDoc = buildMemberReportCase(
    report,
    targetAuthorId,
    String(messageSnap.data()?.text || "")
  );
  // Why: dual-hat staff who recently posted in the same room cannot self-resolve.
  let needsSuperAdminReview = false;
  try {
    const dual = await adminOps.markDualHatConflictIfNeeded(db, report.reporterUid, {
      roomId: report.roomId,
      targetUid: targetAuthorId,
    });
    needsSuperAdminReview = dual.flagged === true;
  } catch (_) {
    needsSuperAdminReview = false;
  }

  const caseRef = db.collection("escalations").doc(caseDoc.caseId);
  try {
    await caseRef.create({
      ...caseDoc.doc,
      needsSuperAdminReview,
      createdAt: FieldValue.serverTimestamp(),
    });
  } catch (err) {
    // Why: gRPC ALREADY_EXISTS (6) means this member already reported this message.
    if (err?.code === 6) {
      return { reportId: caseDoc.caseId, duplicate: true, hidden: false };
    }
    throw err;
  }

  if (report.severe) {
    await messageRef.update({
      status: "hidden",
      hiddenReason: "member_report_severe",
      hiddenAt: FieldValue.serverTimestamp(),
    });
  }

  await createAdminNotification(db, {
    type: "member_report",
    title: report.severe
      ? "Severe member report"
      : "New member report",
    body: `${MEMBER_REPORT_RULES[report.ruleId]?.label || report.ruleId} · room ${report.roomId}`,
    deepLink: "admin.safety.reports",
    sourceId: `report_${caseDoc.caseId}`,
  }).catch((err) =>
    console.warn("admin_notif_report_failed", err?.message || String(err))
  );

  let pass = null;
  try {
    pass = mailPass.value();
  } catch (_) {
    pass = null;
  }
  if (pass) {
    const messageData = messageSnap.data() || {};
    const [reporter, reported] = await Promise.all([
      loadMemberContact(report.reporterUid, request.auth.token?.email),
      loadMemberContact(targetAuthorId),
    ]);
    // Why: the name in chat is what the team sees on screen, so prefer it when present.
    const nametagName = String(messageData.authorNametag?.displayName || "").trim();
    await notifyMemberReport(pass, {
      severe: report.severe,
      ruleLabel: MEMBER_REPORT_RULES[report.ruleId]?.label || report.ruleId,
      roomLabel: memberReportRoomLabel(report.roomId),
      reporter,
      reported: { ...reported, chatName: nametagName || reported.chatName },
      messageText: String(messageData.text || ""),
      note: report.note,
      ticketId: caseDoc.caseId,
      reportedAt: new Date(),
    });
  }

  return { reportId: caseDoc.caseId, duplicate: false, hidden: report.severe };
});

/**
 * One model call for a reported message. Returns the parsed keep/hide reply.
 */
async function runMemberReviewModel(input) {
  const ai = new GoogleGenAI({ vertexai: true, project: PROJECT, location: LOCATION });
  const response = await ai.models.generateContent({
    model: MODEL,
    contents: buildMemberReviewPrompt(input),
    config: {
      temperature: 0,
      maxOutputTokens: 256,
      responseMimeType: "application/json",
    },
  });
  return parseMemberReviewReply(String(response?.text || ""));
}

/**
 * AI first pass on a member report: keep the message visible, or hide it
 * pending staff review. Staff see the decision in the admin dashboard and can
 * override it. The model never applies strikes or bans.
 * Why: a failed, slow or unclear answer keeps the message visible and the case
 * still goes to staff, so a model outage cannot hide chat silently.
 */
exports.reviewMemberReport = onDocumentCreated(
  "escalations/{caseId}",
  async (event) => {
    const snap = event.data;
    if (!snap) return;
    const caseData = snap.data() || {};
    if (!isMemberReportForAiReview(caseData)) return;

    const caseId = event.params.caseId;
    const messageRef = db
      .collection("chatRooms")
      .doc(caseData.roomId)
      .collection("messages")
      .doc(caseData.messageId);
    const messageSnap = await messageRef.get();
    if (!messageSnap.exists || messageSnap.data()?.status !== "active") {
      await snap.ref.update({
        aiReview: {
          status: "skipped",
          reason: "message_not_active",
          reviewedAt: FieldValue.serverTimestamp(),
        },
      });
      return;
    }

    let parsed;
    try {
      parsed = await withTimeout(
        runMemberReviewModel({
          ruleLabel: caseData.ruleLabel || caseData.ruleId,
          reporterNote: caseData.note,
          messageText: messageSnap.data()?.text,
        }),
        AI_REVIEW_TIMEOUT_MS
      );
    } catch (err) {
      parsed = { ok: false, error: String(err?.code || err?.name || "model_error") };
    }
    if (!parsed.ok) {
      console.warn("member_report_ai_review_failed", JSON.stringify({ caseId, code: parsed.error }));
      await snap.ref.update({
        aiReview: {
          status: "failed",
          error: parsed.error,
          reviewedAt: FieldValue.serverTimestamp(),
        },
      });
      return;
    }

    // Why: staff may have decided while the model was running; their call wins.
    const latest = await snap.ref.get();
    const staffDecidedFirst = Boolean(latest.data()?.staffDecision);
    const shouldHide = parsed.decision === "hide" && !staffDecidedFirst;
    if (shouldHide) {
      await messageRef.update({
        status: "hidden",
        hiddenReason: "ai_review",
        hiddenAt: FieldValue.serverTimestamp(),
      });
    }
    await snap.ref.update({
      aiReview: {
        status: "ok",
        decision: parsed.decision,
        reason: parsed.reason,
        applied: shouldHide,
        model: MODEL,
        reviewedAt: FieldValue.serverTimestamp(),
      },
    });
    console.log(
      "member_report_ai_review",
      JSON.stringify({ caseId, decision: parsed.decision, applied: shouldHide })
    );
  }
);

/**
 * Staff: confirm or override the visibility of a reported chat message, and
 * close the member report. The decision is stored on the case with the staff
 * member's uid and time.
 */
exports.setMemberReportOutcome = onCall(async (request) => {
  const uid = await requireStaffUid(request);
  const parsed = parseStaffOutcome(request.data);
  if (!parsed.ok) {
    throw new HttpsError("invalid-argument", parsed.error);
  }
  const { caseId, action, note, messageStatus } = parsed.value;

  const caseRef = db.collection("escalations").doc(caseId);
  const caseSnap = await caseRef.get();
  if (!caseSnap.exists) {
    throw new HttpsError("not-found", "Case not found");
  }
  const caseData = caseSnap.data() || {};
  if (caseData.kind !== "member_report") {
    throw new HttpsError("failed-precondition", "Not a member report");
  }
  if (!caseData.roomId || !caseData.messageId) {
    throw new HttpsError("failed-precondition", "Case has no message");
  }

  const messageRef = db
    .collection("chatRooms")
    .doc(caseData.roomId)
    .collection("messages")
    .doc(caseData.messageId);
  const messageSnap = await messageRef.get();
  if (messageSnap.exists) {
    await messageRef.update(
      messageStatus === "hidden"
        ? {
            status: "hidden",
            hiddenReason: "staff_override",
            hiddenAt: FieldValue.serverTimestamp(),
          }
        : {
            status: "active",
            hiddenReason: FieldValue.delete(),
            hiddenAt: FieldValue.delete(),
          }
    );
  }
  await caseRef.update({
    status: "reviewed",
    staffDecision: { action, note, by: uid, at: FieldValue.serverTimestamp() },
  });
  console.log(
    "member_report_staff_outcome",
    JSON.stringify({ caseId, action, by: uid, messageFound: messageSnap.exists })
  );
  return { ok: true, action, messageFound: messageSnap.exists };
});

/**
 * Member report on an AI guide reply. The reply is not a chat-room message, so
 * the app sends its text; the case lands in the same staff queue as member
 * reports and emails the team.
 */
exports.reportAiReply = onCall({ secrets: [mailPass] }, async (request) => {
  if (!request.auth?.uid) {
    throw new HttpsError("unauthenticated", "Sign in required");
  }
  const parsed = parseAiReplyReport({
    data: request.data,
    reporterUid: request.auth.uid,
  });
  if (!parsed.ok) {
    throw new HttpsError("invalid-argument", parsed.error);
  }
  const caseDoc = buildAiReplyReportCase(parsed.value);
  try {
    await db.collection("escalations").doc(caseDoc.caseId).create({
      ...caseDoc.doc,
      createdAt: FieldValue.serverTimestamp(),
    });
  } catch (err) {
    // Why: gRPC ALREADY_EXISTS (6) means this member already reported this reply.
    if (err?.code === 6) return { reportId: caseDoc.caseId, duplicate: true };
    throw err;
  }

  let pass = null;
  try {
    pass = mailPass.value();
  } catch (_) {
    pass = null;
  }
  await notifyImportantAlert(pass, {
    kind: "ai_reply_report",
    reason: parsed.value.reason,
    uid: parsed.value.reporterUid,
    snippet: parsed.value.replyText,
    escalationId: caseDoc.caseId,
  });
  await createAdminNotification(db, {
    type: "ai_reply_report",
    title: "AI reply reported",
    body: `${parsed.value.reason} · ${String(parsed.value.replyText || "").slice(0, 120)}`,
    deepLink: "admin.safety.reports",
    sourceId: `report_${caseDoc.caseId}`,
  }).catch((err) =>
    console.warn("admin_notif_ai_reply_failed", err?.message || String(err))
  );

  return { reportId: caseDoc.caseId, duplicate: false };
});

/**
 * Mark in-app notifications read (owner only). Safe unreadCount decrement.
 */
exports.markNotificationsRead = onCall(async (request) => {
  if (!request.auth?.uid) {
    throw new HttpsError("unauthenticated", "Sign in required");
  }
  const ids = Array.isArray(request.data?.ids) ? request.data.ids : [];
  const all = Boolean(request.data?.all);
  try {
    const result = await markNotificationsRead(db, request.auth.uid, {
      ids,
      all,
    });
    // Why: country_launch campaign stats need delivery.seenAt when the member
    // opens the inbox item — mirror without blocking mark-read on failure.
    try {
      const col = db
        .collection("users")
        .doc(request.auth.uid)
        .collection("notifications");
      let docs = [];
      if (all) {
        const snap = await col
          .where("type", "==", "country_launch")
          .limit(40)
          .get();
        docs = snap.docs;
      } else if (ids.length) {
        const snaps = await Promise.all(
          ids.map((id) => col.doc(String(id)).get())
        );
        docs = snaps.filter((s) => s.exists);
      }
      await destinationLaunch.mirrorCountryLaunchSeen(
        db,
        request.auth.uid,
        docs
      );
    } catch (mirrorErr) {
      console.warn(
        "country_launch_seen_mirror_failed",
        mirrorErr?.message || String(mirrorErr)
      );
    }
    return result;
  } catch (err) {
    console.error("mark_notifications_read_failed", err?.message || String(err));
    throw new HttpsError("internal", err?.message || "mark_read_failed");
  }
});

/**
 * Delete in-app notification rows (owner only). Decrements unread when needed.
 */
exports.deleteNotifications = onCall(async (request) => {
  if (!request.auth?.uid) {
    throw new HttpsError("unauthenticated", "Sign in required");
  }
  const ids = Array.isArray(request.data?.ids) ? request.data.ids : [];
  try {
    return await deleteNotifications(db, request.auth.uid, { ids });
  } catch (err) {
    console.error("delete_notifications_failed", err?.message || String(err));
    throw new HttpsError("internal", err?.message || "delete_failed");
  }
});

/**
 * Notify invitee when a dossier share invite is created (client writes invite docs).
 */
exports.onDossierInviteCreated = onDocumentCreated(
  "dossierInvites/{shareId}",
  async (event) => {
    const snap = event.data;
    if (!snap) return;
    const data = snap.data() || {};
    const email = String(data.inviteeEmail || "")
      .trim()
      .toLowerCase();
    if (!email) return;
    const ownerLabel = String(data.ownerLabel || "A gudgide member").trim();
    const shareId = event.params.shareId;
    let inviteeUid = null;
    try {
      const user = await getAuth().getUserByEmail(email);
      inviteeUid = user.uid;
    } catch (_) {
      // Invitee may not have an account yet — skip inbox until they register.
      return;
    }
    await createUserNotification(db, {
      uid: inviteeUid,
      type: "dossier_invite",
      title: "Dossier invite",
      body: `${ownerLabel} shared a relocation dossier with you.`,
      deepLink: "journey.dossier",
      sourceId: `dossier_invite_${shareId}`,
    }).catch((err) =>
      console.warn("notif_dossier_invite_failed", err?.message || String(err))
    );
  }
);

exports.escalateHitl = onCall({ secrets: [mailPass] }, async (request) => {
  if (!request.auth) {
    throw new HttpsError("unauthenticated", "Sign in required");
  }
  const reason = String(request.data?.reason || "user_request");
  let pass = null;
  try {
    pass = mailPass.value();
  } catch (_) {
    pass = null;
  }
  const escalationId = await writeEscalation(
    request.auth.uid,
    reason,
    request.data?.snippet || "",
    pass
  );
  return { escalationId };
});

const crypto = require("crypto");

function hashOtp(code) {
  return crypto.createHash("sha256").update(String(code)).digest("hex");
}

function generateOtp() {
  return String(Math.floor(100000 + Math.random() * 900000));
}

/**
 * Emails a 6-digit registration confirmation number via Gmail SMTP.
 * Secret: MAIL_PASS. Customer gets branded OTP; team@ gets a separate ops report
 * (not a BCC replica; confirmation code omitted from ops mail).
 * debugCode is returned only when OTP_RETURN_CODE=true (local development).
 */
exports.sendRegistrationOtp = onCall(
  {
    secrets: [mailPass],
    timeoutSeconds: 30,
  },
  async (request) => {
    if (!request.auth) {
      throw new HttpsError("unauthenticated", "Sign in required");
    }
    const uid = request.auth.uid;
    const email = String(
      request.data?.email || request.auth.token.email || ""
    )
      .trim()
      .toLowerCase();
    if (!email) {
      throw new HttpsError("invalid-argument", "email required");
    }

    const code = generateOtp();
    const expiresAt = Date.now() + 15 * 60 * 1000;
    const pathway = String(request.data?.pathway || "other")
      .trim()
      .toLowerCase() || "other";
    const firstName = String(request.data?.firstName || "")
      .trim()
      .split(/\s+/)[0];
    const corridor = String(request.data?.corridor || "").trim();
    await db.collection("emailOtps").doc(uid).set({
      hash: hashOtp(code),
      email,
      purpose: "registration",
      pathway,
      corridor,
      expiresAt,
      createdAt: FieldValue.serverTimestamp(),
    });

    let emailed = false;
    let mailMeta = null;
    let mailError = null;
    let opsReported = false;
    try {
      const pass = mailPass.value();
      const branded = buildRegistrationConfirmationEmail({
        code,
        email,
        firstName,
        pathway,
        expiresMinutes: 15,
      });
      // Why: customer-only — team@ must not receive a replica of this HTML.
      mailMeta = await sendMail({
        mailPass: pass,
        to: email,
        subject: branded.subject,
        text: branded.text,
        html: branded.html,
        attachments: branded.attachments,
        bccReporting: false,
      });
      emailed = true;

      {
        const ops = buildOtpOpsReportEmail({
          uid,
          email,
          firstName,
          pathway,
          corridor,
        });
        const opsMeta = await deliverOpsEmail(pass, "signup", ops);
        opsReported = opsMeta.sent;
      }
    } catch (err) {
      mailError = err?.message || String(err);
      console.error("sendRegistrationOtp_mail_failed", mailError);
    }

    // Why: Admin Dashboard must show OTP attempts even when SMTP / ops mail fails.
    try {
      const pathwayLabel = resolvePathwayCopy(pathway).label;
      await createAdminNotification(db, {
        type: "otp_sent",
        title: "Registration OTP sent",
        body: `${email} · ${pathwayLabel}${corridor ? ` · ${corridor}` : ""} · awaiting verification`,
        deepLink: `admin.customer.${uid}`,
        sourceId: `otp_${uid}`,
        priority: "normal",
      });
    } catch (e) {
      console.warn("admin_notif_otp_failed", e?.message || String(e));
    }

    // Why: returning the code lets anyone verify an email they do not own, so
    // it is opt-in for local development only (OTP_RETURN_CODE=true).
    const returnCode =
      process.env.OTP_RETURN_CODE === "true" && emailed === false;
    return {
      sent: true,
      emailed,
      opsReported,
      reportingEmail: REPORTING_EMAIL,
      ...(mailMeta
        ? {
            messageId: mailMeta.messageId,
          }
        : {}),
      ...(mailError && !emailed ? { mailError: "delivery_failed" } : {}),
      ...(returnCode ? { debugCode: code } : {}),
    };
  }
);

exports.verifyRegistrationOtp = onCall(
  { secrets: [mailPass] },
  async (request) => {
    if (!request.auth) {
      throw new HttpsError("unauthenticated", "Sign in required");
    }
    const uid = request.auth.uid;
    // Why: clients may paste spaced or punctuated codes; normalize before reject.
    const rawCode = String(request.data?.code || "").trim();
    const digitsOnly = rawCode.replace(/\D/g, "");
    const matched = digitsOnly.length === 6 ? digitsOnly : (rawCode.match(/\d{6}/) || [])[0];
    const code = matched || "";
    if (!/^\d{6}$/.test(code)) {
      throw new HttpsError("invalid-argument", "code must be 6 digits");
    }
    const snap = await db.collection("emailOtps").doc(uid).get();
    if (!snap.exists) {
      return { verified: false };
    }
    const data = snap.data();
    // Why: login OTPs share the doc id; reject so a sign-in code cannot
    // mark emailVerified via the registration callable.
    if (data?.purpose === "login") {
      return { verified: false, reason: "wrong_purpose" };
    }
    if (!data || data.expiresAt < Date.now()) {
      return { verified: false, reason: "expired" };
    }
    if (data.hash !== hashOtp(code)) {
      return { verified: false, reason: "mismatch" };
    }
    await db.collection("emailOtps").doc(uid).delete();
    await db.collection("users").doc(uid).set(
      {
        emailVerified: true,
        updatedAt: FieldValue.serverTimestamp(),
      },
      { merge: true }
    );
    // Why: Identity Platform MFA enrollment checks Auth emailVerified, not
    // Firestore — stamp both so Staff Security TOTP enroll is not blocked.
    try {
      await getAuth().updateUser(uid, { emailVerified: true });
    } catch (e) {
      console.warn("verify_registration_otp_auth_email_flag_failed", {
        uid,
        message: e?.message || String(e),
      });
    }

    // Branded signup welcome + ops report to super admin / opted-in staff.
    const email = String(
      data.email || request.auth.token.email || ""
    )
      .trim()
      .toLowerCase();
    const userSnap = await db.collection("users").doc(uid).get();
    const userData = userSnap.exists ? userSnap.data() || {} : {};
    const firstName = String(userData.fullLegalName || "")
      .trim()
      .split(/\s+/)[0];
    const pathway = String(
      request.data?.pathway || userData.pathway || "other"
    )
      .trim()
      .toLowerCase() || "other";
    const pathwayLabel = resolvePathwayCopy(pathway).label;
    let pass = null;
    try {
      pass = mailPass.value();
    } catch (_) {
      pass = null;
    }
    if (pass && email) {
      const welcome = buildSignupWelcomeEmail({
        firstName,
        email,
        pathwayLabel,
      });
      // Why: customer welcome only — ops gets a separate [signup] report.
      await safeSendMail(pass, {
        to: email,
        subject: welcome.subject,
        text: welcome.text,
        html: welcome.html,
        attachments: welcome.attachments,
        bccReporting: false,
      });
    }
    if (pass) {
      const ops = buildSignupOpsReportEmail({
        uid,
        email,
        firstName,
        pathway,
        corridor: userData.corridor,
      });
      await deliverOpsEmail(pass, "signup", ops);
    }

    // Why: staff Inbox must surface registrations even when ops email is missed.
    try {
      const corridorLabel = String(userData.corridor || "").trim() || "—";
      await createAdminNotification(db, {
        type: "signup",
        title: "New member registered",
        body: `${firstName || "Member"} verified email · ${pathwayLabel} · corridor ${corridorLabel}`,
        deepLink: `admin.customer.${uid}`,
        sourceId: uid,
        priority: "normal",
      });
    } catch (e) {
      console.warn("admin_notif_signup_failed", e?.message || String(e));
    }

    // Why: waitlist emails that later register should show joinedAt on campaigns.
    if (email) {
      await destinationLaunch
        .linkInterestOnJoin(db, { email, uid })
        .catch((err) =>
          console.warn(
            "destination_interest_link_failed",
            err?.message || String(err)
          )
        );
    }

    return { verified: true, reportingEmail: REPORTING_EMAIL };
  }
);

/**
 * Emails a 6-digit sign-in confirmation when the member enabled login OTP.
 * Reuses emailOtps/{uid} with purpose=login (separate from registration).
 */
exports.sendLoginOtp = onCall(
  {
    secrets: [mailPass],
    timeoutSeconds: 30,
  },
  async (request) => {
    if (!request.auth) {
      throw new HttpsError("unauthenticated", "Sign in required");
    }
    const uid = request.auth.uid;
    const userSnap = await db.collection("users").doc(uid).get();
    const userData = userSnap.exists ? userSnap.data() || {} : {};
    const emailLoginOtpSignIn = require("./lib/emailLoginOtpSignIn");
    const method = emailLoginOtpSignIn.resolveMethod(userData);
    // Why: Settings can confirm Email OTP before flipping the active method —
    // allow send while signInSecurityPending.to === emailOtp.
    const pendingTo = String(
      (userData.signInSecurityPending &&
        userData.signInSecurityPending.to) ||
        ""
    ).trim();
    if (method !== "emailOtp" && pendingTo !== "emailOtp") {
      throw new HttpsError(
        "failed-precondition",
        "login_otp_not_enabled"
      );
    }
    const email = String(
      request.data?.email || request.auth.token.email || ""
    )
      .trim()
      .toLowerCase();
    if (!email) {
      throw new HttpsError("invalid-argument", "email required");
    }

    const code = generateOtp();
    const expiresAt = Date.now() + 15 * 60 * 1000;
    const firstName = String(request.data?.firstName || "")
      .trim()
      .split(/\s+/)[0];
    await db.collection("emailOtps").doc(uid).set({
      hash: hashOtp(code),
      email,
      purpose: "login",
      expiresAt,
      createdAt: FieldValue.serverTimestamp(),
    });

    let emailed = false;
    let mailMeta = null;
    let mailError = null;
    try {
      const pass = mailPass.value();
      const branded = buildLoginConfirmationEmail({
        code,
        email,
        firstName,
        expiresMinutes: 15,
      });
      mailMeta = await sendMail({
        mailPass: pass,
        to: email,
        subject: branded.subject,
        text: branded.text,
        html: branded.html,
        attachments: branded.attachments,
        bccReporting: false,
      });
      emailed = true;
    } catch (err) {
      mailError = err?.message || String(err);
      console.error("sendLoginOtp_mail_failed", mailError);
    }

    try {
      await createAdminNotification(db, {
        type: "otp_sent",
        title: "Login OTP sent",
        body: `${email} · sign-in confirmation awaiting entry`,
        deepLink: `admin.customer.${uid}`,
        sourceId: `login_otp_${uid}`,
        priority: "normal",
      });
    } catch (e) {
      console.warn("admin_notif_login_otp_failed", e?.message || String(e));
    }

    const returnCode =
      process.env.OTP_RETURN_CODE === "true" && emailed === false;
    return {
      sent: true,
      emailed,
      ...(mailMeta ? { messageId: mailMeta.messageId } : {}),
      ...(mailError && !emailed ? { mailError: "delivery_failed" } : {}),
      ...(returnCode ? { debugCode: code } : {}),
    };
  }
);

/**
 * Pre-auth Email OTP begin — password check + send code (MFA factors may exist).
 */
exports.beginEmailLoginOtpSignIn = onCall(
  {
    secrets: [mailPass],
    timeoutSeconds: 30,
  },
  async (request) => {
    const emailLoginOtpSignIn = require("./lib/emailLoginOtpSignIn");
    // Why: same Web API key resolution as redeemStaffMfaBackupCode.
    const apiKey =
      process.env.GCLOUD_PROJECT === "gudgide" ||
      process.env.GCP_PROJECT === "gudgide"
        ? "AIzaSyDUvFsyHJOE04lOfD37oEI7Onrw6NoyfeI"
        : String(process.env.FIREBASE_WEB_API_KEY || "").trim();
    const prepared = await emailLoginOtpSignIn.beginEmailLoginOtpSignIn(db, {
      email: request.data?.email,
      password: request.data?.password,
      apiKey,
      firstName: request.data?.firstName,
    });

    let emailed = false;
    let mailError = null;
    try {
      const pass = mailPass.value();
      const branded = buildLoginConfirmationEmail({
        code: prepared.code,
        email: prepared.email,
        firstName: prepared.firstName,
        expiresMinutes: prepared.expiresMinutes,
      });
      await sendMail({
        mailPass: pass,
        to: prepared.email,
        subject: branded.subject,
        text: branded.text,
        html: branded.html,
        attachments: branded.attachments,
        bccReporting: false,
      });
      emailed = true;
    } catch (err) {
      mailError = err?.message || String(err);
      console.error("beginEmailLoginOtpSignIn_mail_failed", mailError);
    }

    const returnCode =
      process.env.OTP_RETURN_CODE === "true" && emailed === false;
    return {
      sent: true,
      emailed,
      method: "emailOtp",
      ...(mailError && !emailed ? { mailError: "delivery_failed" } : {}),
      ...(returnCode ? { debugCode: prepared.code } : {}),
    };
  }
);

/**
 * Pre-auth Email OTP complete → custom token (bypasses Auth MFA challenge).
 */
exports.completeEmailLoginOtpSignIn = onCall(async (request) => {
  const emailLoginOtpSignIn = require("./lib/emailLoginOtpSignIn");
  const apiKey =
    process.env.GCLOUD_PROJECT === "gudgide" ||
    process.env.GCP_PROJECT === "gudgide"
      ? "AIzaSyDUvFsyHJOE04lOfD37oEI7Onrw6NoyfeI"
      : String(process.env.FIREBASE_WEB_API_KEY || "").trim();
  return emailLoginOtpSignIn.completeEmailLoginOtpSignIn(db, {
    email: request.data?.email,
    password: request.data?.password,
    code: request.data?.code,
    apiKey,
  });
});

exports.verifyLoginOtp = onCall(async (request) => {
  if (!request.auth) {
    throw new HttpsError("unauthenticated", "Sign in required");
  }
  const uid = request.auth.uid;
  const rawCode = String(request.data?.code || "").trim();
  const digitsOnly = rawCode.replace(/\D/g, "");
  const matched =
    digitsOnly.length === 6 ? digitsOnly : (rawCode.match(/\d{6}/) || [])[0];
  const code = matched || "";
  if (!/^\d{6}$/.test(code)) {
    throw new HttpsError("invalid-argument", "code must be 6 digits");
  }
  const snap = await db.collection("emailOtps").doc(uid).get();
  if (!snap.exists) {
    return { verified: false };
  }
  const data = snap.data();
  if (!data || data.purpose !== "login") {
    return { verified: false, reason: "wrong_purpose" };
  }
  if (data.expiresAt < Date.now()) {
    return { verified: false, reason: "expired" };
  }
  if (data.hash !== hashOtp(code)) {
    return { verified: false, reason: "mismatch" };
  }
  await db.collection("emailOtps").doc(uid).delete();

  // Why: staff/superAdmin who chose Email OTP need a server second-step trust
  // so privileged Admin callables accept them without Auth TOTP.
  try {
    const userSnap = await db.collection("users").doc(uid).get();
    const userData = userSnap.exists ? userSnap.data() || {} : {};
    const method =
      userData.signInSecurityMethod ||
      (userData.emailLoginOtpEnabled === true ? "emailOtp" : "");
    const roles = Array.isArray(userData.roles) ? userData.roles : [];
    const isStaff =
      roles.includes("staff") || roles.includes("superAdmin");
    if (method === "emailOtp" && isStaff) {
      const okUntil = Timestamp.fromMillis(Date.now() + 12 * 60 * 60 * 1000);
      await db.collection("users").doc(uid).set(
        {
          staffSecondStepOkUntil: okUntil,
          updatedAt: FieldValue.serverTimestamp(),
        },
        { merge: true }
      );
    }
  } catch (e) {
    console.warn(
      "verify_login_otp_staff_trust_failed",
      e?.message || String(e)
    );
  }

  return { verified: true };
});

/**
 * Branded password-reset email (replaces Firebase's default template).
 * Public callable: replies `{ sent: true }` for every well-formed address —
 * known, unknown, per-email throttled or SMTP-failed — so it cannot be used to
 * discover accounts. Only a per-IP flood returns `resource-exhausted`.
 * The reset link is a credential, so it is never BCC'd to team@.
 */
exports.sendPasswordResetEmail = onCall(
  { secrets: [mailPass], timeoutSeconds: 30 },
  async (request) => {
    const email = normalizeEmail(request.data?.email);
    if (!email) {
      throw new HttpsError("invalid-argument", "valid email required");
    }
    let pass;
    try {
      pass = mailPass.value();
    } catch (_) {
      pass = null;
    }
    if (!pass) {
      console.error("password_reset_mail_unconfigured");
      throw new HttpsError("unavailable", "mail_unavailable");
    }

    const outcome = await sendBrandedPasswordReset({
      db,
      auth: getAuth(),
      deliver: (mail) =>
        sendMail({ mailPass: pass, bccReporting: false, ...mail }),
      email,
      ip: clientIpFromRequest(request) || "unknown",
    });
    if (outcome === "ip_throttled") {
      throw new HttpsError("resource-exhausted", "too_many_requests");
    }
    return { sent: true };
  }
);

/**
 * Onboarding asks this right after the email is typed so a registered address
 * takes the login path. Returns only `{ registered }` and is throttled per IP;
 * see `lib/emailLookup.js` for the enumeration trade-off.
 */
exports.checkEmailRegistered = onCall(async (request) => {
  const email = normalizeEmail(request.data?.email);
  if (!email) {
    throw new HttpsError("invalid-argument", "valid email required");
  }
  let outcome;
  try {
    outcome = await lookupEmailRegistered({
      db,
      auth: getAuth(),
      email,
      ip: clientIpFromRequest(request) || "unknown",
    });
  } catch (err) {
    console.error("check_email_registered_failed", {
      error: err?.message || String(err),
    });
    throw new HttpsError("unavailable", "lookup_unavailable");
  }
  if (outcome === "ip_throttled") {
    throw new HttpsError("resource-exhausted", "too_many_requests");
  }
  return { registered: outcome === "registered" };
});

/**
 * Branded verify-and-change sign-in email link, sent to the NEW address.
 * The client re-authenticates first; we also require a recent `auth_time` so a
 * stolen session cannot redirect the account's email.
 */
exports.sendEmailChangeVerification = onCall(
  { secrets: [mailPass], timeoutSeconds: 30 },
  async (request) => {
    if (!request.auth) {
      throw new HttpsError("unauthenticated", "Sign in required");
    }
    if (!isRecentLogin(request.auth.token.auth_time, Date.now())) {
      throw new HttpsError("failed-precondition", "requires_recent_login");
    }
    const currentEmail = normalizeEmail(request.auth.token.email);
    const newEmail = normalizeEmail(request.data?.newEmail);
    if (!currentEmail || !newEmail) {
      throw new HttpsError("invalid-argument", "valid email required");
    }
    let pass;
    try {
      pass = mailPass.value();
    } catch (_) {
      pass = null;
    }
    if (!pass) {
      console.error("email_change_mail_unconfigured");
      throw new HttpsError("unavailable", "mail_unavailable");
    }

    try {
      await sendBrandedEmailChange({
        auth: getAuth(),
        deliver: (mail) =>
          sendMail({ mailPass: pass, bccReporting: false, ...mail }),
        currentEmail,
        newEmail,
      });
    } catch (err) {
      if (err?.code === "email_in_use") {
        throw new HttpsError("already-exists", "email_in_use");
      }
      if (err?.code === "email_unchanged") {
        throw new HttpsError("invalid-argument", "email_unchanged");
      }
      console.error("email_change_mail_failed", {
        uid: request.auth.uid,
        error: err?.message || String(err),
      });
      throw new HttpsError("internal", "email_change_failed");
    }
    return { sent: true };
  }
);

const FEEDBACK_MAX_SCREENSHOTS = 3;
// Why: callables are JSON — ~1.5MB raw per screenshot keeps three well under the 10MB request cap.
const FEEDBACK_MAX_SCREENSHOT_BASE64 = 2_100_000;

/** Validates the client `screenshots` payload before anything is written. */
function parseFeedbackScreenshots(raw) {
  if (raw == null) return [];
  if (!Array.isArray(raw)) {
    throw new HttpsError("invalid-argument", "screenshots must be a list");
  }
  if (raw.length > FEEDBACK_MAX_SCREENSHOTS) {
    throw new HttpsError(
      "invalid-argument",
      `At most ${FEEDBACK_MAX_SCREENSHOTS} screenshots`,
    );
  }
  return raw.map((item) => {
    const contentType = String(item?.contentType || "image/jpeg")
      .trim()
      .toLowerCase();
    const base64 = String(item?.bytesBase64 || "").trim();
    if (!contentType.startsWith("image/") || !base64) {
      throw new HttpsError("invalid-argument", "Invalid screenshot");
    }
    if (base64.length > FEEDBACK_MAX_SCREENSHOT_BASE64) {
      throw new HttpsError(
        "invalid-argument",
        "Screenshot too large — pick a smaller one",
      );
    }
    return { contentType, buffer: Buffer.from(base64, "base64") };
  });
}

/**
 * Stores screenshots under users/{uid}/feedback/{feedbackId}/ and returns
 * token download URLs. Under users/{uid}/ so account deletion wipes them.
 * Per-file failures are logged and skipped so the text feedback is never lost.
 */
async function saveFeedbackScreenshots(uid, feedbackId, screenshots) {
  const bucket = getStorage().bucket("gudgide.firebasestorage.app");
  const urls = [];
  for (const [index, shot] of screenshots.entries()) {
    if (!shot.buffer.length) continue;
    const path = `users/${uid}/feedback/${feedbackId}/shot_${index + 1}.jpg`;
    const token = randomUUID();
    try {
      await bucket.file(path).save(shot.buffer, {
        metadata: {
          contentType: shot.contentType,
          metadata: { uploadedBy: uid, firebaseStorageDownloadTokens: token },
        },
        resumable: false,
        validation: false,
      });
      urls.push(
        `https://firebasestorage.googleapis.com/v0/b/${bucket.name}/o/${encodeURIComponent(path)}?alt=media&token=${token}`,
      );
    } catch (err) {
      console.error("feedback_screenshot_save_failed", {
        feedbackId,
        index,
        message: err?.message || String(err),
      });
    }
  }
  return urls;
}

/**
 * In-app feedback / Email operators → Firestore staff inbox + team@gudgide.com.
 * Why: local-only session feedback and blank mailto left ops without user context.
 */
exports.submitFeedback = onCall(
  { secrets: [mailPass], timeoutSeconds: 60, memory: "512MiB" },
  async (request) => {
    if (!request.auth) {
      throw new HttpsError("unauthenticated", "Sign in required");
    }
    const uid = request.auth.uid;
    const note = String(request.data?.note || "").trim();
    if (!note) {
      throw new HttpsError("invalid-argument", "note required");
    }
    const screenshots = parseFeedbackScreenshots(request.data?.screenshots);
    const menu = String(request.data?.menu || "App").trim().slice(0, 120);
    const kindRaw = String(request.data?.kind || "feedback")
      .trim()
      .toLowerCase();
    const kind =
      kindRaw === "email_operators"
        ? "email_operators"
        : kindRaw === "listing_report"
          ? "listing_report"
          : "feedback";
    // Why: email_operators stays uncategorized; member feedback must pick a class.
    let category = "general";
    let categoryLabel = "General";
    if (kind === "feedback") {
      const parsedCategory = parseFeedbackCategory(request.data?.category);
      if (parsedCategory.error) {
        throw new HttpsError("invalid-argument", parsedCategory.error);
      }
      category = parsedCategory.category;
      categoryLabel = parsedCategory.categoryLabel;
    }

    const userSnap = await db.collection("users").doc(uid).get();
    const userDoc = userSnap.exists ? userSnap.data() || {} : {};
    const authEmail = String(request.auth.token?.email || "")
      .trim()
      .toLowerCase();
    const email = String(userDoc.email || authEmail || "")
      .trim()
      .toLowerCase();

    // Why: same ticket briefing shape as HITL escalations; clients filter PII.
    const customerSafe = require("./lib/customerSafe");
    const mergedForSnap = {
      ...userDoc,
      email: email || userDoc.email,
      corridor: request.data?.corridor || userDoc.corridor,
      pathway: request.data?.pathway || userDoc.pathway,
      readinessStage:
        request.data?.readinessStage || userDoc.readinessStage,
      // Why: never trust client-supplied identityLevel in ops snapshots.
      identityLevel: computeIdentityLevel(
        { ...userDoc, email: email || userDoc.email },
        {
          uid,
          emailVerified: Boolean(
            request.auth.token?.email_verified || userDoc.emailVerified,
          ),
        },
      ),
    };
    const userSnapshot = {
      ...customerSafe.buildTicketUserSnapshot(uid, mergedForSnap),
      // Why: feedback historically kept address/ID for ops email — keep for email body.
      fullAddress: String(userDoc.fullAddress || "").trim(),
      ukFullAddress: String(userDoc.ukFullAddress || "").trim(),
      ngFullAddress: String(userDoc.ngFullAddress || "").trim(),
      ukIdType: String(userDoc.ukIdType || "").trim(),
      ukIdNumber: String(userDoc.ukIdNumber || "").trim(),
      nin: String(userDoc.nin || "").trim(),
      passportNumber: String(userDoc.passportNumber || "").trim(),
    };

    // Why: id first so screenshots can live under the feedback id in Storage.
    const ref = db.collection("feedback").doc();
    const screenshotUrls = await saveFeedbackScreenshots(
      uid,
      ref.id,
      screenshots,
    );
    await ref.set({
      userId: uid,
      menu,
      note: note.slice(0, 4000),
      kind,
      category,
      categoryLabel,
      status: "open",
      user: userSnapshot,
      screenshots: screenshotUrls,
      createdAt: FieldValue.serverTimestamp(),
    });
    await createAdminNotification(db, {
      type: "feedback",
      title:
        kind === "email_operators"
          ? "Email operators"
          : category === "complaint"
            ? "New feedback · Complaint"
            : `New feedback · ${categoryLabel}`,
      body: `${menu} · ${note.slice(0, 140)}`,
      deepLink: "admin.dashboard.feedback",
      sourceId: `feedback_${ref.id}`,
      priority: category === "complaint" ? "high" : "normal",
    }).catch((err) =>
      console.warn("admin_notif_feedback_failed", err?.message || String(err))
    );

    let pass = null;
    try {
      pass = mailPass.value();
    } catch (_) {
      pass = null;
    }
    let opsReported = false;
    if (pass) {
      const ops = buildFeedbackOpsReportEmail({
        kind,
        menu,
        note,
        category,
        categoryLabel,
        feedbackId: ref.id,
        screenshots: screenshotUrls,
        user: userSnapshot,
        uid,
        email,
        fullLegalName: userSnapshot.fullLegalName,
      });
      const opsMeta = await deliverOpsEmail(pass, { kind }, ops);
      opsReported = opsMeta.sent;
    }

    return {
      ok: true,
      feedbackId: ref.id,
      screenshotsSaved: screenshotUrls.length,
      opsReported,
      reportingEmail: REPORTING_EMAIL,
    };
  }
);

/**
 * Confirm an App Store Plus purchase, verify the receipt, and grant planTier.
 * Why: clients never write planTier — Functions own entitlement after IAP.
 */
exports.confirmApplePurchase = onCall(
  { secrets: [mailPass, appleIapSharedSecret], timeoutSeconds: 60 },
  async (request) => {
    if (!request.auth) {
      throw new HttpsError("unauthenticated", "Sign in required");
    }
    const uid = request.auth.uid;
    const productId = String(request.data?.productId || "").trim();
    const verificationData = String(
      request.data?.verificationData || ""
    ).trim();
    if (productId && productId !== PLUS_PRODUCT_ID) {
      throw new HttpsError(
        "invalid-argument",
        `Unsupported product: ${productId}`
      );
    }
    if (!verificationData) {
      throw new HttpsError("invalid-argument", "verificationData required");
    }

    // Why: mounted from Secret Manager (APPLE_IAP_SHARED_SECRET). Fail closed
    // until the operator sets it — see asc_media/IAP_SETUP.md.
    let sharedSecret = "";
    try {
      sharedSecret = String(appleIapSharedSecret.value() || "").trim();
    } catch (e) {
      console.warn("confirmApplePurchase_secret_unavailable", e?.message || e);
    }
    const verified = await verifyAppleReceipt({
      receiptData: verificationData,
      sharedSecret,
    });
    const userRef = db.collection("users").doc(uid);
    // Why: Restore / refresh after cancel must drop Plus when Apple says the
    // period ended — otherwise Plan stays Plus forever with no path to Free.
    if (!verified.ok && verified.reason === "subscription_expired") {
      console.warn("confirmApplePurchase_revoked", { uid });
      await userRef.set(
        {
          planTier: "free",
          planExpiresAt: FieldValue.delete(),
          planUpdatedAt: FieldValue.serverTimestamp(),
          planSource: "apple_iap",
          appleOriginalTransactionId:
            verified.originalTransactionId || FieldValue.delete(),
        },
        { merge: true }
      );
      return {
        ok: true,
        planTier: "free",
        revoked: true,
        expiresAtMs: verified.expiresAtMs || null,
        message:
          "Your Plus period ended. You are on Free again — Stage 1 stays open.",
      };
    }
    if (!verified.ok) {
      console.warn("confirmApplePurchase_denied", {
        uid,
        reason: verified.reason,
      });
      throw new HttpsError(
        "failed-precondition",
        verified.reason === "missing_shared_secret"
          ? "Apple IAP is not configured on the server yet."
          : `Purchase could not be verified (${verified.reason || "unknown"}).`
      );
    }

    const patch = {
      planTier: "plus",
      planUpdatedAt: FieldValue.serverTimestamp(),
      planSource: "apple_iap",
      appleOriginalTransactionId: verified.originalTransactionId || null,
    };
    if (verified.expiresAtMs) {
      patch.planExpiresAt = Timestamp.fromMillis(verified.expiresAtMs);
    } else {
      patch.planExpiresAt = FieldValue.delete();
    }
    await userRef.set(patch, { merge: true });

    const appleEmail = String(request.auth.token.email || "").toLowerCase();
    const paymentDoc = await db.collection("paymentEvents").add({
      userId: uid,
      product: PLUS_PRODUCT_ID,
      status: "apple_iap_confirmed",
      gateway: "apple",
      currency: "",
      amountMinor: 0,
      email: appleEmail,
      originalTransactionId: verified.originalTransactionId || null,
      expiresAtMs: verified.expiresAtMs || null,
      environment: verified.environment || null,
      createdAt: FieldValue.serverTimestamp(),
    });

    // Why: Plus IAP previously skipped both ops email and Admin inbox.
    try {
      await createAdminNotification(db, {
        type: "subscription",
        title: "Plus subscription confirmed",
        body: `${appleEmail || uid} · Apple IAP · ${PLUS_PRODUCT_ID}`,
        deepLink: `admin.customer.${uid}`,
        sourceId: paymentDoc.id,
        priority: "high",
      });
    } catch (e) {
      console.warn("admin_notif_subscription_failed", e?.message || String(e));
    }

    return {
      ok: true,
      planTier: "plus",
      expiresAtMs: verified.expiresAtMs || null,
      message: "Plus is active on your account.",
    };
  }
);

/**
 * Record payment intent / checkout and email user + team@gudgide.com.
 * MVP: called from Plan after stub checkout; later wire live payment webhooks.
 */
exports.reportPaymentEvent = onCall(
  { secrets: [mailPass], timeoutSeconds: 30 },
  async (request) => {
    if (!request.auth) {
      throw new HttpsError("unauthenticated", "Sign in required");
    }
    const uid = request.auth.uid;
    const product = String(request.data?.product || "payment").trim();
    const status = String(request.data?.status || "recorded").trim();
    const gateway = String(request.data?.gateway || "").trim();
    const currency = String(request.data?.currency || "").trim();
    const amountMinor = Number(request.data?.amountMinor || 0);
    const email = String(
      request.data?.email || request.auth.token.email || ""
    )
      .trim()
      .toLowerCase();

    const paymentDoc = await db.collection("paymentEvents").add({
      userId: uid,
      product,
      status,
      gateway,
      currency,
      amountMinor,
      email,
      createdAt: FieldValue.serverTimestamp(),
    });

    let pass = null;
    try {
      pass = mailPass.value();
    } catch (_) {
      pass = null;
    }
    let emailed = false;
    let opsReported = false;
    if (pass) {
      if (email) {
        const branded = buildPaymentEmail({
          product,
          status,
          gateway,
          currency,
          amountMinor,
          email,
        });
        const meta = await safeSendMail(pass, {
          to: email,
          subject: branded.subject,
          text: branded.text,
          html: branded.html,
          attachments: branded.attachments,
          bccReporting: false,
        });
        emailed = Boolean(meta);
      }
      {
        const ops = buildPaymentOpsReportEmail({
          uid,
          email,
          product,
          status,
          gateway,
          currency,
          amountMinor,
        });
        const opsMeta = await deliverOpsEmail(pass, "payment", ops);
        opsReported = opsMeta.sent;
      }
    }

    // Why: Admin Inbox should mirror payment lifecycle, not email-only.
    try {
      const amountLabel =
        currency && amountMinor
          ? `${currency.toUpperCase()} ${(amountMinor / 100).toFixed(2)}`
          : "amount n/a";
      await createAdminNotification(db, {
        type: "payment",
        title: "Payment recorded",
        body: `${email || uid} · ${product} · ${status}${gateway ? ` · ${gateway}` : ""} · ${amountLabel}`,
        deepLink: `admin.customer.${uid}`,
        sourceId: paymentDoc.id,
        priority: "high",
      });
    } catch (e) {
      console.warn("admin_notif_payment_failed", e?.message || String(e));
    }

    return {
      ok: true,
      emailed,
      opsReported,
      reportingEmail: REPORTING_EMAIL,
    };
  }
);

/**
 * Ops smoke: verify SMTP auth and send a probe message to team@gudgide.com.
 * Requires signed-in caller with custom claim `admin` or `superAdmin`.
 * Check Sent (and Inbox if From≠To) on the Workspace mailbox.
 */
exports.smokeTestRegistrationEmail = onCall(
  {
    secrets: [mailPass],
    timeoutSeconds: 30,
  },
  async (request) => {
    if (!request.auth) {
      throw new HttpsError("unauthenticated", "Sign in required");
    }
    const token = request.auth.token || {};
    let isAdmin =
      token.admin === true ||
      token.superAdmin === true ||
      (Array.isArray(token.roles) &&
        (token.roles.includes("admin") ||
          token.roles.includes("superAdmin")));
    // Why: production roles live on users/{uid}.roles; custom claims may lag.
    if (!isAdmin) {
      const roles = (await db.collection("users").doc(request.auth.uid).get())
        .data()?.roles || [];
      isAdmin = roles.includes("superAdmin") || roles.includes("staff");
    }
    if (!isAdmin) {
      throw new HttpsError("permission-denied", "admin required");
    }

    const to = String(request.data?.to || REPORTING_EMAIL)
      .trim()
      .toLowerCase();
    const pass = mailPass.value();

    const smtp = await verifySmtp(pass);
    const code = generateOtp();
    const pathway = String(request.data?.pathway || "other")
      .trim()
      .toLowerCase();
    const branded = buildRegistrationConfirmationEmail({
      code,
      email: to,
      firstName: "Smoke",
      pathway,
      expiresMinutes: 15,
    });
    const mailMeta = await sendMail({
      mailPass: pass,
      to,
      // Why: when To === From (team@), Gmail may skip Inbox; Sent still proves SMTP.
      subject: `[smoke] ${branded.subject}`,
      text: [
        "gudgide registration email smoke test (branded HTML)",
        "",
        branded.text,
        "",
        `Reporting inbox: ${REPORTING_EMAIL}`,
        `Requested at: ${new Date().toISOString()}`,
      ].join("\n"),
      html: branded.html,
      attachments: branded.attachments,
      // Avoid BCC self when smoking the reporting mailbox.
      bccReporting: to !== REPORTING_EMAIL.toLowerCase(),
    });

    await db.collection("mailSmokeTests").add({
      to,
      reportingEmail: REPORTING_EMAIL,
      messageId: mailMeta.messageId,
      probeCode: code,
      smtpUser: smtp.user,
      createdBy: request.auth.uid,
      createdAt: FieldValue.serverTimestamp(),
    });

    return {
      ok: true,
      emailed: true,
      to,
      reportingEmail: REPORTING_EMAIL,
      messageId: mailMeta.messageId,
      probeCode: code,
      smtp,
    };
  }
);

/**
 * Address autocomplete for Profile (UK / Nigeria).
 * Auth required — returns Google Places (New) when keyed, else Nominatim.
 */
exports.placesAutocomplete = onCall(
  {
    timeoutSeconds: 30,
    memory: "256MiB",
  },
  async (request) => {
    if (!request.auth) {
      throw new HttpsError("unauthenticated", "Sign in required");
    }
    const input = String(request.data?.input || "").trim();
    const country = String(request.data?.country || "uk")
      .trim()
      .toLowerCase();
    const regionCode = country === "nigeria" || country === "ng" ? "ng" : "gb";
    // Why: optional — set GOOGLE_MAPS_API_KEY on Functions to prefer Places API
    // (New). When unset, Nominatim still returns UK/NG suggestions.
    const key = String(process.env.GOOGLE_MAPS_API_KEY || "").trim();
    try {
      const result = await autocompleteAddress({
        input,
        regionCode,
        mapsApiKey: key || undefined,
      });
      // Why: empty results with no thrown error look like a silent client bug —
      // log source + count so ops can see Nominatim/Photon/postcodes paths.
      console.info("places_autocomplete_ok", {
        regionCode,
        source: result.source,
        count: Array.isArray(result.predictions)
          ? result.predictions.length
          : 0,
        qLen: input.length,
      });
      return {
        ok: true,
        source: result.source,
        predictions: result.predictions,
      };
    } catch (err) {
      console.error("places_autocomplete_failed", err?.message || String(err));
      throw new HttpsError(
        "internal",
        err?.message || "address_search_failed",
      );
    }
  },
);

/**
 * Recompute and persist `users/{uid}.identityLevel` from profile fields.
 * Why: identityLevel is Functions-owned — clients must not forge 100 for Lounge.
 */
exports.syncIdentityLevel = onCall(async (request) => {
  if (!request.auth?.uid) {
    throw new HttpsError("unauthenticated", "Sign in required");
  }
  const uid = request.auth.uid;
  try {
    const result = await syncIdentityLevelForUid(db, uid, {
      authEmailVerified: request.auth.token?.email_verified === true,
    });
    return {
      ok: true,
      identityLevel: result.identityLevel,
      previous: result.previous,
      wrote: result.wrote,
    };
  } catch (err) {
    console.error("sync_identity_level_failed", err?.message || String(err));
    throw new HttpsError(
      "internal",
      err?.message || "identity_sync_failed",
    );
  }
});

/**
 * Identity / profile image upload for Flutter web.
 * Why: browser → Storage uploads need bucket CORS; a callable writes with
 * Admin SDK and returns a download URL so localhost/prod web never hit CORS.
 */
exports.uploadIdentityImage = onCall(
  {
    timeoutSeconds: 60,
    memory: "512MiB",
  },
  async (request) => {
    if (!request.auth?.uid) {
      throw new HttpsError("unauthenticated", "Sign in required");
    }
    const uid = request.auth.uid;
    const label = String(request.data?.label || "id")
      .trim()
      .replace(/[^a-zA-Z0-9_-]/g, "_")
      .slice(0, 40) || "id";
    const contentType = String(request.data?.contentType || "image/jpeg")
      .trim()
      .toLowerCase();
    if (!contentType.startsWith("image/")) {
      throw new HttpsError("invalid-argument", "contentType must be an image");
    }
    const base64 = String(request.data?.bytesBase64 || "").trim();
    if (!base64) {
      throw new HttpsError("invalid-argument", "bytesBase64 required");
    }
    // Why: callables are JSON — keep payload under ~4MB raw (~5.3MB base64).
    const maxChars = 5_500_000;
    if (base64.length > maxChars) {
      throw new HttpsError(
        "invalid-argument",
        "Image too large — use a smaller photo",
      );
    }
    let buffer;
    try {
      buffer = Buffer.from(base64, "base64");
    } catch (_) {
      throw new HttpsError("invalid-argument", "Invalid image data");
    }
    if (!buffer.length) {
      throw new HttpsError("invalid-argument", "Empty image data");
    }
    const path = `users/${uid}/identity/${label}_${randomUUID()}.jpg`;
    try {
      // Why: pin the Firebase Storage default bucket created for gudgide.
      const bucket = getStorage().bucket("gudgide.firebasestorage.app");
      const file = bucket.file(path);
      await file.save(buffer, {
        metadata: {
          contentType,
          metadata: {
            uploadedBy: uid,
            label,
          },
        },
        resumable: false,
        validation: false,
      });
      // Why: token-based download URL matches client SDK getDownloadURL shape.
      const token = randomUUID();
      await file.setMetadata({
        metadata: {
          firebaseStorageDownloadTokens: token,
          uploadedBy: uid,
          label,
        },
      });
      const encoded = encodeURIComponent(path);
      const bucketName = bucket.name;
      const downloadUrl =
        `https://firebasestorage.googleapis.com/v0/b/${bucketName}/o/${encoded}` +
        `?alt=media&token=${token}`;
      return { ok: true, downloadUrl, path };
    } catch (err) {
      console.error("upload_identity_image_failed", err?.message || String(err));
      throw new HttpsError(
        "internal",
        err?.message || "upload_failed",
      );
    }
  },
);

/**
 * Structured address parts for a Google place id (house number, street, …).
 */
exports.placesGeocode = onCall(
  {
    timeoutSeconds: 20,
    memory: "256MiB",
  },
  async (request) => {
    if (!request.auth) {
      throw new HttpsError("unauthenticated", "Sign in required");
    }
    const postalCode = String(request.data?.postalCode || "").trim();
    const country = String(request.data?.country || "uk")
      .trim()
      .toLowerCase();
    if (!postalCode) {
      throw new HttpsError("invalid-argument", "postalCode required");
    }
    if (country !== "uk" && country !== "gb") {
      return { ok: false, reason: "uk_only" };
    }
    const { geocodeUkPostcode } = require("./lib/places");
    try {
      return await geocodeUkPostcode(postalCode);
    } catch (err) {
      console.error("places_geocode_failed", err?.message || String(err));
      throw new HttpsError("internal", err?.message || "geocode_failed");
    }
  },
);

exports.placesPlaceDetails = onCall(
  {
    timeoutSeconds: 30,
    memory: "256MiB",
  },
  async (request) => {
    if (!request.auth) {
      throw new HttpsError("unauthenticated", "Sign in required");
    }
    const placeId = String(request.data?.placeId || "").trim();
    if (!placeId) {
      throw new HttpsError("invalid-argument", "placeId required");
    }
    const { placeDetails } = require("./lib/places");
    const key = String(process.env.GOOGLE_MAPS_API_KEY || "").trim();
    try {
      const result = await placeDetails({
        placeId,
        mapsApiKey: key || undefined,
      });
      return result;
    } catch (err) {
      console.error("places_details_failed", err?.message || String(err));
      throw new HttpsError(
        "internal",
        err?.message || "address_details_failed",
      );
    }
  },
);

/**
 * Reverse-geocode GPS for Address Find me (UK / Nigeria).
 */
exports.placesReverseGeocode = onCall(
  {
    timeoutSeconds: 30,
    memory: "256MiB",
  },
  async (request) => {
    if (!request.auth) {
      throw new HttpsError("unauthenticated", "Sign in required");
    }
    const latitude = Number(request.data?.latitude);
    const longitude = Number(request.data?.longitude);
    if (!Number.isFinite(latitude) || !Number.isFinite(longitude)) {
      throw new HttpsError("invalid-argument", "latitude and longitude required");
    }
    const country = String(request.data?.country || "uk")
      .trim()
      .toLowerCase();
    const regionCode = country === "nigeria" || country === "ng" ? "ng" : "gb";
    const key = String(process.env.GOOGLE_MAPS_API_KEY || "").trim();
    try {
      const result = await reverseGeocodeAddress({
        latitude,
        longitude,
        regionCode,
        mapsApiKey: key || undefined,
      });
      console.info("places_reverse_ok", {
        regionCode,
        ok: result.ok,
        source: result.source || null,
        reason: result.reason || null,
      });
      return result;
    } catch (err) {
      console.error("places_reverse_failed", err?.message || String(err));
      throw new HttpsError(
        "internal",
        err?.message || "address_reverse_failed",
      );
    }
  },
);

/**
 * AI verification for Journey task submissions.
 * Stub-safe: returns structured feedback without requiring Vertex when thin.
 * Personalised immigration advice freezes → escalateHitl path for the client.
 */
exports.auditJourneyTask = onCall(
  {
    timeoutSeconds: 45,
    memory: "512MiB",
  },
  async (request) => {
    if (!request.auth?.uid) {
      throw new HttpsError("unauthenticated", "Sign in required");
    }
    const title = String(request.data?.title || "").trim();
    const kind = String(request.data?.kind || "").trim();
    const submissionText = String(request.data?.submissionText || "").trim();
    const attachedFileUrl = String(request.data?.attachedFileUrl || "").trim();
    const taskId = String(request.data?.taskId || "").trim();
    const taskKey =
      String(taskId || title || "task")
        .trim()
        .replace(/[^a-zA-Z0-9_-]/g, "_")
        .slice(0, 80) || "task";

    // Why: Stages 4–7 (credit/tax/CV/…) never immigration-freeze; visa-stage
    // freezes keep an actionable resubmit path — see journeyTaskAudit.js.
    const audit = evaluateJourneyTaskAudit({
      taskId,
      title,
      kind,
      submissionText,
      attachedFileUrl,
      advisorsEnabled: ADVISORS_ENABLED,
    });

    if (audit.freeze) {
      // Why: freeze replaces revise — drop the older actionable alert so the
      // gold strip does not keep a stale "needs revision" row.
      await clearUserNotificationsBySource(db, request.auth.uid, [
        { type: "journey_task", sourceId: `journey_revise_${taskKey}` },
      ]).catch((err) =>
        console.warn("notif_journey_clear_revise_failed", err?.message || String(err))
      );
      await createUserNotification(db, {
        uid: request.auth.uid,
        type: "journey_task",
        title: ADVISORS_ENABLED
          ? "Journey task needs an adviser"
          : "Journey task needs a regulated adviser",
        body:
          "Rewrite this step as what you completed, then submit again. " +
          (ADVISORS_ENABLED
            ? "Personal case questions: book an advisor checkpoint or use Help."
            : "Personal case questions: use an Immigration Advice Authority–registered adviser."),
        deepLink: ADVISORS_ENABLED ? "plan.advisor" : "help.home",
        sourceId: `journey_freeze_${taskKey}`,
      }).catch((err) =>
        console.warn("notif_journey_freeze_failed", err?.message || String(err))
      );
      return {
        verified: false,
        freeze: true,
        feedback: audit.feedback,
      };
    }

    if (!audit.verified) {
      // Why: revise replaces freeze for the same task.
      await clearUserNotificationsBySource(db, request.auth.uid, [
        { type: "journey_task", sourceId: `journey_freeze_${taskKey}` },
      ]).catch((err) =>
        console.warn("notif_journey_clear_freeze_failed", err?.message || String(err))
      );
      await createUserNotification(db, {
        uid: request.auth.uid,
        type: "journey_task",
        title: "Journey task needs revision",
        body:
          "Add more detail or an attachment, then submit again for verification.",
        // Why: tasks live under Stages — Actions is guide/dossier settings.
        deepLink: "journey.stages",
        sourceId: `journey_revise_${taskKey}`,
      }).catch((err) =>
        console.warn("notif_journey_revise_failed", err?.message || String(err))
      );
      return {
        verified: false,
        freeze: false,
        feedback: audit.feedback,
      };
    }

    // Why: task is done — remove revise/freeze alerts even if the member never
    // opened the notification window (gold strip must drop those rows).
    await clearUserNotificationsBySource(db, request.auth.uid, [
      { type: "journey_task", sourceId: `journey_revise_${taskKey}` },
      { type: "journey_task", sourceId: `journey_freeze_${taskKey}` },
    ]).catch((err) =>
      console.warn("notif_journey_clear_actionable_failed", err?.message || String(err))
    );

    // Why: keep verify feedback short — no Path A GOV.UK / payment disclaimer
    // chrome on the Journey sheet (Progress → companion only).
    await createUserNotification(db, {
      uid: request.auth.uid,
      type: "journey_task",
      title: "Journey task verified",
      body: `“${title || "Your task"}” passed verification. Keep going on your Journey.`,
      // Why: tasks live under Stages — Actions is guide/dossier settings.
      deepLink: "journey.stages",
      sourceId: `journey_verified_${taskKey}`,
    }).catch((err) =>
      console.warn("notif_journey_verified_failed", err?.message || String(err))
    );

    return { verified: true, freeze: false, feedback: audit.feedback };
  },
);

/**
 * Functions-owned Journey Verified / needs_revision / self_attested (JRN-001).
 * Why: clients may not promote task status to verified in Firestore rules.
 */
exports.finalizeJourneyTaskSubmission = onCall(
  {
    timeoutSeconds: 60,
    memory: "512MiB",
  },
  async (request) => {
    if (!request.auth?.uid) {
      throw new HttpsError("unauthenticated", "Sign in required");
    }
    try {
      return await journeyFinalize.finalizeJourneyTaskSubmission(
        db,
        request.auth.uid,
        request.data || {}
      );
    } catch (err) {
      const code = err?.code === "invalid-argument" ? "invalid-argument" : "internal";
      throw new HttpsError(code, err?.message || "finalize_failed");
    }
  }
);

/** Between Stages / binge-wait return events → Firestore + journey_funnel BQ. */
exports.recordJourneyFunnelEvent = onCall(async (request) => {
  if (!request.auth?.uid) {
    throw new HttpsError("unauthenticated", "Sign in required");
  }
  return journeyFinalize.recordJourneyFunnelEvent(
    db,
    request.auth.uid,
    request.data || {}
  );
});

/**
 * Relocation vault upload for Journey task attachments (web-safe Admin write).
 */
exports.uploadJourneyVaultFile = onCall(
  {
    timeoutSeconds: 60,
    memory: "512MiB",
  },
  async (request) => {
    if (!request.auth?.uid) {
      throw new HttpsError("unauthenticated", "Sign in required");
    }
    const uid = request.auth.uid;
    const taskId = String(request.data?.taskId || "task")
      .trim()
      .replace(/[^a-zA-Z0-9_-]/g, "_")
      .slice(0, 80) || "task";
    const fileName = String(request.data?.fileName || "upload.bin")
      .trim()
      .replace(/[^a-zA-Z0-9._-]/g, "_")
      .slice(0, 120) || "upload.bin";
    const contentType = String(
      request.data?.contentType || "application/octet-stream",
    )
      .trim()
      .toLowerCase();
    const base64 = String(request.data?.bytesBase64 || "").trim();
    if (!base64) {
      throw new HttpsError("invalid-argument", "bytesBase64 required");
    }
    const maxChars = 5_500_000;
    if (base64.length > maxChars) {
      throw new HttpsError("invalid-argument", "File too large");
    }
    let buffer;
    try {
      buffer = Buffer.from(base64, "base64");
    } catch (_) {
      throw new HttpsError("invalid-argument", "Invalid file data");
    }
    if (!buffer.length) {
      throw new HttpsError("invalid-argument", "Empty file data");
    }
    const dlp = evaluateVaultUploadMeta({
      contentType,
      fileName,
      byteLength: buffer.length,
    });
    if (!dlp.ok) {
      throw new HttpsError(
        "invalid-argument",
        `upload_blocked:${dlp.reason || "dlp"}`
      );
    }
    const path = `journeys/${uid}/vault/${taskId}/${randomUUID()}_${fileName}`;
    try {
      const bucket = getStorage().bucket("gudgide.firebasestorage.app");
      const file = bucket.file(path);
      await file.save(buffer, {
        metadata: {
          contentType,
          metadata: { uploadedBy: uid, taskId },
        },
        resumable: false,
        validation: false,
      });
      const token = randomUUID();
      await file.setMetadata({
        metadata: {
          firebaseStorageDownloadTokens: token,
          uploadedBy: uid,
          taskId,
        },
      });
      const encoded = encodeURIComponent(path);
      const downloadUrl =
        `https://firebasestorage.googleapis.com/v0/b/${bucket.name}/o/${encoded}` +
        `?alt=media&token=${token}`;
      return { ok: true, downloadUrl, path };
    } catch (err) {
      console.error("upload_journey_vault_failed", err?.message || String(err));
      throw new HttpsError("internal", err?.message || "upload_failed");
    }
  },
);

/** Documents vault upload — Storage under users/{uid}/workspaceDocs/. */
exports.uploadWorkspaceDocument = onCall(
  {
    // Why: short inventory/evidence videos need a larger base64 budget + time.
    timeoutSeconds: 120,
    memory: "1GiB",
  },
  async (request) => {
    if (!request.auth?.uid) {
      throw new HttpsError("unauthenticated", "Sign in required");
    }
    const uid = request.auth.uid;
    const docId =
      String(request.data?.docId || request.data?.replaceDocId || "")
        .trim()
        .replace(/[^a-zA-Z0-9_-]/g, "_")
        .slice(0, 80) || randomUUID();
    const fileName = String(request.data?.fileName || "upload.bin")
      .trim()
      .replace(/[^a-zA-Z0-9._-]/g, "_")
      .slice(0, 120) || "upload.bin";
    const contentType = String(
      request.data?.contentType || "application/octet-stream",
    )
      .trim()
      .toLowerCase();
    const base64 = String(request.data?.bytesBase64 || "").trim();
    if (!base64) {
      throw new HttpsError("invalid-argument", "bytesBase64 required");
    }
    // ~12MB decoded short clips / multi-page scans (client caps ~9MB).
    if (base64.length > 16_000_000) {
      throw new HttpsError("invalid-argument", "File too large");
    }
    let buffer;
    try {
      buffer = Buffer.from(base64, "base64");
    } catch (_) {
      throw new HttpsError("invalid-argument", "Invalid file data");
    }
    if (!buffer.length) {
      throw new HttpsError("invalid-argument", "Empty file data");
    }
    const path = `users/${uid}/workspaceDocs/${docId}/${randomUUID()}_${fileName}`;
    try {
      const bucket = getStorage().bucket("gudgide.firebasestorage.app");
      const file = bucket.file(path);
      await file.save(buffer, {
        metadata: {
          contentType,
          metadata: { uploadedBy: uid, docId },
        },
        resumable: false,
        validation: false,
      });
      const token = randomUUID();
      await file.setMetadata({
        metadata: {
          firebaseStorageDownloadTokens: token,
          uploadedBy: uid,
          docId,
        },
      });
      const encoded = encodeURIComponent(path);
      const downloadUrl =
        `https://firebasestorage.googleapis.com/v0/b/${bucket.name}/o/${encoded}` +
        `?alt=media&token=${token}`;
      const row = await writeWorkspaceDocumentRow(db, uid, {
        docId,
        checklistItemId: request.data?.checklistItemId,
        title: request.data?.title,
        sectionTags: request.data?.sectionTags,
        storagePath: path,
        downloadUrl,
        contentType,
        holderName: request.data?.holderName,
        dateOfBirth: request.data?.dateOfBirth,
        documentNumber: request.data?.documentNumber,
        expiresAt: request.data?.expiresAt,
        profileField: request.data?.profileField,
        memberPurpose: request.data?.memberPurpose,
        memberPurposeNote: request.data?.memberPurposeNote,
        replace: Boolean(request.data?.replaceDocId),
      });
      return { ok: true, downloadUrl, path, docId: row.docId };
    } catch (err) {
      console.error("upload_workspace_document_failed", err?.message || String(err));
      throw new HttpsError("internal", err?.message || "upload_failed");
    }
  },
);

/** Name/date consistency check across Documents vault rows (AI allowance). */
exports.checkWorkspaceDocumentConsistency = onCall(
  {
    timeoutSeconds: 45,
    memory: "512MiB",
  },
  async (request) => {
    if (!request.auth?.uid) {
      throw new HttpsError("unauthenticated", "Sign in required");
    }
    try {
      const aiAllowed = await memberAllowsAi(
        db,
        request.auth.uid,
        "workspace",
      );
      const allowance = aiAllowed
        ? await consumeAiAllowance(db, request.auth.uid)
        : { allowed: false, reason: "ai_consent_or_plan" };
      if (!allowance.allowed) {
        throw new HttpsError(
          "resource-exhausted",
          allowance.reason || "starter_exhausted",
        );
      }
      return await checkWorkspaceDocumentConsistency(db, request.auth.uid, {
        docIds: request.data?.docIds,
        useModel: true,
      });
    } catch (err) {
      if (err instanceof HttpsError) throw err;
      console.error(
        "check_workspace_document_consistency_failed",
        err?.message || String(err),
      );
      throw new HttpsError("internal", err?.message || "check_failed");
    }
  },
);

/**
 * Path A OCR / lease red-flag review for one vault document (AI allowance).
 * Why: Apple 5.1.2(i) — consent + quota before sending bytes to Vertex.
 */
exports.analyseWorkspaceDocument = onCall(
  {
    timeoutSeconds: 90,
    memory: "1GiB",
  },
  async (request) => {
    if (!request.auth?.uid) {
      throw new HttpsError("unauthenticated", "Sign in required");
    }
    try {
      const aiAllowed = await memberAllowsAi(
        db,
        request.auth.uid,
        "workspace",
      );
      const allowance = aiAllowed
        ? await consumeAiAllowance(db, request.auth.uid)
        : { allowed: false, reason: "ai_consent_or_plan" };
      if (!allowance.allowed) {
        throw new HttpsError(
          "resource-exhausted",
          allowance.reason || "starter_exhausted",
        );
      }
      const result = await analyseWorkspaceDocument(db, request.auth.uid, {
        docId: request.data?.docId,
        mode: request.data?.mode,
      });
      if (result?.ok === false && result.error === "docId_required") {
        throw new HttpsError("invalid-argument", "docId required");
      }
      if (result?.ok === false && result.error === "invalid_mode") {
        throw new HttpsError(
          "invalid-argument",
          "mode must be read_fields, understand, or lease_review",
        );
      }
      if (result?.ok === false && result.error === "not_found") {
        throw new HttpsError("not-found", "Document not found");
      }
      return result;
    } catch (err) {
      if (err instanceof HttpsError) throw err;
      console.error(
        "analyse_workspace_document_failed",
        err?.message || String(err),
      );
      throw new HttpsError("internal", err?.message || "analyse_failed");
    }
  },
);

/**
 * Low-cost Journey insight harvest → Firestore (no AlloyDB).
 * Why: backfilled timelines feed community Chat via communityWisdom text docs.
 * Skips Vertex when submission is thin to control spend.
 */
exports.extractJourneyInsight = onCall(
  {
    timeoutSeconds: 30,
    memory: "256MiB",
    // Why: Gen2 Cloud Run blocks OPTIONS without public invoker → CORS fails from Flutter web localhost.
    invoker: "public",
  },
  async (request) => {
    if (!request.auth?.uid) {
      throw new HttpsError("unauthenticated", "Sign in required");
    }
    const uid = request.auth.uid;
    const submissionText = String(request.data?.submissionText || "").trim();
    if (submissionText.length < 24) {
      return { ok: true, skipped: true, reason: "too_thin" };
    }
    const taskId = String(request.data?.taskId || "").trim();
    const title = String(request.data?.title || "").trim();
    const stageId = String(request.data?.stageId || "").trim();
    const pathway = String(request.data?.pathway || "").trim();
    const corridor = String(request.data?.corridor || "").trim();
    const backfill = Boolean(request.data?.backfill);

    // Cheap heuristic first — avoid Vertex when numbers/banks are obvious.
    const daysMatch = submissionText.match(
      /(\d{1,3})\s*(days?|weeks?|months?)/i
    );
    const bankMatch = submissionText.match(
      /\b(Zenith|GTBank|Guaranty Trust|Access|UBA|First Bank|Stanbic|FCMB|Ecobank|Barclays|HSBC|Monzo|Starling)\b/i
    );
    let insight = {
      bank: bankMatch ? bankMatch[1] : null,
      processingDays: daysMatch ? Number(daysMatch[1]) : null,
      processingUnit: daysMatch ? daysMatch[2].toLowerCase() : null,
      pathway: pathway || null,
      corridor: corridor || null,
      stageId: stageId || null,
      taskTitle: title || null,
      backfill,
      summary: submissionText.slice(0, 280),
      source: "heuristic",
    };

    // Optional Flash pass only when heuristic is weak (cost control).
    // Why: background extraction is cheap but still Vertex; skip it when the
    // member has no AI allowance left (it never consumes credits itself), or
    // has not agreed to AI processing (Apple 5.1.2(i)).
    const needsModel =
      !insight.bank &&
      !insight.processingDays &&
      (await peekAiAllowance(getFirestore(), uid).catch(() => false)) &&
      (await memberAllowsAi(getFirestore(), uid, "journey").catch((err) => {
        console.warn("ai_consent_check_failed", err?.message || String(err));
        return false;
      }));
    if (needsModel) {
      try {
        const { GoogleGenAI } = require("@google/genai");
        const project = process.env.GCLOUD_PROJECT || process.env.GCP_PROJECT;
        const location = process.env.VERTEX_LOCATION || "global";
        const model = process.env.VERTEX_MODEL || "gemini-3.8-flash";
        const ai = new GoogleGenAI({
          vertexai: true,
          project,
          location,
        });
        const prompt =
          "Extract migration timeline facts as JSON only: " +
          '{"bank":string|null,"processingDays":number|null,"processingUnit":string|null,' +
          '"partnerOrAgent":string|null,"outcome":string|null,"summary":string}. ' +
          "Remove personal details (names, passport numbers, emails, phones). Text:\n" +
          submissionText.slice(0, 1200);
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
        insight = {
          ...insight,
          bank: parsed.bank || insight.bank,
          processingDays: parsed.processingDays ?? insight.processingDays,
          processingUnit: parsed.processingUnit || insight.processingUnit,
          partnerOrAgent: parsed.partnerOrAgent || null,
          outcome: parsed.outcome || null,
          summary: String(parsed.summary || insight.summary).slice(0, 280),
          source: "vertex",
        };
      } catch (err) {
        console.warn(
          "extract_journey_insight_vertex_skip",
          err?.message || String(err)
        );
      }
    }

    const db = getFirestore();
    const doc = {
      userId: uid,
      taskId,
      ...insight,
      createdAt: FieldValue.serverTimestamp(),
    };
    const ref = await db.collection("journeyInsights").add(doc);

    // Why: community Chat retrieval already reads communityWisdom — keep text short.
    const wisdomText = [
      insight.bank ? `Bank/provider: ${insight.bank}` : null,
      insight.processingDays != null
        ? `Timeline: ${insight.processingDays} ${insight.processingUnit || "days"}`
        : null,
      insight.summary,
      pathway ? `Pathway: ${pathway}` : null,
      corridor ? `Corridor: ${corridor}` : null,
      backfill ? "Source: user backfill" : "Source: live Journey task",
    ]
      .filter(Boolean)
      .join(". ");

    await db.collection("communityWisdom").add({
      text: wisdomText.slice(0, 500),
      tags: ["journey", stageId, pathway, corridor].filter(Boolean),
      journeyInsightId: ref.id,
      status: "active",
      createdAt: FieldValue.serverTimestamp(),
    });

    return { ok: true, insightId: ref.id, source: insight.source };
  },
);

const SEED_ROOMS = [
  {
    id: "uk_general",
    corridor: "UK",
    topic: "general",
    macroPhase: "general",
    stageMin: 1,
    stageMax: 7,
    title: "UK · Community Lounge",
    kind: "lounge",
  },
  {
    id: "uk_launchpad",
    corridor: "UK",
    topic: "launchpad",
    macroPhase: "launchpad",
    stageMin: 1,
    stageMax: 3,
    title: "UK · The Launchpad",
    kind: "journey",
  },
  {
    id: "uk_arrival",
    corridor: "UK",
    topic: "arrival",
    macroPhase: "arrival",
    stageMin: 4,
    stageMax: 5,
    title: "UK · Arrival & Settlement",
    kind: "journey",
  },
  {
    id: "uk_wealth",
    corridor: "UK",
    topic: "wealth",
    macroPhase: "wealth",
    stageMin: 6,
    stageMax: 7,
    title: "UK · Diaspora Wealth",
    educationOnly: true,
    kind: "journey",
  },
  {
    id: "ng_general",
    corridor: "NG",
    topic: "general",
    macroPhase: "general",
    stageMin: 1,
    stageMax: 7,
    title: "Nigeria · Community Lounge",
    kind: "lounge",
  },
  {
    id: "ng_launchpad",
    corridor: "NG",
    topic: "launchpad",
    macroPhase: "launchpad",
    stageMin: 1,
    stageMax: 3,
    title: "Nigeria · The Launchpad",
    kind: "journey",
  },
  {
    id: "ng_arrival",
    corridor: "NG",
    topic: "arrival",
    macroPhase: "arrival",
    stageMin: 4,
    stageMax: 5,
    title: "Nigeria · Arrival & Settlement",
    kind: "journey",
  },
  {
    id: "ng_wealth",
    corridor: "NG",
    topic: "wealth",
    macroPhase: "wealth",
    stageMin: 6,
    stageMax: 7,
    title: "Nigeria · Diaspora Wealth",
    educationOnly: true,
    kind: "journey",
  },
];

/** Seed lounge + Journey rooms; soft-disable legacy topic rooms. */
exports.ensureChatRooms = onCall(async (request) => {
  if (!request.auth) {
    throw new HttpsError("unauthenticated", "Sign in required");
  }
  const batch = db.batch();
  for (const room of SEED_ROOMS) {
    const ref = db.collection("chatRooms").doc(room.id);
    batch.set(
      ref,
      {
        corridor: room.corridor,
        topic: room.topic,
        macroPhase: room.macroPhase,
        stageMin: room.stageMin,
        stageMax: room.stageMax,
        title: room.title,
        kind: room.kind || "journey",
        memberPolicy: "identity100",
        educationOnly: Boolean(room.educationOnly),
        active: true,
        // Why: clear superseded soft-disable when Lounge is reactivated.
        supersededBy: FieldValue.delete(),
        createdAt: FieldValue.serverTimestamp(),
      },
      { merge: true }
    );
  }
  for (const legacyId of LEGACY_CHAT_ROOMS) {
    const ref = db.collection("chatRooms").doc(legacyId);
    batch.set(
      ref,
      {
        active: false,
        supersededBy: "macro-phase",
      },
      { merge: true }
    );
  }
  await batch.commit();
  return {
    ok: true,
    rooms: SEED_ROOMS.map((r) => r.id),
    legacyDisabled: LEGACY_CHAT_ROOMS,
  };
});

/**
 * Ensure per-member Private AI room (`pai_{uid}`) and upsert the stable intro.
 * Owner may open their own; staff/admin may open any member's thread.
 * Why upsert: product copy can widen (full-app co-pilot) without leaving stale
 * first messages in rooms that already had the older seed.
 */
exports.ensurePrivateAiRoom = onCall(async (request) => {
  if (!request.auth?.uid) {
    throw new HttpsError("unauthenticated", "Sign in required");
  }
  const callerUid = request.auth.uid;
  const requestedOwner = String(request.data?.ownerUid || callerUid).trim();
  const ownerUid = requestedOwner || callerUid;
  if (!/^[A-Za-z0-9]+$/.test(ownerUid) || ownerUid.length > 128) {
    throw new HttpsError("invalid-argument", "Invalid ownerUid");
  }
  if (ownerUid !== callerUid) {
    const staff = await authorIsStaff(callerUid);
    if (!staff) {
      throw new HttpsError(
        "permission-denied",
        "Only staff can open another member's Private AI"
      );
    }
  }
  const corridorRaw = String(request.data?.corridor || "UK")
    .trim()
    .toUpperCase();
  const corridor = corridorRaw === "NG" ? "NG" : "UK";
  const roomId = `pai_${ownerUid}`;
  const roomRef = db.collection("chatRooms").doc(roomId);
  await roomRef.set(
    {
      corridor,
      topic: "private_ai",
      macroPhase: "private_ai",
      stageMin: 1,
      stageMax: 7,
      title: "Private AI",
      kind: "private_ai",
      ownerUid,
      memberPolicy: "identity100",
      educationOnly: false,
      active: true,
      createdAt: FieldValue.serverTimestamp(),
    },
    { merge: true }
  );

  const messagesRef = roomRef.collection("messages");
  const introSnap = await messagesRef
    .where("clientId", "==", "private-ai-intro")
    .limit(1)
    .get();
  const expireAt = Timestamp.fromDate(
    new Date(Date.now() + 30 * 24 * 60 * 60 * 1000)
  );
  const introFields = {
    authorId: "gudgide_ai",
    text: PRIVATE_AI_INTRO_TEXT,
    expireAt,
    status: "active",
    clientId: "private-ai-intro",
    corridor,
    topic: "private_ai",
    fromAi: true,
    isSystem: false,
    skipAiAudit: true,
    helpfulCount: 0,
    verifiedCount: 0,
    citations: [],
    appActions: [],
    authorNametag: {
      displayName: "gudgide AI",
      level: 0,
      tier: "member",
      trustScore: 99,
      topBadge: "Guide",
      photoUrl: "",
    },
  };
  if (introSnap.empty) {
    await messagesRef.add({
      ...introFields,
      createdAt: FieldValue.serverTimestamp(),
    });
  } else {
    const introDoc = introSnap.docs[0];
    if (String(introDoc.data()?.text || "") !== PRIVATE_AI_INTRO_TEXT) {
      await introDoc.ref.set(
        {
          text: PRIVATE_AI_INTRO_TEXT,
          expireAt,
          status: "active",
          skipAiAudit: true,
        },
        { merge: true }
      );
    }
  }

  return { ok: true, roomId, ownerUid };
});

/**
 * Peer Helpful/Verified reaction — +1 reputation, no self-vote, no negatives.
 */
exports.reactToMessage = onCall(async (request) => {
  if (!request.auth) {
    throw new HttpsError("unauthenticated", "Sign in required");
  }
  const uid = request.auth.uid;
  const roomId = String(request.data?.roomId || "").trim();
  const messageId = String(request.data?.messageId || "").trim();
  const type = String(request.data?.type || "").trim().toLowerCase();
  if (!roomId || !messageId) {
    throw new HttpsError("invalid-argument", "roomId and messageId required");
  }
  if (type !== "helpful" && type !== "verified") {
    throw new HttpsError("invalid-argument", "type must be helpful or verified");
  }

  const msgRef = db
    .collection("chatRooms")
    .doc(roomId)
    .collection("messages")
    .doc(messageId);
  const reactionRef = msgRef
    .collection("reactions")
    .doc(reactionDocId(uid, type));
  const legacyReactionRef = msgRef.collection("reactions").doc(uid);

  const result = await db.runTransaction(async (tx) => {
    // Why: Firestore requires all reads before any writes in a transaction.
    const msgSnap = await tx.get(msgRef);
    if (!msgSnap.exists) {
      throw new HttpsError("not-found", "Message not found");
    }
    const msg = msgSnap.data() || {};
    const authorId = String(msg.authorId || "");
    if (!authorId || authorId === uid) {
      throw new HttpsError("failed-precondition", "Cannot react to own message");
    }
    if (msg.fromAi || msg.isSystem) {
      throw new HttpsError("failed-precondition", "Cannot react to system messages");
    }
    const existing = await tx.get(reactionRef);
    const legacy = await tx.get(legacyReactionRef);
    if (
      existing.exists ||
      (legacy.exists && legacyReactionMatches(legacy.data(), type))
    ) {
      return { ok: true, already: true };
    }
    const userRef = db.collection("users").doc(authorId);
    const userSnap = await tx.get(userRef);
    const current = userSnap.exists
      ? userSnap.data()?.reputation || emptySnapshot()
      : emptySnapshot();
    const next = applyDelta(current, {
      delta: PEER_POINTS,
      peerHelpful: true,
    });

    tx.set(reactionRef, {
      type,
      createdAt: FieldValue.serverTimestamp(),
    });
    const countField = type === "verified" ? "verifiedCount" : "helpfulCount";
    tx.update(msgRef, {
      [countField]: FieldValue.increment(1),
    });
    tx.set(userRef, { reputation: next }, { merge: true });
    const eventRef = db.collection("reputationEvents").doc();
    tx.set(eventRef, {
      uid: authorId,
      delta: PEER_POINTS,
      reason: `peer_${type}`,
      roomId,
      messageId,
      actorUid: uid,
      createdAt: FieldValue.serverTimestamp(),
    });
    return {
      ok: true,
      already: false,
      points: next.points,
      tier: next.tier,
      authorId,
      type,
    };
  });

  if (result.ok && !result.already && result.authorId) {
    await createUserNotification(db, {
      uid: result.authorId,
      type: "reputation",
      title: "Community recognition",
      body:
        result.type === "verified"
          ? "A member marked your reply as Verified. +1 trust point."
          : "A member marked your reply as Helpful. +1 trust point.",
      // Why: open the exact message that earned the points, not only Progress Card.
      deepLink: "chat.home",
      sourceId: `peer_${roomId}_${messageId}_${uid}`,
      target: { roomId, messageId },
    }).catch((err) =>
      console.warn("notif_reputation_failed", err?.message || String(err))
    );
  }

  return result;
});

/**
 * Gold Guide+ can ping HITL directly (premium support for community work).
 */
exports.requestContributorHitl = onCall(
  { secrets: [mailPass] },
  async (request) => {
    if (!request.auth) {
      throw new HttpsError("unauthenticated", "Sign in required");
    }
    // Why: human advisor support is hidden in v1 (lib/featureFlags.js).
    if (!ADVISORS_ENABLED) {
      throw new HttpsError("failed-precondition", "advisor_support_unavailable");
    }
    const uid = request.auth.uid;
    const userSnap = await db.collection("users").doc(uid).get();
    const rep = userSnap.data()?.reputation || emptySnapshot();
    const points = Number(rep.points) || 0;
    if (points < GOLD && rep.tier !== "gold" && rep.tier !== "sovereign") {
      throw new HttpsError(
        "permission-denied",
        "Gold Guide tier required to ask a human advisor"
      );
    }
    let mailPassValue = null;
    try {
      mailPassValue = mailPass.value();
    } catch (_) {
      mailPassValue = null;
    }
    const reason = String(request.data?.reason || "contributor_hitl").slice(0, 120);
    const snippet = String(request.data?.snippet || "").slice(0, 500);
    const escalationId = await writeEscalation(uid, reason, snippet, mailPassValue);
    return { ok: true, escalationId };
  }
);

/**
 * Stamp room lastMessageAt for Chat-tab unread (docs/design/chat-unread-and-refresh.md).
 * Why a dedicated trigger: onChatMessageCreated returns early for short chatter.
 */
exports.onChatRoomActivity = onDocumentCreated(
  "chatRooms/{roomId}/messages/{messageId}",
  async (event) => {
    const message = event.data?.data();
    const { roomActivityFromMessage } = require("./lib/chatRoomActivity");
    const patch = roomActivityFromMessage(message, {
      serverTimestamp: () => FieldValue.serverTimestamp(),
      increment: (n) => FieldValue.increment(n),
    });
    if (!patch) return;
    const { roomId } = event.params;
    await db
      .collection("chatRooms")
      .doc(roomId)
      .set(patch, { merge: true })
      .catch((err) =>
        console.warn("chat_room_activity_failed", err?.message || String(err)),
      );
  },
);

/**
 * Direct reply → in-app alert for the member who wrote the replied-to message.
 * Why separate from onChatMessageCreated: that trigger returns early for short
 * or non-visa chatter, which is exactly what most replies are.
 * Why skip Private AI: onStaffPrivateAiMessage owns team replies in pai_{uid}
 * (StaffPrivateAiScreen posts without replyTo, and replyTo would double-alert).
 */
exports.onChatReplyCreated = onDocumentCreated(
  "chatRooms/{roomId}/messages/{messageId}",
  async (event) => {
    const reply = event.data?.data();
    const { roomId, messageId } = event.params;

    // Why: one-level thread replies bump Functions-owned replyCount on the root.
    const countRootId = threadRootIdForCount(reply);
    if (countRootId) {
      await db
        .collection("chatRooms")
        .doc(roomId)
        .collection("messages")
        .doc(countRootId)
        .update({ replyCount: FieldValue.increment(1) })
        .catch((err) =>
          console.warn(
            "thread_reply_count_failed",
            err?.message || String(err),
          ),
        );
    }

    if (privateAiOwnerUidFromNotify(roomId)) return;

    const targetId = replyTargetId(reply);
    if (!targetId) return;

    // Why: the parent author is read here, never taken from the client's replyTo.
    const parentSnap = await db
      .collection("chatRooms")
      .doc(roomId)
      .collection("messages")
      .doc(targetId)
      .get();
    const decision = decideReplyNotification({
      reply,
      parent: parentSnap.exists ? parentSnap.data() : null,
    });
    if (!decision.notify) return;

    // Why: the alert text names the replier, so use the server's name for them,
    // not the nametag their app wrote (it could impersonate another member).
    const authorNametag = await serverNametagFor(reply.authorId);
    await createUserNotification(db, {
      uid: decision.uid,
      ...buildReplyNotification({ roomId, messageId, reply: { ...reply, authorNametag } }),
    }).catch((err) =>
      console.warn("notif_chat_reply_failed", err?.message || String(err))
    );
  }
);

/**
 * Private AI thread alerts (both directions):
 * - Staff post → member in-app/FCM + stamp staffEngagedAt on the room.
 * - Member post after staff engagement → Admin Alerts (not staff Chat PAI).
 * Why: Chat `_switchRoom` remaps every `pai_*` to the signed-in user’s room,
 * so member replies must never use `chat.home` for staff.
 */
exports.onStaffPrivateAiMessage = onDocumentCreated(
  "chatRooms/{roomId}/messages/{messageId}",
  async (event) => {
    const message = event.data?.data();
    const { roomId, messageId } = event.params;
    const ownerUid = privateAiOwnerUidFromNotify(roomId);
    if (!ownerUid) return;

    const authorId = String(message?.authorId || "").trim();
    const isStaffAuthor = authorId ? await authorIsStaff(authorId) : false;

    // Staff → member (existing path) + mark the room as staff-engaged.
    const staffToMember = decideStaffPrivateAiNotification({
      roomId,
      message,
      authorIsStaff: isStaffAuthor,
    });
    if (staffToMember.notify) {
      await db
        .collection("chatRooms")
        .doc(roomId)
        .set(
          {
            // Why: boolean equality query for Admin Safety Private AI inbox.
            staffEngaged: true,
            staffEngagedAt: FieldValue.serverTimestamp(),
          },
          { merge: true },
        )
        .catch((err) =>
          console.warn(
            "pai_staff_engaged_stamp_failed",
            err?.message || String(err),
          ),
        );

      const authorNametag = await serverNametagFor(authorId);
      await createUserNotification(db, {
        uid: staffToMember.uid,
        ...buildStaffPrivateAiNotification({
          roomId,
          messageId,
          message: { ...message, authorNametag },
        }),
      }).catch((err) =>
        console.warn("notif_staff_pai_failed", err?.message || String(err)),
      );
      return;
    }

    // Member → Admin Alerts after staff engagement (or reply-to-staff).
    let staffEngaged = false;
    try {
      const roomSnap = await db.collection("chatRooms").doc(roomId).get();
      const roomData = roomSnap.data() || {};
      staffEngaged =
        roomData.staffEngaged === true || Boolean(roomData.staffEngagedAt);
      // Why: backfill boolean so Admin inbox queries catch pre-flag rooms.
      if (staffEngaged && roomData.staffEngaged !== true) {
        await db
          .collection("chatRooms")
          .doc(roomId)
          .set({ staffEngaged: true }, { merge: true })
          .catch((err) =>
            console.warn(
              "pai_staff_engaged_backfill_failed",
              err?.message || String(err),
            ),
          );
      }
    } catch (err) {
      console.warn(
        "pai_staff_engaged_read_failed",
        err?.message || String(err),
      );
    }

    let replyParentIsStaff = false;
    const parentId = replyTargetId(message);
    if (parentId) {
      try {
        const parentSnap = await db
          .collection("chatRooms")
          .doc(roomId)
          .collection("messages")
          .doc(parentId)
          .get();
        const parentAuthor = String(parentSnap.data()?.authorId || "").trim();
        if (parentAuthor && parentAuthor !== ownerUid) {
          replyParentIsStaff = await authorIsStaff(parentAuthor);
        }
      } catch (err) {
        console.warn(
          "pai_reply_parent_staff_failed",
          err?.message || String(err),
        );
      }
    }

    const memberToAdmin = decideMemberPrivateAiAdminNotification({
      roomId,
      message,
      staffEngaged,
      replyParentIsStaff,
    });
    if (!memberToAdmin.notify) return;

    const authorNametag = await serverNametagFor(authorId);
    await createAdminNotification(db, {
      ...buildMemberPrivateAiAdminNotification({
        roomId,
        messageId,
        message: { ...message, authorNametag },
        ownerUid: memberToAdmin.uid,
      }),
    }).catch((err) =>
      console.warn("notif_member_pai_admin_failed", err?.message || String(err)),
    );
  },
);

/**
 * @mentions → in-app alert for each mentioned member.
 * Why: @handles were suggestion-only; client stamps `mentions: [uid]` so we
 * can alert without guessing display-name collisions.
 */
exports.onChatMentionCreated = onDocumentCreated(
  "chatRooms/{roomId}/messages/{messageId}",
  async (event) => {
    const message = event.data?.data();
    const decision = decideMentionNotifications(message);
    if (!decision.uids.length) return;

    const { roomId, messageId } = event.params;
    const authorNametag = await serverNametagFor(message.authorId);
    const stamped = { ...message, authorNametag };
    await Promise.all(
      decision.uids.map((uid) =>
        createUserNotification(db, {
          uid,
          ...buildMentionNotification({
            roomId,
            messageId,
            message: stamped,
            uid,
          }),
        }).catch((err) =>
          console.warn("notif_chat_mention_failed", err?.message || String(err)),
        ),
      ),
    );
  },
);

/**
 * Async AI audit of human community answers — reward accuracy, never punish.
 */
exports.onChatMessageCreated = onDocumentCreated(
  "chatRooms/{roomId}/messages/{messageId}",
  async (event) => {
    const snap = event.data;
    if (!snap) return;
    const data = snap.data() || {};
    if (data.fromAi || data.isSystem || data.skipAiAudit) return;
    const text = String(data.text || "").trim();
    if (text.length < 40) return;
    // Why: skip pure chatter / greetings.
    if (!/\b(visa|fee|nhs|gp|nmc|sponsor|cas|cos|housing|rent|bank|credit|home office|ukvi)\b/i.test(text)) {
      return;
    }

    const roomId = event.params.roomId;
    const messageId = event.params.messageId;
    const authorId = String(data.authorId || "");
    if (!authorId) return;

    const retrieved = await retrieveSources(db, { query: text });
    const fresh = (retrieved.chunks || []).filter((c) => !c.stale);
    let accuracyScore = "skip";
    let note = null;
    let delta = AI_CONFLICT_POINTS;
    let aiAccurate = false;

    // Heuristic conflict: message claims a £ fee that differs from a verified rule summary.
    const feeInMsg = text.match(/£\s?(\d{2,5})/);
    const feeInKb = fresh
      .map((c) => String(c.summary || "").match(/£\s?(\d{2,5})/))
      .find(Boolean);

    if (feeInMsg && feeInKb && feeInMsg[1] !== feeInKb[1]) {
      accuracyScore = "conflict";
      delta = AI_CONFLICT_POINTS;
      const source = fresh[0];
      note =
        `AI Correction: Thanks for jumping in! Just a quick update for everyone: ` +
        `a verified source currently lists £${feeInKb[1]}` +
        (source?.url ? ` (${source.url})` : "") +
        `. No points deducted — appreciate you helping.`;
    } else if (fresh.length >= 1) {
      accuracyScore = "high";
      delta = AI_ACCURATE_POINTS;
      aiAccurate = true;
      const source = fresh[0];
      // Rate-limit visible endorsements: ~30% of accurate audits.
      if (Math.random() < 0.35) {
        note =
          `AI Note: Spot on. This aligns with our verified knowledge` +
          (source?.title ? ` (${source.title})` : "") +
          ".";
      }
    } else {
      return;
    }

    const msgRef = db
      .collection("chatRooms")
      .doc(roomId)
      .collection("messages")
      .doc(messageId);

    await msgRef.set(
      {
        aiAudit: {
          accuracyScore,
          checkedAt: FieldValue.serverTimestamp(),
          ruleIds: fresh.slice(0, 3).map((c) => c.id),
        },
        aiNote: note || data.aiNote || null,
      },
      { merge: true }
    );

    if (delta > 0 || accuracyScore === "conflict") {
      const userRef = db.collection("users").doc(authorId);
      await db.runTransaction(async (tx) => {
        const userSnap = await tx.get(userRef);
        const current = userSnap.exists
          ? userSnap.data()?.reputation || emptySnapshot()
          : emptySnapshot();
        const next = applyDelta(current, {
          delta,
          aiAccurate,
          aiAudited: true,
        });
        tx.set(userRef, { reputation: next }, { merge: true });
        tx.set(db.collection("reputationEvents").doc(), {
          uid: authorId,
          delta,
          reason: `ai_audit_${accuracyScore}`,
          roomId,
          messageId,
          createdAt: FieldValue.serverTimestamp(),
        });
      });
      if (delta > 0) {
        await createUserNotification(db, {
          uid: authorId,
          type: "reputation",
          title: "AI verified your reply",
          body: `Your community answer earned +${delta} trust points.`,
          deepLink: "chat.home",
          sourceId: `ai_audit_${roomId}_${messageId}`,
          target: { roomId, messageId },
        }).catch((err) =>
          console.warn("notif_ai_rep_failed", err?.message || String(err))
        );
      }
    }

    if (note) {
      const expireAt = Timestamp.fromDate(
        new Date(Date.now() + 30 * 24 * 60 * 60 * 1000)
      );
      await db
        .collection("chatRooms")
        .doc(roomId)
        .collection("messages")
        .add({
          authorId: "gudgide_ai",
          text: note,
          createdAt: FieldValue.serverTimestamp(),
          expireAt,
          status: "active",
          clientId: `ai-audit-${messageId}`,
          corridor: data.corridor || null,
          topic: data.topic || null,
          fromAi: true,
          isSystem: true,
          skipAiAudit: true,
          helpfulCount: 0,
          verifiedCount: 0,
          authorNametag: {
            displayName: "gudgide AI",
            level: 0,
            tier: "member",
            trustScore: 99,
            topBadge: "Verifier",
          },
        });
    }
  }
);

/**
 * Daily ISO Document Control watcher — Tier 1 hash diff + HITL on material change.
 * Schedule: every day 06:00 UTC (Cloud Scheduler via Functions v2).
 */
exports.watchCorpus = onSchedule(
  {
    schedule: "0 6 * * *",
    timeZone: "UTC",
    secrets: [mailPass],
    timeoutSeconds: 540,
    memory: "512MiB",
  },
  async () => {
    let mailPassValue = null;
    try {
      mailPassValue = mailPass.value();
    } catch (_) {
      mailPassValue = null;
    }
    const summary = await runCorpusWatcher(db, {
      writeEscalation,
      mailPass: mailPassValue,
      limit: 40,
    });
    console.log("watchCorpus_complete", JSON.stringify(summary));
    return summary;
  }
);

/**
 * Daily directory source re-check — bumps verifiedAt or pending_review on listing cards.
 */
exports.watchDirectoryListings = onSchedule(
  {
    schedule: "30 6 * * *",
    timeZone: "UTC",
    timeoutSeconds: 300,
    memory: "256MiB",
  },
  async () => {
    const { recheckDirectoryListings } = require("./lib/directoryRecheck");
    const summary = await recheckDirectoryListings(db);
    console.log("watchDirectoryListings_complete", JSON.stringify(summary));
    return summary;
  }
);

/**
 * Daily topic research: researches the most urgent never-researched or due
 * chat topics with live search. Each topic renews on its ISO review cycle;
 * the backlog drains over several days (see topicResearch.js).
 */
exports.refreshTopicResearchDue = onSchedule(
  {
    schedule: "0 3 * * *",
    timeZone: "UTC",
    timeoutSeconds: 540,
    memory: "512MiB",
  },
  async () => {
    const summary = await runDueTopicResearch(db, { limit: 8 });
    console.log("refreshTopicResearchDue_complete", JSON.stringify(summary));
    return summary;
  }
);

/**
 * Staff: research one topic now (Admin → Topic research → Refresh).
 */
exports.refreshTopicResearch = onCall(
  { timeoutSeconds: 180, memory: "512MiB" },
  async (request) => {
    await requireStaffUid(request);
    const topic = findTopic(request.data?.tag);
    if (!topic) {
      throw new HttpsError("invalid-argument", "Unknown topic");
    }
    const snap = await db.collection(TOPIC_RESEARCH_COLLECTION).doc(topic.tag).get();
    const lastAttempt = snap.data()?.lastAttemptAt?.toDate?.();
    if (lastAttempt && Date.now() - lastAttempt.getTime() < MANUAL_REFRESH_COOLDOWN_MS) {
      throw new HttpsError(
        "resource-exhausted",
        "This topic was just researched. Try again in a couple of minutes."
      );
    }
    const result = await researchTopic(db, topic);
    return { ok: result.ok, tag: topic.tag, error: result.error || null };
  }
);

/**
 * Staff: approve a knowledge doc waiting for review (Tier 1 HITL overwrite).
 */
exports.approveKnowledgeDoc = onCall(
  { secrets: [mailPass] },
  async (request) => {
    const uid = await requireStaffUid(request);
    const collection = String(request.data?.collection || "ragCorpus");
    const documentId = String(request.data?.documentId || "").trim();
    if (!["ragCorpus", "verifiedRules"].includes(collection) || !documentId) {
      throw new HttpsError("invalid-argument", "collection + documentId required");
    }
    const ref = db.collection(collection).doc(documentId);
    const snap = await ref.get();
    if (!snap.exists) {
      throw new HttpsError("not-found", "Document not found");
    }
    const prior = { id: snap.id, ...snap.data() };
    await archiveKnowledgeVersion(db, {
      collection,
      documentId,
      prior,
      reason: "staff_approve",
      changedBy: uid,
    });
    const approved = applyApproval(
      {
        ...prior,
        contentHash: prior.pendingContentHash || prior.contentHash,
        summary: prior.pendingSummary || prior.summary,
      },
      uid
    );
    const control = buildControlMetadata(approved, {
      documentId,
      versionNumber: approved.versionNumber,
      approvedBy: uid,
      ownerId: prior.ownerId || uid,
      status: "active",
      contentHash: approved.contentHash,
    });
    await ref.set(
      {
        ...control,
        summary: approved.summary,
        reviewState: FieldValue.delete(),
        pendingContentHash: FieldValue.delete(),
        pendingFetchedAt: FieldValue.delete(),
        pendingSummary: FieldValue.delete(),
        pendingChangeSummary: FieldValue.delete(),
        pendingPlainEnglish: FieldValue.delete(),
        updatedAt: FieldValue.serverTimestamp(),
      },
      { merge: true }
    );
    const closed = await closeOpenEscalationsForDocument(
      documentId,
      "resolved",
      uid
    );
    return {
      ok: true,
      documentId,
      versionNumber: control.versionNumber,
      escalationsClosed: closed,
    };
  }
);

/**
 * Staff: leave a pending Tier 1 review for later (keep last approved content live).
 */
exports.deferKnowledgeReview = onCall(async (request) => {
  const uid = await requireStaffUid(request);
  const collection = String(request.data?.collection || "ragCorpus");
  const documentId = String(request.data?.documentId || "").trim();
  const escalationId = String(request.data?.escalationId || "").trim();
  if (!["ragCorpus", "verifiedRules"].includes(collection) || !documentId) {
    throw new HttpsError("invalid-argument", "collection + documentId required");
  }
  const ref = db.collection(collection).doc(documentId);
  const snap = await ref.get();
  if (!snap.exists) {
    throw new HttpsError("not-found", "Document not found");
  }
  const now = FieldValue.serverTimestamp();
  await ref.set(
    {
      staffDeferredAt: now,
      staffDeferredBy: uid,
      updatedAt: now,
    },
    { merge: true }
  );
  if (escalationId) {
    await db
      .collection("escalations")
      .doc(escalationId)
      .set(
        {
          status: "deferred",
          deferredAt: now,
          deferredBy: uid,
          updatedAt: now,
        },
        { merge: true }
      );
  } else {
    const open = await db
      .collection("escalations")
      .where("documentId", "==", documentId)
      .where("status", "==", "open")
      .get();
    if (!open.empty) {
      const batch = db.batch();
      for (const doc of open.docs) {
        batch.set(
          doc.ref,
          {
            status: "deferred",
            deferredAt: now,
            deferredBy: uid,
            updatedAt: now,
          },
          { merge: true }
        );
      }
      await batch.commit();
    }
  }
  return { ok: true, documentId, deferred: true };
});

/**
 * Mirror ISO knowledgeVersions → BigQuery on create.
 */
exports.onKnowledgeVersionCreated = onDocumentCreated(
  "knowledgeVersions/{id}",
  async (event) => {
    const snap = event.data;
    if (!snap) return null;
    try {
      await insertKnowledgeVersionRow(snap.id, snap.data() || {});
    } catch (e) {
      console.error("knowledge_bq_insert_failed", e?.message || e);
    }
    return null;
  }
);

/**
 * Nightly GCS export of knowledgeVersions (Bucket Lock deferred until DPIA).
 */
exports.exportKnowledgeArchive = onSchedule(
  {
    schedule: "30 5 * * *",
    timeZone: "UTC",
    timeoutSeconds: 540,
    memory: "512MiB",
  },
  async () => {
    const result = await exportKnowledgeVersionsToGcs(db, { limit: 500 });
    console.log("exportKnowledgeArchive_complete", JSON.stringify(result));
    return result;
  }
);

/**
 * Staff: backfill Vertex embeddings onto ragCorpus / verifiedRules.
 */
exports.embedKnowledgeDocs = onCall(
  { timeoutSeconds: 300, memory: "1GiB" },
  async (request) => {
    if (!request.auth?.uid) {
      throw new HttpsError("unauthenticated", "Sign in required");
    }
    const uid = request.auth.uid;
    const userSnap = await db.collection("users").doc(uid).get();
    const roles = userSnap.data()?.roles || [];
    const isStaff =
      roles.includes("staff") ||
      roles.includes("superAdmin") ||
      userSnap.data()?.isStaff === true;
    if (!isStaff) {
      throw new HttpsError("permission-denied", "Staff only");
    }
    const collection = String(request.data?.collection || "ragCorpus");
    const limit = Math.min(Number(request.data?.limit) || 40, 80);
    if (!["ragCorpus", "verifiedRules"].includes(collection)) {
      throw new HttpsError("invalid-argument", "bad collection");
    }
    const snap = await db.collection(collection).limit(limit).get();
    let ok = 0;
    let failed = 0;
    for (const doc of snap.docs) {
      try {
        await upsertDocEmbedding(db, collection, doc.id, {
          id: doc.id,
          ...doc.data(),
        });
        ok += 1;
      } catch (e) {
        failed += 1;
        console.warn("embed_doc_failed", doc.id, e?.message || e);
      }
    }
    return { ok, failed, collection };
  }
);

/**
 * Partner Tier 2 upsert — partner role or staff.
 * Why: the partnerId a partner may write for comes from the super-admin-written
 * invite for their verified email, never from the user document (clients used
 * to be able to set users.partnerId themselves). The partner record must also
 * be integrating/active and opted in to rule pushes.
 */
exports.partnerUpsertRule = onCall(async (request) => {
  if (!request.auth?.uid) {
    throw new HttpsError("unauthenticated", "Sign in required");
  }
  const uid = request.auth.uid;
  const userSnap = await db.collection("users").doc(uid).get();
  const data = userSnap.data() || {};
  const roles = data.roles || [];
  const isStaff =
    roles.includes("staff") ||
    roles.includes("superAdmin") ||
    data.isStaff === true;
  let partnerId;
  try {
    partnerId = await partnerCrm.authorizePartnerRulePush(db, {
      isStaff,
      roles,
      email: request.auth.token?.email || "",
      emailVerified: request.auth.token?.email_verified === true,
      requestedPartnerId: request.data?.partnerId,
    });
  } catch (e) {
    if (e instanceof partnerCrm.PartnerError) {
      throw new HttpsError(e.code, e.message);
    }
    throw e;
  }
  try {
    return await upsertPartnerRule(db, {
      partnerId,
      ruleKey: request.data?.ruleKey,
      value: request.data?.value,
      summary: request.data?.summary,
      sourceUrl: request.data?.sourceUrl,
      sourceDomain: request.data?.sourceDomain,
      numericValue: request.data?.numericValue,
      country: request.data?.country,
      topic: request.data?.topic,
      changedBy: `uid:${uid}`,
    });
  } catch (e) {
    const code = e?.code || "internal";
    if (code === "invalid-argument" || code === "permission-denied") {
      throw new HttpsError(code, e.message);
    }
    console.error("partner_upsert_failed", e?.message || e);
    throw new HttpsError("internal", "Partner upsert failed");
  }
});

// Partner CRM (admin dashboard). Staff may create/edit/negotiate; super admin
// only for activate/pause/end and invites. Rules live in lib/partnerCrm.js.
exports.partnerUpsert = onCall((request) => runPartnerCrm(partnerCrm.upsertPartner, request));
exports.partnerAddNote = onCall((request) => runPartnerCrm(partnerCrm.addPartnerNote, request));
exports.partnerSetStatus = onCall((request) => runPartnerCrm(partnerCrm.setPartnerStatus, request));
exports.partnerInviteUser = onCall((request) => runPartnerCrm(partnerCrm.invitePartnerUser, request));

let secretManagerClient;
/**
 * Read the latest version of a partner-* secret. The client is created on first
 * use so functions that never touch partner secrets do not load it.
 * Needs roles/secretmanager.secretAccessor on the functions service account.
 */
async function readPartnerSecret(name) {
  const { SecretManagerServiceClient } = require("@google-cloud/secret-manager");
  secretManagerClient = secretManagerClient || new SecretManagerServiceClient();
  const projectId = process.env.GCLOUD_PROJECT || process.env.GCP_PROJECT;
  const [version] = await secretManagerClient.accessSecretVersion({
    name: `projects/${projectId}/secrets/${name}/versions/latest`,
  });
  return version.payload.data.toString("utf8").trim();
}

exports.partnerSendRequest = onCall({ secrets: [mailPass], timeoutSeconds: 30 }, (request) =>
  runPartnerCrm(
    (database, actor, data) =>
      sendPartnerRequest(database, actor, data, {
        send: (mail) => sendMail({ mailPass: mailPass.value(), ...mail }),
      }),
    request
  )
);

exports.partnerTestConnection = onCall({ timeoutSeconds: 30 }, (request) =>
  runPartnerCrm(
    (database, actor, data) =>
      testPartnerConnection(database, actor, data, { readSecret: readPartnerSecret }),
    request
  )
);

/** Signed rule pushes from partner servers; the protocol is documented in lib/partnerWebhook.js. */
exports.partnerWebhook = onRequest({ timeoutSeconds: 30, cors: false }, async (req, res) => {
  if (req.method !== "POST") {
    res.status(405).json({ error: "method_not_allowed" });
    return;
  }
  const result = await handlePartnerWebhook(
    db,
    {
      partnerId: req.get("x-gudgide-partner"),
      timestamp: req.get("x-gudgide-timestamp"),
      signature: req.get("x-gudgide-signature"),
      rawBody: req.rawBody ? req.rawBody.toString("utf8") : "",
    },
    { readSecret: readPartnerSecret, upsertRule: upsertPartnerRule }
  );
  res.status(result.status).json(result.body);
});

/**
 * Rebuild Workspace month calendar from Journey tasks + verifiedRules lead times.
 */
exports.rebuildWorkspaceCalendar = onCall(
  {
    timeoutSeconds: 60,
    memory: "256MiB",
  },
  async (request) => {
    if (!request.auth?.uid) {
      throw new HttpsError("unauthenticated", "Sign in required");
    }
    try {
      const result = await rebuildWorkspaceCalendar(db, request.auth.uid);
      const uid = request.auth.uid;
      const dayKey = new Date().toISOString().slice(0, 10);
      if (result.fallingBehind) {
        await createUserNotification(db, {
          uid,
          type: "falling_behind",
          title: "Workspace: falling behind",
          body:
            result.criticalMissCount > 0
              ? `You have ${result.criticalMissCount} critical missed deadlines. Open Workspace for a rescue plan.`
              : "Critical deadlines are slipping. Open Workspace for a rescue plan.",
          deepLink: "workspace.rescue",
          sourceId: `falling_behind_${dayKey}`,
        }).catch((err) =>
          console.warn("notif_falling_behind_failed", err?.message || String(err))
        );
      } else if (result.criticalMissCount > 0) {
        await createUserNotification(db, {
          uid,
          type: "workspace_missed",
          title: "Workspace: missed deadline",
          body: "A critical Workspace deadline was marked missed. Review your calendar.",
          deepLink: "workspace.calendar",
          sourceId: `workspace_missed_${dayKey}`,
        }).catch((err) =>
          console.warn("notif_workspace_missed_failed", err?.message || String(err))
        );
      }
      return result;
    } catch (err) {
      console.error(
        "rebuild_workspace_calendar_failed",
        err?.message || String(err)
      );
      throw new HttpsError("internal", err?.message || "rebuild_failed");
    }
  }
);

/**
 * Apply a pending Workspace proposal after the member taps Confirm.
 */
exports.applyWorkspaceAction = onCall(
  {
    timeoutSeconds: 30,
    memory: "256MiB",
  },
  async (request) => {
    if (!request.auth?.uid) {
      throw new HttpsError("unauthenticated", "Sign in required");
    }
    const actionId = String(request.data?.actionId || "").trim();
    const discard = Boolean(request.data?.discard);
    try {
      if (discard) {
        return await discardPendingWorkspaceAction(
          db,
          request.auth.uid,
          actionId
        );
      }
      return await applyPendingWorkspaceAction(
        db,
        request.auth.uid,
        actionId
      );
    } catch (err) {
      console.error("apply_workspace_action_failed", err?.message || String(err));
      throw new HttpsError("internal", err?.message || "apply_failed");
    }
  }
);

/**
 * Gemini Flash organize + PII redact for Workspace Smart Notes.
 */
exports.organizeWorkspaceNote = onCall(
  {
    timeoutSeconds: 45,
    memory: "256MiB",
  },
  async (request) => {
    if (!request.auth?.uid) {
      throw new HttpsError("unauthenticated", "Sign in required");
    }
    const draftText = String(request.data?.draftText || "").trim();
    if (!draftText) {
      throw new HttpsError("invalid-argument", "draftText required");
    }
    const noteId = request.data?.noteId
      ? String(request.data.noteId).trim()
      : null;
    try {
      // Why: without AI consent the note is organised without the model, and
      // no allowance credit is spent on a call that never happens.
      const aiAllowed = await memberAllowsAi(db, request.auth.uid, "workspace");
      const allowance = aiAllowed
        ? await consumeAiAllowance(db, request.auth.uid)
        : { allowed: false };
      return await organizeWorkspaceNote(db, request.auth.uid, {
        draftText,
        noteId,
        useModel: allowance.allowed,
      });
    } catch (err) {
      console.error(
        "organize_workspace_note_failed",
        err?.message || String(err)
      );
      throw new HttpsError("internal", err?.message || "organize_failed");
    }
  }
);

/**
 * Keeps `publicProfiles/{uid}` — the only member data other members can read —
 * in step with `users/{uid}`. Server-owned: clients cannot write that collection.
 * Covers reputation changes, pins, photo/name edits, bans and deletion alike.
 * Design: docs/design/public-profile.md
 */
exports.syncPublicProfile = onDocumentWritten("users/{userId}", async (event) => {
  const uid = event.params.userId;
  const plan = planPublicProfileSync(
    event.data?.before?.exists ? event.data.before.data() : null,
    event.data?.after?.exists ? event.data.after.data() : null
  );
  if (plan.action === "skip") return;
  const ref = db.collection("publicProfiles").doc(uid);
  try {
    if (plan.action === "delete") {
      await ref.delete();
    } else {
      await ref.set({ ...plan.data, updatedAt: FieldValue.serverTimestamp() });
    }
  } catch (err) {
    // Why: a failed sync leaves the card on the message-nametag fallback until
    // the next users/{uid} write or scripts/backfillPublicProfiles.js heals it.
    console.error("public_profile_sync_failed", {
      uid,
      action: plan.action,
      error: err?.message || String(err),
    });
  }
});

/** Chat nametag for a member, built from their `users/{uid}` doc (server truth). */
async function serverNametagFor(authorId) {
  const uid = String(authorId || "");
  if (!uid) return nametagFromUser(null);
  const snap = await db.collection("users").doc(uid).get();
  return nametagFromUser(snap.exists ? snap.data() : null);
}

/** True when users/{uid}.roles includes staff or superAdmin. */
async function authorIsStaff(authorId) {
  const uid = String(authorId || "");
  if (!uid) return false;
  const snap = await db.collection("users").doc(uid).get();
  const roles = Array.isArray(snap.data()?.roles)
    ? snap.data().roles.map(String)
    : [];
  return roles.includes("staff") || roles.includes("superAdmin");
}

/**
 * Replaces the nametag a member's app wrote on a new message with one built
 * from server data, and marks it `nametagVerified` so readers can tell.
 * Also stamps `fromStaff` from the author's roles so chat UI can keep staff
 * bubbles on the AI/team lane (clients must not claim fromStaff).
 * Why: the app writes name, level, tier and Trust Score itself, so a modified
 * client could claim any of them. Rules stop clients setting `nametagVerified`
 * or fromStaff true. Until this runs (a second or two) readers treat the
 * claims as unverified.
 * Design: docs/design/public-profile.md
 */
exports.stampMessageNametag = onDocumentCreated(
  "chatRooms/{roomId}/messages/{messageId}",
  async (event) => {
    const snap = event.data;
    if (!snap) return;
    const data = snap.data() || {};
    // AI / system lines are written by Functions with their own nametag.
    if (data.fromAi || data.isSystem || data.nametagVerified === true) return;
    const authorId = String(data.authorId || "");
    if (!authorId) return;
    const { roomId, messageId } = event.params;
    try {
      const [authorNametag, fromStaff] = await Promise.all([
        serverNametagFor(authorId),
        authorIsStaff(authorId),
      ]);
      await snap.ref.update({
        authorNametag,
        nametagVerified: true,
        fromStaff,
      });
    } catch (err) {
      // Why: the message stays readable but unverified; scripts/backfillMessageNametags.js heals it.
      console.error("message_nametag_stamp_failed", {
        roomId,
        messageId,
        error: err?.message || String(err),
      });
    }
  }
);

/**
 * Soft-delete: schedule account anonymization after a 30-day grace period.
 * Client must re-authenticate before calling. Auth is not deleted until the
 * scheduled hard-anonymization job runs (so login can cancel).
 */
exports.requestAccountDeletion = onCall(
  { secrets: [mailPass], timeoutSeconds: 60 },
  async (request) => {
    if (!request.auth?.uid) {
      throw new HttpsError("unauthenticated", "Sign in required");
    }
    const uid = request.auth.uid;
    const userSnap = await db.collection("users").doc(uid).get();
    const userData = userSnap.data() || {};
    if (userData.accountStatus === "scheduled_for_deletion") {
      return {
        ok: true,
        alreadyScheduled: true,
        requestId: userData.deletionRequestId || null,
        dueAt: userData.deletionDueAt?.toDate?.()?.toISOString?.() || null,
        graceDays: GRACE_DAYS,
      };
    }
    if (userData.accountStatus === "anonymized") {
      throw new HttpsError("failed-precondition", "Account already anonymized");
    }

    // Why: validate before scheduling so a rejected survey leaves the account untouched.
    const parsed = parseDeletionSurvey(request.data, userData);
    if (parsed.error) {
      throw new HttpsError("invalid-argument", parsed.error);
    }
    const { survey } = parsed;

    const email =
      String(userData.email || request.auth.token.email || "")
        .trim()
        .toLowerCase() || "";
    const fullLegalName = String(userData.fullLegalName || "").trim();
    const scheduled = await scheduleAccountDeletion(db, {
      uid,
      email,
      fullLegalName,
      survey,
    });

    const due = new Date(scheduled.dueAt);
    const dueLabel = `on ${due.toLocaleDateString("en-GB", {
      day: "numeric",
      month: "long",
      year: "numeric",
      timeZone: "UTC",
    })} (UTC)`;

    // Why: the member's mail and the team's report are separate sends. Neither
    // BCCs the other — the team must never get a copy of the member's mail
    // instead of a report, and the member must never see the team's report.
    // The Admin dashboard reads Firestore, so a mail failure cannot hide a request.
    let pass = null;
    try {
      pass = mailPass.value();
    } catch (_) {
      pass = null;
    }
    if (pass && email) {
      const mail = buildAccountDeletionCoolingOffEmail({
        email,
        dueLabel,
        requestId: scheduled.requestId,
        contactPreference: survey.contactPreference,
        phone: survey.phone,
      });
      const sent = await safeSendMail(pass, {
        to: email,
        subject: mail.subject,
        text: mail.text,
        html: mail.html,
        attachments: mail.attachments,
        bccReporting: false,
      });
      if (!sent) {
        console.warn(
          "account_deletion_member_email_failed",
          JSON.stringify({ requestId: scheduled.requestId })
        );
      }
    }
    if (pass) {
      const ops = buildAccountDeletionOpsReportEmail({
        requestId: scheduled.requestId,
        uid,
        fullLegalName,
        email,
        phone: survey.phone,
        contactPreference: survey.contactPreference,
        reasonLabel: survey.reasonLabel,
        reasonDetail: survey.reasonDetail,
        planTier: userData.planTier,
        dueLabel,
        hasComplaint: survey.hasComplaint === true,
      });
      const delivered = await deliverOpsEmail(pass, "deletion", ops, {
        // Why: complaint deletions keep high mail priority; normal exits still
        // notify ops but do not use emergency headers.
        priority: survey.hasComplaint === true ? "high" : "normal",
      });
      if (!delivered.sent) {
        console.error(
          "account_deletion_ops_report_failed",
          JSON.stringify({ requestId: scheduled.requestId })
        );
      }
    }

    return {
      ok: true,
      alreadyScheduled: false,
      requestId: scheduled.requestId,
      dueAt: scheduled.dueAt,
      graceDays: scheduled.graceDays,
      contactPreference: survey.contactPreference,
    };
  }
);

/**
 * Cancel a pending soft-delete (called after login during the grace period).
 */
exports.cancelAccountDeletion = onCall(
  { timeoutSeconds: 30 },
  async (request) => {
    if (!request.auth?.uid) {
      throw new HttpsError("unauthenticated", "Sign in required");
    }
    const result = await cancelAccountDeletion(db, { uid: request.auth.uid });
    return { ok: true, ...result };
  }
);

/**
 * Daily: drop lapsed prepaid Plus passes to Free, and warn 3 days before one ends.
 * Why: entitlements are enforced server-side, so a lapse must not wait for the
 * member to open the app. Expiry runs first, so a pass that just ended is not
 * reminded.
 */
exports.processPlanExpiries = onSchedule(
  {
    schedule: "30 4 * * *",
    timeZone: "UTC",
    timeoutSeconds: 540,
    memory: "512MiB",
    secrets: [mailPass],
  },
  async () => {
    const now = new Date();
    const expiry = await expireLapsedPasses(db, { now });
    const reminders = await remindExpiringPasses(db, {
      now,
      sendReminder: ({ email, expiresAt }) => {
        const expiresLabel = `on ${expiresAt.toLocaleDateString("en-GB", {
          day: "numeric",
          month: "long",
          year: "numeric",
          timeZone: "UTC",
        })} (UTC)`;
        const mail = buildPlanExpiryReminderEmail({ email, expiresLabel });
        return safeSendMail(mailPass.value(), {
          to: email,
          subject: mail.subject,
          text: mail.text,
          html: mail.html,
          attachments: mail.attachments,
        });
      },
    });
    console.log(
      "processPlanExpiries_complete",
      JSON.stringify({ expiry, reminders })
    );
    return { expiry, reminders };
  }
);

/**
 * Daily hard anonymization for accounts past their 30-day due date.
 */
exports.processScheduledAccountDeletions = onSchedule(
  {
    schedule: "15 4 * * *",
    timeZone: "UTC",
    timeoutSeconds: 540,
    memory: "1GiB",
  },
  async () => {
    const result = await processScheduledAccountDeletions(db, { limit: 5 });
    console.log(
      "processScheduledAccountDeletions_complete",
      JSON.stringify({
        processed: result.processed,
        ok: result.results.filter((r) => r.ok).length,
        failed: result.results.filter((r) => !r.ok).length,
      })
    );
    return result;
  }
);

/** Layer A keyword enrichment — runs alongside AI audit on new chat messages. */
exports.onChatMessageKeywordLayerA = onDocumentCreated(
  "chatRooms/{roomId}/messages/{messageId}",
  async (event) => {
    const snap = event.data;
    if (!snap) return null;
    const data = snap.data() || {};
    if (data.fromAi || data.isSystem) return null;
    const text = String(data.text || "").trim();
    if (text.length < 12) return null;
    const roomId = event.params.roomId;
    const corridor = roomId.startsWith("ng_")
      ? "NG"
      : roomId.startsWith("uk_")
        ? "UK"
        : null;
    try {
      return await enrichKeywordLayerA(db, {
        messageId: event.params.messageId,
        roomId,
        userId: String(data.authorId || data.userId || ""),
        text,
        corridor,
        lifecycleStage: data.lifecycleStage || null,
      });
    } catch (err) {
      console.error("keyword_layer_a_failed", err?.message || err);
      return null;
    }
  }
);

/** Tier 2: mirror chat messages to BigQuery for analytics / Layer B. */
exports.onChatMessageBigQueryStream = onDocumentCreated(
  {
    document: "chatRooms/{roomId}/messages/{messageId}",
    memory: "256MiB",
  },
  async (event) => {
    const snap = event.data;
    if (!snap) return null;
    const data = snap.data() || {};
    try {
      await insertChatMessageRow(
        event.params.roomId,
        event.params.messageId,
        {
          ...data,
          userId: data.authorId || data.userId,
          corridor: event.params.roomId.startsWith("ng_")
            ? "NG"
            : event.params.roomId.startsWith("uk_")
              ? "UK"
              : "",
        },
        "create"
      );
    } catch (err) {
      console.warn("chat_bq_stream_failed", err?.message || String(err));
    }
    return null;
  }
);

exports.refreshKeywordLayerB = onSchedule(
  {
    schedule: "every monday 04:00",
    timeZone: "UTC",
    timeoutSeconds: 300,
    memory: "512MiB",
  },
  async () => {
    const summary = await runKeywordLayerBJob(db, { limit: 400 });
    console.log("refreshKeywordLayerB_complete", JSON.stringify(summary));
    return summary;
  }
);

exports.refreshRelocationGapAgg = onSchedule(
  {
    schedule: "every monday 05:00",
    timeZone: "UTC",
    timeoutSeconds: 540,
    memory: "512MiB",
  },
  async () => {
    const summary = await runRelocationGapAggJob(db, { limit: 800 });
    console.log("refreshRelocationGapAgg_complete", JSON.stringify(summary));
    return summary;
  }
);

exports.refreshJourneyEnrichment = onSchedule(
  {
    schedule: "every monday 06:00",
    timeZone: "UTC",
    timeoutSeconds: 540,
    memory: "512MiB",
  },
  async () => {
    const summary = await runWeeklyJourneyEnrichment(db, { limit: 25 });
    console.log("refreshJourneyEnrichment_complete", JSON.stringify(summary));
    return summary;
  }
);

/**
 * Weekly Journey R&D rollup (JRN-001 §3.5) — gated metrics for Admin Insights.
 */
exports.refreshJourneyRdMetrics = onSchedule(
  {
    schedule: "every monday 07:00",
    timeZone: "UTC",
    timeoutSeconds: 540,
    memory: "512MiB",
  },
  async () => {
    const summary = await journeyRd.runJourneyRdRollup(db, { limit: 2000 });
    console.log("refreshJourneyRdMetrics_complete", JSON.stringify(summary));
    return summary;
  }
);

/** Staff: refresh Journey R&D metrics now (Admin → Insights → Journey R&D). */
exports.refreshJourneyRdMetricsNow = onCall(
  { timeoutSeconds: 180, memory: "512MiB" },
  async (request) => {
    await requireStaffUid(request);
    return journeyRd.runJourneyRdRollup(db, { limit: 2000 });
  }
);

/** Staff: update phase/risk follow-up status on the Journey R&D board. */
exports.updateJourneyRdItem = onCall(async (request) => {
  const uid = await requireStaffUid(request);
  return journeyRd.updateJourneyRdItem(db, uid, request.data || {});
});

/** Staff: ensure board seed + return snapshot. */
exports.readJourneyRdBoard = onCall(async (request) => {
  await requireStaffUid(request);
  return journeyRd.readJourneyRdBoard(db);
});

exports.submitAdminAgentFeedback = onCall(async (request) => {
  const uid = await requireStaffUid(request);
  return staffInsightsTools.recordAdminAgentFeedback(db, uid, request.data || {});
});

exports.updateModerationFlag = onCall(async (request) => {
  const uid = await requireStaffUid(request);
  return adminOps.updateModerationFlag(db, uid, request.data || {});
});

exports.reinstateMember = onCall(async (request) => {
  const uid = await requireStaffUid(request);
  const customerSafe = require("./lib/customerSafe");
  await customerSafe.requireSuperAdminMfa(db, request, uid);
  return adminOps.reinstateMember(db, uid, request.data || {});
});

exports.markFeedbackStatus = onCall(async (request) => {
  const uid = await requireStaffUid(request);
  return adminOps.markFeedbackStatus(db, uid, request.data || {});
});

exports.markDeletionContacted = onCall(async (request) => {
  const uid = await requireStaffUid(request);
  return adminOps.markDeletionContacted(db, uid, request.data || {});
});

/** Staff: drop from Admin queue; auto timeline still erases when due. */
exports.dismissDeletionRequest = onCall(async (request) => {
  const uid = await requireStaffUid(request);
  return adminOps.dismissDeletionRequest(db, uid, request.data || {});
});

/** Staff: cancel soft-delete after convincing the member to stay. */
exports.cancelDeletionConvincedToStay = onCall(async (request) => {
  const uid = await requireStaffUid(request);
  return adminOps.cancelDeletionConvincedToStay(db, uid, request.data || {});
});

/** Staff: immediate hard anonymization (skip 30-day grace). */
exports.adminEraseAccountNow = onCall(
  { timeoutSeconds: 540, memory: "1GiB" },
  async (request) => {
    const uid = await requireStaffUid(request);
    return adminEraseAccountNow(db, uid, request.data || {});
  }
);

/** Member: open a UK GDPR / NDPA rights request. */
exports.createRightsRequest = onCall(async (request) => {
  if (!request.auth?.uid) {
    throw new HttpsError("unauthenticated", "Sign in required");
  }
  const uid = request.auth.uid;
  const userSnap = await db.collection("users").doc(uid).get();
  const email =
    String(userSnap.data()?.email || request.auth.token.email || "")
      .trim()
      .toLowerCase() || "";
  return accountRights.createRightsRequest(db, {
    uid,
    email,
    type: request.data?.type,
    detail: request.data?.detail,
    secondaryConfirm: request.data?.secondaryConfirm === true,
  });
});

/** Staff: fulfil access/portability with a time-limited export download. */
exports.fulfilRightsExport = onCall(
  { timeoutSeconds: 300, memory: "1GiB" },
  async (request) => {
    const uid = await requireStaffUid(request);
    return accountRights.fulfilAccessExport(db, uid, request.data || {});
  }
);

/** Staff: update rights case (status, hold, Art 19, extension). */
exports.updateRightsRequest = onCall(async (request) => {
  const uid = await requireStaffUid(request);
  return accountRights.updateRightsRequest(db, uid, request.data || {});
});

exports.resolveEscalation = onCall(async (request) => {
  const uid = await requireStaffUid(request);
  return adminOps.resolveEscalation(db, uid, request.data || {});
});

exports.grantMemberPlan = onCall(async (request) => {
  const uid = await requireStaffUid(request);
  const customerSafe = require("./lib/customerSafe");
  await customerSafe.requireSuperAdminMfa(db, request, uid);
  return adminOps.grantMemberPlan(db, uid, request.data || {});
});

exports.setClusterStatus = onCall(async (request) => {
  const uid = await requireStaffUid(request);
  return adminOps.setClusterStatus(db, uid, request.data || {});
});

exports.revokeAdminInvite = onCall(async (request) => {
  const uid = await requireStaffUid(request);
  return adminOps.revokeAdminInvite(db, uid, request.data || {});
});

/** Super admin: create/update staff invite + branded email. */
exports.inviteStaff = onCall({ secrets: [mailPass] }, async (request) => {
  const uid = await requireStaffUid(request);
  const customerSafe = require("./lib/customerSafe");
  await customerSafe.requireSuperAdminMfa(db, request, uid);
  let pass = null;
  try {
    pass = mailPass.value();
  } catch (_) {
    pass = null;
  }
  return adminOps.inviteStaff(db, uid, request.data || {}, {
    sendMailFn: pass
      ? async (payload) => safeSendMail(pass, payload)
      : undefined,
  });
});

/** Super admin: resend staff invite email and refresh expiry. */
exports.resendStaffInvite = onCall({ secrets: [mailPass] }, async (request) => {
  const uid = await requireStaffUid(request);
  const customerSafe = require("./lib/customerSafe");
  await customerSafe.requireSuperAdminMfa(db, request, uid);
  let pass = null;
  try {
    pass = mailPass.value();
  } catch (_) {
    pass = null;
  }
  return adminOps.resendStaffInvite(db, uid, request.data || {}, {
    sendMailFn: pass
      ? async (payload) => safeSendMail(pass, payload)
      : undefined,
  });
});

/**
 * Invitee accepts staff invite (roles + employment + suggested pack).
 * Auth required; email must match the invite doc.
 */
exports.acceptStaffInvite = onCall(async (request) => {
  const uid = request.auth?.uid;
  if (!uid) {
    throw new HttpsError("unauthenticated", "Sign in required");
  }
  const email =
    request.data?.email ||
    request.auth?.token?.email ||
    "";
  return adminOps.acceptStaffInvite(db, uid, { email });
});

/** Super admin: seed departments/teams from GudGideOrg catalog (flag may stay false). */
exports.seedOrgCatalog = onCall(async (request) => {
  const uid = await requireStaffUid(request);
  const customerSafe = require("./lib/customerSafe");
  await customerSafe.requireSuperAdminMfa(db, request, uid);
  const orgLayer = require("./lib/orgLayer");
  return orgLayer.seedOrgCatalog(db, uid);
});

/** Super admin: move staff between department/team (Organization hub). */
exports.moveStaffOrgPlacement = onCall(async (request) => {
  const uid = await requireStaffUid(request);
  const customerSafe = require("./lib/customerSafe");
  await customerSafe.requireSuperAdminMfa(db, request, uid);
  const orgLayer = require("./lib/orgLayer");
  return orgLayer.moveStaffOrgPlacement(db, uid, request.data || {});
});

exports.upsertOrgMeeting = onCall(async (request) => {
  const uid = await requireStaffUid(request);
  const customerSafe = require("./lib/customerSafe");
  await customerSafe.requireSuperAdminMfa(db, request, uid);
  const orgLayer = require("./lib/orgLayer");
  return orgLayer.upsertOrgMeeting(db, uid, request.data || {});
});

exports.upsertOrgMetric = onCall(async (request) => {
  const uid = await requireStaffUid(request);
  const customerSafe = require("./lib/customerSafe");
  await customerSafe.requireSuperAdminMfa(db, request, uid);
  const orgLayer = require("./lib/orgLayer");
  return orgLayer.upsertOrgMetric(db, uid, request.data || {});
});

exports.createPromotionCase = onCall(async (request) => {
  const uid = await requireStaffUid(request);
  const customerSafe = require("./lib/customerSafe");
  await customerSafe.requireSuperAdminMfa(db, request, uid);
  const orgLayer = require("./lib/orgLayer");
  return orgLayer.createPromotionCase(db, uid, request.data || {});
});

exports.setAdminPrivileges = onCall(async (request) => {
  const uid = await requireStaffUid(request);
  const customerSafe = require("./lib/customerSafe");
  await customerSafe.requireSuperAdminMfa(db, request, uid);
  return adminOps.setAdminPrivileges(db, uid, request.data || {});
});

/** Super admin: assign staff / superAdmin / partner roles on an account. */
exports.setStaffRoles = onCall(async (request) => {
  const uid = await requireStaffUid(request);
  const customerSafe = require("./lib/customerSafe");
  await customerSafe.requireSuperAdminMfa(db, request, uid);
  return adminOps.setStaffRoles(db, uid, request.data || {});
});

/** Staff CRM: ops-safe customer directory (no raw users/{uid} client reads). */
exports.listCustomersSafe = onCall(async (request) => {
  const uid = await requireStaffUid(request);
  const customerSafe = require("./lib/customerSafe");
  await customerSafe.requireStaffPiiMfa(db, request, uid);
  return customerSafe.listCustomersSafe(db, uid, request.data || {});
});

/** Staff CRM: one customer dossier with privilege-gated PII + audit. */
exports.getCustomerSafe = onCall(async (request) => {
  const uid = await requireStaffUid(request);
  const customerSafe = require("./lib/customerSafe");
  await customerSafe.requireStaffPiiMfa(db, request, uid);
  return customerSafe.getCustomerSafe(db, uid, request.data || {});
});

/** Claim / unclaim Safety or feedback cases. */
exports.claimAdminCase = onCall(async (request) => {
  const uid = await requireStaffUid(request);
  return adminOps.claimAdminCase(db, uid, request.data || {});
});

/**
 * Staff / superAdmin: stamp mfaEnrolledAt after real Auth MFA factors exist.
 * Soft mfaSessionOkUntil is cleared — privileged callables need
 * firebase.sign_in_second_factor on the ID token.
 */
async function syncStaffMfaEnrollmentImpl(uid) {
  const roles =
    (await db.collection("users").doc(uid).get()).data()?.roles || [];
  if (!roles.includes("superAdmin") && !roles.includes("staff")) {
    throw new HttpsError("permission-denied", "Staff only");
  }
  const authUser = await getAuth().getUser(uid);
  const factors = authUser.multiFactor?.enrolledFactors || [];
  if (factors.length === 0) {
    throw new HttpsError(
      "failed-precondition",
      "Enroll authenticator (TOTP) or passkey in Auth first"
    );
  }
  await db
    .collection("users")
    .doc(uid)
    .set(
      {
        mfaEnrolledAt: FieldValue.serverTimestamp(),
        mfaFactorCount: factors.length,
        updatedAt: FieldValue.serverTimestamp(),
      },
      { merge: true }
    );
  try {
    await db.collection("users").doc(uid).update({
      mfaSessionOkUntil: FieldValue.delete(),
    });
  } catch (_) {
    // Field may not exist.
  }
  return { ok: true, factorCount: factors.length };
}

exports.syncStaffMfaEnrollment = onCall(async (request) => {
  const uid = await requireStaffUid(request);
  return syncStaffMfaEnrollmentImpl(uid);
});

/** @deprecated Prefer syncStaffMfaEnrollment — kept for older clients. */
exports.markSuperAdminMfaEnrolled = onCall(async (request) => {
  const uid = await requireStaffUid(request);
  return syncStaffMfaEnrollmentImpl(uid);
});

/**
 * Issue one-time MFA backup codes after TOTP enrollment (hashes only in Firestore).
 * Emails plaintext codes with the security branded template when SMTP is available.
 */
exports.issueStaffMfaBackupCodes = onCall(
  { secrets: [mailPass] },
  async (request) => {
    const uid = await requireStaffUid(request);
    const mfaBackupCodes = require("./lib/mfaBackupCodes");
    let pass = null;
    try {
      pass = mailPass.value();
    } catch (_) {
      pass = null;
    }
    return mfaBackupCodes.issueBackupCodes(db, uid, {
      sendMailFn: async ({ email, codes }) => {
        if (!pass) return false;
        const mail = buildMfaBackupCodesEmail({ email, codes });
        const sent = await safeSendMail(pass, {
          to: email,
          subject: mail.subject,
          text: mail.text,
          html: mail.html,
          attachments: mail.attachments,
          bccReporting: false,
        });
        return Boolean(sent);
      },
    });
  }
);

/**
 * Public-ish recovery: password + unused backup code → custom token (skips MFA UI).
 * Rate-limited; staff/superAdmin accounts only.
 */
exports.redeemStaffMfaBackupCode = onCall(async (request) => {
  const mfaBackupCodes = require("./lib/mfaBackupCodes");
  const apiKey =
    process.env.GCLOUD_PROJECT === "gudgide" || process.env.GCP_PROJECT === "gudgide"
      ? "AIzaSyDUvFsyHJOE04lOfD37oEI7Onrw6NoyfeI"
      : String(process.env.FIREBASE_WEB_API_KEY || "").trim();
  const ip = clientIpFromRequest(request) || "";
  return mfaBackupCodes.redeemBackupCode(db, {
    email: request.data?.email,
    password: request.data?.password,
    code: request.data?.code,
    apiKey,
    clientKey: ip || null,
  });
});

/** Record optional WebAuthn credential id preference (not Auth MFA itself). */
exports.recordStaffPasskeyPreference = onCall(async (request) => {
  const uid = await requireStaffUid(request);
  const adminSecurity = require("./lib/adminSecurity");
  return adminSecurity.recordPasskeyPreference(db, uid, request.data || {});
});

/** Staff security hub: factors, passkeys, devices, sessions, policy. */
exports.getAdminSecurityState = onCall(async (request) => {
  const uid = await requireStaffUid(request);
  const adminSecurity = require("./lib/adminSecurity");
  return adminSecurity.getAdminSecurityState(db, uid);
});

/** Register / refresh this Admin device session (enforces device caps). */
exports.touchAdminSession = onCall(async (request) => {
  const uid = await requireStaffUid(request);
  const adminSecurity = require("./lib/adminSecurity");
  return adminSecurity.touchAdminSession(db, uid, request.data || {});
});

exports.renameAdminFactor = onCall(async (request) => {
  const uid = await requireStaffUid(request);
  const adminSecurity = require("./lib/adminSecurity");
  return adminSecurity.renameAdminFactor(db, uid, request.data || {});
});

exports.renameAdminDevice = onCall(async (request) => {
  const uid = await requireStaffUid(request);
  const adminSecurity = require("./lib/adminSecurity");
  return adminSecurity.renameAdminDevice(db, uid, request.data || {});
});

exports.revokeAdminDevice = onCall(async (request) => {
  const uid = await requireStaffUid(request);
  const adminSecurity = require("./lib/adminSecurity");
  return adminSecurity.revokeAdminDevice(db, uid, request.data || {});
});

exports.approveAdminSession = onCall(async (request) => {
  const uid = await requireStaffUid(request);
  const adminSecurity = require("./lib/adminSecurity");
  return adminSecurity.approveAdminSession(db, uid, request.data || {});
});

/** Hourly: strip expired temporary privilege grants. */
exports.stripExpiredAdminPrivileges = onSchedule(
  { schedule: "every 60 minutes" },
  async () => {
    const customerSafe = require("./lib/customerSafe");
    return customerSafe.stripExpiredPrivileges(db);
  }
);

/** Public/auth: which destination ISO codes are live (defaults to GB). */
exports.getLaunchedDestinations = onCall(async () => {
  return destinationLaunch.getLaunchedDestinations(db);
});

/** Opt in for email when a destination launches (pre-reg or signed-in). */
exports.optInDestinationLaunch = onCall(async (request) => {
  const email =
    request.data?.email ||
    request.auth?.token?.email ||
    "";
  try {
    return await destinationLaunch.optInDestinationLaunch(db, {
      email,
      destinationCountry: request.data?.destinationCountry,
      source: request.data?.source,
      uid: request.auth?.uid || null,
    });
  } catch (err) {
    if (err instanceof HttpsError) throw err;
    console.error("opt_in_destination_failed", err?.message || String(err));
    throw new HttpsError("internal", "opt_in_failed");
  }
});

/**
 * Admin Customers: mark destination launched + fan-out in-app + email.
 */
exports.adminLaunchDestination = onCall(
  { secrets: [mailPass], timeoutSeconds: 300 },
  async (request) => {
    const uid = await requireStaffUid(request);
    let pass = null;
    try {
      pass = mailPass.value();
    } catch (_) {
      pass = null;
    }
    const sendMailFn = pass
      ? async ({ to, mail }) => {
          if (!to || !mail) return false;
          const meta = await safeSendMail(pass, {
            to,
            subject: mail.subject,
            text: mail.text,
            html: mail.html,
            attachments: mail.attachments,
            bccReporting: false,
          });
          return Boolean(
            meta && (meta.messageId || meta.accepted || meta.ok !== false)
          );
        }
      : null;

    try {
      return await destinationLaunch.adminLaunchDestination(db, uid, {
        destinationCountry: request.data?.destinationCountry,
        title: request.data?.title,
        body: request.data?.body,
        sendMailFn,
      });
    } catch (err) {
      if (err instanceof HttpsError) throw err;
      console.error("admin_launch_destination_failed", err?.message || String(err));
      throw new HttpsError("internal", "launch_failed");
    }
  }
);

exports.adminGetCountryLaunchStats = onCall(async (request) => {
  const uid = await requireStaffUid(request);
  try {
    return await destinationLaunch.adminGetCountryLaunchStats(db, uid, {
      campaignId: request.data?.campaignId,
      destinationCountry: request.data?.destinationCountry,
    });
  } catch (err) {
    if (err instanceof HttpsError) throw err;
    console.error("admin_country_launch_stats_failed", err?.message || String(err));
    throw new HttpsError("internal", "stats_failed");
  }
});

exports.listCountryLaunchCampaigns = onCall(async (request) => {
  const uid = await requireStaffUid(request);
  try {
    return await destinationLaunch.listCountryLaunchCampaigns(db, uid, {
      limit: request.data?.limit,
    });
  } catch (err) {
    if (err instanceof HttpsError) throw err;
    console.error("list_country_launch_failed", err?.message || String(err));
    throw new HttpsError("internal", "list_failed");
  }
});

const DIASPORA_BRIEFINGS = "diasporaBriefings";

/**
 * Dual-write one approved briefing into both Lounges (idempotent).
 * @returns {{ ok: boolean, contentId: string, roomMessageIds?: object, reason?: string }}
 */
async function publishOneDiasporaBrief(contentId, briefData) {
  const decision = diasporaBriefs.decidePublishDue(briefData, new Date());
  if (!decision.publish) {
    return { ok: false, contentId, reason: decision.reason };
  }
  const text = diasporaBriefs.assembleBriefBody(briefData);
  const cites = diasporaBriefs.normalizeCitations(briefData.citations);
  const roomMessageIds = {
    ...(briefData.roomMessageIds && typeof briefData.roomMessageIds === "object"
      ? briefData.roomMessageIds
      : {}),
  };
  for (const roomId of diasporaBriefs.LOUNGE_ROOMS) {
    if (roomMessageIds[roomId]) continue;
    const meta = ROOM_META[roomId] || {};
    const published = await publishAiRoomMessage({
      roomId,
      text,
      corridor: meta.corridor || null,
      topic: "general",
      citations: cites,
      clientId: diasporaBriefs.briefClientId(contentId, roomId),
      messageKind: diasporaBriefs.MESSAGE_KIND,
      contentId,
    });
    if (!published?.id) {
      throw new Error(`brief_publish_failed_${roomId}`);
    }
    roomMessageIds[roomId] = published.id;
  }
  await db.collection(DIASPORA_BRIEFINGS).doc(contentId).set(
    {
      status: "published",
      publishedAt: FieldValue.serverTimestamp(),
      roomMessageIds,
      updatedAt: FieldValue.serverTimestamp(),
    },
    { merge: true }
  );
  return { ok: true, contentId, roomMessageIds };
}

/** Staff: create or update a draft diaspora Lounge brief. */
exports.upsertDiasporaBrief = onCall(async (request) => {
  const uid = await requireStaffUid(request);
  const data = request.data || {};
  const contentIdRaw = String(data.contentId || "").trim();
  const normalized = diasporaBriefs.normalizeDraftInput(data, uid);
  if (!normalized.ok) {
    throw new HttpsError("invalid-argument", normalized.error);
  }
  const ref = contentIdRaw
    ? db.collection(DIASPORA_BRIEFINGS).doc(contentIdRaw)
    : db.collection(DIASPORA_BRIEFINGS).doc();
  const existing = await ref.get();
  if (existing.exists) {
    const prior = existing.data() || {};
    if (prior.status === "published" || prior.status === "withdrawn") {
      throw new HttpsError(
        "failed-precondition",
        "Cannot edit a published or withdrawn brief"
      );
    }
  }
  const fields = { ...normalized.fields };
  const payload = {
    title: fields.title,
    body: fields.body,
    whyItMatters: fields.whyItMatters,
    discussionPrompt: fields.discussionPrompt,
    tags: fields.tags,
    citations: fields.citations,
    notLegalAdvice: fields.notLegalAdvice,
    kind: fields.kind,
    status: "draft",
    updatedBy: uid,
    updatedAt: FieldValue.serverTimestamp(),
  };
  if (fields.scheduledFor) {
    payload.scheduledFor = Timestamp.fromDate(fields.scheduledFor);
  } else if (data.clearSchedule === true) {
    payload.scheduledFor = FieldValue.delete();
  }
  if (!existing.exists) {
    payload.createdAt = FieldValue.serverTimestamp();
    payload.createdBy = uid;
  }
  await ref.set(payload, { merge: true });
  return { ok: true, contentId: ref.id, status: "draft" };
});

/**
 * Occupied calendar days: approved queue + recent publishes (one brief/day).
 * @returns {Promise<Date[]>}
 */
async function loadOccupiedDiasporaCadenceSlots(excludeContentId) {
  const out = [];
  const approved = await db
    .collection(DIASPORA_BRIEFINGS)
    .where("status", "==", "approved")
    .limit(40)
    .get();
  for (const doc of approved.docs) {
    if (excludeContentId && doc.id === excludeContentId) continue;
    const when = diasporaBriefs.coerceScheduleDate(doc.data()?.scheduledFor);
    if (when) out.push(when);
  }
  // Why: a publish earlier today still occupies the day for approve/defer.
  const published = await db
    .collection(DIASPORA_BRIEFINGS)
    .where("status", "==", "published")
    .limit(40)
    .get();
  for (const doc of published.docs) {
    if (excludeContentId && doc.id === excludeContentId) continue;
    const data = doc.data() || {};
    const when =
      diasporaBriefs.coerceScheduleDate(data.publishedAt) ||
      diasporaBriefs.coerceScheduleDate(data.scheduledFor);
    if (when) out.push(when);
  }
  return out;
}

/**
 * Staff: approve a draft. If no schedule is set, the next free calendar day
 * (morning or evening UTC) is applied — one brief per day.
 */
exports.approveDiasporaBrief = onCall(async (request) => {
  const uid = await requireStaffUid(request);
  const contentId = String(request.data?.contentId || "").trim();
  if (!contentId) {
    throw new HttpsError("invalid-argument", "contentId required");
  }
  const ref = db.collection(DIASPORA_BRIEFINGS).doc(contentId);
  const snap = await ref.get();
  if (!snap.exists) {
    throw new HttpsError("not-found", "Brief not found");
  }
  const brief = snap.data() || {};
  const occupiedSlots = await loadOccupiedDiasporaCadenceSlots(contentId);
  const result = diasporaBriefs.applyApprove(brief, uid, { occupiedSlots });
  if (!result.ok) {
    throw new HttpsError("failed-precondition", result.error);
  }
  const patch = {
    status: "approved",
    approvedBy: uid,
    approvedAt: FieldValue.serverTimestamp(),
    updatedAt: FieldValue.serverTimestamp(),
    scheduleSource: result.fields.scheduleSource || "staff",
  };
  if (result.fields.scheduledFor instanceof Date) {
    patch.scheduledFor = Timestamp.fromDate(result.fields.scheduledFor);
  }
  await ref.set(patch, { merge: true });
  return {
    ok: true,
    contentId,
    status: "approved",
    scheduledFor:
      result.fields.scheduledFor instanceof Date
        ? result.fields.scheduledFor.toISOString()
        : null,
    scheduleSource: result.fields.scheduleSource || null,
  };
});

/**
 * Staff: dismiss an AI draft (never published).
 * Why export name `rejectDiasporaBriefDraft`: Cloud Run already held
 * `dismissdiasporabrief` from a partial create (409 on redeploy).
 */
exports.rejectDiasporaBriefDraft = onCall(async (request) => {
  const uid = await requireStaffUid(request);
  const contentId = String(request.data?.contentId || "").trim();
  if (!contentId) {
    throw new HttpsError("invalid-argument", "contentId required");
  }
  const ref = db.collection(DIASPORA_BRIEFINGS).doc(contentId);
  const snap = await ref.get();
  if (!snap.exists) {
    throw new HttpsError("not-found", "Brief not found");
  }
  const result = diasporaBriefs.applyDismiss(snap.data() || {}, uid);
  if (!result.ok) {
    throw new HttpsError("failed-precondition", result.error);
  }
  await ref.set(
    {
      status: "dismissed",
      dismissedBy: uid,
      dismissedAt: FieldValue.serverTimestamp(),
      updatedAt: FieldValue.serverTimestamp(),
    },
    { merge: true }
  );
  return { ok: true, contentId, status: "dismissed" };
});

/**
 * Daily AI channel watch — drafts Lounge briefs for staff review.
 * Schedule: every day 07:00 UTC (before Mon/Wed/Fri morning window).
 */
exports.watchDiasporaBriefChannels = onSchedule(
  {
    schedule: "0 7 * * *",
    timeZone: "UTC",
    timeoutSeconds: 540,
    memory: "512MiB",
  },
  async () => {
    const summary = await runDiasporaBriefWatch(db, {
      limit: 5,
      FieldValue,
      Timestamp,
    });
    console.info("diaspora_brief_watch_complete", summary);
    return summary;
  }
);

/**
 * Staff: run channel watch now (Admin → Knowledge → Briefs → Watch now).
 */
exports.runDiasporaBriefWatchNow = onCall(
  { timeoutSeconds: 180, memory: "512MiB" },
  async (request) => {
    await requireStaffUid(request);
    const metaRef = db.collection("diasporaBriefChannels").doc("_watchMeta");
    const metaSnap = await metaRef.get();
    const lastRun = metaSnap.data()?.lastManualAt?.toDate?.();
    if (
      lastRun &&
      Date.now() - lastRun.getTime() < MANUAL_WATCH_COOLDOWN_MS
    ) {
      throw new HttpsError(
        "resource-exhausted",
        "Channel watch just ran. Try again in a couple of minutes."
      );
    }
    const summary = await runDiasporaBriefWatch(db, {
      limit: 3,
      budgetMs: 150000,
      FieldValue,
      Timestamp,
    });
    await metaRef.set(
      {
        lastManualAt: FieldValue.serverTimestamp(),
        lastManualSummary: {
          drafts: summary.drafts,
          channels: summary.channels,
          failed: summary.failed,
        },
        updatedAt: FieldValue.serverTimestamp(),
      },
      { merge: true }
    );
    return {
      ok: true,
      drafts: summary.drafts,
      channels: summary.channels,
      failed: summary.failed,
      created: summary.created || [],
    };
  }
);

/**
 * Staff: soft-hide both Lounge copies and mark briefing withdrawn.
 * Why: App Store / T&S need a fast path to remove a bad AI broadcast.
 */
exports.withdrawDiasporaBrief = onCall(async (request) => {
  const uid = await requireStaffUid(request);
  const contentId = String(request.data?.contentId || "").trim();
  if (!contentId) {
    throw new HttpsError("invalid-argument", "contentId required");
  }
  const ref = db.collection(DIASPORA_BRIEFINGS).doc(contentId);
  const snap = await ref.get();
  if (!snap.exists) {
    throw new HttpsError("not-found", "Brief not found");
  }
  const brief = snap.data() || {};
  const ids =
    brief.roomMessageIds && typeof brief.roomMessageIds === "object"
      ? brief.roomMessageIds
      : {};
  const batch = db.batch();
  for (const roomId of diasporaBriefs.LOUNGE_ROOMS) {
    const messageId = String(ids[roomId] || "").trim();
    if (!messageId) continue;
    const msgRef = db
      .collection("chatRooms")
      .doc(roomId)
      .collection("messages")
      .doc(messageId);
    batch.set(
      msgRef,
      {
        status: "hidden",
        moderation: {
          reason: "diaspora_brief_withdrawn",
          reviewerUid: uid,
          at: FieldValue.serverTimestamp(),
        },
      },
      { merge: true }
    );
  }
  batch.set(
    ref,
    {
      status: "withdrawn",
      withdrawnBy: uid,
      withdrawnAt: FieldValue.serverTimestamp(),
      updatedAt: FieldValue.serverTimestamp(),
    },
    { merge: true }
  );
  await batch.commit();
  return { ok: true, contentId, status: "withdrawn" };
});

const DIASPORA_PUBLISH_META = "diasporaBriefChannels";
const DIASPORA_PUBLISH_META_DOC = "_publishMeta";

/**
 * Last Lounge diaspora brief publish time (stagger gate).
 * @returns {Promise<Date|null>}
 */
async function readDiasporaPublishMeta() {
  const snap = await db
    .collection(DIASPORA_PUBLISH_META)
    .doc(DIASPORA_PUBLISH_META_DOC)
    .get();
  const raw = snap.data()?.lastPublishedAt;
  if (!raw) return null;
  if (typeof raw.toDate === "function") return raw.toDate();
  const d = new Date(raw);
  return Number.isNaN(d.getTime()) ? null : d;
}

/**
 * Every 15 minutes: publish at most one due approved brief (6h stagger).
 * Extra due briefs defer to the next free morning/evening cadence window.
 */
exports.publishDueDiasporaBriefs = onSchedule(
  {
    schedule: "every 15 minutes",
    timeZone: "UTC",
    timeoutSeconds: 120,
    memory: "256MiB",
  },
  async () => {
    const nowTs = Timestamp.now();
    const now = nowTs.toDate();
    const snap = await db
      .collection(DIASPORA_BRIEFINGS)
      .where("status", "==", "approved")
      .where("scheduledFor", "<=", nowTs)
      .limit(20)
      .get();
    // Why: earliest-due first so deferred extras keep relative order.
    const due = snap.docs.slice().sort((a, b) => {
      const aAt =
        diasporaBriefs.coerceScheduleDate(a.data()?.scheduledFor)?.getTime() ||
        0;
      const bAt =
        diasporaBriefs.coerceScheduleDate(b.data()?.scheduledFor)?.getTime() ||
        0;
      return aAt - bAt;
    });
    let published = 0;
    let skipped = 0;
    let deferred = 0;
    let lastPublishedAt = await readDiasporaPublishMeta();
    const occupied = await loadOccupiedDiasporaCadenceSlots(null);

    for (const doc of due) {
      try {
        const stagger = diasporaBriefs.decidePublishStagger({
          lastBriefAt: lastPublishedAt,
          now,
        });
        if (!stagger.allow) {
          const next = diasporaBriefs.proposeSlotAfterStagger(
            stagger.retryAfter,
            { now, occupied }
          );
          await doc.ref.set(
            {
              scheduledFor: Timestamp.fromDate(next),
              scheduleSource: "stagger_defer",
              updatedAt: FieldValue.serverTimestamp(),
            },
            { merge: true }
          );
          occupied.push(next);
          deferred += 1;
          continue;
        }

        const result = await publishOneDiasporaBrief(doc.id, doc.data() || {});
        if (result.ok) {
          published += 1;
          lastPublishedAt = now;
          await db
            .collection(DIASPORA_PUBLISH_META)
            .doc(DIASPORA_PUBLISH_META_DOC)
            .set(
              {
                lastPublishedAt: FieldValue.serverTimestamp(),
                lastContentId: doc.id,
                updatedAt: FieldValue.serverTimestamp(),
              },
              { merge: true }
            );
        } else {
          skipped += 1;
        }
      } catch (e) {
        console.error("diaspora_brief_publish_failed", {
          contentId: doc.id,
          message: e?.message || String(e),
        });
        skipped += 1;
      }
    }
    console.info("diaspora_briefs_publish_tick", {
      published,
      skipped,
      deferred,
    });
    return { published, skipped, deferred };
  }
);

