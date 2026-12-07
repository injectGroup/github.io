# Paste into App Store Connect → Resolution Center

Reply to Guideline 2.1 — Information Needed (build **1.0.0 (71)**).  
Also paste the **Notes field** block into **App Review Information → Notes**.

---

Hello App Review team,

Thank you for the feedback. gudgide 1.0.0 (71) is complete and ready for customers. Answers to your questions are below. A screen recording on a physical iPhone (latest iOS) showing launch → registration → main features → report/block → Plan/IAP → account deletion is attached to this reply.

## 1. Screen recording

The attached recording was captured on a physical iPhone running the latest iOS. It starts at cold launch and shows:

1. Launch → demo sign-in (if VPN/Private Relay is flagged, **Continue for App Store review**)
2. Sign in with the provided demo account (email + password below) — please exercise the flows; do not skip testing
3. Typical flow: Chat (Private AI + Community Lounge after identity), Journey Stage 1, Discover, Workspace
4. User-generated content: Community Lounge message → **Report** sheet (reasons + note) → **Block this member**; AI reply → **Report this reply**
5. Paid feature: Profile / Plan → **Upgrade** to gudgide Plus (Sandbox Apple ID) → cooling-off acknowledgement → App Store purchase sheet; Restore purchases / Manage subscription on Plan
6. Account deletion: Settings → **Delete account** (30-day cooling-off) — cancel afterward if you want to keep the demo account

**Demo account (sign-in required):**  
Username: `abdul@abdul.today`  
Password: `#Password12345`

## 2. Purpose and target audience

**Purpose:** gudgide is an AI companion and community app for people on the Nigeria ↔ UK diaspora corridor. It helps members prepare, travel, settle, and thrive with clear next steps, Journey milestones, a Discover directory, Workspace tools, and moderated community chat.

**Target audience:** Adults 18+ (students, workers, family members, visitors, and British citizens relocating) who need practical, corridor-aware information — not personalised immigration advice.

**Problem / value:** Moving between Nigeria and the UK is confusing and fragmented. gudgide gives grounded information about published rules, community wisdom with report/block safety, progress tracking, and links to the official OISC / Immigration Advice Authority register when regulated advice is needed.

Operator: Recapture Me Ltd (UK). RECAPTURE LTD (Nigeria) supports Nigeria customers locally.

## 3. How to set up and access main features

1. Install the attached build and open the app.
2. If a VPN or iCloud Private Relay warning appears, tap **Continue for App Store review** (members are asked to turn VPN off; reviewers are not blocked).
3. **Sign in with the demo account (required — please test):** Username `abdul@abdul.today` / Password `#Password12345` (email → password). Onboarding for this account is already complete.
4. **Private AI:** open Chat → Private AI; on first use reply **I agree** (or decline). Toggle later in Settings → AI guide.
5. **Community Lounge / report-block:** Profile → UK details or NG details → enter any test phone, address, ID number (e.g. `ASC-REVIEW-0001`), and any photo. We do **not** check government databases. When identity shows **100%**, open Chat → Community Lounge. On a peer message use Report / Block; on AI replies use Report this reply.
6. **Journey / Discover / Workspace:** use the main tabs. Free includes Journey Stage 1, Discover, starter AI credits, and Private AI. Lounge/Journey rooms stay visible for activity; opening/posting in Lounge and Journey rooms requires Plus.
7. **Plus (IAP):** Profile or nav → **Plan** → Upgrade → tick cooling-off acknowledgement → Continue to App Store. Use a Sandbox Apple ID. Privacy Policy, Terms of Use, Restore purchases, and Manage subscription are on Plan.
8. **Account deletion:** Settings → Delete account (30-day cooling-off). Privacy: https://gudgide.web.app/privacy · Terms: https://gudgide.web.app/terms

Human paid adviser sessions and company booking listings are **not** in this build.

## 4. External services / platforms

| Service | Role |
| --- | --- |
| Apple App Store / StoreKit | gudgide Plus auto-renewable subscription |
| Firebase Authentication | Email + OTP account registration and sign-in |
| Cloud Firestore / Cloud Storage / Cloud Functions | Profiles, chat, Journey, Workspace, entitlements, moderation |
| Firebase Hosting | Privacy, Terms, and related legal pages (gudgide.web.app) |
| Google Cloud Vertex AI (Gemini) | AI guide replies (only after member consent); retrieval over our verified knowledge corpus |
| Apple Maps / device location (optional) | Corridor suggestion and Discover Near Me while the app is open |
| Transactional email (via our backend) | Verification codes and account-deletion notices |

There is no third-party payment processor inside the iOS app other than Apple IAP. Web Paystack/Stripe rails are not part of this iOS binary.

## 5. Regional differences

Core features are the same worldwide for this iOS build. Content and onboarding are oriented to the **Nigeria ↔ UK** corridor (guide market, Journey pathways, Discover listings such as OISC advisers). Pricing UI may show illustrative UK/NG amounts; **in-app purchase of Plus on iOS always goes through Apple**. We do not ship a different feature set by App Store country for this version.

## 6. Regulated industry / protected material

gudgide provides **general information** about published immigration and settlement rules and community discussion tools. It does **not** provide personalised immigration advice and is **not** an OISC / IAA regulated advice practice.

When members need regulated advice, Discover links to the official OISC / Immigration Advice Authority register (“Find an immigration adviser”). Curated Discover directory listings are content we are authorised to show. We do not embed protected third-party material that requires a separate licence beyond normal directory / public-register linking.

## 7. In-App Purchase

**Product:** gudgide Plus — auto-renewable subscription  
**Product ID:** `com.gudgide.gudgide.plus.monthly`

**What Plus unlocks:** Journey Stages 2–7, opening/posting in Community Lounge and Journey chat rooms, and the monthly AI message allowance (plus related Plus Workspace checks). Free keeps Private AI, Journey Stage 1, Discover, starter AI credits, and visibility of Lounge/Journey activity.

Privacy Policy and Terms of Use are linked on the Plan screen. Restore purchases and Manage subscription (Apple) are available after purchase. Plus is not gifted on new accounts — reviewers should use a Sandbox Apple ID to purchase.

Please let us know if you need anything further.

Contact: Abdulkadir Mohammed · team@gudgide.com · +44 208 040 5010

—
Recapture Me Ltd

---

## Notes field (App Review Information) — paste this too

```
gudgide 1.0 — App Review notes

PURPOSE: AI companion + community for adults (18+) on the Nigeria↔UK diaspora corridor. General information about published rules + Journey, Discover, Workspace, moderated chat. Not personalised immigration advice; Discover links to official OISC/IAA register.

ACCESS (sign-in required — please test with this account): Username abdul@abdul.today / Password #Password12345. Open app → email → password. If VPN/Private Relay flagged → tap "Continue for App Store review".

UGC / 1.2: Profile → UK/NG details → any test phone, address, ID (e.g. ASC-REVIEW-0001) + any photo (no government DB check). Identity 100% unlocks Community Lounge. Report + Block on peer messages; Report this reply on AI. Community Rules in-app.

AI: First Private AI use asks consent ("I agree"); Settings → AI guide. Backend: Firebase + Vertex AI Gemini after consent.

MAIN TABS: Chat · Journey (Stage 1 free) · Discover · Workspace · Profile/Plan.

IAP: com.gudgide.gudgide.plus.monthly (auto-renewable Plus). Free by default. Plan → Upgrade → cooling-off tick → App Store (Sandbox). Privacy + Terms + Restore + Manage subscription on Plan. Plus = Journey 2–7, Lounge/Journey open+post, monthly AI allowance.

DELETE ACCOUNT: Settings → Delete account (30-day cooling-off). https://gudgide.web.app/privacy · https://gudgide.web.app/terms

REGIONS: Same iOS feature set worldwide; content oriented to NG↔UK. iOS billing = Apple IAP only.

NOT IN BUILD: Human paid advisers / company listings (FeatureFlags off).

Contact: team@gudgide.com · +442080405010 · Recapture Me Ltd
```
