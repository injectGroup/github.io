const { describe, it } = require("node:test");
const assert = require("node:assert/strict");
const { writeWorkspaceDocumentRow } = require("../lib/workspace");

function fakeDb(store) {
  return {
    collection(name) {
      assert.equal(name, "users");
      return {
        doc(uid) {
          return {
            collection(sub) {
              assert.equal(sub, "workspaceDocuments");
              return {
                doc(id) {
                  const key = `${uid}/${id}`;
                  return {
                    async get() {
                      const data = store.get(key);
                      return {
                        exists: data != null,
                        data: () => data,
                      };
                    },
                    async set(row, opts) {
                      const prev = store.get(key) || {};
                      store.set(
                        key,
                        opts?.merge ? { ...prev, ...row } : { ...row },
                      );
                    },
                  };
                },
              };
            },
          };
        },
      };
    },
  };
}

describe("writeWorkspaceDocumentRow expiresAt", () => {
  it("persists a valid expiresAt ISO string", async () => {
    const store = new Map();
    const db = fakeDb(store);
    const row = await writeWorkspaceDocumentRow(db, "u1", {
      docId: "d1",
      checklistItemId: "passport",
      title: "Passport",
      sectionTags: ["travel"],
      expiresAt: "2027-03-01T00:00:00.000Z",
    });
    assert.equal(row.expiresAt, "2027-03-01T00:00:00.000Z");
    assert.equal(store.get("u1/d1").expiresAt, "2027-03-01T00:00:00.000Z");
  });

  it("omits expiresAt when missing or invalid", async () => {
    const store = new Map();
    const db = fakeDb(store);
    const row = await writeWorkspaceDocumentRow(db, "u1", {
      docId: "d2",
      checklistItemId: "uk_id",
      title: "UK ID",
      expiresAt: "not-a-date",
    });
    assert.equal(row.expiresAt, undefined);
    assert.equal(store.get("u1/d2").expiresAt, undefined);
  });

  it("persists Add-other purpose metadata", async () => {
    const store = new Map();
    const db = fakeDb(store);
    const row = await writeWorkspaceDocumentRow(db, "u1", {
      docId: "d3",
      checklistItemId: "custom_1",
      title: "Inventory clip",
      sectionTags: ["travel"],
      contentType: "video/mp4",
      memberPurpose: "housing_inventory",
      memberPurposeNote: "Living room condition",
    });
    assert.equal(row.memberPurpose, "housing_inventory");
    assert.equal(row.memberPurposeNote, "Living room condition");
    assert.equal(store.get("u1/d3").memberPurpose, "housing_inventory");
  });
});
