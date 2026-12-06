# gudgide 1.0 — App Review walkthrough

Internal notes for the App Store Connect "Notes" field.

## What gudgide is
gudgide is a community and AI guide for people moving between Nigeria and the UK. It has community chat, a Journey of milestones, a Discover directory, and a Workspace for documents and tasks.

**Purchases:** gudgide Plus is an **auto-renewable App Store subscription** (`com.gudgide.gudgide.plus.monthly`). Free members keep Private AI chat, Journey Stage 1, Discover, and starter AI credits (community Lounge/Journey rooms stay visible for activity but open/post behind Plus). Plus adds Journey Stages 2–7, Community Lounge + Journey chat rooms, and the monthly AI allowance. Use a Sandbox Apple ID to buy Plus in review.

## How to review
1. Open the app and create an account in the app (email, then the code we email you). No other sign-in is needed.
2. **VPN / Private Relay:** If sign-up warns about a VPN or proxy (common on iCloud Private Relay), tap **Continue for App Store review**. Members are asked to turn VPN off; reviewers are not blocked.
3. **Unlock Community Lounge (Guideline 1.2):** After account creation, open **Profile → UK details or NG details**. Complete phone, address, any test ID number (e.g. `ASC-REVIEW-0001`), and any photo — we do **not** check government databases. When identity shows **100%**, open **Chat** → Community Lounge.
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
