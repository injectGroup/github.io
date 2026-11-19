# gudgide 1.0 — App Review walkthrough

Internal notes for the App Store Connect "Notes" field. The sign-in details are in App Store Connect under App Review Information, not in this repo.

## What gudgide is
gudgide is a free community and AI guide for people moving between Nigeria and the UK. It has community chat, a Journey of milestones, a Discover directory, and a Workspace for documents and tasks. There are no purchases in this release.

## How to review
1. Open the app and sign in with the demo account.
2. Community chat: on another member's message, tap **Report** (or press and hold the message). The sheet lists the reasons, lets you add a note, and has **Block this member**.
3. AI guide: ask any question. Before the first answer, the guide asks for permission in the chat. Reply "I agree" to continue, or "I don't agree" and the guide stays silent.
4. Settings → **AI guide** turns the AI on or off.
5. Community Rules (section 6) describe reporting and blocking. Privacy Policy (section 4) describes the AI processor.

## The gates a reviewer may meet
| Gate | What it checks | What to do |
| --- | --- | --- |
| Location | GPS. Any country is accepted; the corridor defaults to Nigeria if the UK is not detected | Allow location. Denying it keeps you on the access step. |
| VPN | A server check on the internet address. It stops a device that shows a VPN, proxy or Tor signal, or whose GPS country differs from its internet address country | Turn off any VPN, proxy, or private relay before you sign up. |
| Identity | UK: driving licence or passport. Nigeria: NIN or passport. Each needs a photo. | Use the demo account. Before submission, its identity documents must be completed (not yet done). |

## Known limits
- A device with a VPN, proxy or private relay, or with location and internet address in different countries, may be stopped at the VPN step. Contact team@gudgide.com if that happens.
- There is no reviewer-only exception in the app. The gates run before sign-in, so a demo flag cannot be checked yet. A US device test is planned before submission (Yuzu card `task-1795077702990`).
- AI replies are general information only and point to official sources.
- Subscriptions and in-app purchases are not in this release.

## Contact
team@gudgide.com · Recapture Me Ltd (operator) · RECAPTURE LTD (Nigeria) supports Nigeria customers locally.
