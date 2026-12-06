const assert = require("assert");
const {
  isPasswordAccepted,
  resolveMethod,
} = require("../lib/emailLoginOtpSignIn");

function test(name, fn) {
  try {
    fn();
    console.log(`ok - ${name}`);
  } catch (e) {
    console.error(`fail - ${name}`);
    throw e;
  }
}

test("accepts idToken", () => {
  assert.strictEqual(isPasswordAccepted({ idToken: "t" }), true);
});

test("accepts mfaPendingCredential without error wrapper", () => {
  assert.strictEqual(
    isPasswordAccepted({ mfaPendingCredential: "pending" }),
    true
  );
});

test("accepts MFA_REQUIRED error message", () => {
  assert.strictEqual(
    isPasswordAccepted({ error: { message: "MFA_REQUIRED" } }),
    true
  );
});

test("accepts MFA details blob", () => {
  assert.strictEqual(
    isPasswordAccepted({
      error: {
        message: "INVALID_LOGIN_CREDENTIALS",
        details: [{ mfaPendingCredential: "x" }],
      },
    }),
    true
  );
});

test("rejects wrong password", () => {
  assert.strictEqual(
    isPasswordAccepted({
      error: { message: "INVALID_LOGIN_CREDENTIALS" },
    }),
    false
  );
});

test("resolveMethod prefers stored emailOtp over mfaEnrolledAt", () => {
  assert.strictEqual(
    resolveMethod({
      signInSecurityMethod: "emailOtp",
      mfaEnrolledAt: {},
      emailLoginOtpEnabled: true,
    }),
    "emailOtp"
  );
});

console.log("emailLoginOtpSignIn tests passed");
