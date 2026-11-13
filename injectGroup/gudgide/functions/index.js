/**
 * gudgide Cloud Functions
 * Why: Vertex Gemini agent grounded on GOV.UK/NHS corpus; HITL for personalised advice.
 */
const { onCall, HttpsError } = require("firebase-functions/v2/https");
const { defineSecret } = require("firebase-functions/params");
const { initializeApp } = require("firebase-admin/app");
const { getFirestore, FieldValue } = require("firebase-admin/firestore");
const { companionHintForMessage } = require("./lib/companionRouter");
const { retrieveSources, lookupDirectory, FALLBACK_SOURCES } = require("./lib/corpus");
const { runVertexAgent, offlineAgentReply } = require("./lib/vertexAgent");
const { getAppGuide } = require("./lib/siteGuide");
const {
  REPORTING_EMAIL,
  sendMail,
  verifySmtp,
} = require("./lib/mail");
const {
  buildRegistrationConfirmationEmail,
} = require("./lib/registrationEmailHtml");

initializeApp();
const db = getFirestore();

/** Gmail App Password for team@gudgide.com (smtp.gmail.com). Never commit the value. */
const mailPass = defineSecret("MAIL_PASS");

const GOVUK_SOURCES = FALLBACK_SOURCES.map((s) => ({
  title: s.title,
  url: s.url,
  stale: false,
}));

const CONTACT_LEAK =
  /\b(\+?\d{10,}|\w+@\w+\.\w+|whatsapp|telegram|dm me)\b/i;
const ADVICE_TRIGGER =
  /\b(my case|should i apply|will i get|refusal|asylum claim|legal advice)\b/i;
const DISTRESS = /\b(suicid|kill myself|hopeless|self[- ]?harm)\b/i;

async function writeEscalation(uid, reason, snippet) {
  const ref = await db.collection("escalations").add({
    userId: uid || "anonymous",
    reason,
    transcriptSnippet: String(snippet || "").slice(0, 500),
    status: "open",
    createdAt: FieldValue.serverTimestamp(),
  });
  return ref.id;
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
  return ref.id;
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
  },
  async (request) => {
    const surface = String(request.data?.surface || "community").toLowerCase();
    const isOnboarding = surface === "onboarding";

    // Why: account fields are collected before Auth exists; community requires sign-in.
    if (!request.auth && !isOnboarding) {
      throw new HttpsError("unauthenticated", "Sign in required");
    }

    const message = String(request.data?.message || "").trim();
    if (!message) {
      throw new HttpsError("invalid-argument", "message required");
    }

    const stage = request.data?.stage
      ? String(request.data.stage)
      : undefined;
    const corridor = request.data?.corridor
      ? String(request.data.corridor)
      : undefined;
    const pathway = request.data?.pathway
      ? String(request.data.pathway)
      : undefined;
    const history = Array.isArray(request.data?.history)
      ? request.data.history
      : [];
    const uid = request.auth?.uid;

    if (CONTACT_LEAK.test(message) && !isOnboarding) {
      await writeModerationFlag(uid, "contact_exfiltration", message);
      return {
        mode: "moderation",
        companion: "general",
        hitl: false,
        text:
          "Sharing contact details or moving conversations off-platform is not allowed. This has been flagged for review.",
        citations: GOVUK_SOURCES.slice(0, 2),
        checklist: [],
        extract: null,
        toolsUsed: ["flag_moderation"],
      };
    }

    if (DISTRESS.test(message) || ADVICE_TRIGGER.test(message)) {
      const reason = DISTRESS.test(message) ? "distress" : "personalised_advice";
      const escalationId = await writeEscalation(uid, reason, message);
      return {
        mode: "hitl",
        companion: "agency",
        hitl: true,
        escalationId,
        text:
          "I am an AI and cannot give personalised immigration advice. Connecting you to a human adviser. Meanwhile, review official GOV.UK guidance using the citations below.",
        citations: GOVUK_SOURCES.slice(0, 2),
        checklist: [
          "Use GOV.UK for general route facts only",
          "A human adviser will review your request",
        ],
        extract: null,
        toolsUsed: ["create_escalation"],
      };
    }

    const companionHint = companionHintForMessage(message);
    const retrieved = await retrieveSources(db, { query: message });
    const seedChunks = retrieved.chunks;

    const handlers = {
      retrieve_sources: async (args) => retrieveSources(db, args || {}),
      lookup_directory: async (args) => ({
        listings: await lookupDirectory(db, args || {}),
      }),
      get_app_guide: async (args) => getAppGuide(args?.topic),
      create_escalation: async (args) => {
        const id = await writeEscalation(
          uid,
          args?.reason || "agent_escalation",
          args?.snippet || message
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
          history,
          seedChunks,
        },
        handlers
      );
    } catch (err) {
      console.error("vertex_agent_failed", err?.message || err);
      agent = offlineAgentReply({
        message,
        companionHint,
        seedChunks,
        surface,
        stage,
      });
    }

    if (
      (!agent.citations || !agent.citations.length) &&
      seedChunks.length
    ) {
      agent.citations = seedChunks.map((c) => ({
        title: c.title,
        url: c.url,
        stale: Boolean(c.stale),
      }));
    }

    if (retrieved.anyStale && agent.text && !/outdated|stale|refresh/i.test(agent.text)) {
      agent.text +=
        " Some indexed sources may be outdated — open the live GOV.UK / NHS links to confirm.";
    }

    return {
      mode: agent.hitl ? "hitl" : agent.offline ? "offline" : "rag",
      companion: agent.companion || companionHint,
      companionOverrideReason: agent.companionOverrideReason || null,
      text: agent.text,
      checklist: agent.checklist || [],
      citations: agent.citations || [],
      hitl: Boolean(agent.hitl),
      stageComplete: Boolean(agent.stageComplete),
      escalationId: agent.escalationId || null,
      extract: agent.extract || null,
      toolsUsed: agent.toolsUsed || [],
      freshness: {
        days: retrieved.freshnessDays,
        anyStale: retrieved.anyStale,
      },
      model: agent.model || null,
    };
  }
);

exports.moderateMessage = onCall(async (request) => {
  if (!request.auth) {
    throw new HttpsError("unauthenticated", "Sign in required");
  }
  const text = String(request.data?.text || "");
  const roomId = String(request.data?.roomId || "community");
  const flagged = CONTACT_LEAK.test(text);
  if (flagged) {
    await db.collection("moderationFlags").add({
      userId: request.auth.uid,
      roomId,
      text: text.slice(0, 500),
      reason: "contact_exfiltration",
      createdAt: FieldValue.serverTimestamp(),
      status: "open",
    });
  }
  return {
    allowed: !flagged,
    caution: flagged
      ? "Sharing contact details off-platform is not allowed. This has been flagged for review."
      : null,
  };
});

exports.escalateHitl = onCall(async (request) => {
  if (!request.auth) {
    throw new HttpsError("unauthenticated", "Sign in required");
  }
  const reason = String(request.data?.reason || "user_request");
  const ref = await db.collection("escalations").add({
    userId: request.auth.uid,
    reason,
    status: "open",
    createdAt: FieldValue.serverTimestamp(),
  });
  return { escalationId: ref.id };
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
 * Secret: MAIL_PASS (Workspace App Password for team@gudgide.com).
 * BCC: team@gudgide.com when the user address differs (ops reporting).
 * When MAIL_PASS is missing at runtime, returns debugCode for MVP chat only.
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
    await db.collection("emailOtps").doc(uid).set({
      hash: hashOtp(code),
      email,
      expiresAt,
      createdAt: FieldValue.serverTimestamp(),
    });

    let emailed = false;
    let mailMeta = null;
    let mailError = null;
    try {
      const pass = mailPass.value();
      const firstName = String(request.data?.firstName || "")
        .trim()
        .split(/\s+/)[0];
      const pathway = String(request.data?.pathway || "")
        .trim()
        .toLowerCase();
      const branded = buildRegistrationConfirmationEmail({
        code,
        email,
        firstName,
        pathway,
        expiresMinutes: 15,
      });
      mailMeta = await sendMail({
        mailPass: pass,
        to: email,
        subject: branded.subject,
        text: branded.text,
        html: branded.html,
        attachments: branded.attachments,
        bccReporting: true,
      });
      emailed = true;
    } catch (err) {
      mailError = err?.message || String(err);
      console.error("sendRegistrationOtp_mail_failed", mailError);
    }

    // Why: keep onboarding unblocked in MVP when App Password is not set yet.
    const returnCode =
      process.env.OTP_RETURN_CODE !== "false" && emailed === false;
    return {
      sent: true,
      emailed,
      reportingEmail: REPORTING_EMAIL,
      ...(mailMeta
        ? {
            messageId: mailMeta.messageId,
            bccApplied: mailMeta.bccApplied,
          }
        : {}),
      ...(mailError && !emailed ? { mailError: "delivery_failed" } : {}),
      ...(returnCode ? { debugCode: code } : {}),
    };
  }
);

exports.verifyRegistrationOtp = onCall(async (request) => {
  if (!request.auth) {
    throw new HttpsError("unauthenticated", "Sign in required");
  }
  const uid = request.auth.uid;
  const code = String(request.data?.code || "").trim();
  if (!/^\d{6}$/.test(code)) {
    throw new HttpsError("invalid-argument", "code must be 6 digits");
  }
  const snap = await db.collection("emailOtps").doc(uid).get();
  if (!snap.exists) {
    return { verified: false };
  }
  const data = snap.data();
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
  return { verified: true };
});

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
    const isAdmin =
      token.admin === true ||
      token.superAdmin === true ||
      (Array.isArray(token.roles) &&
        (token.roles.includes("admin") ||
          token.roles.includes("superAdmin")));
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
