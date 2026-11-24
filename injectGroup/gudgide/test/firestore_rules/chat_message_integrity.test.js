// Emulator tests for Functions-owned fields on chat messages: a member's app
// may not pose as the AI guide, fake reaction counts, or mark its own nametag
// verified. Run with `npm test` in this folder.
// Design: docs/design/public-profile.md
const { test, before, after, beforeEach } = require("node:test");
const fs = require("node:fs");
const path = require("node:path");
const {
  initializeTestEnvironment,
  assertFails,
  assertSucceeds,
} = require("@firebase/rules-unit-testing");
const { doc, setDoc, updateDoc } = require("firebase/firestore");

let env;

before(async () => {
  env = await initializeTestEnvironment({
    projectId: "demo-gudgide-chat-integrity",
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
  await env.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.firestore();
    await setDoc(doc(db, "users/u1"), {
      identityLevel: 100,
      emailVerified: true,
      planTier: "plus",
    });
    await setDoc(doc(db, "chatRooms/uk_launchpad"), {
      active: true,
      stageMin: 1,
      stageMax: 3,
    });
  });
});

const message = (id) =>
  doc(
    env.authenticatedContext("u1").firestore(),
    `chatRooms/uk_launchpad/messages/${id}`,
  );

// Exactly the field set CommunityChatService.sendMessage writes today, so an
// older app build keeps working.
const appMessage = (extra = {}) => ({
  authorId: "u1",
  text: "Hello room",
  clientId: "c1",
  status: "active",
  corridor: "uk",
  topic: "general",
  authorNametag: {
    displayName: "Ada Okafor",
    photoUrl: "",
    level: 3,
    tier: "member",
    trustScore: 61,
  },
  fromAi: false,
  isSystem: false,
  fromStaff: false,
  helpfulCount: 0,
  verifiedCount: 0,
  priority: false,
  ...extra,
});

test("the app's normal message payload is accepted", async () => {
  await assertSucceeds(setDoc(message("m1"), appMessage()));
});

test("a message without the optional flags is accepted", async () => {
  await assertSucceeds(
    setDoc(message("m1"), {
      authorId: "u1",
      text: "Hello room",
      clientId: "c1",
      status: "active",
    }),
  );
});

test("a member cannot post as the AI guide or the system", async () => {
  await assertFails(setDoc(message("m1"), appMessage({ fromAi: true })));
  await assertFails(setDoc(message("m2"), appMessage({ isSystem: true })));
});

test("a member cannot claim a staff/team lane flag", async () => {
  await assertFails(setDoc(message("m1"), appMessage({ fromStaff: true })));
});

test("a member cannot create a message with reaction counts", async () => {
  await assertFails(setDoc(message("m1"), appMessage({ helpfulCount: 40 })));
  await assertFails(setDoc(message("m2"), appMessage({ verifiedCount: 5 })));
});

test("a member cannot self-mark a nametag as verified", async () => {
  await assertFails(setDoc(message("m1"), appMessage({ nametagVerified: true })));
});

test("a member cannot attach AI audit fields, notes or citations", async () => {
  await assertFails(setDoc(message("m1"), appMessage({ aiNote: "AI Note: Spot on." })));
  await assertFails(
    setDoc(message("m2"), appMessage({ aiAudit: { accuracyScore: "high" } })),
  );
  await assertFails(
    setDoc(message("m3"), appMessage({ citations: [{ title: "GOV.UK", url: "https://gov.uk" }] })),
  );
  await assertFails(
    setDoc(message("m4"), appMessage({ appActions: [{ target: "profile" }] })),
  );
});

test("a member cannot edit a message after posting it", async () => {
  await setDoc(message("m1"), appMessage());
  await assertFails(updateDoc(message("m1"), { nametagVerified: true }));
  await assertFails(updateDoc(message("m1"), { fromAi: true }));
});
