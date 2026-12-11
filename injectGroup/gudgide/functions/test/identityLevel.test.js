const { describe, it } = require("node:test");
const assert = require("node:assert/strict");
const {
  computeIdentityLevel,
  ACCOUNT_READY,
  COMMUNITY_READY,
} = require("../lib/identityLevel");

describe("computeIdentityLevel", () => {
  it("scores name → email+uid → verified", () => {
    assert.equal(computeIdentityLevel({}), 0);
    assert.equal(computeIdentityLevel({ fullLegalName: "Ada" }), 20);
    assert.equal(
      computeIdentityLevel(
        { fullLegalName: "Ada", email: "ada@example.com" },
        { uid: "u1" },
      ),
      40,
    );
    assert.equal(
      computeIdentityLevel(
        {
          fullLegalName: "Ada",
          email: "ada@example.com",
          emailVerified: true,
        },
        { uid: "u1" },
      ),
      60,
    );
  });

  it("reaches account-ready (80) with corridor contact or legacy contact", () => {
    const base = {
      fullLegalName: "Ada",
      email: "ada@example.com",
      emailVerified: true,
      corridor: "nigeria",
    };
    assert.equal(
      computeIdentityLevel(
        {
          ...base,
          phoneNg: "+2348012345678",
          ngFullAddress: "1 Marina, Lagos",
        },
        { uid: "u1" },
      ),
      ACCOUNT_READY,
    );
    assert.equal(
      computeIdentityLevel(
        {
          ...base,
          phone: "+2348012345678",
          fullAddress: "1 Marina, Lagos",
        },
        { uid: "u1" },
      ),
      ACCOUNT_READY,
    );
  });

  it("reaches 100 for NG with NIN+photo and resolved contact", () => {
    assert.equal(
      computeIdentityLevel(
        {
          fullLegalName: "Ada",
          email: "ada@example.com",
          emailVerified: true,
          corridor: "nigeria",
          phoneNg: "+2348012345678",
          ngFullAddress: "1 Marina, Lagos",
          nin: "12345678901",
          ninImageUrl: "https://example.com/nin.jpg",
        },
        { uid: "u1" },
      ),
      COMMUNITY_READY,
    );
  });

  it("accepts NG passport instead of NIN", () => {
    assert.equal(
      computeIdentityLevel(
        {
          fullLegalName: "Ada",
          email: "ada@example.com",
          emailVerified: true,
          corridor: "nigeria",
          phoneNg: "+2348012345678",
          ngFullAddress: "1 Marina, Lagos",
          passportNumber: "A12345678",
          passportImageUrl: "https://example.com/pp.jpg",
        },
        { uid: "u1" },
      ),
      COMMUNITY_READY,
    );
  });

  it("reaches 100 for UK ID + contact", () => {
    assert.equal(
      computeIdentityLevel(
        {
          fullLegalName: "Ada",
          email: "ada@example.com",
          emailVerified: true,
          corridor: "uk",
          phoneUk: "+447700900123",
          ukFullAddress: "10 Downing Street, London",
          ukIdType: "passport",
          ukIdNumber: "123456789",
          ukIdImageUrl: "https://example.com/uk.jpg",
        },
        { uid: "u1" },
      ),
      COMMUNITY_READY,
    );
  });

  it("stops at 90 when secondary residence docs are required but missing", () => {
    assert.equal(
      computeIdentityLevel(
        {
          fullLegalName: "Ada",
          email: "ada@example.com",
          emailVerified: true,
          corridor: "nigeria",
          phoneNg: "+2348012345678",
          ngFullAddress: "1 Marina, Lagos",
          nin: "12345678901",
          ninImageUrl: "https://example.com/nin.jpg",
          secondaryResidenceRequired: true,
        },
        { uid: "u1" },
      ),
      90,
    );
  });

  it("does not trust a forged stored identityLevel field", () => {
    assert.equal(
      computeIdentityLevel(
        {
          identityLevel: 100,
          fullLegalName: "Ada",
          email: "ada@example.com",
          emailVerified: true,
          corridor: "nigeria",
        },
        { uid: "u1" },
      ),
      60,
    );
  });
});
