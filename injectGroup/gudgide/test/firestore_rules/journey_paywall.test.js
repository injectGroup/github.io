// Emulator tests for the Journey preview paywall (Stage 1 free, Stage 2+ and
// Journey chat rooms Plus-only). Run with `npm test` in this folder.
// Policy: docs/design/pricing-and-billing.md. Keep in step with aiQuota.js.
const { test, before, after, beforeEach } = require("node:test");
const fs = require("node:fs");
const path = require("node:path");
const {
  initializeTestEnvironment,
  assertFails,
  assertSucceeds,
} = require("@firebase/rules-unit-testing");
const { doc, setDoc, updateDoc, Timestamp } = require("firebase/firestore");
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
    projectId: "demo-gudgide-paywall",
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
const taskDoc = (taskId) => doc(owner().firestore(), `journeys/u1/tasks/${taskId}`);
const roomMessage = () =>
  doc(owner().firestore(), "chatRooms/uk_launchpad/messages/m1");

const verifiedUser = (extra) => ({
  identityLevel: 100,
  emailVerified: true,
  ...extra,
});

const ROOM = {
  "chatRooms/uk_launchpad": { active: true, stageMin: 1, stageMax: 3 },
};

const LOUNGE = {
  "chatRooms/uk_general": { active: true, stageMin: 1, stageMax: 7, kind: "lounge" },
};

const loungeMessage = () =>
  doc(owner().firestore(), "chatRooms/uk_general/messages/m1");

test("Free member can work Stage 1 tasks", async () => {
  await seed({ "users/u1": verifiedUser({ planTier: "free" }) });
  await assertSucceeds(
    setDoc(taskDoc("s1-learn-overview"), { stageId: "stage-1", status: "available" }),
  );
});

test("Free member can keep Stage 2+ tasks locked (onboarding seed)", async () => {
  await seed({ "users/u1": verifiedUser({ planTier: "free" }) });
  await assertSucceeds(
    setDoc(taskDoc("s2-capital-plan"), { stageId: "stage-2", status: "locked" }),
  );
});

paywallTest("Free member cannot unlock or progress a Stage 2+ task", async () => {
  await seed({
    "users/u1": verifiedUser({ planTier: "free" }),
    "journeys/u1/tasks/s2-capital-plan": { stageId: "stage-2", status: "locked" },
  });
  await assertFails(
    updateDoc(taskDoc("s2-capital-plan"), { status: "available" }),
  );
  await assertFails(
    setDoc(taskDoc("s3-visa-pack"), { stageId: "stage-3", status: "verified" }),
  );
});

test("Plus member with no expiry (open-ended grant) can work Stage 2+ tasks", async () => {
  await seed({ "users/u1": verifiedUser({ planTier: "plus" }) });
  await assertSucceeds(
    setDoc(taskDoc("s2-capital-plan"), { stageId: "stage-2", status: "available" }),
  );
});

test("Plus member with a live prepaid pass can work Stage 2+ tasks", async () => {
  await seed({
    "users/u1": verifiedUser({
      planTier: "plus",
      planExpiresAt: Timestamp.fromMillis(Date.now() + 30 * DAY_MS),
    }),
  });
  await assertSucceeds(
    setDoc(taskDoc("s2-capital-plan"), { stageId: "stage-2", status: "available" }),
  );
});

paywallTest("expired prepaid pass is treated as Free for Stage 2+ tasks", async () => {
  await seed({
    "users/u1": verifiedUser({
      planTier: "plus",
      planExpiresAt: Timestamp.fromMillis(Date.now() - DAY_MS),
    }),
  });
  await assertFails(
    setDoc(taskDoc("s2-capital-plan"), { stageId: "stage-2", status: "available" }),
  );
  await assertSucceeds(
    setDoc(taskDoc("s1-learn-overview"), { stageId: "stage-1", status: "available" }),
  );
});

paywallTest("Free member cannot post in a Journey chat room", async () => {
  await seed({ ...ROOM, "users/u1": verifiedUser({ planTier: "free" }) });
  await assertFails(
    setDoc(roomMessage(), {
      authorId: "u1",
      text: "Hello room",
      clientId: "c1",
      status: "active",
    }),
  );
});

paywallTest("Free member cannot post in Community Lounge", async () => {
  await seed({ ...LOUNGE, "users/u1": verifiedUser({ planTier: "free" }) });
  await assertFails(
    setDoc(loungeMessage(), {
      authorId: "u1",
      text: "Hello lounge",
      clientId: "c1",
      status: "active",
    }),
  );
});

test("Plus member can post in Community Lounge", async () => {
  await seed({ ...LOUNGE, "users/u1": verifiedUser({ planTier: "plus" }) });
  await assertSucceeds(
    setDoc(loungeMessage(), {
      authorId: "u1",
      text: "Hello lounge",
      clientId: "c1",
      status: "active",
    }),
  );
});

test("Plus member can post in a Journey chat room", async () => {
  await seed({ ...ROOM, "users/u1": verifiedUser({ planTier: "plus" }) });
  await assertSucceeds(
    setDoc(roomMessage(), {
      authorId: "u1",
      text: "Hello room",
      clientId: "c1",
      status: "active",
    }),
  );
});

paywallTest("expired Plus member cannot post in a Journey chat room", async () => {
  await seed({
    ...ROOM,
    "users/u1": verifiedUser({
      planTier: "plus",
      planExpiresAt: Timestamp.fromMillis(Date.now() - DAY_MS),
    }),
  });
  await assertFails(
    setDoc(roomMessage(), {
      authorId: "u1",
      text: "Hello room",
      clientId: "c1",
      status: "active",
    }),
  );
});

test("ordinary Plus at stage 1 cannot post in Arrival (aspirational read-only)", async () => {
  await seed({
    "users/u1": verifiedUser({ planTier: "plus" }),
    "journeys/u1": { activeStageId: "stage-1" },
    "chatRooms/uk_arrival": { active: true, stageMin: 4, stageMax: 5 },
  });
  await assertFails(
    setDoc(doc(owner().firestore(), "chatRooms/uk_arrival/messages/m1"), {
      authorId: "u1",
      text: "Too early",
      clientId: "c1",
      status: "active",
    }),
  );
});

test("staff dual-hat at stage 1 can post in Arrival and Wealth", async () => {
  await seed({
    "users/u1": verifiedUser({ planTier: "free", roles: ["staff"] }),
    "journeys/u1": { activeStageId: "stage-1" },
    "chatRooms/uk_arrival": { active: true, stageMin: 4, stageMax: 5 },
    "chatRooms/uk_wealth": { active: true, stageMin: 6, stageMax: 7 },
  });
  await assertSucceeds(
    setDoc(doc(owner().firestore(), "chatRooms/uk_arrival/messages/m1"), {
      authorId: "u1",
      text: "Staff support in Arrival",
      clientId: "c1",
      status: "active",
    }),
  );
  await assertSucceeds(
    setDoc(doc(owner().firestore(), "chatRooms/uk_wealth/messages/m1"), {
      authorId: "u1",
      text: "Staff support in Wealth",
      clientId: "c2",
      status: "active",
    }),
  );
});
