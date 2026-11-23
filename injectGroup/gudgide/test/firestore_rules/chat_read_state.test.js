// Owner chatReadState watermarks for Chat-tab unread.
// Run with `npm test` under test/firestore_rules.
const { test, before, after, beforeEach } = require("node:test");
const fs = require("node:fs");
const path = require("node:path");
const {
  initializeTestEnvironment,
  assertFails,
  assertSucceeds,
} = require("@firebase/rules-unit-testing");
const { doc, setDoc, getDoc, Timestamp } = require("firebase/firestore");

let env;

before(async () => {
  env = await initializeTestEnvironment({
    projectId: "demo-gudgide-chat-read",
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

test("owner may write lastReadAt only on chatReadState", async () => {
  const ctx = env.authenticatedContext("u1", { email: "u1@example.com" });
  const ref = doc(ctx.firestore(), "users/u1/chatReadState/uk_general");
  await assertSucceeds(
    setDoc(ref, { lastReadAt: Timestamp.now() }),
  );
  await assertSucceeds(
    setDoc(ref, {
      lastReadAt: Timestamp.now(),
      lastReadMessageCount: 12,
    }),
  );
  await assertFails(
    setDoc(ref, { lastReadAt: Timestamp.now(), extra: true }),
  );
  await assertFails(
    setDoc(ref, {
      lastReadAt: Timestamp.now(),
      lastReadMessageCount: -1,
    }),
  );
});

test("peer cannot read or write another member's chatReadState", async () => {
  await env.withSecurityRulesDisabled(async (admin) => {
    await setDoc(doc(admin.firestore(), "users/u1/chatReadState/uk_general"), {
      lastReadAt: Timestamp.now(),
    });
  });
  const peer = env.authenticatedContext("u2", { email: "u2@example.com" });
  await assertFails(
    getDoc(doc(peer.firestore(), "users/u1/chatReadState/uk_general")),
  );
  await assertFails(
    setDoc(doc(peer.firestore(), "users/u1/chatReadState/uk_general"), {
      lastReadAt: Timestamp.now(),
    }),
  );
});
