const { describe, it } = require("node:test");
const assert = require("node:assert/strict");
const {
  TB_BRING_ITEM,
  tbCertificateRequired,
  vacBringPackItems,
  memberConfirmedPackReady,
  mergeBringPackChecklist,
  repairVacBringPackReply,
} = require("../lib/vacBringPack");

describe("vacBringPack", () => {
  it("includes TB by default on the NG VAC task unless waived", () => {
    assert.equal(tbCertificateRequired({}), true);
    assert.equal(
      tbCertificateRequired({
        userMessage: "TB test is not required for my route",
      }),
      false
    );
    assert.equal(
      tbCertificateRequired({
        milestones: {
          tb_test: { status: "done", targetWindow: "", note: "" },
        },
      }),
      true
    );
  });

  it("builds pack labels with optional TB", () => {
    const withTb = vacBringPackItems({ includeTb: true });
    assert.ok(withTb.includes(TB_BRING_ITEM));
    assert.equal(withTb.length, 4);
    const without = vacBringPackItems({ includeTb: false });
    assert.equal(without.includes(TB_BRING_ITEM), false);
    assert.equal(without.length, 3);
  });

  it("detects pack-ready confirms", () => {
    assert.equal(memberConfirmedPackReady("the pack is ready"), true);
    assert.equal(memberConfirmedPackReady("all documents are ready"), true);
    assert.equal(memberConfirmedPackReady("the 5th of December"), false);
  });

  it("merges required pack ahead of model extras", () => {
    const merged = mergeBringPackChecklist(
      ["Extra tip", "Original passport"],
      vacBringPackItems({ includeTb: true })
    );
    assert.equal(merged[0], "Original passport");
    assert.ok(merged.includes(TB_BRING_ITEM));
    assert.ok(merged.includes("Extra tip"));
  });

  it("repairs date-lock reply: checklist + TB + no stageComplete", () => {
    const out = repairVacBringPackReply({
      journeyTaskId: "s3-ng-visa-appointment",
      userMessage: "the 5th of December",
      priorAnswers: "Booked TB test at IOM",
      relocationMilestones: {
        tb_test: { status: "done", targetWindow: "1 Dec", note: "" },
      },
      stageComplete: true,
      checklist: [],
      text:
        "Brilliant, locking in your biometrics appointment for 5 December. Remember to bring your original Nigerian passport, your printed appointment confirmation letter, and your UKVI document checklist to the centre. This briefing is complete, and you are ready for the next step.",
    });
    assert.equal(out.repaired, true);
    assert.equal(out.stageComplete, false);
    assert.equal(out.includeTb, true);
    assert.ok(out.checklist.includes(TB_BRING_ITEM));
    assert.match(out.text, /TB/i);
    assert.doesNotMatch(out.text, /This briefing is complete/i);
    assert.match(out.text, /Tick each document/i);
  });

  it("allows stageComplete after pack-ready confirm", () => {
    const out = repairVacBringPackReply({
      journeyTaskId: "s3-ng-visa-appointment",
      userMessage: "pack is ready — all docs ticked",
      stageComplete: true,
      checklist: vacBringPackItems({ includeTb: true }),
      text: "Brilliant — pack confirmed. This briefing is complete.",
      relocationMilestones: {
        vac_biometrics: { status: "booked", targetWindow: "5 Dec", note: "" },
        tb_test: { status: "done", targetWindow: "", note: "" },
      },
      extract: {
        relocationMilestones: {
          vac_biometrics: { status: "booked", targetWindow: "5 Dec" },
        },
      },
    });
    assert.equal(out.stageComplete, true);
    assert.ok(out.checklist.includes(TB_BRING_ITEM));
  });

  it("omits TB when waived and leaves other tasks alone", () => {
    const waived = repairVacBringPackReply({
      journeyTaskId: "s3-ng-visa-appointment",
      userMessage: "15 December 10am",
      priorAnswers: "TB test is not required",
      stageComplete: false,
      text: "Locked 15 December. Bring passport and appointment letter.",
      checklist: [],
    });
    assert.equal(waived.includeTb, false);
    assert.equal(waived.checklist.includes(TB_BRING_ITEM), false);

    const other = repairVacBringPackReply({
      journeyTaskId: "s3-landing-cash",
      userMessage: "ok",
      stageComplete: true,
      text: "Cash plan ready.",
      checklist: ["Carry contactless"],
    });
    assert.equal(other.repaired, false);
    assert.deepEqual(other.checklist, ["Carry contactless"]);
  });
});
