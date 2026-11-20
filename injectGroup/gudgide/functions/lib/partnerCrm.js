/**
 * Partner CRM operations — everything the admin callables do, with the
 * database passed in so the rules can be tested without Firebase.
 * Why: index.js only authenticates and maps errors; the decisions (who may do
 * what, in which order side effects run) live here.
 *
 * Errors carry a Cloud Functions error code in `.code` so the callable wrapper
 * can turn them into HttpsError without string matching.
 *
 * Design: docs/design/partners.md
 */
const { normalizePartnerInput, partnerSlug, mergePartnerEdit } = require("./partners");
const { evaluateTransition, activationChecklist } = require("./partnerStatus");
const { applyActivation, applyDeactivation } = require("./partnerActivation");

const NOTE_MAX = 2000;
const INVITABLE_STATUSES = Object.freeze(["agreed", "integrating", "active"]);
const RULE_PUSH_STATUSES = Object.freeze(["integrating", "active"]);
const EMAIL_RE = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;

class PartnerError extends Error {
  constructor(code, message, details) {
    super(message);
    this.name = "PartnerError";
    this.code = code;
    this.details = details;
  }
}

function partnerRef(db, partnerId) {
  return db.collection("partners").doc(partnerId);
}

async function loadPartner(db, partnerId) {
  const id = String(partnerId || "").trim();
  if (!id) throw new PartnerError("invalid-argument", "partnerId required");
  const snap = await partnerRef(db, id).get();
  if (!snap.exists) throw new PartnerError("not-found", "Partner not found");
  return { id, ref: partnerRef(db, id), data: snap.data() };
}

async function logActivity(db, partnerId, row) {
  await partnerRef(db, partnerId)
    .collection("activity")
    .add({ ...row, createdAt: new Date() });
}

function newPartnerDefaults() {
  return {
    status: "prospect",
    dataVerified: false,
    hubs: [],
    contacts: [],
    links: [],
    compliance: {},
    agreement: { type: "none" },
    integration: { mode: "none", apiStatus: "not_started", apiHosts: [] },
    publicProfile: { enabled: false },
    aiAccess: { citeDomains: [], mayPushRules: false },
  };
}

/**
 * Fields whose change makes an earlier verification stale.
 * Why: "dataVerified" and the regulator check are claims about specific
 * values; if staff edit those values the claim no longer holds.
 */
function staleVerification(existing, patch) {
  const identityChanged = ["name", "legalName", "category"].some(
    (k) => k in patch && patch[k] !== existing[k]
  );
  const prev = existing.compliance || {};
  const next = patch.compliance || {};
  const regulatorChanged =
    ("regulator" in next && next.regulator !== prev.regulator) ||
    ("regulatorNumber" in next && next.regulatorNumber !== prev.regulatorNumber);
  return { identityChanged, regulatorChanged };
}

/** Unset, blank, false and empty list all mean "nothing here"; compare everything else by value. */
function comparable(value) {
  const empty =
    value === undefined ||
    value === null ||
    value === "" ||
    value === false ||
    (Array.isArray(value) && value.length === 0);
  return empty ? "" : JSON.stringify(value);
}

/**
 * True when the patch really changes a section. The admin resends whole
 * sections on every save, so "present in the patch" is not the same as "edited".
 */
function sectionChanged(existingSection, patchSection) {
  if (!patchSection) return false;
  return Object.entries(patchSection).some(
    ([key, value]) => comparable(value) !== comparable(existingSection?.[key])
  );
}

/**
 * Create a partner (no partnerId) or edit one.
 * @param {object} actor { uid, isSuperAdmin }
 * @param {{ partnerId?: string, fields?: object, markDataVerified?: boolean, markComplianceVerified?: boolean }} data
 */
async function upsertPartner(db, actor, data) {
  const partnerId = String(data?.partnerId || "").trim();
  const creating = !partnerId;
  const norm = normalizePartnerInput(data?.fields, { create: creating });
  if (!norm.ok) {
    throw new PartnerError("invalid-argument", norm.errors.join("; "), norm.errors);
  }
  const now = new Date();

  if (creating) {
    const id = partnerSlug(norm.value.name);
    if (!id) throw new PartnerError("invalid-argument", "name must contain letters or numbers");
    const base = mergePartnerEdit(newPartnerDefaults(), norm.value);
    const doc = {
      ...base,
      activationChecklist: activationChecklist(base),
      createdAt: now,
      createdBy: actor.uid,
      updatedAt: now,
      statusChangedAt: now,
    };
    try {
      await partnerRef(db, id).create(doc);
    } catch (e) {
      // Admin SDK reports a duplicate as gRPC code 6 / ALREADY_EXISTS.
      if (e?.code === 6 || /already exists/i.test(String(e?.message))) {
        throw new PartnerError("already-exists", "A partner with this name already exists");
      }
      throw e;
    }
    await logActivity(db, id, { type: "created", by: actor.uid, text: `Added as ${doc.status}` });
    return { ok: true, partnerId: id, created: true };
  }

  const existing = await loadPartner(db, partnerId);
  const patch = norm.value;
  const touchesPublicFace =
    sectionChanged(existing.data.publicProfile, patch.publicProfile) ||
    sectionChanged(existing.data.aiAccess, patch.aiAccess);
  if (existing.data.status === "active" && touchesPublicFace && !actor.isSuperAdmin) {
    throw new PartnerError(
      "permission-denied",
      "Only a super admin can change the public listing or AI access of an active partner"
    );
  }

  const stale = staleVerification(existing.data, patch);
  const write = { ...patch, updatedAt: now };
  if (stale.identityChanged) write.dataVerified = false;
  if (data.markDataVerified === true) {
    write.dataVerified = true;
    write.dataVerifiedAt = now;
    write.dataVerifiedBy = actor.uid;
  }
  if (stale.regulatorChanged) {
    write.compliance = { ...(write.compliance || {}), verifiedAt: null, verifiedBy: null };
  }
  if (data.markComplianceVerified === true) {
    const c = mergePartnerEdit(existing.data, write).compliance || {};
    if (!c.regulator || !c.regulatorNumber) {
      throw new PartnerError(
        "failed-precondition",
        "Record the regulator and registration number before marking it checked"
      );
    }
    write.compliance = { ...(write.compliance || {}), verifiedAt: now, verifiedBy: actor.uid };
  }

  // Stored so the admin can show what is still missing before activation
  // without re-implementing the rules client side; every write that can change
  // the answer goes through this function.
  const merged = mergePartnerEdit(existing.data, write);
  write.activationChecklist = activationChecklist(merged);

  await existing.ref.set(write, { merge: true });
  await logActivity(db, partnerId, {
    type: "edited",
    by: actor.uid,
    text: `Updated: ${Object.keys(patch).join(", ") || "verification"}`,
  });

  if (existing.data.status === "active" && touchesPublicFace) {
    await applyActivation(db, partnerId, merged);
  }
  return { ok: true, partnerId, created: false };
}

async function addPartnerNote(db, actor, data) {
  const text = String(data?.text ?? "").trim();
  if (!text) throw new PartnerError("invalid-argument", "Write a note first");
  if (text.length > NOTE_MAX) {
    throw new PartnerError("invalid-argument", `Notes are limited to ${NOTE_MAX} characters`);
  }
  const existing = await loadPartner(db, data?.partnerId);
  await logActivity(db, existing.id, { type: "note", by: actor.uid, text });
  await existing.ref.set({ updatedAt: new Date() }, { merge: true });
  return { ok: true, partnerId: existing.id };
}

/**
 * Move a partner along the pipeline.
 * Order matters: the status rules are checked first, then the live-app side
 * effects run, and only then is the new status written. If a side effect fails
 * the partner keeps its old status and the move can simply be retried (all
 * side effects are idempotent).
 */
async function setPartnerStatus(db, actor, data) {
  const to = String(data?.status || "").trim();
  const note = String(data?.note ?? "").trim().slice(0, NOTE_MAX);
  const existing = await loadPartner(db, data?.partnerId);
  const from = existing.data.status;

  const verdict = evaluateTransition({
    from,
    to,
    isSuperAdmin: actor.isSuperAdmin === true,
    partner: existing.data,
  });
  if (!verdict.ok) {
    throw new PartnerError(verdict.code, verdict.message, verdict.missing);
  }

  if (to === "active") await applyActivation(db, existing.id, existing.data);
  if (to === "paused" || to === "ended") await applyDeactivation(db, existing.id);

  const now = new Date();
  await db.runTransaction(async (tx) => {
    const fresh = await tx.get(existing.ref);
    if (!fresh.exists || fresh.data().status !== from) {
      throw new PartnerError("aborted", "This partner changed while you were editing; reload and retry");
    }
    tx.set(
      existing.ref,
      {
        status: to,
        statusChangedAt: now,
        statusChangedBy: actor.uid,
        updatedAt: now,
        ...(to === "contacted" ? { lastContactedAt: now } : {}),
      },
      { merge: true }
    );
  });
  await logActivity(db, existing.id, {
    type: "status_change",
    by: actor.uid,
    from,
    to,
    text: note,
  });
  return { ok: true, partnerId: existing.id, from, status: to };
}

/** Super admin: invite a person from the partner as a `partner` user. */
async function invitePartnerUser(db, actor, data) {
  if (!actor.isSuperAdmin) {
    throw new PartnerError("permission-denied", "Only a super admin can invite partner users");
  }
  const email = String(data?.email || "").trim().toLowerCase();
  if (!EMAIL_RE.test(email)) throw new PartnerError("invalid-argument", "Enter a valid email");
  const existing = await loadPartner(db, data?.partnerId);
  if (existing.data.relationship !== "partner" || !INVITABLE_STATUSES.includes(existing.data.status)) {
    throw new PartnerError(
      "failed-precondition",
      "Partner users can be invited once the partnership is agreed"
    );
  }
  const inviteRef = db.collection("adminInvites").doc(email);
  const prior = await inviteRef.get();
  if (prior.exists && prior.data().role !== "partner") {
    throw new PartnerError("already-exists", "This email already has a different invite");
  }
  if (prior.exists && prior.data().partnerId && prior.data().partnerId !== existing.id) {
    throw new PartnerError("already-exists", "This email is already invited for another partner");
  }
  await inviteRef.set(
    {
      email,
      role: "partner",
      partnerId: existing.id,
      invitedByUid: actor.uid,
      createdAt: new Date(),
    },
    { merge: true }
  );
  await logActivity(db, existing.id, { type: "invited", by: actor.uid, text: `Invited ${email}` });
  return { ok: true, partnerId: existing.id };
}

/**
 * Who may push a Tier 2 rule, and for which partner.
 * Why: the partnerId is never taken from the user document (a user could not
 * be trusted to hold it) but from the super-admin-written invite for their
 * verified email, and the partner record must be live and opted in.
 *
 * @param {{ isStaff: boolean, roles: string[], email: string, emailVerified: boolean, requestedPartnerId?: string }} who
 * @returns {Promise<string>} the partnerId the caller may write for
 */
async function authorizePartnerRulePush(db, who) {
  let partnerId = String(who.requestedPartnerId || "").trim();
  if (!who.isStaff) {
    if (!who.roles.includes("partner")) {
      throw new PartnerError("permission-denied", "Partner or staff only");
    }
    if (!who.emailVerified || !who.email) {
      throw new PartnerError("permission-denied", "Verify your email first");
    }
    const invite = await db.collection("adminInvites").doc(String(who.email).toLowerCase()).get();
    const invitedFor = invite.exists ? String(invite.data().partnerId || "") : "";
    if (!invitedFor || (partnerId && partnerId !== invitedFor)) {
      throw new PartnerError("permission-denied", "Cannot write other partnerId");
    }
    partnerId = invitedFor;
  }
  if (!partnerId) throw new PartnerError("invalid-argument", "partnerId required");

  const snap = await partnerRef(db, partnerId).get();
  const partner = snap.exists ? snap.data() : null;
  if (
    !partner ||
    !RULE_PUSH_STATUSES.includes(partner.status) ||
    partner.aiAccess?.mayPushRules !== true
  ) {
    throw new PartnerError(
      "failed-precondition",
      "This partner is not set up to push rules (needs to be integrating or active, with rule pushes enabled)"
    );
  }
  return partnerId;
}

module.exports = {
  PartnerError,
  upsertPartner,
  addPartnerNote,
  setPartnerStatus,
  invitePartnerUser,
  authorizePartnerRulePush,
};
