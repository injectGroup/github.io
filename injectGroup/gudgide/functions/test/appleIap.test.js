const test = require("node:test");
const assert = require("node:assert/strict");
const {
  PLUS_PRODUCT_ID,
  pickLatestPlusEntitlement,
  verifyAppleReceipt,
} = require("../lib/appleIap");

test("pickLatestPlusEntitlement prefers newest Plus row", () => {
  const row = pickLatestPlusEntitlement({
    latest_receipt_info: [
      {
        product_id: PLUS_PRODUCT_ID,
        expires_date_ms: "1000",
        original_transaction_id: "a",
      },
      {
        product_id: PLUS_PRODUCT_ID,
        expires_date_ms: "5000",
        original_transaction_id: "b",
      },
      {
        product_id: "other",
        expires_date_ms: "9000",
        original_transaction_id: "c",
      },
    ],
  });
  assert.equal(row.original_transaction_id, "b");
});

test("pickLatestPlusEntitlement returns null without Plus", () => {
  assert.equal(
    pickLatestPlusEntitlement({
      latest_receipt_info: [{ product_id: "other", expires_date_ms: "9" }],
    }),
    null
  );
});

test("verifyAppleReceipt fails closed without receipt or secret", async () => {
  const missingReceipt = await verifyAppleReceipt({
    receiptData: "",
    sharedSecret: "secret",
  });
  assert.equal(missingReceipt.ok, false);
  assert.equal(missingReceipt.reason, "missing_receipt");

  const missingSecret = await verifyAppleReceipt({
    receiptData: "abc",
    sharedSecret: "",
  });
  assert.equal(missingSecret.ok, false);
  assert.equal(missingSecret.reason, "missing_shared_secret");
});
