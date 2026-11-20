/**
 * Partnership request email — preview and send, with a per-partner rate limit.
 * Why: staff email people on behalf of gudgide, so the recipient must be a
 * contact already stored on the partner (never free text from the client), the
 * wording is previewed first, and a partner cannot be mailed twice in a week.
 *
 * `send` is injected (index.js passes the SMTP sender) so this stays testable.
 * Design: docs/design/partners.md
 */
const { PartnerError } = require("./partnerCrm");
const { buildPartnershipRequestEmail } = require("./brandedEmail");

const OUTREACH_INTERVAL_MS = 7 * 24 * 60 * 60 * 1000;
const MESSAGE_MAX = 1500;
const OUTREACH_STATUSES = Object.freeze(["prospect", "contacted", "negotiating"]);
const OUTREACH_RELATIONSHIPS = Object.freeze(["partner", "listed_resource"]);

function toMillis(value) {
  if (!value) return 0;
  if (typeof value.toMillis === "function") return value.toMillis();
  if (value instanceof Date) return value.getTime();
  const parsed = Date.parse(value);
  return Number.isNaN(parsed) ? 0 : parsed;
}

function defaultOutreachMessage(partner) {
  const kind =
    partner.relationship === "listed_resource"
      ? "list your service in the gudgide directory"
      : "explore a partnership with gudgide";
  return [
    `gudgide helps people moving between Nigeria and the UK find trustworthy guidance, from visas and housing to banking and support services. We would like to ${kind}, and think ${partner.name} could be a strong fit for the people we serve.`,
    "Would you be open to a short call to talk about how we could work together? If it is easier, just reply to this email and tell us who the best person to speak to is.",
  ].join("\n\n");
}

/** The stored contact that will receive the mail (the named one, else the first with an email). */
function pickContact(partner, requestedEmail) {
  const withEmail = (partner.contacts || []).filter((c) => c?.email);
  if (withEmail.length === 0) {
    throw new PartnerError(
      "failed-precondition",
      "Add a contact with an email address before sending a request"
    );
  }
  const wanted = String(requestedEmail || "").trim().toLowerCase();
  if (!wanted) return withEmail[0];
  const match = withEmail.find((c) => c.email.toLowerCase() === wanted);
  if (!match) {
    throw new PartnerError("invalid-argument", "That email is not one of this partner's saved contacts");
  }
  return match;
}

function assertMayEmail(partner) {
  if (!OUTREACH_STATUSES.includes(partner.status)) {
    throw new PartnerError(
      "failed-precondition",
      `Requests can be sent while a partner is ${OUTREACH_STATUSES.join(", ")} (this one is ${partner.status})`
    );
  }
  if (!OUTREACH_RELATIONSHIPS.includes(partner.relationship)) {
    throw new PartnerError(
      "failed-precondition",
      "Only partners and listed resources can be sent a request"
    );
  }
}

/**
 * @param {import("firebase-admin/firestore").Firestore} db
 * @param {{ uid: string }} actor
 * @param {{ partnerId: string, contactEmail?: string, message?: string, preview?: boolean }} data
 * @param {{ send: (mail: object) => Promise<object>, now?: Date }} deps
 */
async function sendPartnerRequest(db, actor, data, deps) {
  const now = deps.now || new Date();
  const partnerId = String(data?.partnerId || "").trim();
  if (!partnerId) throw new PartnerError("invalid-argument", "partnerId required");
  const ref = db.collection("partners").doc(partnerId);

  const snap = await ref.get();
  if (!snap.exists) throw new PartnerError("not-found", "Partner not found");
  const partner = snap.data();
  assertMayEmail(partner);
  const contact = pickContact(partner, data?.contactEmail);

  const message = String(data?.message ?? "").trim() || defaultOutreachMessage(partner);
  if (message.length > MESSAGE_MAX) {
    throw new PartnerError("invalid-argument", `The message is limited to ${MESSAGE_MAX} characters`);
  }
  const mail = buildPartnershipRequestEmail({
    partnerName: partner.name,
    contactName: contact.name,
    message,
  });

  if (data?.preview === true) {
    return {
      ok: true,
      preview: { to: contact.email, subject: mail.subject, text: mail.text, message },
    };
  }

  // Claim the weekly slot before sending so two staff clicking at once cannot
  // both mail the partner; the claim is released if the send fails.
  const previousOutreachAt = partner.lastOutreachAt ?? null;
  await db.runTransaction(async (tx) => {
    const fresh = await tx.get(ref);
    const last = toMillis(fresh.data()?.lastOutreachAt);
    if (last && now.getTime() - last < OUTREACH_INTERVAL_MS) {
      throw new PartnerError(
        "resource-exhausted",
        "This partner was already sent a request in the last 7 days"
      );
    }
    tx.set(ref, { lastOutreachAt: now }, { merge: true });
  });

  try {
    await deps.send({
      to: contact.email,
      subject: mail.subject,
      text: mail.text,
      html: mail.html,
      attachments: mail.attachments,
    });
  } catch (e) {
    await ref.set({ lastOutreachAt: previousOutreachAt }, { merge: true });
    console.error("partner_request_send_failed", { partnerId, message: e?.message || String(e) });
    throw new PartnerError("unavailable", "The email could not be sent. Nothing was recorded; try again shortly.");
  }

  await ref.set(
    {
      lastContactedAt: now,
      updatedAt: now,
      ...(partner.status === "prospect" ? { status: "contacted", statusChangedAt: now, statusChangedBy: actor.uid } : {}),
    },
    { merge: true }
  );
  await ref.collection("activity").add({
    type: "outreach",
    by: actor.uid,
    to: contact.email,
    text: `${mail.subject}\n\n${message}`.slice(0, 2000),
    createdAt: now,
  });
  return { ok: true, sentTo: contact.email };
}

module.exports = {
  OUTREACH_INTERVAL_MS,
  defaultOutreachMessage,
  sendPartnerRequest,
};
