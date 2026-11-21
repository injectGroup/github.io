# gudgide 1.0 — App Review walkthrough

Internal notes for the App Store Connect "Notes" field.

## What gudgide is
gudgide is a free community and AI guide for people moving between Nigeria and the UK. It has community chat, a Journey of milestones, a Discover directory, and a Workspace for documents and tasks. There are no purchases in this release.

Free members share a moderated **Community Lounge** (peer chat; AI guide only via `@gudgide` with starter credits). Journey stage rooms are Plus.

## How to review
1. Open the app and create an account in the app (email, then the code we email you). No other sign-in is needed.
2. Community chat: on another member's message, tap **Report** (or press and hold the message). The sheet lists the reasons, lets you add a note, and has **Block this member**. AI replies have a **Report this reply** control.
3. AI guide: ask any question. Before the first answer, the guide asks for permission in the chat. Reply "I agree" to continue, or "I don't agree" and the guide stays silent.
4. Settings → **AI guide** turns the AI on or off.
5. Discover: open the Discover tab. Add or change your address (or tap **Use GPS**). On **Near Me**, change the radius and category bar; open a listing for Call / Directions / Save / Report incorrect information. Switch to **Settlement Essentials** and open **Find an immigration adviser (OISC)** or the GP Journey CTA.
6. Community Rules (section 6) describe reporting and blocking. Privacy Policy (section 4) describes the AI processor.

## The sign-up steps
| Step | What it does |
| --- | --- |
| Location | Optional. Used while the app is open for sign-up corridor suggestion, Discover Near Me, and Address Finder Find me. You can decline and set country/address yourself. Any country is accepted. |
| 18+ | Confirm you are 18 or older. |
| VPN | A server check on the internet address. A device that shows a VPN, proxy or Tor signal may be stopped here. Turn it off and re-check. |

## Age
The product is **18+**. Onboarding requires an explicit confirmation. There are no child features.

## Information, not immigration advice
gudgide provides information about **published** immigration rules (with source and date). It does **not** provide personalised immigration advice. For advice about a specific case, use Discover → Find an immigration adviser (OISC/IAA register). AI answers carry that disclaimer.

## Account deletion
Settings → Delete account. Soft-delete with a **30-day** cooling-off (login cancels). Staff can accelerate anonymization on request. Privacy Policy: https://gudgide.web.app/privacy

## Staff / Admin (if reviewing)
Staff tools are role-gated. Most staff see ops codes only — not full customer PII. Demo: create a normal member account; Admin appears only for accounts granted staff/superAdmin. Dual identity: staff are also members.

## Data locations
Processing uses Firebase/Google (UK/EU regions where configured) and Nigeria support via RECAPTURE LTD under contractual safeguards. Details in the Privacy Policy.

## Known limits
- A device with a VPN, proxy or private relay may be stopped at the VPN step. Contact team@gudgide.com if that happens.
- AI replies are general information only and point to official sources.
- Subscriptions and in-app purchases are not in this release.
- Human adviser sessions and company booking listings are hidden in this build.

## Contact
team@gudgide.com · Recapture Me Ltd (operator) · RECAPTURE LTD (Nigeria) supports Nigeria customers locally.
