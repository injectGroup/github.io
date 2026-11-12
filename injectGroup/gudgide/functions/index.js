/**
 * GudGuide Cloud Functions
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
