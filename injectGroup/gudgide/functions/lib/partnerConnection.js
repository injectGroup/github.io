/**
 * Partner API connection check.
 * Why: staff supply the URL, host list and secret name, so this function is a
 * server-side request forger waiting to happen unless it is locked down. The
 * request is https-only, the host must be on the partner's own apiHosts list,
 * every resolved address must be public (checked again at connect time to
 * defeat DNS rebinding), redirects are not followed, and the secret is read
 * from Secret Manager only to build the request header — never stored, logged
 * or returned.
 *
 * `readSecret` and `request` are injected so tests never touch the network.
 * Design: docs/design/partners.md
 */
const dns = require("node:dns");
const https = require("node:https");
const net = require("node:net");
const { PartnerError } = require("./partnerCrm");

const TIMEOUT_MS = 8000;

/** True for loopback, private, link-local (incl. cloud metadata), CGNAT, multicast and reserved addresses. */
function isPrivateAddress(address) {
  const family = net.isIP(address);
  if (family === 4) {
    const [a, b] = address.split(".").map(Number);
    return (
      a === 0 ||
      a === 10 ||
      a === 127 ||
      (a === 100 && b >= 64 && b <= 127) ||
      (a === 169 && b === 254) ||
      (a === 172 && b >= 16 && b <= 31) ||
      (a === 192 && b === 168) ||
      (a === 192 && b === 0) ||
      (a === 198 && (b === 18 || b === 19)) ||
      a >= 224
    );
  }
  if (family === 6) {
    const lower = address.toLowerCase();
    const mapped = lower.match(/^::ffff:(\d+\.\d+\.\d+\.\d+)$/);
    if (mapped) return isPrivateAddress(mapped[1]);
    return (
      lower === "::" ||
      lower === "::1" ||
      lower.startsWith("fe8") ||
      lower.startsWith("fe9") ||
      lower.startsWith("fea") ||
      lower.startsWith("feb") ||
      lower.startsWith("fc") ||
      lower.startsWith("fd") ||
      lower.startsWith("ff")
    );
  }
  return true; // not an IP at all: refuse rather than guess
}

/** dns.lookup replacement used on the live socket so the address that is connected to is the one checked. */
function guardedLookup(hostname, options, callback) {
  dns.lookup(hostname, { all: true }, (err, addresses) => {
    if (err) return callback(err);
    if (!addresses.length || addresses.some((a) => isPrivateAddress(a.address))) {
      return callback(new Error("blocked_address"));
    }
    if (options?.all) return callback(null, addresses);
    return callback(null, addresses[0].address, addresses[0].family);
  });
}

/** Validate the stored integration settings and return the URL to call. */
function resolveTarget(partner) {
  const integration = partner.integration || {};
  if (integration.mode !== "api") {
    throw new PartnerError("failed-precondition", "Set the integration mode to API first");
  }
  if (!integration.healthUrl) {
    throw new PartnerError("failed-precondition", "Add the health-check URL first");
  }
  if (!integration.secretRef) {
    throw new PartnerError("failed-precondition", "Add the Secret Manager secret name first");
  }
  const hosts = integration.apiHosts || [];
  let url;
  try {
    url = new URL(integration.healthUrl);
  } catch (_) {
    throw new PartnerError("failed-precondition", "The health-check URL is not valid");
  }
  if (url.protocol !== "https:" || url.username || url.password) {
    throw new PartnerError("failed-precondition", "The health-check URL must be a plain https address");
  }
  if (url.port && url.port !== "443") {
    throw new PartnerError("failed-precondition", "Only the standard https port is allowed");
  }
  if (!hosts.includes(url.hostname.toLowerCase())) {
    throw new PartnerError(
      "failed-precondition",
      "The health-check host must be listed in this partner's API hosts"
    );
  }
  return { url, secretRef: integration.secretRef };
}

function defaultRequest({ url, headers }) {
  return new Promise((resolve, reject) => {
    const req = https.request(
      {
        protocol: "https:",
        hostname: url.hostname,
        port: 443,
        path: `${url.pathname}${url.search}`,
        method: "GET",
        headers,
        lookup: guardedLookup,
        timeout: TIMEOUT_MS,
      },
      (res) => {
        res.resume();
        resolve({ statusCode: res.statusCode });
        req.destroy();
      }
    );
    req.on("timeout", () => req.destroy(new Error("timeout")));
    req.on("error", reject);
    req.end();
  });
}

function classify(statusCode) {
  if (statusCode >= 200 && statusCode < 300) return { apiStatus: "ok", detail: `HTTP ${statusCode}` };
  if (statusCode === 401 || statusCode === 403) {
    return { apiStatus: "auth_failed", detail: `HTTP ${statusCode}` };
  }
  if (statusCode >= 300 && statusCode < 400) {
    return { apiStatus: "error", detail: `HTTP ${statusCode} (redirects are not followed)` };
  }
  return { apiStatus: "error", detail: `HTTP ${statusCode}` };
}

/**
 * @param {import("firebase-admin/firestore").Firestore} db
 * @param {{ uid: string }} actor
 * @param {{ partnerId: string }} data
 * @param {{ readSecret: (name: string) => Promise<string>, request?: Function, now?: Date }} deps
 */
async function testConnection(db, actor, data, deps) {
  const partnerId = String(data?.partnerId || "").trim();
  if (!partnerId) throw new PartnerError("invalid-argument", "partnerId required");
  const ref = db.collection("partners").doc(partnerId);
  const snap = await ref.get();
  if (!snap.exists) throw new PartnerError("not-found", "Partner not found");
  const { url, secretRef } = resolveTarget(snap.data());

  let secret;
  try {
    secret = await deps.readSecret(secretRef);
  } catch (e) {
    console.error("partner_secret_unavailable", { partnerId, secretRef, message: e?.message || String(e) });
    throw new PartnerError(
      "failed-precondition",
      `Could not read the secret "${secretRef}". Create it in Secret Manager and give the functions service account access.`
    );
  }

  const now = deps.now || new Date();
  const request = deps.request || defaultRequest;
  let outcome;
  try {
    const res = await request({
      url,
      headers: { Authorization: `Bearer ${secret}`, Accept: "application/json", "User-Agent": "gudgide-partner-check/1" },
    });
    outcome = classify(res.statusCode);
  } catch (e) {
    const blocked = e?.message === "blocked_address";
    outcome = {
      apiStatus: "error",
      detail: blocked ? "Blocked: the host resolves to a non-public address" : e?.message === "timeout" ? "Timed out after 8 seconds" : "Could not connect",
    };
  }

  await ref.set(
    { integration: { apiStatus: outcome.apiStatus, lastCheckAt: now, lastCheckDetail: outcome.detail }, updatedAt: now },
    { merge: true }
  );
  await ref.collection("activity").add({
    type: "api_check",
    by: actor.uid,
    text: `${outcome.apiStatus}: ${outcome.detail}`,
    createdAt: now,
  });
  return { ok: true, apiStatus: outcome.apiStatus, detail: outcome.detail };
}

module.exports = { isPrivateAddress, guardedLookup, resolveTarget, classify, testConnection };
