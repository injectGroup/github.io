/**
 * Partner status pipeline — pure decisions, no Firestore / API side effects.
 * Why: who may move a partner where, and what must be true before one goes
 * live, is a business rule that must be testable on its own. The callables in
 * index.js only apply the result.
 *
 * Design: docs/design/partners.md
 */

const STATUSES = Object.freeze([
  "prospect",
  "contacted",
  "negotiating",
  "agreed",
  "integrating",
  "active",
  "paused",
  "declined",
  "ended",
]);

// agreed -> active is allowed directly: a manual (no API) partner has nothing
// to integrate. declined can be reopened; ended is terminal (create a new
// record to restart a relationship so the history stays honest).
const TRANSITIONS = Object.freeze({
  prospect: ["contacted", "declined"],
  contacted: ["negotiating", "declined"],
  negotiating: ["agreed", "declined"],
  agreed: ["integrating", "active", "declined"],
  integrating: ["agreed", "active", "declined"],
  active: ["paused", "ended"],
  paused: ["active", "ended"],
  declined: ["prospect"],
  ended: [],
});

// Going live, going dark and ending change what members see and what the AI
// may cite, so only a super admin may do them.
const SUPER_ADMIN_TARGETS = Object.freeze(["active", "paused", "ended"]);

// Immigration advice and legal services are regulated in the UK, so a named
// regulator and number must be checked before one is shown to members.
const REGULATED_CATEGORIES = Object.freeze(["immigration_adviser", "legal"]);

// Only these can ever be activated; competitors and policy context are tracked
// for reference and must never become public.
const ACTIVATABLE_RELATIONSHIPS = Object.freeze(["partner", "listed_resource"]);

function isKnownStatus(status) {
  return STATUSES.includes(status);
}

function canTransition(from, to) {
  return (TRANSITIONS[from] || []).includes(to);
}

function requiresSuperAdmin(to) {
  return SUPER_ADMIN_TARGETS.includes(to);
}

function hasContactEmail(partner) {
  const contacts = Array.isArray(partner?.contacts) ? partner.contacts : [];
  return contacts.some((c) => String(c?.email || "").trim() !== "");
}

/**
 * The checks a super admin sees before activating.
 * @returns {{ key: string, label: string, ok: boolean }[]}
 */
function activationChecklist(partner) {
  const p = partner || {};
  const relationshipOk = ACTIVATABLE_RELATIONSHIPS.includes(p.relationship);
  const needsAgreement = p.relationship === "partner";
  const agreement = p.agreement || {};
  const compliance = p.compliance || {};
  const regulated = REGULATED_CATEGORIES.includes(p.category);
  const publicProfile = p.publicProfile || {};
  const blurb = String(publicProfile.blurb || "").trim();

  const items = [
    {
      key: "relationship",
      label: "Relationship is partner or listed resource",
      ok: relationshipOk,
    },
    {
      key: "dataVerified",
      label: "Organisation details checked against an official source",
      ok: p.dataVerified === true,
    },
    { key: "contact", label: "At least one contact with an email", ok: hasContactEmail(p) },
  ];
  if (needsAgreement) {
    items.push({
      key: "agreement",
      label: "Agreement type and signed date recorded",
      ok:
        Boolean(agreement.type) &&
        agreement.type !== "none" &&
        String(agreement.signedAt || "").trim() !== "",
    });
  }
  if (regulated) {
    items.push({
      key: "regulator",
      label: "Regulator, registration number and check date recorded",
      ok:
        String(compliance.regulator || "").trim() !== "" &&
        String(compliance.regulatorNumber || "").trim() !== "" &&
        Boolean(compliance.verifiedAt),
    });
  }
  if (publicProfile.enabled === true) {
    items.push({
      key: "publicBlurb",
      label: "Public description written (20 to 280 characters)",
      ok: blurb.length >= 20 && blurb.length <= 280,
    });
  }
  return items;
}

/**
 * Decide a status change.
 * @param {{ from: string, to: string, isSuperAdmin: boolean, partner: object }} input
 * @returns {{ ok: true } | { ok: false, code: string, message: string, missing?: string[] }}
 */
function evaluateTransition({ from, to, isSuperAdmin, partner }) {
  if (!isKnownStatus(to)) {
    return { ok: false, code: "invalid-argument", message: "Unknown status" };
  }
  if (!canTransition(from, to)) {
    return {
      ok: false,
      code: "failed-precondition",
      message: `Cannot move a partner from ${from} to ${to}`,
    };
  }
  if (requiresSuperAdmin(to) && !isSuperAdmin) {
    return {
      ok: false,
      code: "permission-denied",
      message: "Only a super admin can activate, pause or end a partner",
    };
  }
  if (to === "active") {
    const missing = activationChecklist(partner)
      .filter((item) => !item.ok)
      .map((item) => item.label);
    if (missing.length) {
      return {
        ok: false,
        code: "failed-precondition",
        message: "Activation checklist is incomplete",
        missing,
      };
    }
  }
  return { ok: true };
}

module.exports = {
  STATUSES,
  TRANSITIONS,
  SUPER_ADMIN_TARGETS,
  REGULATED_CATEGORIES,
  ACTIVATABLE_RELATIONSHIPS,
  isKnownStatus,
  canTransition,
  requiresSuperAdmin,
  activationChecklist,
  evaluateTransition,
};
