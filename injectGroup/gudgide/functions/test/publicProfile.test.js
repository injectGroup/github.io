const test = require("node:test");
const assert = require("node:assert/strict");
const {
  buildPublicProfile,
  isPubliclyListable,
  nametagFromUser,
  planPublicProfileSync,
} = require("../lib/publicProfile");

const member = (extra = {}) => ({
  identityLevel: 100,
  fullLegalName: "  Ada Okafor ",
  email: "ada@example.com",
  profilePhotoUrl: "https://example.com/ada.jpg",
  pinnedBadgeIds: ["Visa Veteran", "housing_sage"],
  reputation: {
    points: 130,
    trustScore: 72.46,
    tier: "silver",
    level: 6,
    helpfulCount: 40,
    aiVerifiedCount: 9,
    aiAuditedCount: 12,
    helpedMembersEstimate: 30,
    hoursSavedEstimate: 10,
    strikes: 1,
  },
  ...extra,
});

test("projects only allowlisted, sanitised fields", () => {
  const profile = buildPublicProfile(
    member({
      phoneUk: "+447000000000",
      nin: "QQ123456C",
      planTier: "plus",
      roles: ["staff"],
    }),
  );
  assert.deepEqual(profile, {
    displayName: "Ada Okafor",
    photoUrl: "https://example.com/ada.jpg",
    level: 6,
    tier: "silver",
    trustScore: 72.5,
    points: 130,
    helpfulCount: 40,
    helpedMembersEstimate: 30,
    hoursSavedEstimate: 10,
    aiAuditedCount: 12,
    aiAccuracyPercent: 75,
    pinnedBadgeIds: ["Visa Veteran", "housing_sage"],
    topBadgeId: "Visa Veteran",
  });
  const flat = JSON.stringify(profile);
  for (const secret of ["ada@example.com", "phoneUk", "QQ123456C", "plus", "staff", "strikes"]) {
    assert.ok(!flat.includes(secret), `${secret} must not be public`);
  }
});

test("a member with no name or reputation still gets a safe card", () => {
  const profile = buildPublicProfile({ identityLevel: 100, email: "private@example.com" });
  assert.equal(profile.displayName, "Member");
  assert.equal(profile.tier, "member");
  assert.equal(profile.level, 1);
  assert.equal(profile.trustScore, 0);
  assert.equal(profile.aiAccuracyPercent, 0);
  assert.deepEqual(profile.pinnedBadgeIds, []);
  assert.equal("topBadgeId" in profile, false);
});

test("drops non-https photos, unknown tiers and extra or duplicate pins", () => {
  const profile = buildPublicProfile(
    member({
      profilePhotoUrl: "file:///Users/ada/photo.jpg",
      pinnedBadgeIds: ["a", "a", "b", "c", "d", 7, ""],
      reputation: { tier: "emperor", aiVerifiedCount: 50, aiAuditedCount: 10 },
    }),
  );
  assert.equal(profile.photoUrl, "");
  assert.equal(profile.tier, "member");
  assert.deepEqual(profile.pinnedBadgeIds, ["a", "b", "c", "d"]);
  assert.equal(profile.aiAccuracyPercent, 100);
});

test("falls back to the reputation top badge when nothing is pinned", () => {
  const profile = buildPublicProfile(
    member({ pinnedBadgeIds: [], reputation: { topBadgeId: "top_5_contributor" } }),
  );
  assert.equal(profile.topBadgeId, "top_5_contributor");
});

test("members who left, are banned or are unverified have no public card", () => {
  assert.equal(buildPublicProfile(member({ banned: true })), null);
  assert.equal(buildPublicProfile(member({ accountStatus: "scheduled_for_deletion" })), null);
  assert.equal(buildPublicProfile(member({ accountStatus: "anonymized" })), null);
  assert.equal(buildPublicProfile(member({ identityLevel: 80 })), null);
  assert.equal(buildPublicProfile(null), null);
  assert.equal(isPubliclyListable(member()), true);
});

test("sync plan skips unrelated profile saves", () => {
  const before = member();
  const after = member({ phoneUk: "+447000000001", dateOfBirth: "1990-01-01" });
  assert.deepEqual(planPublicProfileSync(before, after), { action: "skip" });
  assert.deepEqual(planPublicProfileSync(null, { identityLevel: 10 }), { action: "skip" });
});

test("sync plan sets on change and creation", () => {
  const after = member({ reputation: { ...member().reputation, points: 131 } });
  const plan = planPublicProfileSync(member(), after);
  assert.equal(plan.action, "set");
  assert.equal(plan.data.points, 131);
  assert.equal(planPublicProfileSync(null, member()).action, "set");
});

test("sync plan deletes when the member leaves, is banned or the user doc is gone", () => {
  assert.deepEqual(
    planPublicProfileSync(member(), member({ accountStatus: "scheduled_for_deletion" })),
    { action: "delete" },
  );
  assert.deepEqual(planPublicProfileSync(member(), member({ banned: true })), {
    action: "delete",
  });
  assert.deepEqual(planPublicProfileSync(member(), null), { action: "delete" });
});

test("chat nametag comes from server data, not anything the app claimed", () => {
  const tag = nametagFromUser(member());
  assert.deepEqual(tag, {
    displayName: "Ada Okafor",
    photoUrl: "https://example.com/ada.jpg",
    level: 6,
    tier: "silver",
    trustScore: 72.5,
    topBadge: "Visa Veteran",
  });
});

test("chat nametag omits the badge when the member has none", () => {
  const tag = nametagFromUser(member({ pinnedBadgeIds: [], reputation: {} }));
  assert.equal("topBadge" in tag, false);
  assert.equal(tag.tier, "member");
});

test("an unlisted or missing member gets a bare Member tag with no claims", () => {
  const bare = { displayName: "Member", photoUrl: "" };
  assert.deepEqual(nametagFromUser(member({ banned: true })), bare);
  assert.deepEqual(nametagFromUser(member({ identityLevel: 10 })), bare);
  assert.deepEqual(nametagFromUser(null), bare);
});

test("a chat nametag never carries more than the public card does", () => {
  const user = member({ fullLegalName: "Ada Okafor", email: "ada@example.com", phoneUk: "+44700" });
  const flat = JSON.stringify(nametagFromUser(user));
  for (const secret of ["ada@example.com", "+44700", "strikes", "plus"]) {
    assert.ok(!flat.includes(secret), `${secret} must not be on a message`);
  }
});
