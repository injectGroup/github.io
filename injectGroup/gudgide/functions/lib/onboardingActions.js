/**
 * Onboarding action contract between the Gemini guide and the Flutter client.
 *
 * Why: the model proposes typed actions (fix a name, reopen a step, resend a
 * code) and the client's policy gate applies them. This module only
 * normalises SHAPE on the server — values are re-validated against the user's
 * own message in `lib/core/onboarding_actions.dart`, the source of truth.
 */

const ACTION_TYPES = new Set([
  "set_field",
  "clear_field",
  "goto_stage",
  "confirm_details",
  "resend_otp",
  "change_email",
  "request_reset",
  "switch_sign_in_email",
  "block",
  "none",
]);

const EDITABLE_FIELDS = new Set(["firstName", "lastName", "email"]);

const MAX_ACTIONS = 4;

function clip(value, max) {
  return String(value ?? "")
    .trim()
    .slice(0, max);
}

/**
 * Trim the client snapshot to known keys so arbitrary client JSON never lands
 * in the system prompt.
 */
function sanitizeOnboardingState(raw) {
  if (!raw || typeof raw !== "object") return null;
  const collectedRaw =
    raw.collected && typeof raw.collected === "object" ? raw.collected : {};
  const collected = {};
  for (const key of EDITABLE_FIELDS) {
    const v = clip(collectedRaw[key], 120);
    if (v) collected[key] = v;
  }
  const list = (v, allowed) =>
    Array.isArray(v)
      ? v
          .map((x) => clip(x, 40))
          .filter((x) => x && (!allowed || allowed.has(x)))
          .slice(0, 12)
      : [];
  return {
    stage: clip(raw.stage, 40),
    collected,
    accountCreated: raw.accountCreated === true,
    emailVerified: raw.emailVerified === true,
    detailsConfirmed: raw.detailsConfirmed === true,
    editableFields: list(raw.editableFields, EDITABLE_FIELDS),
    allowedActions: list(raw.allowedActions, ACTION_TYPES),
    gotoStages: list(raw.gotoStages),
  };
}

/** Keep only well-formed actions whose type the client said is allowed now. */
function normalizeOnboardingActions(raw, state) {
  if (!Array.isArray(raw)) return [];
  const allowed =
    state && state.allowedActions.length
      ? new Set(state.allowedActions)
      : ACTION_TYPES;
  const out = [];
  for (const item of raw) {
    if (!item || typeof item !== "object") continue;
    const type = clip(item.type, 32).toLowerCase();
    if (!ACTION_TYPES.has(type) || !allowed.has(type)) continue;
    const action = { type };
    const field = clip(item.field, 24);
    if (field) action.field = field;
    const value = clip(item.value, 120);
    if (value) action.value = value;
    const stage = clip(item.stage, 40);
    if (stage) action.stage = stage;
    const reason = clip(item.reason, 120);
    if (reason) action.reason = reason;
    out.push(action);
    if (out.length >= MAX_ACTIONS) break;
  }
  return out;
}

/**
 * Safety net for models that still answer in the older extract shape:
 * `extract.firstName/lastName/email` on an account stage becomes set_field.
 */
function legacyExtractToActions(extract, state) {
  if (!extract || typeof extract !== "object") return [];
  const stage = state?.stage || "";
  if (!["firstName", "lastName", "email"].includes(stage)) return [];
  const actions = [];
  for (const field of ["firstName", "lastName", "email"]) {
    const value = clip(extract[field], 120);
    if (value) actions.push({ type: "set_field", field, value });
  }
  return actions;
}

module.exports = {
  ACTION_TYPES,
  sanitizeOnboardingState,
  normalizeOnboardingActions,
  legacyExtractToActions,
};
