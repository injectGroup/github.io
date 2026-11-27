/**
 * Pathway-relevant citations — Student must not get worker sponsor dumps.
 */
const { describe, it } = require("node:test");
const assert = require("node:assert/strict");
const {
  inferTags,
  sourcePathwayLane,
  isSourceRelevantToPathway,
  filterSourcesByPathway,
  pathwayFallbackCitations,
  harvestReplyCitations,
  extractUrlsFromText,
  seedChunkReferencedInText,
  FALLBACK_SOURCES,
} = require("../lib/corpus");

const ALLOW = ["gov.uk", "nhs.uk", "moneyhelper.org.uk"];

const workerSponsor = {
  title: "Register of licensed sponsors (workers)",
  url: "https://www.gov.uk/government/publications/register-of-licensed-sponsors-workers",
  tags: ["sponsor", "visa", "worker"],
};

const studentSponsor = {
  title: "Register of student sponsors",
  url: "https://www.gov.uk/government/publications/register-of-licensed-sponsors-students",
  tags: ["sponsor", "visa", "student"],
};

const skilledWorker = {
  title: "Skilled Worker visa",
  url: "https://www.gov.uk/skilled-worker-visa",
  tags: ["visa", "worker"],
};

const studentVisa = {
  title: "Student visa",
  url: "https://www.gov.uk/student-visa",
  tags: ["visa", "student"],
};

const visasBrowse = {
  title: "UK visas and immigration",
  url: "https://www.gov.uk/browse/visas-immigration",
  tags: ["visa"],
};

describe("pathway citation lanes", () => {
  it("classifies student vs worker sources", () => {
    assert.equal(sourcePathwayLane(studentSponsor), "students");
    assert.equal(sourcePathwayLane(workerSponsor), "workers");
    assert.equal(sourcePathwayLane(skilledWorker), "workers");
    assert.equal(sourcePathwayLane(studentVisa), "students");
    assert.equal(sourcePathwayLane(visasBrowse), "shared");
  });

  it("keeps student sources for students pathway", () => {
    assert.equal(
      isSourceRelevantToPathway(studentVisa, "students", "How do I apply?"),
      true
    );
    assert.equal(
      isSourceRelevantToPathway(studentSponsor, "students", "CAS sponsor"),
      true
    );
    assert.equal(
      isSourceRelevantToPathway(workerSponsor, "students", "How do I apply?"),
      false
    );
    assert.equal(
      isSourceRelevantToPathway(skilledWorker, "students", "How do I apply?"),
      false
    );
  });

  it("allows worker links on student pathway only when query names that route", () => {
    assert.equal(
      isSourceRelevantToPathway(
        skilledWorker,
        "students",
        "Tell me about the Skilled Worker visa"
      ),
      true
    );
  });

  it("filters a mixed pack down to pathway-relevant only", () => {
    const mixed = [
      visasBrowse,
      workerSponsor,
      studentSponsor,
      skilledWorker,
      studentVisa,
    ];
    const studentOnly = filterSourcesByPathway(
      mixed,
      "students",
      "What documents for my student visa?"
    );
    const urls = studentOnly.map((c) => c.url);
    assert.ok(urls.includes(studentVisa.url));
    assert.ok(urls.includes(visasBrowse.url));
    assert.ok(!urls.includes(workerSponsor.url));
    assert.ok(!urls.includes(skilledWorker.url));
  });

  it("pathwayFallbackCitations for students excludes worker sponsor", () => {
    const cites = pathwayFallbackCitations(
      "students",
      "What are the student visa fees?",
      { limit: 4 }
    );
    assert.ok(cites.length >= 1, "expected at least one student-scoped cite");
    for (const c of cites) {
      assert.notEqual(
        sourcePathwayLane(c),
        "workers",
        `unexpected worker cite: ${c.url}`
      );
    }
  });

  it("pathwayFallbackCitations for workers excludes student sponsor", () => {
    const cites = pathwayFallbackCitations(
      "workers",
      "Skilled Worker salary threshold",
      { limit: 4 }
    );
    assert.ok(cites.length >= 1);
    for (const c of cites) {
      assert.notEqual(
        sourcePathwayLane(c),
        "students",
        `unexpected student cite: ${c.url}`
      );
    }
  });

  it("pathwayFallbackCitations stays empty for soft chat with no official need", () => {
    const cites = pathwayFallbackCitations(
      "students",
      "thanks that helped",
      { limit: 2 }
    );
    assert.deepEqual(cites, []);
  });

  it("inferTags no longer defaults to visa+sponsor for empty queries", () => {
    assert.deepEqual(inferTags("hello there"), []);
    const studentTags = inferTags("CAS for my course", "students");
    assert.ok(studentTags.includes("sponsor") || studentTags.includes("visa"));
    assert.ok(studentTags.includes("student"));
  });

  it("FALLBACK_SOURCES marks student and worker packs separately", () => {
    const studentPack = FALLBACK_SOURCES.filter((s) =>
      (s.pathways || []).includes("students")
    );
    const workerPack = FALLBACK_SOURCES.filter((s) =>
      (s.pathways || []).includes("workers")
    );
    assert.ok(studentPack.length >= 1);
    assert.ok(workerPack.length >= 1);
    assert.ok(
      !studentPack.some((s) => sourcePathwayLane(s) === "workers")
    );
  });
});

describe("harvestReplyCitations", () => {
  it("extracts bare and markdown URLs from reply text", () => {
    const urls = extractUrlsFromText(
      "See [Student visa](https://www.gov.uk/student-visa) and also https://www.nhs.uk/nhs-services/gps/how-to-register-with-a-gp-surgery/."
    );
    assert.equal(urls.length, 2);
    assert.equal(urls[0].url, "https://www.gov.uk/student-visa");
    assert.equal(urls[0].title, "Student visa");
    assert.ok(urls[1].url.includes("nhs.uk"));
  });

  it("promotes reply-text URLs into citations even when model citations were empty", () => {
    const cites = harvestReplyCitations({
      text: "Here is the official page: https://www.gov.uk/student-visa — start there.",
      existing: [],
      seedChunks: [],
      pathway: "students",
      query: "how do I apply",
      allowlist: ALLOW,
    });
    assert.equal(cites.length, 1);
    assert.equal(cites[0].url, "https://www.gov.uk/student-visa");
  });

  it("adds seedChunks clearly referenced by title or slug in the reply", () => {
    const cites = harvestReplyCitations({
      text: "Check the Student visa guidance on GOV.UK for funds and CAS rules.",
      existing: [],
      seedChunks: [studentVisa, workerSponsor, skilledWorker],
      pathway: "students",
      query: "student visa funds",
      allowlist: ALLOW,
    });
    const urls = cites.map((c) => c.url);
    assert.ok(urls.includes(studentVisa.url));
    assert.ok(!urls.includes(workerSponsor.url));
    assert.ok(!urls.includes(skilledWorker.url));
  });

  it("detects seedChunkReferencedInText via path slug words", () => {
    assert.equal(
      seedChunkReferencedInText(
        studentVisa,
        "Read the student visa page carefully."
      ),
      true
    );
    assert.equal(
      seedChunkReferencedInText(
        workerSponsor,
        "Read the student visa page carefully."
      ),
      false
    );
  });

  it("keeps soft replies citation-empty", () => {
    const cites = harvestReplyCitations({
      text: "Glad that helped — ask anytime.",
      existing: [],
      seedChunks: [studentVisa, workerSponsor, visasBrowse],
      pathway: "students",
      query: "thanks",
      allowlist: ALLOW,
    });
    assert.deepEqual(cites, []);
  });

  it("keeps a worker URL that the reply itself already linked", () => {
    const cites = harvestReplyCitations({
      text: `If you later switch routes, compare ${skilledWorker.url}`,
      existing: [],
      seedChunks: [],
      pathway: "students",
      query: "student path",
      allowlist: ALLOW,
    });
    assert.equal(cites.length, 1);
    assert.equal(cites[0].url, skilledWorker.url);
  });

  it("drops non-allowlisted hosts from harvested text", () => {
    const cites = harvestReplyCitations({
      text: "See https://evil.example/phish",
      existing: [],
      seedChunks: [],
      pathway: "students",
      allowlist: ALLOW,
    });
    assert.deepEqual(cites, []);
  });
});
