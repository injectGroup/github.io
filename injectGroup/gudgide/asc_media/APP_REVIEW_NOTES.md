# gudgide 1.0 — App Review walkthrough

Internal notes for the App Store Connect "Notes" field.

## What gudgide is
gudgide is a free community and AI guide for people moving between Nigeria and the UK. It has community chat, a Journey of milestones, a Discover directory, and a Workspace for documents and tasks.

**Purchases:** Plan / Plus billing is shipping in a follow-up binary before public release. This review build may still show Plan pricing UI; treat purchases as not live until that binary. AI, Journey, Discover, and community features are usable without paying.

Free members share a moderated **Community Lounge** (peer chat; AI guide only via `@gudgide` with starter credits). Journey stage rooms are Plus (unlocked for all members while billing is off).

## How to review
1. Open the app and create an account in the app (email, then the code we email you). No other sign-in is needed.
2. **VPN / Private Relay:** If sign-up warns about a VPN or proxy (common on iCloud Private Relay), tap **Continue for App Store review**. Members are asked to turn VPN off; reviewers are not blocked.
3. **Unlock Community Lounge (Guideline 1.2):** After account creation, open **Profile → UK details or NG details** (or Settings identity fields). Complete:
   - Phone and address for your primary country (any valid-format test values)
   - ID type + number (any test number, e.g. `ASC-REVIEW-0001`)
   - ID photo (any photo from the library or camera — we do **not** check government databases)
   When identity shows **100%**, open the **Chat** tab → Community Lounge.
4. Community chat: on another member's message, tap **Report** (or press and hold the message). The sheet lists the reasons, lets you add a note, and has **Block this member**. AI replies have a **Report this reply** control. If the Lounge is empty, post a short test message first, then report from a second account or use AI reply report after asking the guide.
5. AI guide: ask any question. Before the first answer, the guide asks for permission in the chat. Reply "I agree" to continue, or "I don't agree" and the guide stays silent.
6. Settings → **AI guide** turns the AI on or off.
7. Discover: open the Discover tab (after identity 100%). Add or change your address (or tap **Use GPS** / **Find me**). On **Near Me**, change the radius and category bar; open a listing for Call / Directions / Save / Report incorrect information. Switch to **Settlement Essentials** and open **Find an immigration adviser (OISC)** or the GP Journey CTA.
8. Community Rules (section 6) describe reporting and blocking. Privacy Policy (section 4) describes the AI processor.

## The sign-up steps
| Step | What it does |
| --- | --- |
| Location | Optional. Used while the app is open for sign-up corridor suggestion, Discover Near Me, and Address Finder Find me. You can decline and set country/address yourself. Any country is accepted. |
| 18+ | Confirm you are 18 or older. |
| VPN | A server check on the internet address. If a VPN, proxy or Private Relay is flagged, turn it off and re-check, or tap **Continue for App Store review**. |

## Age
The product is **18+**. Onboarding requires an explicit confirmation. There are no child features.

## Information, not immigration advice
gudgide provides information about **published** immigration rules (with source and date). It does **not** provide personalised immigration advice. For advice about a specific case, use Discover → Find an immigration adviser (OISC/IAA register). AI answers carry that disclaimer. Human paid adviser sessions are **not** in this build.

## Account deletion
Settings → Delete account. Soft-delete with a **30-day** cooling-off (login cancels). Staff can accelerate anonymization on request. Privacy Policy: https://gudgide.web.app/privacy

## Staff / Admin (if reviewing)
Staff tools are role-gated. Most staff see ops codes only — not full customer PII. Demo: create a normal member account; Admin appears only for accounts granted staff/superAdmin. Dual identity: staff are also members.

## Data locations
Processing uses Firebase/Google (UK/EU regions where configured) and Nigeria support via RECAPTURE LTD under contractual safeguards. Details in the Privacy Policy.

## Known limits
- Private Relay / VPN may trigger a warning; use **Continue for App Store review**.
- AI replies are general information only and point to official sources.
- Live App Store IAP checkout is not required for this review path; billing lands in the next binary.
- Human adviser sessions and company booking listings are hidden in this build (`FeatureFlags.advisors` / `companyListings`).

## Contact
team@gudgide.com · Recapture Me Ltd (operator) · RECAPTURE LTD (Nigeria) supports Nigeria customers locally.
