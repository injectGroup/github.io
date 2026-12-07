# App Store Plus IAP setup

Product id (must match code): `com.gudgide.gudgide.plus.monthly`

Client + `confirmApplePurchase` are already in the app. Shared secret is live on
Firebase. ASC subscription product was created **2026-12-06** (was missing —
that caused device `iap_products_not_found` / StoreKit failures):

| ASC object | Id / value |
| --- | --- |
| Subscription group | **gudgide Plus** (`22669183`) |
| Subscription | **gudgide Plus Monthly** (`6843663840`) |
| Product id | `com.gudgide.gudgide.plus.monthly` |
| Price | USD 9.99 base (GBR £7.99 + worldwide equalizations) |
| State | **Ready to Submit** (subscriptionVersion **READY_FOR_REVIEW** with app version) |

### First subscription + device / TestFlight

Apple requires the **first** subscription to be submitted **with an app version**
(`FIRST_SUBSCRIPTION_MUST_BE_SUBMITTED_ON_VERSION`). As of 2026-12-07:

- App version **2026 gudgide** (build **83**) and Plus subscriptionVersion are on
  the same ASC review submission → both **READY_FOR_REVIEW** (not submitted yet).
- Cancelled the prior **UNRESOLVED_ISSUES** submission that had locked the version.
- Do **not** Submit for Review until rejection notes are addressed — but attach is done.

### Why the App Store sheet never appears (physical TestFlight)

The system purchase UI only opens after StoreKit returns the Plus product and
`buyNonConsumable` runs. If the product query fails, Plan shows **Retry** and
never pretends to open Apple’s sheet — that is the “Upgrade does nothing /
no App Store window” bug on device.

| Symptom | Cause | Fix |
| --- | --- | --- |
| TestFlight / device: “App Store did not respond”, Upgrade = **Retry**, no Apple sheet | **Paid Apps / Bank / Tax not Active** (most common) | ASC → [Agreements, Tax, and Banking](https://appstoreconnect.apple.com/agreements) → all **Active** → wait up to ~1h → force-quit → retry |
| Same, agreements already Active | Product metadata lag or unfinished txn | Force-quit → reopen → Restore purchases → Upgrade; confirm product `com.gudgide.gudgide.plus.monthly` is Ready to Submit with price |
| Cooling-off → Continue, spinner, **no** Apple sheet | Unfinished prior StoreKit transaction blocked the sheet | Build **90+** drains unfinished txns on launch (StoreKit 1 preferred); force-quit once then retry |
| Simulator via `flutter run` | StoreKit config not applied | Xcode Product → Run with Configuration.storekit (not needed for TestFlight) |
| Upgrade shows store price, then Apple sheet | Happy path | Confirm Sandbox purchase |

If Plan → Upgrade still shows “App Store did not respond” on TestFlight:

1. Confirm **Agreements, Tax, and Banking → Paid Apps** is **Active**
2. Force-quit gudgide, reopen, retry Plan → Upgrade (wait ~1–2 min after ASC changes)
3. Optional: Settings → App Store → Sandbox Account (TestFlight already uses sandbox)

### Do you need a new App Store binary?

| Change | New binary? |
| --- | --- |
| Creating / pricing the ASC subscription product | **No** — StoreKit loads the product id from ASC |
| Plan status banner / client copy / StoreKit Configuration | **Yes** — ship a TestFlight / App Store build |
| `confirmApplePurchase` Functions change | Deploy Functions only |

**Simulator / `flutter run` note (important):**

Live App Store Sandbox on Simulator often fails with `storekit_no_response` or
`storekit2_products_error` (NSURLError -1008). Local StoreKit Testing only
works when the app is launched with **Xcode → Product → Run** and the Runner
scheme has StoreKit Configuration = `Configuration.storekit`.

**`flutter run` does not apply** the scheme’s StoreKit file (known Flutter /
Apple limitation). Cursor / CLI debug on Simulator will keep showing
“App Store did not respond” even when `ios/Configuration.storekit` is correct.

| How you launch | Plus product source |
| --- | --- |
| `flutter run` on Simulator | Live App Store → usually fails |
| Xcode Product → Run (scheme StoreKit file set) | Local `Configuration.storekit` |
| TestFlight / device Sandbox | Live ASC product `com.gudgide.gudgide.plus.monthly` |

Scheme path (relative to the `.xcodeproj` bundle): `../Configuration.storekit`
→ `ios/Configuration.storekit`.

Exact product id (two `gudgide` segments): `com.gudgide.gudgide.plus.monthly`.

---

## A. App Store Connect — subscription product (your Chrome session)

Do this in the Chrome window where you are already logged into App Store Connect.

### 1. Agreements (once)

1. Open [Agreements, Tax, and Banking](https://appstoreconnect.apple.com/agreements)
2. Confirm **Paid Apps** is **Active** (banking + tax complete)

### 2. Create the subscription

1. [My Apps](https://appstoreconnect.apple.com/apps) → **gudgide** (`com.gudgide.gudgide`)
2. Sidebar → **Subscriptions** (under Monetization)
3. Create a subscription group if none exists:
   - Reference name: **gudgide Plus**
4. **Create Subscription**:
   - Reference name: **gudgide Plus Monthly**
   - Product ID: **`com.gudgide.gudgide.plus.monthly`** (exact — cannot change later)
   - Duration: **1 month**
5. Add a price (e.g. **£7.99** UK; let Apple fill local equivalents)
6. Add localization (English UK / English US):
   - Display name: **gudgide Plus**
   - Description: Journey stages + monthly AI allowance
7. Save until status is **Ready to Submit** (attach to the next app version if ASC asks)

### 3. Sandbox tester (for purchases)

1. Users and Access → **Sandbox** → **Testers**
2. Add a Sandbox Apple Account (unique email; not your real Apple ID)
3. On the test device: Settings → App Store → Sandbox Account → sign in with that tester  
   (or sign in when the purchase sheet prompts)

---

## B. App-Specific Shared Secret — you set this yourself

Never paste the secret into chat, git, or screenshots.

### 1. Generate / copy in App Store Connect

1. My Apps → **gudgide**
2. Sidebar → **App Information** (General)
3. Find **App-Specific Shared Secret** → **Manage**
4. **Generate** (or copy if one already exists)
5. Copy the 32-character hex string somewhere private (password manager)

Do **not** click **Regenerate** if a secret is already used elsewhere — that invalidates the old one.

### 2. Store it in Firebase (Secret Manager)

In Terminal, from the gudgide repo:

```bash
cd /Users/researcher/developement/github/injectGroup/gudgide
firebase functions:secrets:set APPLE_IAP_SHARED_SECRET --project gudgide
```

When prompted, **paste the secret** and press Enter.  
Confirm the secret exists:

```bash
firebase functions:secrets:access APPLE_IAP_SHARED_SECRET --project gudgide
```

(You should see the value; Ctrl+C when done. Do not commit output.)

### 3. Redeploy the confirm function

After the secret is set **and** this repo’s secret wiring is committed/deployed:

```bash
firebase deploy --only functions:confirmApplePurchase --project gudgide
```

Until the secret is set, Upgrade fails closed with:  
`Apple IAP is not configured on the server yet.`

---

## C. On-device test (TestFlight)

1. Wait until build **1.0.0 (69)** (or newer) shows **Ready to Test** in App Store Connect → TestFlight
2. On your iPhone: open the **TestFlight** app → **gudgide** → **Update** / Install
3. Open gudgide → sign in → **Plan** → **Upgrade** → tick cooling-off in the sheet → **Continue to App Store**
4. Confirm the Apple purchase sheet (TestFlight does **not** charge your real card)
5. You should see Plus active on your account

If Apple asks for an Apple ID during purchase and your normal ID fails, create one Sandbox tester under Users and Access → Sandbox → Testers and use that when prompted. Most TestFlight installs never need that step.

## Review notes

Demo account (sign-in required): Username `abdul@abdul.today` / Password `#Password12345`.
Sandbox Apple ID on Plan → Upgrade → cooling-off checkbox in the confirmation sheet → Continue to App Store. Restore purchases available.
See also `APP_REVIEW_NOTES.md`.
