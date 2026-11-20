/**
 * Signed webhook for partners that push rule updates themselves.
 * Why: a partner's server cannot sign in as a Firebase user, so it proves
 * identity with an HMAC over `<timestamp>.<raw body>` using a shared secret held
 * in Secret Manager. The timestamp must be within five minutes, which bounds
 * how long a captured request could be replayed (a replay re-applies the same
 * value, so it cannot change anything).
 *
 * Every authentication failure returns the same 401 so the endpoint does not
 * reveal which partner ids exist or how they are configured.
 *
 * Request: POST, headers X-Gudgide-Partner, X-Gudgide-Timestamp (unix seconds),
 * X-Gudgide-Signature (`sha256=<hex>`); JSON body with ruleKey + value/summary.
 * Design: docs/design/partners.md
 */
const crypto = require("node:crypto");

const MAX_AGE_SECONDS = 300;
const MAX_BODY_BYTES = 20 * 1024;
const LIVE_STATUSES = Object.freeze(["integrating", "active"]);

function signPayload(secret, timestamp, rawBody) {
  return `sha256=${crypto
    .createHmac("sha256", secret)
    .update(`${timestamp}.${rawBody}`)
    .digest("hex")}`;
}

function signatureMatches(expected, received) {
  const a = Buffer.from(expected);
  const b = Buffer.from(String(received || ""));
  return a.length === b.length && crypto.timingSafeEqual(a, b);
}

const unauthorized = { status: 401, body: { error: "unauthorized" } };

/**
 * @param {import("firebase-admin/firestore").Firestore} db
 * @param {{ partnerId: string, timestamp: string, signature: string, rawBody: string }} req
 * @param {{ readSecret: (name: string) => Promise<string>, upsertRule: (db: object, opts: object) => Promise<object>, now?: Date }} deps
 * @returns {Promise<{ status: number, body: object }>}
 */
async function handlePartnerWebhook(db, req, deps) {
  const partnerId = String(req.partnerId || "").trim();
  const rawBody = String(req.rawBody ?? "");
  if (!partnerId || Buffer.byteLength(rawBody) > MAX_BODY_BYTES) {
    return { status: 400, body: { error: "bad_request" } };
  }

  const nowSeconds = Math.floor((deps.now || new Date()).getTime() / 1000);
  const sentAt = Number(req.timestamp);
  if (!Number.isFinite(sentAt) || Math.abs(nowSeconds - sentAt) > MAX_AGE_SECONDS) {
    return unauthorized;
  }

  const snap = await db.collection("partners").doc(partnerId).get();
  const partner = snap.exists ? snap.data() : null;
  const integration = partner?.integration || {};
  const configured =
    partner &&
    integration.mode === "webhook" &&
    integration.secretRef &&
    LIVE_STATUSES.includes(partner.status) &&
    partner.aiAccess?.mayPushRules === true;
  if (!configured) return unauthorized;

  let secret;
  try {
    secret = await deps.readSecret(integration.secretRef);
  } catch (e) {
    console.error("partner_webhook_secret_unavailable", { partnerId, message: e?.message || String(e) });
    return unauthorized;
  }
  if (!signatureMatches(signPayload(secret, req.timestamp, rawBody), req.signature)) {
    return unauthorized;
  }

  let payload;
  try {
    payload = JSON.parse(rawBody);
  } catch (_) {
    return { status: 400, body: { error: "invalid_json" } };
  }
  try {
    const result = await deps.upsertRule(db, {
      partnerId,
      ruleKey: payload?.ruleKey,
      value: payload?.value,
      summary: payload?.summary,
      sourceUrl: payload?.sourceUrl,
      sourceDomain: payload?.sourceDomain,
      numericValue: payload?.numericValue,
      country: payload?.country,
      topic: payload?.topic,
      changedBy: `webhook:${partnerId}`,
    });
    return { status: 200, body: { ok: true, documentId: result.documentId, status: result.status } };
  } catch (e) {
    if (e?.code === "invalid-argument") return { status: 400, body: { error: e.message } };
    console.error("partner_webhook_upsert_failed", { partnerId, message: e?.message || String(e) });
    return { status: 500, body: { error: "internal" } };
  }
}

module.exports = { signPayload, handlePartnerWebhook, MAX_AGE_SECONDS };
