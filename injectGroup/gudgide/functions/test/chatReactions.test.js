"use strict";

const test = require("node:test");
const assert = require("node:assert/strict");
const {
  reactionDocId,
  legacyReactionMatches,
} = require("../lib/chatReactions");

test("reactionDocId separates helpful and verified for the same member", () => {
  assert.notEqual(
    reactionDocId("u1", "helpful"),
    reactionDocId("u1", "verified")
  );
  assert.equal(reactionDocId("u1", "verified"), "u1_verified");
});

test("legacyReactionMatches only blocks the same reaction type", () => {
  assert.equal(legacyReactionMatches({ type: "helpful" }, "helpful"), true);
  assert.equal(legacyReactionMatches({ type: "helpful" }, "verified"), false);
  assert.equal(legacyReactionMatches(undefined, "verified"), false);
});
