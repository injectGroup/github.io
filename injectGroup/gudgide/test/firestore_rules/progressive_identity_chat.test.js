// Progressive identity: Private AI at identityLevel ≥ 80; peer community
// messages at 100. Keep in step with firestore.rules + UserProfile thresholds.
const { test, before, after, beforeEach } = require("node:test");
const fs = require("node:fs");
const path = require("node:path");
const {
  initializeTestEnvironment,
  assertFails,
  assertSucceeds,
} = require("@firebase/rules-unit-testing");
const { doc, getDoc, setDoc } = require("firebase/firestore");

let env;

before(async () => {
  env = await initializeTestEnvironment({
    projectId: "demo-gudgide-progressive-identity",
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

async function seed(docs) {
  await env.withSecurityRulesDisabled(async (ctx) => {
    for (const [docPath, data] of Object.entries(docs)) {
      await setDoc(doc(ctx.firestore(), docPath), data);
    }
  });
}

const owner = () => env.authenticatedContext("u1", { email: "u1@example.com" });

const PAI = "chatRooms/pai_u1";
const PAI_MSG = `${PAI}/messages/m1`;
const LOUNGE = "chatRooms/uk_general";
const LOUNGE_MSG = `${LOUNGE}/messages/m1`;

test("account-ready Free member can read Private AI room and message", async () => {
  await seed({
    "users/u1": {
      identityLevel: 80,
      emailVerified: true,
      planTier: "free",
    },
    [PAI]: { active: true, kind: "privateAi", ownerUid: "u1" },
    [PAI_MSG]: {
      authorId: "u1",
      text: "Hello private",
      clientId: "c0",
      status: "active",
      fromAi: false,
      isSystem: false,
    },
  });
  await assertSucceeds(getDoc(doc(owner().firestore(), PAI)));
  await assertSucceeds(getDoc(doc(owner().firestore(), PAI_MSG)));
});

test("account-ready Free member can read Lounge room meta but not messages", async () => {
  await seed({
    "users/u1": {
      identityLevel: 80,
      emailVerified: true,
      planTier: "free",
    },
    [LOUNGE]: { active: true, stageMin: 1, stageMax: 7 },
    [LOUNGE_MSG]: {
      authorId: "u2",
      text: "Lounge chat",
      clientId: "c1",
      status: "active",
      fromAi: false,
      isSystem: false,
    },
  });
  await assertSucceeds(getDoc(doc(owner().firestore(), LOUNGE)));
  await assertFails(getDoc(doc(owner().firestore(), LOUNGE_MSG)));
});

test("below account-ready cannot read Private AI messages", async () => {
  await seed({
    "users/u1": {
      identityLevel: 60,
      emailVerified: true,
      planTier: "free",
    },
    [PAI]: { active: true, kind: "privateAi", ownerUid: "u1" },
    [PAI_MSG]: {
      authorId: "u1",
      text: "Hello private",
      clientId: "c0",
      status: "active",
      fromAi: false,
      isSystem: false,
    },
  });
  await assertFails(getDoc(doc(owner().firestore(), PAI)));
  await assertFails(getDoc(doc(owner().firestore(), PAI_MSG)));
});

test("Plus community-ready can read Lounge messages", async () => {
  await seed({
    "users/u1": {
      identityLevel: 100,
      emailVerified: true,
      planTier: "plus",
    },
    [LOUNGE]: { active: true, stageMin: 1, stageMax: 7 },
    [LOUNGE_MSG]: {
      authorId: "u2",
      text: "Lounge chat",
      clientId: "c1",
      status: "active",
      fromAi: false,
      isSystem: false,
    },
  });
  await assertSucceeds(getDoc(doc(owner().firestore(), LOUNGE_MSG)));
});
