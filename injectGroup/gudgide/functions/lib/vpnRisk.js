/**
 * Network trust / VPN risk helpers for onboarding.
 * Why: attestation alone cannot prove a clear network; compare IP intel + GPS country.
 */

/**
 * @param {import("firebase-functions/v2/https").CallableRequest} request
 * @returns {string}
 */
function clientIpFromRequest(request) {
  const raw = request?.rawRequest;
  const headers = raw?.headers || {};
  const fwd = headers["x-forwarded-for"] || headers["X-Forwarded-For"];
  if (typeof fwd === "string" && fwd.trim()) {
    return fwd.split(",")[0].trim();
  }
  if (typeof headers["x-appengine-user-ip"] === "string") {
    return headers["x-appengine-user-ip"].trim();
  }
  const ip = raw?.ip || raw?.socket?.remoteAddress || "";
  return String(ip).replace(/^::ffff:/, "").trim();
}

/**
 * @param {string} ip
 * @returns {Promise<{
 *   ok: boolean,
 *   ipCountry: string,
 *   isVpn: boolean,
 *   isProxy: boolean,
 *   isTor: boolean,
 *   isHosting: boolean,
 *   org: string,
 *   error?: string,
 * }>}
 */
async function lookupIpIntelligence(ip) {
  if (!ip || ip === "127.0.0.1" || ip === "::1") {
    return {
      ok: false,
      ipCountry: "",
      isVpn: false,
      isProxy: false,
      isTor: false,
      isHosting: false,
      org: "",
      error: "local_ip",
    };
  }
  const url = `https://ipwho.is/${encodeURIComponent(ip)}`;
  const res = await fetch(url, {
    headers: { Accept: "application/json" },
  });
  if (!res.ok) {
    return {
      ok: false,
      ipCountry: "",
      isVpn: false,
      isProxy: false,
      isTor: false,
      isHosting: false,
      org: "",
      error: `http_${res.status}`,
    };
  }
  const data = await res.json();
  if (!data || data.success === false) {
    return {
      ok: false,
      ipCountry: "",
      isVpn: false,
      isProxy: false,
      isTor: false,
      isHosting: false,
      org: "",
      error: String(data?.message || "lookup_failed"),
    };
  }
  const security = data.security || {};
  return {
    ok: true,
    ipCountry: String(data.country_code || "")
      .trim()
      .toUpperCase(),
    isVpn: Boolean(security.vpn),
    isProxy: Boolean(security.proxy),
    isTor: Boolean(security.tor),
    isHosting: Boolean(security.hosting),
    org: String(data.connection?.org || data.org || "").trim(),
  };
}

/**
 * Strict onboarding rule: lock on VPN/proxy/Tor, or GPS↔IP country mismatch.
 * Hosting-only without mismatch is a soft signal (logged, not hard lock) to
 * reduce false positives on carrier CGNAT — still locks when countries differ.
 *
 * @param {{
 *   ipCountry?: string,
 *   gpsCountryIso?: string,
 *   isVpn?: boolean,
 *   isProxy?: boolean,
 *   isTor?: boolean,
 *   isHosting?: boolean,
 * }} signals
 */
function evaluateVpnRisk(signals) {
  const ipCountry = String(signals.ipCountry || "")
    .trim()
    .toUpperCase();
  const gpsCountry = String(signals.gpsCountryIso || "")
    .trim()
    .toUpperCase();
  const isVpn = Boolean(signals.isVpn);
  const isProxy = Boolean(signals.isProxy);
  const isTor = Boolean(signals.isTor);
  const isHosting = Boolean(signals.isHosting);
  const countryMismatch =
    Boolean(ipCountry) && Boolean(gpsCountry) && ipCountry !== gpsCountry;

  const reasons = [];
  if (isVpn) reasons.push("vpn_flag");
  if (isProxy) reasons.push("proxy_flag");
  if (isTor) reasons.push("tor_flag");
  if (countryMismatch) reasons.push("gps_ip_country_mismatch");
  if (isHosting && countryMismatch) reasons.push("hosting_with_mismatch");

  const vpnSuspected =
    isVpn || isProxy || isTor || countryMismatch;

  return {
    vpnSuspected,
    reasons,
    ipCountry,
    gpsCountryIso: gpsCountry || null,
    signals: { isVpn, isProxy, isTor, isHosting, countryMismatch },
  };
}

/**
 * @param {{
 *   clientIp: string,
 *   gpsCountryIso?: string | null,
 * }} opts
 */
async function assessVpnRisk(opts) {
  const clientIp = String(opts.clientIp || "").trim();
  const gpsCountryIso = opts.gpsCountryIso
    ? String(opts.gpsCountryIso).trim().toUpperCase()
    : "";
  const intel = await lookupIpIntelligence(clientIp);
  const evaluated = evaluateVpnRisk({
    ipCountry: intel.ipCountry,
    gpsCountryIso,
    isVpn: intel.isVpn,
    isProxy: intel.isProxy,
    isTor: intel.isTor,
    isHosting: intel.isHosting,
  });
  return {
    ...evaluated,
    clientIp: clientIp || null,
    lookupOk: intel.ok,
    org: intel.org || null,
    lookupError: intel.error || null,
  };
}

module.exports = {
  clientIpFromRequest,
  lookupIpIntelligence,
  evaluateVpnRisk,
  assessVpnRisk,
};
