/**
 * Plus expiry nudge copy — finish what you started.
 *
 * Why: the 3-day reminder used to lead with “Renew to keep Stages 2–7”, which
 * reads as a parking ticket. Members mid-move need an honest split (what stays
 * forever vs what pauses) and a follow-through frame, not bare loss aversion.
 *
 * Product truth for Free after a prepaid pass ends:
 * - Stays: Journey history / medals / completed tasks, Stage 1, Private AI
 *   starter, profile + documents, Lounge & Journey unread visibility.
 * - Pauses: Stages 2–7, Journey chat open/post, Lounge open/post, Plus AI.
 *
 * Full T‑14 → T‑0 sequence lives in docs/design/plus-renewal-nudges.md.
 * This module ships the live T‑3 surface used by the daily sweep.
 */

/** In-app inbox row for the 3-day heads-up. */
function planExpiringNotificationCopy() {
  return {
    title: "3 days left on Plus — finish what you started",
    body:
      "Your Journey history and medals stay yours. Stages 2–7 and Journey chat rooms pause without Plus. Stage 1 and Private AI stay open — renew when you're ready to keep moving.",
  };
}

/**
 * Branded email strings for the 3-day heads-up.
 * @param {{ expiresLabel?: string }} opts
 */
function planExpiringEmailCopy(opts = {}) {
  const expiresLabel = String(opts.expiresLabel || "in 3 days").trim();
  const subject = "3 days left on Plus — finish what you started";
  const headline = "Finish what you started";
  const lead =
    `3 days left on Plus (${expiresLabel}). Here's the honest split — then renew if you're still mid-move.`;
  const stays =
    "Stays with you, always: your Journey history and medals, Stage 1, Private AI, your saved profile and documents. Lounge and Journey activity stay visible.";
  const pauses =
    "Pauses without Plus: Stages 2–7, Journey chat rooms, and opening or posting in the Lounge.";
  const softExit =
    "If you're still mid-move, renew to keep going. If you're not, your history is safe — pick up whenever you're ready.";
  const text = [
    headline,
    "",
    lead,
    "",
    stays,
    pauses,
    softExit,
    "",
    "Open Plan in the app to renew.",
  ].join("\n");

  return {
    subject,
    headline,
    lead,
    stays,
    pauses,
    softExit,
    highlightTitle: "3 days left",
    highlightHint: "Your past is yours. Plus buys the next stage.",
    ctaLabel: "Renew Plus",
    ctaHint: "Open Plan to renew — or leave it paused. Your history stays.",
    text,
  };
}

module.exports = {
  planExpiringNotificationCopy,
  planExpiringEmailCopy,
};
