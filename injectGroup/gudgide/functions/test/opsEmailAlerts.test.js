const test = require("node:test");
const assert = require("node:assert/strict");
const {
  CATEGORIES,
  FALLBACK_REPORTING_EMAIL,
  resolveOpsEmailCategory,
  staffCategoryEnabled,
  resolveOpsEmailRecipients,
  shouldSendOpsEmail,
} = require("../lib/opsEmailAlerts");

/**
 * Minimal Firestore stub for recipient resolution.
 * @param {{
 *   supers?: Array<{ email?: string, roles?: string[], opsEmailAlerts?: object }>,
 *   staff?: Array<{ email?: string, roles?: string[], opsEmailAlerts?: object }>,
 *   bootstrapEmail?: string | null,
 * }} seed
 */
function fakeDb(seed) {
  const supers = seed.supers || [];
  const staff = seed.staff || [];
  const bootstrapEmail = seed.bootstrapEmail;

  return {
    collection(name) {
      if (name === "config") {
        return {
          doc(id) {
            assert.equal(id, "adminBootstrap");
            return {
              get: async () => ({
                exists: bootstrapEmail != null,
                data: () =>
                  bootstrapEmail == null
                    ? undefined
                    : { superAdminEmail: bootstrapEmail },
              }),
            };
          },
        };
      }
      assert.equal(name, "users");
      return {
        where(field, op, value) {
          assert.equal(field, "roles");
          assert.equal(op, "array-contains");
          const rows = value === "superAdmin" ? supers : staff;
          return {
            get: async () => ({
              docs: rows.map((data, i) => ({
                id: `u${i}`,
                data: () => ({ ...data }),
              })),
            }),
          };
        },
      };
    },
  };
}

test("category catalog covers the Staff profile switches", () => {
  assert.deepEqual(
    [...CATEGORIES].sort(),
    [
      "deletion",
      "escalation",
      "feedback",
      "knowledge",
      "moderation",
      "payment",
      "reports",
      "signup",
    ].sort()
  );
});

test("resolveOpsEmailCategory maps kinds and corpus reasons", () => {
  assert.equal(resolveOpsEmailCategory({ kind: "escalation" }), "escalation");
  assert.equal(
    resolveOpsEmailCategory({
      kind: "escalation",
      reason: "corpus_change_tier1",
    }),
    "knowledge"
  );
  assert.equal(resolveOpsEmailCategory({ kind: "moderation" }), "moderation");
  assert.equal(resolveOpsEmailCategory({ kind: "ai_reply_report" }), "reports");
  assert.equal(resolveOpsEmailCategory({ kind: "member_report" }), "reports");
  assert.equal(resolveOpsEmailCategory({ kind: "feedback" }), "feedback");
  assert.equal(resolveOpsEmailCategory({ kind: "email_operators" }), "feedback");
  assert.equal(resolveOpsEmailCategory("payment"), "payment");
  assert.equal(resolveOpsEmailCategory("signup"), "signup");
  assert.equal(resolveOpsEmailCategory("otp_sent"), "signup");
  assert.equal(resolveOpsEmailCategory("subscription"), "payment");
  assert.equal(resolveOpsEmailCategory("moderation_flag"), "moderation");
  assert.equal(resolveOpsEmailCategory("knowledge_review"), "knowledge");
  assert.equal(resolveOpsEmailCategory("account_rights"), "deletion");
  assert.equal(resolveOpsEmailCategory("deletion"), "deletion");
});

test("staffCategoryEnabled requires explicit true", () => {
  assert.equal(staffCategoryEnabled(null, "signup"), false);
  assert.equal(staffCategoryEnabled({}, "signup"), false);
  assert.equal(
    staffCategoryEnabled({ opsEmailAlerts: { signup: false } }, "signup"),
    false
  );
  assert.equal(
    staffCategoryEnabled({ opsEmailAlerts: { signup: true } }, "signup"),
    true
  );
});

test("super admin receives signup only when category enabled", async () => {
  const recipients = await resolveOpsEmailRecipients(
    fakeDb({
      supers: [
        {
          email: "boss@gudgide.com",
          roles: ["superAdmin"],
          opsEmailAlerts: { signup: true },
        },
      ],
      staff: [
        {
          email: "ops@gudgide.com",
          roles: ["staff"],
          opsEmailAlerts: { signup: false },
        },
      ],
    }),
    "signup"
  );
  assert.deepEqual(recipients, ["boss@gudgide.com"]);
});

test("super admin with category off is skipped", async () => {
  const recipients = await resolveOpsEmailRecipients(
    fakeDb({
      supers: [
        {
          email: "boss@gudgide.com",
          roles: ["superAdmin"],
          opsEmailAlerts: { signup: false },
        },
      ],
      staff: [],
      bootstrapEmail: null,
    }),
    "signup"
  );
  assert.deepEqual(recipients, [FALLBACK_REPORTING_EMAIL]);
});

test("opted-in staff are copied alongside opted-in super admin", async () => {
  const recipients = await resolveOpsEmailRecipients(
    fakeDb({
      supers: [
        {
          email: "boss@gudgide.com",
          roles: ["superAdmin"],
          opsEmailAlerts: { payment: true },
        },
      ],
      staff: [
        {
          email: "ops@gudgide.com",
          roles: ["staff"],
          opsEmailAlerts: { payment: true },
        },
        {
          email: "quiet@gudgide.com",
          roles: ["staff"],
          opsEmailAlerts: { payment: false },
        },
      ],
    }),
    "payment"
  );
  assert.deepEqual(recipients.sort(), ["boss@gudgide.com", "ops@gudgide.com"]);
});

test("falls back to team@ when nobody opted in", async () => {
  const recipients = await resolveOpsEmailRecipients(
    fakeDb({ supers: [], staff: [], bootstrapEmail: null }),
    "signup"
  );
  assert.deepEqual(recipients, [FALLBACK_REPORTING_EMAIL]);
});

test("bootstrap superAdminEmail used when nobody opted in", async () => {
  const recipients = await resolveOpsEmailRecipients(
    fakeDb({
      supers: [],
      staff: [],
      bootstrapEmail: "founder@gudgide.com",
    }),
    "signup"
  );
  assert.deepEqual(recipients, ["founder@gudgide.com"]);
});

test("shouldSendOpsEmail is true when recipients resolve", async () => {
  assert.equal(
    await shouldSendOpsEmail(
      fakeDb({
        supers: [
          {
            email: "boss@gudgide.com",
            roles: ["superAdmin"],
            opsEmailAlerts: { escalation: true },
          },
        ],
      }),
      "escalation"
    ),
    true
  );
});
