// Emulator tests for Journey chat room reads. Journey macro rooms are Plus to
// read as well as to post in; other rooms stay open. Run with `npm test` here.
// Policy: docs/design/pricing-and-billing.md. Keep in step with firestore.rules.
const { test, before, after, beforeEach } = require("node:test");
const fs = require("node:fs");
const path = require("node:path");
const {
  initializeTestEnvironment,
  assertFails,
  assertSucceeds,
} = require("@firebase/rules-unit-testing");
const { doc, getDoc, setDoc, Timestamp } = require("firebase/firestore");
const {
  PLUS_FOR_ALL_UNTIL_PAYMENTS,
} = require("../../functions/lib/featureFlags");

// Why: while every member is Plus (featureFlags.js), the Free and expired-pass
// denials below do not apply. Re-enable them with the flag.
const paywallTest = PLUS_FOR_ALL_UNTIL_PAYMENTS ? test.skip : test;

const DAY_MS = 24 * 60 * 60 * 1000;
let env;

before(async () => {
  env = await initializeTestEnvironment({
    projectId: "demo-gudgide-chat-reads",
    firestore: {
      rules: fs.readFileSync(
        path.join(__dirname, "..", "..", "firestore.rules"),
        "utf8",
      ),
    },
  });
});

after(async () => {
  await env.cleanup();
});

beforeEach(async () => {
  await env.clearFirestore();
});

/** Seeds docs bypassing rules. `docs` maps a path to its data. */
async function seed(docs) {
  await env.withSecurityRulesDisabled(async (ctx) => {
    for (const [docPath, data] of Object.entries(docs)) {
      await setDoc(doc(ctx.firestore(), docPath), data);
    }
  });
}

const owner = () => env.authenticatedContext("u1", { email: "u1@example.com" });

const verifiedUser = (extra) => ({
  identityLevel: 100,
  emailVerified: true,
  ...extra,
});

const JOURNEY_ROOM = {
  "chatRooms/uk_launchpad": { active: true, stageMin: 1, stageMax: 3 },
  "chatRooms/uk_launchpad/messages/m1": {
    authorId: "u2",
    text: "Welcome to the Launchpad",
    clientId: "c0",
    status: "active",
    fromAi: false,
    isSystem: false,
  },
};

const journeyMessage = () =>
  doc(owner().firestore(), "chatRooms/uk_launchpad/messages/m1");
const journeyRoom = () => doc(owner().firestore(), "chatRooms/uk_launchpad");

paywallTest("Free member cannot read Journey room messages", async () => {
  await seed({
    ...JOURNEY_ROOM,
    "users/u1": verifiedUser({ planTier: "free" }),
  });
  await assertFails(getDoc(journeyMessage()));
});

paywallTest("Free member can read a Journey room document for unread badges", async () => {
  await seed({
    ...JOURNEY_ROOM,
    "users/u1": verifiedUser({ planTier: "free" }),
  });
  await assertSucceeds(getDoc(journeyRoom()));
});

paywallTest("expired Plus member cannot read Journey room messages", async () => {
  await seed({
    ...JOURNEY_ROOM,
    "users/u1": verifiedUser({
      planTier: "plus",
      planExpiresAt: Timestamp.fromMillis(Date.now() - DAY_MS),
    }),
  });
  await assertFails(getDoc(journeyMessage()));
});

test("Plus member can read Journey room messages and the room", async () => {
  await seed({
    ...JOURNEY_ROOM,
    "users/u1": verifiedUser({ planTier: "plus" }),
  });
  await assertSucceeds(getDoc(journeyMessage()));
  await assertSucceeds(getDoc(journeyRoom()));
});

paywallTest("Free member cannot read Community Lounge messages", async () => {
  await seed({
    "chatRooms/uk_general": { active: true, stageMin: 1, stageMax: 7 },
    "chatRooms/uk_general/messages/m1": {
      authorId: "u2",
      text: "Lounge chat",
      clientId: "c1",
      status: "active",
      fromAi: false,
      isSystem: false,
    },
    "users/u1": verifiedUser({ planTier: "free" }),
  });
  await assertFails(
    getDoc(doc(owner().firestore(), "chatRooms/uk_general/messages/m1")),
  );
});

paywallTest("Free member can read Community Lounge room meta", async () => {
  await seed({
    "chatRooms/uk_general": { active: true, stageMin: 1, stageMax: 7 },
    "users/u1": verifiedUser({ planTier: "free" }),
  });
  await assertSucceeds(
    getDoc(doc(owner().firestore(), "chatRooms/uk_general")),
  );
});
