"use strict";

const REACTION_TYPES = ["helpful", "verified"];

/**
 * Reaction doc id for one member + one reaction type on a message.
 *
 * Why: the first release keyed reactions by uid alone, so a member who tapped
 * Helpful could never also mark the same message Verified (the second tap
 * returned "already" and never counted). One doc per (uid, type) lets both
 * counters work independently.
 */
function reactionDocId(uid, type) {
  return `${uid}_${type}`;
}

/**
 * Whether [legacyData] (the old uid-keyed doc) already records [type].
 * Keeps members from double-counting a reaction they made before the change.
 */
function legacyReactionMatches(legacyData, type) {
  return Boolean(legacyData) && legacyData.type === type;
}

module.exports = { REACTION_TYPES, reactionDocId, legacyReactionMatches };
