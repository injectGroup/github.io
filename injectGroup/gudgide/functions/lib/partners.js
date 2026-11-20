/**
 * Partner record validation and normalisation — pure, no Firestore.
 * Why: partner data is typed by staff in the admin and later read by outbound
 * email, an API checker and the public directory, so every field is checked and
 * trimmed once, here, before it is stored.
 *
 * Design: docs/design/partners.md
 */

const CATEGORIES = Object.freeze([
  "immigration_adviser",
  "legal",
  "migrant_support",
  "community_hub",
  "government",
  "education",
  "travel",
  "banking",
  "tech",
  "other",
]);
const RELATIONSHIPS = Object.freeze([
  "partner",
  "listed_resource",
  "competitor",
  "context",
]);
const CORRIDORS = Object.freeze(["UK", "NG", "BOTH"]);
const REGULATORS = Object.freeze(["OISC", "SRA", "other"]);
const AGREEMENT_TYPES = Object.freeze(["none", "mou", "referral", "api_sla", "listing"]);
const INTEGRATION_MODES = Object.freeze(["none", "manual", "webhook", "api"]);
const LINK_KINDS = Object.freeze(["website", "api_docs", "contract", "crm", "social", "other"]);

const MAX_CONTACTS = 10;
const MAX_LINKS = 20;
const MAX_HOSTS = 5;
const MAX_HUBS = 10;

// Letters-only final label so IP literals never validate as hosts.
const HOST_RE = /^(?=.{1,253}$)([a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?\.)+[a-z]{2,63}$/;
const EMAIL_RE = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;
// Why the prefix: the connection test sends this secret to the partner's API
// host. Limiting names to "partner-*" keeps staff from pointing it at an
// unrelated project secret such as the SMTP password.
const SECRET_REF_RE = /^partner-[A-Za-z0-9_-]{1,93}$/;

function text(value, max) {
  return String(value ?? "").trim().slice(0, max);
}

/** Slug used as the partner document id. */
function partnerSlug(name) {
  return String(name || "")
    .toLowerCase()
    .replace(/[^a-z0-9]+/g, "-")
    .replace(/^-+|-+$/g, "")
    .slice(0, 40)
    .replace(/-+$/g, "");
}

/** http(s) URL without embedded credentials, or null. */
function normalizeUrl(value) {
  const raw = String(value ?? "").trim();
  if (!raw) return null;
  let url;
  try {
    url = new URL(raw);
  } catch (_) {
    return null;
  }
  if (url.protocol !== "https:" && url.protocol !== "http:") return null;
  if (url.username || url.password) return null;
  return url.toString();
}

/** Bare lowercase hostname (no scheme, port or path), or null. */
function normalizeHost(value) {
  const host = String(value ?? "").trim().toLowerCase();
  return HOST_RE.test(host) ? host : null;
}

/** ISO date string from a YYYY-MM-DD or ISO input, or null. */
function normalizeDate(value) {
  const raw = String(value ?? "").trim();
  if (!raw) return "";
  const parsed = new Date(raw);
  return Number.isNaN(parsed.getTime()) ? null : parsed.toISOString();
}

function oneOf(value, allowed) {
  return allowed.includes(value) ? value : null;
}

function normalizeContacts(list, errors) {
  if (!Array.isArray(list)) {
    errors.push("contacts must be a list");
    return [];
  }
  const out = [];
  for (const c of list.slice(0, MAX_CONTACTS)) {
    const email = text(c?.email, 200).toLowerCase();
    if (email && !EMAIL_RE.test(email)) {
      errors.push(`contact email is not valid: ${email}`);
      continue;
    }
    const name = text(c?.name, 120);
    if (!name && !email) continue;
    out.push({ name, role: text(c?.role, 120), email, phone: text(c?.phone, 40) });
  }
  return out;
}

function normalizeLinks(list, errors) {
  if (!Array.isArray(list)) {
    errors.push("links must be a list");
    return [];
  }
  const out = [];
  for (const l of list.slice(0, MAX_LINKS)) {
    const url = normalizeUrl(l?.url);
    if (!url) {
      errors.push(`link url is not a valid http(s) address: ${text(l?.url, 80)}`);
      continue;
    }
    out.push({
      label: text(l?.label, 80) || new URL(url).hostname,
      url,
      kind: oneOf(l?.kind, LINK_KINDS) || "other",
    });
  }
  return out;
}

function normalizeHosts(list, field, max, errors) {
  if (!Array.isArray(list)) {
    errors.push(`${field} must be a list`);
    return [];
  }
  const out = [];
  for (const h of list.slice(0, max)) {
    const host = normalizeHost(h);
    if (!host) {
      errors.push(`${field} has an invalid host: ${text(h, 80)}`);
      continue;
    }
    if (!out.includes(host)) out.push(host);
  }
  return out;
}

/**
 * Validate staff-supplied partner fields.
 * Only fields present in `input` are returned, so an edit never blanks others.
 * Server-owned fields are never accepted here: status, dataVerified,
 * compliance.verifiedAt/verifiedBy, integration.apiStatus/lastCheckAt,
 * createdAt/updatedAt.
 *
 * @param {object} input
 * @param {{ create?: boolean }} [opts]
 * @returns {{ ok: boolean, value: object, errors: string[] }}
 */
function normalizePartnerInput(input, opts = {}) {
  const src = input && typeof input === "object" ? input : {};
  const errors = [];
  const value = {};

  if ("name" in src || opts.create) {
    const name = text(src.name, 120);
    if (name.length < 2) errors.push("name is required (2 to 120 characters)");
    else value.name = name;
  }
  if ("legalName" in src) value.legalName = text(src.legalName, 160);
  if ("description" in src) value.description = text(src.description, 1000);

  const pickEnum = (field, allowed, required) => {
    if (!(field in src) && !required) return;
    const picked = oneOf(src[field], allowed);
    if (!picked) errors.push(`${field} must be one of: ${allowed.join(", ")}`);
    else value[field] = picked;
  };
  pickEnum("category", CATEGORIES, opts.create);
  pickEnum("relationship", RELATIONSHIPS, opts.create);
  if ("corridor" in src) pickEnum("corridor", CORRIDORS, false);
  else if (opts.create) value.corridor = "BOTH";

  if ("hubs" in src) {
    if (Array.isArray(src.hubs)) {
      value.hubs = src.hubs
        .slice(0, MAX_HUBS)
        .map((h) => text(h, 20).toUpperCase())
        .filter(Boolean);
    } else {
      errors.push("hubs must be a list");
    }
  }
  if ("ownerUid" in src) value.ownerUid = text(src.ownerUid, 128);
  if ("nextAction" in src) value.nextAction = text(src.nextAction, 200);
  if ("nextActionAt" in src) {
    const at = normalizeDate(src.nextActionAt);
    if (at === null) errors.push("nextActionAt is not a valid date");
    else value.nextActionAt = at;
  }

  if ("contacts" in src) value.contacts = normalizeContacts(src.contacts, errors);
  if ("links" in src) value.links = normalizeLinks(src.links, errors);

  if (src.compliance && typeof src.compliance === "object") {
    const c = src.compliance;
    const compliance = {};
    if ("regulator" in c) {
      const reg = c.regulator === "" ? "" : oneOf(c.regulator, REGULATORS);
      if (reg === null) errors.push(`regulator must be one of: ${REGULATORS.join(", ")}`);
      else compliance.regulator = reg;
    }
    if ("regulatorNumber" in c) compliance.regulatorNumber = text(c.regulatorNumber, 40);
    if ("source" in c) {
      const source = c.source === "" ? "" : normalizeUrl(c.source);
      if (source === null) errors.push("compliance source must be an http(s) address");
      else compliance.source = source;
    }
    value.compliance = compliance;
  }

  if (src.agreement && typeof src.agreement === "object") {
    const a = src.agreement;
    const agreement = {};
    if ("type" in a) {
      const type = oneOf(a.type, AGREEMENT_TYPES);
      if (!type) errors.push(`agreement type must be one of: ${AGREEMENT_TYPES.join(", ")}`);
      else agreement.type = type;
    }
    for (const field of ["signedAt", "expiresAt"]) {
      if (!(field in a)) continue;
      const at = normalizeDate(a[field]);
      if (at === null) errors.push(`agreement ${field} is not a valid date`);
      else agreement[field] = at;
    }
    if ("documentUrl" in a) {
      const url = a.documentUrl === "" ? "" : normalizeUrl(a.documentUrl);
      if (url === null) errors.push("agreement documentUrl must be an http(s) address");
      else agreement.documentUrl = url;
    }
    if ("commercialSummary" in a) agreement.commercialSummary = text(a.commercialSummary, 500);
    value.agreement = agreement;
  }

  if (src.integration && typeof src.integration === "object") {
    const i = src.integration;
    const integration = {};
    if ("mode" in i) {
      const mode = oneOf(i.mode, INTEGRATION_MODES);
      if (!mode) errors.push(`integration mode must be one of: ${INTEGRATION_MODES.join(", ")}`);
      else integration.mode = mode;
    }
    if ("apiHosts" in i) {
      integration.apiHosts = normalizeHosts(i.apiHosts, "apiHosts", MAX_HOSTS, errors);
    }
    if ("secretRef" in i) {
      const ref = String(i.secretRef ?? "").trim();
      if (ref && !SECRET_REF_RE.test(ref)) {
        errors.push("secretRef must be a Secret Manager secret name starting with partner- (letters, numbers, - and _)");
      } else {
        integration.secretRef = ref;
      }
    }
    if ("healthUrl" in i) {
      const raw = String(i.healthUrl ?? "").trim();
      const url = raw === "" ? "" : normalizeUrl(raw);
      if (url === null || (url && !url.startsWith("https://"))) {
        errors.push("healthUrl must be an https address");
      } else {
        integration.healthUrl = url;
      }
    }
    value.integration = integration;
  }

  if (src.publicProfile && typeof src.publicProfile === "object") {
    const p = src.publicProfile;
    const publicProfile = {};
    if ("enabled" in p) publicProfile.enabled = p.enabled === true;
    if ("blurb" in p) publicProfile.blurb = text(p.blurb, 280);
    if ("area" in p) publicProfile.area = text(p.area, 80);
    if ("hub" in p) publicProfile.hub = text(p.hub, 20).toUpperCase();
    value.publicProfile = publicProfile;
  }

  if (src.aiAccess && typeof src.aiAccess === "object") {
    const a = src.aiAccess;
    const aiAccess = {};
    if ("citeDomains" in a) {
      aiAccess.citeDomains = normalizeHosts(a.citeDomains, "citeDomains", MAX_HOSTS, errors);
    }
    if ("mayPushRules" in a) aiAccess.mayPushRules = a.mayPushRules === true;
    value.aiAccess = aiAccess;
  }

  return { ok: errors.length === 0, value, errors };
}

const NESTED_KEYS = Object.freeze([
  "compliance",
  "agreement",
  "integration",
  "publicProfile",
  "aiAccess",
]);

/**
 * Apply a normalised edit onto the stored record.
 * Why: the admin sends whole sections, but sections also hold server-owned
 * fields (integration.apiStatus, compliance.verifiedAt) that an edit must not
 * wipe, so nested objects are merged one level deep.
 */
function mergePartnerEdit(existing, patch) {
  const base = existing || {};
  const merged = { ...base, ...patch };
  for (const key of NESTED_KEYS) {
    if (patch[key]) merged[key] = { ...(base[key] || {}), ...patch[key] };
  }
  return merged;
}

module.exports = {
  CATEGORIES,
  RELATIONSHIPS,
  CORRIDORS,
  REGULATORS,
  AGREEMENT_TYPES,
  INTEGRATION_MODES,
  LINK_KINDS,
  partnerSlug,
  normalizeUrl,
  normalizeHost,
  normalizeDate,
  normalizePartnerInput,
  mergePartnerEdit,
};
