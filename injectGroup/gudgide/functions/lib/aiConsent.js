/**
 * AI processing consent for `ragChat`.
 *
 * Why: members must agree before their messages go to Google Vertex AI
 * (Apple guideline 5.1.2(i)). The client shows the prompt; this check makes the
 * server refuse the call when no valid consent exists.
 *
 * Must stay in step with lib/core/ai_consent.dart (`aiConsentVersion`).
 */

const AI_CONSENT_VERSION = "2026-11-19";

/** Error message sent with `failed-precondition`. The client matches it. */
const AI_CONSENT_REQUIRED = "ai_consent_required";

/**
 * Onboarding runs before an account exists, so there is no saved decision to
 * read. The device attests the version in the request instead. Signed-in
 * surfaces read `users/{uid}.aiConsent`, which the client keeps in step.
 *
 * @param {{surface: string, attestedVersion: unknown, storedConsent: unknown}} input
 * @returns {{allowed: boolean}}
 */
function decideAiConsent({ surface, attestedVersion, storedConsent }) {
  if (surface === "onboarding") {
    return { allowed: attestedVersion === AI_CONSENT_VERSION };
  }
  const stored = storedConsent && typeof storedConsent === "object" ? storedConsent : null;
  const storedGrantValid =
    Boolean(stored) &&
    stored.granted === true &&
    stored.version === AI_CONSENT_VERSION;
  return { allowed: storedGrantValid };
}

/**
 * Reads the saved decision on the account. Used by callables that can fall back
 * to non-AI behaviour instead of refusing, so they check before any model call.
 *
 * @param {FirebaseFirestore.Firestore} db
 * @param {string} uid
 * @param {string} surface
 * @returns {Promise<boolean>}
 */
async function memberAllowsAi(db, uid, surface) {
  const snap = await db.collection("users").doc(uid).get();
  return decideAiConsent({
    surface,
    attestedVersion: undefined,
    storedConsent: snap.data()?.aiConsent,
  }).allowed;
}

module.exports = {
  AI_CONSENT_VERSION,
  AI_CONSENT_REQUIRED,
  decideAiConsent,
  memberAllowsAi,
};
