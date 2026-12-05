const { describe, it } = require("node:test");
const assert = require("node:assert/strict");
const {
  listWorkspaceSummary,
  proposeOrApplyWorkspaceAction,
} = require("../lib/workspace");

function mockDb({ docs = [], notes = [], goals = [], events = [] } = {}) {
  const store = new Map();
  for (const d of docs) {
    store.set(`u1/workspaceDocuments/${d.id}`, { ...d });
  }
  return {
    store,
    collection(name) {
      assert.equal(name, "users");
      return {
        doc(uid) {
          assert.equal(uid, "u1");
          return {
            collection(sub) {
              if (sub === "workspaceCalendar") {
                return {
                  doc() {
                    return {
                      async get() {
                        return {
                          exists: events.length > 0,
                          data: () => ({ events }),
                        };
                      },
                    };
                  },
                };
              }
              if (sub === "workspaceNotes") {
                return {
                  orderBy() {
                    return this;
                  },
                  limit() {
                    return this;
                  },
                  async get() {
                    return {
                      docs: notes.map((n) => ({
                        id: n.id,
                        data: () => n,
                      })),
                    };
                  },
                };
              }
              if (sub === "workspaceMeta") {
                return {
                  doc() {
                    return {
                      async get() {
                        return { exists: true, data: () => ({}) };
                      },
                    };
                  },
                };
              }
              if (sub === "workspaceGoals") {
                return {
                  limit() {
                    return this;
                  },
                  async get() {
                    return {
                      docs: goals.map((g) => ({
                        id: g.id,
                        data: () => g,
                      })),
                    };
                  },
                };
              }
              if (sub === "workspaceDocuments") {
                return {
                  limit() {
                    return this;
                  },
                  async get() {
                    return {
                      docs: docs.map((d) => ({
                        id: d.id,
                        data: () => d,
                      })),
                    };
                  },
                  doc(id) {
                    return {
                      async get() {
                        const row = store.get(`u1/workspaceDocuments/${id}`);
                        return {
                          exists: Boolean(row),
                          data: () => row || null,
                        };
                      },
                      async set(patch, opts) {
                        const prev =
                          store.get(`u1/workspaceDocuments/${id}`) || {};
                        store.set(`u1/workspaceDocuments/${id}`, {
                          ...prev,
                          ...patch,
                        });
                        return opts;
                      },
                    };
                  },
                };
              }
              if (sub === "workspacePending") {
                return {
                  doc() {
                    return {
                      async set() {
                        return undefined;
                      },
                    };
                  },
                };
              }
              throw new Error(`unexpected sub ${sub}`);
            },
          };
        },
      };
    },
  };
}

describe("listWorkspaceSummary documents", () => {
  it("includes vault rows for sort / lease readiness", async () => {
    const db = mockDb({
      docs: [
        {
          id: "d1",
          title: "Housing lease / tenancy",
          checklistItemId: "housing_lease",
          sectionTags: ["shared"],
          status: "uploaded",
          contentType: "application/pdf",
          downloadUrl: "https://example.com/lease.pdf",
          lastCheckSummary: "Deposit scheme missing.",
        },
        {
          id: "d2",
          title: "Meter clip",
          checklistItemId: "custom_meter",
          sectionTags: ["travel"],
          status: "uploaded",
          contentType: "video/mp4",
          downloadUrl: "https://example.com/meter.mp4",
          memberPurpose: "housing_inventory",
          memberPurposeNote: "Gas meter at move-in",
        },
      ],
    });
    const out = await listWorkspaceSummary(db, "u1");
    assert.equal(out.ok, true);
    assert.equal(out.documentCount, 2);
    assert.equal(out.documents[0].checklistItemId, "housing_lease");
    assert.equal(out.documents[0].hasFile, true);
    assert.equal(out.documents[0].contentType, "application/pdf");
    assert.match(out.documents[0].lastCheckSummary, /Deposit/);
    const video = out.documents.find((d) => d.id === "d2");
    assert.equal(video.memberPurpose, "housing_inventory");
    assert.match(video.memberPurposeNote, /Gas meter/);
    assert.equal(video.contentType, "video/mp4");
  });
});

describe("propose update_document", () => {
  it("retags sectionTags when user asked", async () => {
    const db = mockDb({
      docs: [
        {
          id: "d1",
          title: "CV",
          checklistItemId: "cv",
          sectionTags: ["shared"],
          status: "uploaded",
        },
      ],
    });
    const out = await proposeOrApplyWorkspaceAction(db, "u1", {
      op: "update_document",
      docId: "d1",
      sectionTags: ["work"],
      summary: "Move CV under Work",
      userExplicitlyRequested: true,
    });
    assert.equal(out.ok, true);
    assert.equal(out.applied, true);
    assert.deepEqual(db.store.get("u1/workspaceDocuments/d1").sectionTags, [
      "work",
    ]);
  });
});
