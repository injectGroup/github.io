/**
 * gudgide Cloud Functions
 * Why: keep immigration answers citation-bound and escalate personalised advice to humans (IAA compliance).
 */
const { onCall, HttpsError } = require("firebase-functions/v2/https");
const { initializeApp } = require("firebase-admin/app");
const { getFirestore, FieldValue } = require("firebase-admin/firestore");

initializeApp();
const db = getFirestore();

const GOVUK_SOURCES = [
  {
    title: "UK visas and immigration",
    url: "https://www.gov.uk/browse/visas-immigration",
  },
  {
    title: "Register of licensed sponsors (workers)",
    url: "https://www.gov.uk/government/publications/register-of-licensed-sponsors-workers",
  },
  {
    title: "Register of student sponsors",
    url: "https://www.gov.uk/government/publications/register-of-licensed-sponsors-students",
  },
  {
    title: "NHS: how to register with a GP",
    url: "https://www.nhs.uk/nhs-services/gps/how-to-register-with-a-gp-surgery/",
  },
];

const CONTACT_LEAK =
  /\b(\+?\d{10,}|\w+@\w+\.\w+|whatsapp|telegram|dm me)\b/i;
const ADVICE_TRIGGER =
  /\b(my case|should i apply|will i get|refusal|asylum claim|legal advice)\b/i;
const DISTRESS = /\b(suicid|kill myself|hopeless|self[- ]?harm)\b/i;

exports.ragChat = onCall(async (request) => {
  if (!request.auth) {
    throw new HttpsError("unauthenticated", "Sign in required");
  }
  const message = String(request.data?.message || "").trim();
  if (!message) {
    throw new HttpsError("invalid-argument", "message required");
  }

  if (DISTRESS.test(message) || ADVICE_TRIGGER.test(message)) {
    const esc = await db.collection("escalations").add({
      userId: request.auth.uid,
      reason: DISTRESS.test(message) ? "distress" : "personalised_advice",
      transcriptSnippet: message.slice(0, 500),
      status: "open",
      createdAt: FieldValue.serverTimestamp(),
    });
    return {
      mode: "hitl",
      text:
        "I am an AI and cannot give personalised immigration advice. Connecting you to a human adviser. Meanwhile, review official GOV.UK guidance using the citations below.",
      citations: GOVUK_SOURCES.slice(0, 2),
      escalationId: esc.id,
    };
  }

  // MVP: grounded stub with citations — replace with vector RAG when corpus indexed.
  return {
    mode: "rag",
    text:
      "Here is general factual guidance only (not personal advice). Follow the official steps on GOV.UK for your route, keep documents current, and escalate to a regulated adviser for case-specific decisions.",
    checklist: [
      "Confirm your visa route on GOV.UK",
      "Check sponsor register status if applying as a worker or student",
      "Prepare financial evidence per the published rules",
      "Book biometrics / eVisa steps only via official channels",
    ],
    citations: GOVUK_SOURCES,
  };
});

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
const nodemailer = require("nodemailer");

function hashOtp(code) {
  return crypto.createHash("sha256").update(String(code)).digest("hex");
}

function generateOtp() {
  return String(Math.floor(100000 + Math.random() * 900000));
}

/**
 * Emails a 6-digit registration confirmation number.
 * Set SMTP_HOST / SMTP_USER / SMTP_PASS / SMTP_FROM for real delivery.
 * When SMTP is missing, returns debugCode so chat can complete in MVP/dev.
 */
exports.sendRegistrationOtp = onCall(async (request) => {
  if (!request.auth) {
    throw new HttpsError("unauthenticated", "Sign in required");
  }
  const uid = request.auth.uid;
  const email = String(
    request.data?.email || request.auth.token.email || ""
  ).trim();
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

  const smtpHost = process.env.SMTP_HOST;
  let emailed = false;
  if (smtpHost) {
    const transporter = nodemailer.createTransport({
      host: smtpHost,
      port: Number(process.env.SMTP_PORT || 587),
      secure: process.env.SMTP_SECURE === "true",
      auth: {
        user: process.env.SMTP_USER,
        pass: process.env.SMTP_PASS,
      },
    });
    await transporter.sendMail({
      from: process.env.SMTP_FROM || "noreply@gudgide.com",
      to: email,
      subject: "gudgide confirmation number",
      text: `Your gudgide confirmation number is ${code}. It expires in 15 minutes.`,
    });
    emailed = true;
  } else {
    // Queue for Firebase "Trigger Email" extension when installed.
    await db.collection("mail").add({
      to: email,
      message: {
        subject: "gudgide confirmation number",
        text: `Your gudgide confirmation number is ${code}. It expires in 15 minutes.`,
      },
    });
  }

  const returnCode =
    process.env.OTP_RETURN_CODE !== "false" && emailed === false;
  return {
    sent: true,
    emailed,
    ...(returnCode ? { debugCode: code } : {}),
  };
});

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
