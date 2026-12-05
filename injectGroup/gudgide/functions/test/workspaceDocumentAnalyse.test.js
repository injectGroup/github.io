const { describe, it } = require("node:test");
const assert = require("node:assert/strict");
const {
  parseReadFieldsResponse,
  parseLeaseReviewResponse,
  docAnalysisPrompts,
  analyseWorkspaceDocument,
  DOC_ANALYSIS_DISCLAIMER,
} = require("../lib/workspace");

describe("docAnalysisPrompts Path A", () => {
  it("forbids approved/verified authenticity claims in prompts", () => {
    const p = docAnalysisPrompts();
    for (const text of [p.readFields, p.leaseReview]) {
      assert.match(text, /Do NOT say verified, approved, authentic/i);
      assert.doesNotMatch(text, /\byou should (sign|apply)\b/i);
    }
    assert.equal(p.disclaimer, DOC_ANALYSIS_DISCLAIMER);
  });

  it("lease review classifies content before assuming a lease", () => {
    const p = docAnalysisPrompts();
    assert.match(p.leaseReview, /Do NOT assume it is a lease/i);
    assert.match(p.leaseReview, /tenancy_application/);
    assert.match(p.leaseReview, /isWrittenTerms/);
    assert.match(p.leaseReview, /neededDocument/);
  });
});

describe("parseReadFieldsResponse", () => {
  it("parses ISO day expiry and trims fields", () => {
    const out = parseReadFieldsResponse(
      'Here: {"holderName":" Ada Okafor ","dateOfBirth":"1990-01-02","documentNumber":"A123","expiresAt":"2028-06-15","confidence":"high"}',
    );
    assert.equal(out.ok, true);
    assert.equal(out.mode, "read_fields");
    assert.equal(out.holderName, "Ada Okafor");
    assert.equal(out.dateOfBirth, "1990-01-02");
    assert.equal(out.documentNumber, "A123");
    assert.equal(out.expiresAt, "2028-06-15T00:00:00.000Z");
    assert.equal(out.confidence, "high");
    assert.equal(out.disclaimer, DOC_ANALYSIS_DISCLAIMER);
  });

  it("returns nulls when invent-prone fields are missing", () => {
    const out = parseReadFieldsResponse("{}");
    assert.equal(out.holderName, null);
    assert.equal(out.expiresAt, null);
    assert.equal(out.confidence, "low");
  });
});

describe("parseLeaseReviewResponse", () => {
  it("keeps https citations and severity for written terms", () => {
    const out = parseLeaseReviewResponse(
      JSON.stringify({
        documentKind: "ast_or_tenancy_agreement",
        isWrittenTerms: true,
        documentLabel: "Draft AST",
        neededDocument: null,
        summary: "Cash deposit risk.",
        flags: [
          {
            title: "Cash only",
            detail: "Asks for cash before viewing.",
            severity: "high",
          },
        ],
        citations: [
          {
            title: "GOV.UK",
            url: "https://www.gov.uk/tenancy-deposit-protection",
          },
          { title: "Bad", url: "javascript:alert(1)" },
        ],
      }),
    );
    assert.equal(out.ok, true);
    assert.equal(out.mode, "lease_review");
    assert.equal(out.isWrittenTerms, true);
    assert.equal(out.documentKind, "ast_or_tenancy_agreement");
    assert.equal(out.neededDocument, null);
    assert.equal(out.flags.length, 1);
    assert.equal(out.flags[0].severity, "high");
    assert.equal(out.citations.length, 1);
    assert.match(out.citations[0].url, /^https:\/\//);
  });

  it("classifies tenancy application as not written terms and still asks for agreement", () => {
    const out = parseLeaseReviewResponse(
      JSON.stringify({
        documentKind: "tenancy_application",
        isWrittenTerms: false,
        documentLabel: "Tenancy application form",
        neededDocument:
          "Please upload the draft AST or tenancy agreement you are asked to accept.",
        summary:
          "Asks for a holding deposit and full card CVV before any offer.",
        flags: [
          {
            title: "CVV on a form",
            detail: "Requests card security code on written paperwork.",
            severity: "high",
          },
        ],
        citations: [],
      }),
    );
    assert.equal(out.isWrittenTerms, false);
    assert.equal(out.documentKind, "tenancy_application");
    assert.match(out.documentLabel, /application/i);
    assert.match(out.neededDocument || "", /AST|tenancy agreement/i);
    assert.match(out.summary, /not the written tenancy terms/i);
    assert.ok(
      out.flags.some((f) => /not the written terms/i.test(f.title)),
    );
  });

  it("forces isWrittenTerms false for application even if model sets true", () => {
    const out = parseLeaseReviewResponse(
      JSON.stringify({
        documentKind: "tenancy_application",
        isWrittenTerms: true,
        summary: "Looks fine.",
        flags: [],
        citations: [],
      }),
    );
    assert.equal(out.isWrittenTerms, false);
    assert.ok(out.neededDocument);
  });
});

function fakeDocDb(row) {
  const store = new Map([["u1/d1", { ...row }]]);
  return {
    store,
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
                    async set(patch, opts) {
                      const prev = store.get(key) || {};
                      store.set(
                        key,
                        opts?.merge ? { ...prev, ...patch } : { ...patch },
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

describe("analyseWorkspaceDocument", () => {
  it("rejects lease_review on non-housing docs", async () => {
    const db = fakeDocDb({
      checklistItemId: "passport",
      contentType: "image/png",
      storagePath: "users/u1/workspaceDocs/d1/x.png",
    });
    const result = await analyseWorkspaceDocument(
      db,
      "u1",
      { docId: "d1", mode: "lease_review" },
      {
        loadBytes: async () => Buffer.from("x"),
        generateContent: async () => "{}",
      },
    );
    assert.equal(result.ok, false);
    assert.equal(result.error, "lease_review_only_housing_lease");
  });

  it("read_fields returns parsed OCR suggestions", async () => {
    const db = fakeDocDb({
      checklistItemId: "passport",
      contentType: "image/jpeg",
      downloadUrl: "https://example.test/doc.jpg",
    });
    const result = await analyseWorkspaceDocument(
      db,
      "u1",
      { docId: "d1", mode: "read_fields" },
      {
        loadBytes: async () => Buffer.from("fake-image"),
        generateContent: async () =>
          JSON.stringify({
            holderName: "Test User",
            dateOfBirth: null,
            documentNumber: "P9",
            expiresAt: "2029-01-01",
            confidence: "medium",
          }),
      },
    );
    assert.equal(result.ok, true);
    assert.equal(result.holderName, "Test User");
    assert.equal(result.expiresAt, "2029-01-01T00:00:00.000Z");
  });

  it("lease_review persists lastCheckSummary", async () => {
    const db = fakeDocDb({
      checklistItemId: "housing_lease",
      contentType: "application/pdf",
      storagePath: "users/u1/workspaceDocs/d1/lease.pdf",
    });
    const result = await analyseWorkspaceDocument(
      db,
      "u1",
      { docId: "d1", mode: "lease_review" },
      {
        loadBytes: async () => Buffer.from("%PDF"),
        generateContent: async () =>
          JSON.stringify({
            documentKind: "ast_or_tenancy_agreement",
            isWrittenTerms: true,
            documentLabel: "Draft AST",
            neededDocument: null,
            summary: "Deposit scheme missing.",
            flags: [
              {
                title: "Deposit protection",
                detail: "No scheme named.",
                severity: "warn",
              },
            ],
            citations: [],
          }),
      },
    );
    assert.equal(result.ok, true);
    assert.equal(result.isWrittenTerms, true);
    assert.equal(result.summary, "Deposit scheme missing.");
    assert.equal(db.store.get("u1/d1").lastCheckSummary, "Deposit scheme missing.");
  });

  it("lease_review wrong-type persists labelled summary", async () => {
    const db = fakeDocDb({
      checklistItemId: "housing_lease",
      contentType: "application/pdf",
      storagePath: "users/u1/workspaceDocs/d1/app.pdf",
    });
    const result = await analyseWorkspaceDocument(
      db,
      "u1",
      { docId: "d1", mode: "lease_review" },
      {
        loadBytes: async () => Buffer.from("%PDF"),
        generateContent: async () =>
          JSON.stringify({
            documentKind: "tenancy_application",
            isWrittenTerms: false,
            documentLabel: "Tenancy application form",
            neededDocument: "Upload the draft AST / tenancy agreement.",
            summary: "Requests CVV on the form.",
            flags: [],
            citations: [],
          }),
      },
    );
    assert.equal(result.ok, true);
    assert.equal(result.isWrittenTerms, false);
    assert.match(db.store.get("u1/d1").lastCheckSummary, /not written terms/i);
  });
});
