/**
 * Exit survey + follow-up contact choice collected when a member deletes
 * their account. Pure (no Firebase) so the rules are unit-testable.
 *
 * Why: the team calls leaving members to learn what went wrong, so we need a
 * reason, and either a reachable phone number or an explicit "email me".
 */

/** Keep in step with `DeletionReason` in lib/features/settings/deletion_survey.dart. */
const DELETION_REASONS = Object.freeze({
  got_what_i_needed: "I got what I needed",
  not_useful: "It was not useful for me",
  hard_to_use: "It was hard to use",
  too_expensive: "It costs too much",
  privacy: "I am worried about my privacy",
  poor_support: "I had a poor support experience",
  other: "Something else",
});

const NOT_GIVEN_LABEL = "Not given";
const DETAIL_MAX_LENGTH = 1000;
const PHONE_PATTERN = /^\+?\d{8,15}$/;

/** Returns a compact phone string, or "" when it does not look like one. */
function normalizePhone(raw) {
  const compact = String(raw || "").replace(/[\s\-().]/g, "");
  return PHONE_PATTERN.test(compact) ? compact : "";
}

/** Last three digits only — enough for the member to recognise the number. */
function phoneTail(phone) {
  return String(phone || "").replace(/\D/g, "").slice(-3);
}

function phoneOnFile(userData) {
  const candidates = [userData?.phone, userData?.phoneUk, userData?.phoneNg];
  for (const candidate of candidates) {
    const phone = normalizePhone(candidate);
    if (phone) return phone;
  }
  return "";
}

/**
 * @param {object} data callable payload from the client
 * @param {object} userData `users/{uid}` document data
 * @returns {{ survey: object } | { error: "phone_required" }}
 */
function parseDeletionSurvey(data, userData) {
  const payload = data && typeof data === "object" ? data : {};
  const reasonCode = Object.hasOwn(DELETION_REASONS, payload.reasonCode)
    ? payload.reasonCode
    : "not_given";
  const reasonLabel = DELETION_REASONS[reasonCode] || NOT_GIVEN_LABEL;
  const reasonDetail = String(payload.reasonDetail || "")
    .trim()
    .slice(0, DETAIL_MAX_LENGTH);

  // Why: clients that predate the survey send no preference. Failing them
  // would block a GDPR erasure request, so they fall back to email contact.
  const choseContact =
    payload.contactPreference === "phone" ||
    payload.contactPreference === "email";
  const contactPreference = choseContact ? payload.contactPreference : "email";

  if (contactPreference === "email") {
    return {
      survey: { reasonCode, reasonLabel, reasonDetail, contactPreference, phone: "" },
    };
  }

  const phone = normalizePhone(payload.phone) || phoneOnFile(userData);
  if (!phone) return { error: "phone_required" };
  return {
    survey: { reasonCode, reasonLabel, reasonDetail, contactPreference, phone },
  };
}

module.exports = {
  DELETION_REASONS,
  DETAIL_MAX_LENGTH,
  normalizePhone,
  phoneTail,
  parseDeletionSurvey,
};
