/**
 * Apple IAP receipt verification for gudgide Plus.
 * Why: planTier is Functions-owned — never trust the client alone.
 */

const PLUS_PRODUCT_ID = "com.gudgide.gudgide.plus.monthly";

const PROD_VERIFY = "https://buy.itunes.apple.com/verifyReceipt";
const SANDBOX_VERIFY = "https://sandbox.itunes.apple.com/verifyReceipt";

/**
 * @param {string} receiptData base64 app receipt
 * @param {string} sharedSecret App-Specific Shared Secret from ASC
 * @param {string} url
 */
async function postVerifyReceipt(receiptData, sharedSecret, url) {
  const res = await fetch(url, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({
      "receipt-data": receiptData,
      password: sharedSecret,
      "exclude-old-transactions": true,
    }),
  });
  if (!res.ok) {
    const text = await res.text();
    throw new Error(`apple_verify_http_${res.status}:${text.slice(0, 200)}`);
  }
  return res.json();
}

/**
 * Verifies with production first, then sandbox (status 21007).
 * @param {{ receiptData: string, sharedSecret: string }} opts
 */
async function verifyAppleReceipt({ receiptData, sharedSecret }) {
  const data = String(receiptData || "").trim();
  const secret = String(sharedSecret || "").trim();
  if (!data) {
    return { ok: false, reason: "missing_receipt" };
  }
  if (!secret) {
    return { ok: false, reason: "missing_shared_secret" };
  }

  let body = await postVerifyReceipt(data, secret, PROD_VERIFY);
  // Why: sandbox receipts return 21007 from production; Apple requires retry.
  if (body && Number(body.status) === 21007) {
    body = await postVerifyReceipt(data, secret, SANDBOX_VERIFY);
  }
  const status = Number(body?.status);
  if (status !== 0) {
    return { ok: false, reason: `apple_status_${status}`, body };
  }

  const latest = pickLatestPlusEntitlement(body);
  if (!latest) {
    return { ok: false, reason: "plus_not_in_receipt", body };
  }
  const expiresMs = Number(latest.expires_date_ms || 0);
  const now = Date.now();
  const originalTransactionId = String(
    latest.original_transaction_id || latest.transaction_id || ""
  );
  if (expiresMs && expiresMs < now) {
    return {
      ok: false,
      reason: "subscription_expired",
      expiresAtMs: expiresMs,
      originalTransactionId,
      body,
    };
  }
  return {
    ok: true,
    productId: String(latest.product_id || PLUS_PRODUCT_ID),
    expiresAtMs: expiresMs || null,
    originalTransactionId,
    environment: body.environment || null,
  };
}

/**
 * Prefer the newest Plus line from latest_receipt_info / pending_renewal.
 * @param {object} body
 */
function pickLatestPlusEntitlement(body) {
  const rows = [];
  const latest = body?.latest_receipt_info;
  if (Array.isArray(latest)) rows.push(...latest);
  const inApp = body?.receipt?.in_app;
  if (Array.isArray(inApp)) rows.push(...inApp);
  const plusRows = rows.filter(
    (r) => String(r.product_id || "") === PLUS_PRODUCT_ID
  );
  if (!plusRows.length) return null;
  plusRows.sort(
    (a, b) => Number(b.expires_date_ms || 0) - Number(a.expires_date_ms || 0)
  );
  return plusRows[0];
}

module.exports = {
  PLUS_PRODUCT_ID,
  verifyAppleReceipt,
  pickLatestPlusEntitlement,
};
