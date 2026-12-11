/**
 * Lightweight Journey proof DLP (JRN-001 Phase 2).
 * Why: vault uploads + free-text submissions must not echo passport / NI numbers
 * into AI feedback or funnel rows. Full Cloud DLP is optional later.
 */

const PASSPORT_LIKE = /\b[A-Z]{1,2}\d{6,9}\b/gi;
const NI_LIKE = /\b[A-CEGHJ-PR-TW-Z]{2}\d{6}[A-D]\b/gi;
const CARD_LIKE = /\b(?:\d[ -]*?){13,19}\b/g;

/**
 * @param {string} text
 * @returns {{ clean: string, hits: string[] }}
 */
function scrubJourneySubmissionText(text) {
  const hits = [];
  let clean = String(text || "");
  const mark = (re, label) => {
    clean = clean.replace(re, (m) => {
      hits.push(label);
      return `[redacted_${label}]`;
    });
  };
  mark(PASSPORT_LIKE, "id");
  mark(NI_LIKE, "ni");
  mark(CARD_LIKE, "card");
  return { clean, hits: [...new Set(hits)] };
}

/**
 * Reject obviously dangerous upload metadata (executable / empty type abuse).
 * @param {{ contentType?: string, fileName?: string, byteLength?: number }} meta
 * @returns {{ ok: boolean, reason?: string }}
 */
function evaluateVaultUploadMeta(meta = {}) {
  const contentType = String(meta.contentType || "")
    .trim()
    .toLowerCase();
  const fileName = String(meta.fileName || "")
    .trim()
    .toLowerCase();
  const byteLength = Number(meta.byteLength) || 0;

  if (byteLength <= 0) {
    return { ok: false, reason: "empty_file" };
  }
  if (byteLength > 12 * 1024 * 1024) {
    return { ok: false, reason: "too_large" };
  }
  if (
    /\.(exe|bat|cmd|js|msi|sh|apk|dmg)$/i.test(fileName) ||
    contentType.includes("executable") ||
    contentType === "application/x-msdownload"
  ) {
    return { ok: false, reason: "blocked_type" };
  }
  const allowed =
    contentType.startsWith("image/") ||
    contentType === "application/pdf" ||
    contentType === "application/octet-stream" ||
    contentType === "";
  if (!allowed) {
    return { ok: false, reason: "unsupported_type" };
  }
  return { ok: true };
}

/**
 * Tier 2 booking / clinic ref shapes (scaffold — no live partner API).
 */
function looksLikeAirlineBookingRef(raw) {
  const s = String(raw || "")
    .trim()
    .toUpperCase();
  return /^[A-Z0-9]{5,8}$/.test(s);
}

function looksLikeClinicOrVacRef(raw) {
  const s = String(raw || "")
    .trim()
    .toUpperCase();
  return /^[A-Z0-9-]{6,24}$/.test(s) && /[0-9]/.test(s);
}

/**
 * @param {{ kind?: string, externalConfirmationRef?: string, tier2Enabled?: boolean }} opts
 * @returns {'tier0'|'tier1'|'tier2'|'self_attested'}
 */
function resolveProofTier(opts = {}) {
  if (opts.kind === "learn") return "tier0";
  if (opts.selfAttested) return "self_attested";
  const ref = String(opts.externalConfirmationRef || "").trim();
  if (opts.tier2Enabled && ref) {
    if (looksLikeAirlineBookingRef(ref) || looksLikeClinicOrVacRef(ref)) {
      return "tier2";
    }
  }
  return "tier1";
}

/**
 * Classify revision when audit fails (non-blocking UX contract).
 * @param {{ reason?: string, freeze?: boolean, thin?: boolean }} audit
 * @returns {'cosmetic'|'substantive'|'corrective'|null}
 */
function classifyRevisionSeverity(audit = {}) {
  if (audit.freeze) return "corrective";
  if (audit.reason === "thin") return "cosmetic";
  if (audit.verified) return null;
  return "substantive";
}

module.exports = {
  scrubJourneySubmissionText,
  evaluateVaultUploadMeta,
  looksLikeAirlineBookingRef,
  looksLikeClinicOrVacRef,
  resolveProofTier,
  classifyRevisionSeverity,
};
