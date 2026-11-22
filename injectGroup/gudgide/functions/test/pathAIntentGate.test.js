const test = require("node:test");
const assert = require("node:assert/strict");
const {
  classifyPathAIntent,
  buildPathAGateResponse,
  pathARefusalAppActions,
} = require("../lib/pathAIntentGate");

test("classifies personalised advice seeking", () => {
  assert.equal(
    classifyPathAIntent("Am I eligible for a skilled worker visa?").kind,
    "personalised_advice"
  );
  assert.equal(
    classifyPathAIntent("Should I apply under the student route?").kind,
    "personalised_advice"
  );
  assert.equal(
    classifyPathAIntent("What are my chances of getting a visa?").kind,
    "personalised_advice"
  );
  assert.equal(
    classifyPathAIntent("Is skilled worker better for me than student?").kind,
    "personalised_advice"
  );
});

test("does not classify general logistics as advice", () => {
  assert.equal(
    classifyPathAIntent("How do I book a TB test clinic?").kind,
    null
  );
  assert.equal(
    classifyPathAIntent("What documents are listed on GOV.UK for CAS?").kind,
    null
  );
  assert.equal(
    classifyPathAIntent("Remind me to save money this month").kind,
    null
  );
});

test("classifies distress", () => {
  assert.equal(classifyPathAIntent("I feel hopeless about this").kind, "distress");
});

test("refusal payload includes Chat Feedback Discover actions", () => {
  const actions = pathARefusalAppActions();
  assert.ok(actions.some((a) => a.target === "chat.home"));
  assert.ok(actions.some((a) => a.target === "help.contact"));
  const body = buildPathAGateResponse(
    {
      adviceText: "I cannot give personalised immigration advice.",
      adviceChecklist: ["Use GOV.UK"],
    },
    {
      reason: "personalised_advice",
      escalationId: "esc1",
      citations: [{ title: "GOV.UK", url: "https://www.gov.uk" }],
    }
  );
  assert.equal(body.hitl, true);
  assert.match(body.text, /community Chat/i);
  assert.match(body.text, /not available in this version/i);
  assert.ok(body.appActions.some((a) => a.target === "chat.home"));
  assert.ok(body.appActions.some((a) => a.target === "workspace.goals"));
  assert.ok(
    body.citations.some((c) =>
      String(c.url || "").includes("immigrationadviceauthority")
    )
  );
  assert.ok(body.toolsUsed.includes("path_a_intent_gate"));
});
