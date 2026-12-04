/**
 * Pure remind-time helpers for Workspace calendar events.
 * Why: mirror Dart `workspace_event_remind.dart` so Functions validates the
 * same default lead (~2d critical / 12h non-critical) and remindAt rules.
 */

function defaultRemindLeadMs(critical) {
  return critical ? 2 * 24 * 60 * 60 * 1000 : 12 * 60 * 60 * 1000;
}

/**
 * @param {{ dueAt: Date|string|number, critical?: boolean, remindAt?: Date|string|number|null, now?: Date }} args
 * @returns {Date|null}
 */
function effectiveRemindAt({ dueAt, critical = false, remindAt = null, now } = {}) {
  const clock = now instanceof Date ? now : new Date();
  const due = dueAt instanceof Date ? dueAt : new Date(dueAt);
  if (Number.isNaN(due.getTime())) return null;
  let candidate;
  if (remindAt != null && remindAt !== "") {
    candidate = remindAt instanceof Date ? remindAt : new Date(remindAt);
    if (Number.isNaN(candidate.getTime())) return null;
  } else {
    candidate = new Date(due.getTime() - defaultRemindLeadMs(Boolean(critical)));
  }
  if (!(candidate.getTime() < due.getTime())) return null;
  if (!(candidate.getTime() > clock.getTime())) return null;
  return candidate;
}

/**
 * @param {{ dueAt: Date|string|number, remindAt: Date|string|number, now?: Date }} args
 */
function isValidRemindAt({ dueAt, remindAt, now } = {}) {
  const clock = now instanceof Date ? now : new Date();
  const due = dueAt instanceof Date ? dueAt : new Date(dueAt);
  const remind = remindAt instanceof Date ? remindAt : new Date(remindAt);
  if (Number.isNaN(due.getTime()) || Number.isNaN(remind.getTime())) return false;
  if (!(remind.getTime() < due.getTime())) return false;
  if (!(remind.getTime() > clock.getTime())) return false;
  return true;
}

module.exports = {
  defaultRemindLeadMs,
  effectiveRemindAt,
  isValidRemindAt,
};
