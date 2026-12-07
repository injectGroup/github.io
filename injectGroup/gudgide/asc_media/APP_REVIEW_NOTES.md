# gudgide 1.0 — App Review walkthrough

Internal notes for App Store Connect **App Review Information → Notes**, plus the **Guideline 2.1 Information Needed** package (build **1.0.0 (71)**).

**Paste-ready Resolution Center reply:** [`ASC_REPLY_2_1.md`](./ASC_REPLY_2_1.md)

---

## What gudgide is
gudgide is a community and AI guide for people moving between Nigeria and the UK. It has community chat, a Journey of milestones, a Discover directory, and a Workspace for documents and tasks.

**Purchases:** gudgide Plus is an **auto-renewable App Store subscription** (`com.gudgide.gudgide.plus.monthly`). Free members keep Private AI chat, Journey Stage 1, Discover, and starter AI credits (community Lounge/Journey rooms stay visible for activity but open/post behind Plus). Plus adds Journey Stages 2–7, Community Lounge + Journey chat rooms, and the monthly AI allowance. Use a Sandbox Apple ID to buy Plus in review.

## How to review
1. **Sign in with the demo account (required — please test; do not skip):**  
   **Username:** `abdul@abdul.today`  
   **Password:** `#Password12345`  
   Open the app → enter the email → enter the password. Onboarding for this account is already complete.
2. **VPN / Private Relay:** If a VPN or proxy warning appears (common on iCloud Private Relay), tap **Continue for App Store review**. Members are asked to turn VPN off; reviewers are not blocked.
3. **Unlock Community Lounge (Guideline 1.2):** Open **Profile → UK details or NG details**. Complete phone, address, any test ID number (e.g. `ASC-REVIEW-0001`), and any photo — we do **not** check government databases. When identity shows **100%**, open **Chat** → Community Lounge.
4. Community chat: on another member's message, tap **Report** (or press and hold). The sheet has reasons, a note, and **Block this member**. AI replies have **Report this reply**.
5. AI guide: ask any question. Before the first answer, reply **"I agree"** (or **"I don't agree"** to keep the guide silent). Settings → **AI guide** toggles this.
6. **Plan / IAP:** Profile or nav → **Plan**. Free is default (Plus is not gifted). Tap **Upgrade** → in the confirmation sheet, tick the cooling-off acknowledgement → **Continue to App Store** for Plus (Sandbox Apple ID). **Privacy Policy**, **Terms of Use**, **Restore purchases**, and **Manage subscription** (after purchase) are on the Plan screen. Product id: `com.gudgide.gudgide.plus.monthly`.
7. Discover (after identity 100%): Near Me radius/categories; Settlement Essentials → **Find an immigration adviser (OISC)**.
8. Community Rules (section 6) cover reporting/blocking. Privacy Policy (section 4) covers the AI processor.

## The sign-up steps
| Step | What it does |
| --- | --- |
| Location | Optional. Used while the app is open for corridor suggestion, Discover Near Me, and Find me. You can decline. |
| 18+ | Confirm you are 18 or older. |
| VPN | If flagged, turn it off and re-check, or tap **Continue for App Store review**. |

## Age
The product is **18+**. No child features.

## Information, not immigration advice
gudgide provides information about **published** immigration rules. It does **not** provide personalised immigration advice. Use Discover → OISC/IAA register for regulated advice. Human paid adviser sessions are **not** in this build.

## Account deletion
Settings → Delete account (30-day cooling-off). Privacy: https://gudgide.web.app/privacy

## Known limits
- Private Relay may trigger a VPN warning — use **Continue for App Store review**.
- Plus requires a Sandbox purchase (or Restore) after Free starter credits / Stage 1.
- Human adviser sessions and company booking listings are hidden (`FeatureFlags.advisors` / `companyListings`).

## Contact
team@gudgide.com · Recapture Me Ltd (operator) · RECAPTURE LTD (Nigeria) supports Nigeria customers locally.

---

# Guideline 2.1 — Information Needed (resubmit package)

Apple asked for seven items. Use [`ASC_REPLY_2_1.md`](./ASC_REPLY_2_1.md) in Resolution Center **and** update the Notes field.

## 1) Physical-device screen recording — shot list

Record on a **physical iPhone**, **latest iOS**, TestFlight or installed **1.0.0 (71)**. Start with **cold launch**. Keep it continuous; aim ~3–6 minutes. Attach the file in Resolution Center (or share via the reply if ASC upload is available).

| # | Show | Notes |
| --- | --- | --- |
| A | Cold launch → splash/home | Begin recording *before* opening the app |
| B | Onboarding gates | 18+; optional location; if VPN/Private Relay → **Continue for App Store review** |
| C | Demo sign-in | Email `abdul@abdul.today` → password `#Password12345` → signed in |
| D | Private AI | Ask a simple question; consent **I agree**; show a reply |
| E | Identity → Lounge | Profile → UK/NG details → test phone/address/`ASC-REVIEW-0001`/any photo → identity 100% |
| F | UGC report + block | Community Lounge → peer message → Report (reason + note) → **Block this member** |
| G | AI report | **Report this reply** on an AI message |
| H | Journey / Discover / Workspace | Brief pass through each main tab |
| I | Plus IAP | Plan → Upgrade → cooling-off tick → App Store sheet (Sandbox). Show Restore / Privacy / Terms on Plan |
| J | Account deletion | Settings → Delete account → confirm cooling-off UI (cancel afterward if you want to keep the account) |

**After recording:** Reply in ASC with items 2–7 text from `ASC_REPLY_2_1.md`, paste Notes, attach video, then **Resubmit** / Submit for Review.

## 2) Purpose & audience (summary)

Adults 18+ on the Nigeria↔UK corridor. Solves fragmented relocation guidance with AI (after consent), Journey milestones, Discover (incl. OISC register links), Workspace, and moderated community chat. Not personalised immigration advice.

## 3) Access instructions (summary)

Demo account required. Username `abdul@abdul.today` / Password `#Password12345`. VPN review bypass button. Identity 100% for Lounge. Plan → Sandbox Plus. Delete via Settings.

## 4) External services (summary)

Apple IAP · Firebase Auth/Firestore/Storage/Functions/Hosting · Vertex AI Gemini (post-consent) · optional device location · transactional email.

## 5) Regions (summary)

Same iOS feature set worldwide; content oriented to NG↔UK; iOS Plus is Apple IAP only.

## 6) Regulation (summary)

General information + public OISC/IAA register links. Not a regulated immigration advice practice. Curated Discover listings we are authorised to show.

## 7) IAP (summary)

`com.gudgide.gudgide.plus.monthly` — Journey 2–7, Lounge/Journey open+post, monthly AI allowance.

---

## Notes field — compact paste (ASC character-friendly)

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
