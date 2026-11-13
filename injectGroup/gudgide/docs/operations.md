# gudgide — Maintenance and Operations

**SDLC:** Phase 7 ops pack — [docs/sdlc/07-maintenance.md](./sdlc/07-maintenance.md) · index [docs/sdlc/README.md](./sdlc/README.md)

## Monitoring
- Firebase Console → project `gudgide` (771833180978): Crashlytics (enable next), Functions logs, Auth abuse
- Hosting URL: https://gudgide.web.app
- App banners show `gudgide` when Firebase init succeeds

## Firebase Auth
- Email/Password is enabled on Identity Toolkit for project `gudgide`
- Authorized domains include `localhost` (Chrome `flutter run`), `gudgide.web.app`, `gudgide.firebaseapp.com`, `gudgide.com`, `gudgide.app`
- `CONFIGURATION_NOT_FOUND` on `accounts:signUp` means Auth was never initialized — run Identity Platform `initializeAuth` then enable `signIn.email`

## Support path
- In-app feedback → Admin feedback inbox
- Moderation flags → Admin moderation list (2-strike ban)
- HITL escalations → Firestore `escalations` + staff review
- **Reporting email:** `team@gudgide.com` (BCC on registration OTP when the user address differs)

## Registration email (OTP)

Onboarding confirmation numbers are sent by callable `sendRegistrationOtp` over **Gmail SMTP** (`smtp.gmail.com`), same pattern as injectWebApp (not Trigger Email).

Mail is **multipart HTML + plain text**. HTML uses inline CID attachments from `functions/assets/email/` (logo, original 3D travel-bot hero, copy icon). Brand palette is **gold** (`#7B5800` / `#B48307`). Copy is **pathway-aware** (`students`, `workers`, `family`, …; default `other` → diaspora journey). Clients cannot run clipboard JS — the confirmation digits are oversized + `user-select: all` with a copy-icon affordance so mobile long-press/select is easy.

| Item | Value |
| --- | --- |
| SMTP user | `team@injectgroup.com` (App Password that works today; override `MAIL_USER`) |
| From | `gudgide <team@injectgroup.com>` (must match SMTP mailbox) |
| Secret | `MAIL_PASS` — Google Workspace **App Password** for the SMTP user |
| Reporting BCC | `team@gudgide.com` |
| Template | `functions/lib/registrationEmailHtml.js` |
| Verify callable | `verifyRegistrationOtp` |
| Ops smoke callable | `smokeTestRegistrationEmail` (admin / superAdmin claim) |

When `team@gudgide.com` has its own App Password, set `MAIL_USER`/`MAIL_FROM` to that mailbox and rotate `MAIL_PASS` so From is on-domain.

### Set the secret (do not commit)

```bash
firebase functions:secrets:set MAIL_PASS --project gudgide
# paste the 16-character App Password, then:
firebase deploy --only functions:sendRegistrationOtp,functions:verifyRegistrationOtp,functions:smokeTestRegistrationEmail --project gudgide
```

### Local smoke (before or after deploy)

```bash
cd functions
MAIL_PASS='xxxx xxxx xxxx xxxx' npm run smoke:email
# optional different inbox:
MAIL_PASS='...' SMOKE_TO=you@example.com npm run smoke:email
```

When From and To are both `team@gudgide.com`, check the **Sent** folder (Gmail often skips Inbox for self-mail). Successful SMTP still writes `mailSmokeTests` when using the admin callable.

## Patch cadence
- Weekly dependency review (`flutter pub outdated`)
- Security rules review before enabling production PII (ICO/DPIA gate)
- Firebase Functions: redeploy after RAG corpus updates
- **RAG corpus freshness:** chunks older than 90 days are treated as stale by `ragChat`. Re-seed with `cd functions && npm run seed:corpus` (and `npm run seed:directory` for hubs). Then redeploy Functions if tool code changed
- **Vertex:** Functions use Application Default Credentials on project `gudgide`. Ensure Vertex AI API is enabled; set `VERTEX_LOCATION` / `VERTEX_MODEL` if overriding defaults

## Seed commands
```bash
cd functions
npm run seed:corpus      # ragCorpus GOV.UK / NHS / credit
npm run seed:directory   # directoryListings for WC1/EC1/B1/M1/EH1/CF10 + NG
```

## Backlog (revenue-gated)
- ISO 27001 / 42001 certification programme
- IAA-regulated adviser partnership contracts
- University recruitment referral agreements
- Companies House SIC adds: 85609, 78109, 78300
