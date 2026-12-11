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

## Staff / super admin MFA + break-glass
- Identity Platform MFA for project `gudgide`: **TOTP enabled** (`mfa.state=ENABLED`, `totpProviderConfig.adjacentIntervals=5`). Re-check in Console → Authentication → Settings → Multi-factor, or Admin API `projects/gudgide/config` → `mfa`.
- `mfaEnrollment:start` **400** with MFA already enabled almost always means a **stale Auth session** (`CREDENTIAL_TOO_OLD_LOGIN_AGAIN`) or Auth `emailVerified=false`. Staff Settings → Security asks for the **current password** before generating the TOTP QR (Firebase requires recent reauth). Also ensure Auth email is verified (registration OTP now stamps Auth + Firestore).
- Staff and super admins enroll from **Staff settings → Security** (passkey preferred UX; TOTP is the Auth second factor). Soft `Confirm MFA session` / `mfaSessionOkUntil` is retired.
- **Backup codes:** Firebase TOTP has none built-in. After enrollment (or via **Generate backup codes**), we issue 8 one-time `XXXX-XXXX` codes (hashed in `users/{uid}.mfaBackupCodes`), show a Copy dialog, and email them with the security branded template when SMTP works. Sign-in → **Use a backup code instead** redeems one code (password re-check + custom token). Regenerating invalidates unused codes. Console break-glass remains the last resort if codes are gone too.
- **Device policy:** super admin = **1** concurrent Admin device (new device replaces the old). Staff = **up to 2**; a third/new device needs **approval from a trusted device** (`approveAdminSession`). Nicknames required for factors and first-time devices. Callables: `getAdminSecurityState`, `touchAdminSession`, `renameAdminFactor` / `renameAdminDevice`, `revokeAdminDevice`.
- Privilege / reinstate / plan-grant callables and CRM PII paths require a real ID-token second factor (`firebase.sign_in_second_factor`). Client sync helper: callable `syncStaffMfaEnrollment` (stamps `mfaEnrolledAt` after Auth factors exist).
- **Break-glass (no in-app backdoor):** if the sole super-admin account is lost, recover via Firebase Console (project `gudgide`) with an owner GCP account: reset Auth user MFA factors, or set `users/{uid}.roles` to include `superAdmin` for a verified recovery operator, then document the change in the signed ops log. Keep `config/adminBootstrap.superAdminUid` consistent after recovery.
- Prefer at least two enrolled super admins before production scale.

## AI cost controls
- Free members get 10 one-time starter credits; Plus gets 150 messages and 10 grounded turns per month — see [design/pricing-and-billing.md](./design/pricing-and-billing.md).
- Set a GCP budget alert on `gudgide`; review Vertex spend monthly against active Plus members.
- Add Firestore TTL policies on `onboardingThrottle`, `onboardingSessions` and `passwordResetThrottle` (field `expireAt`).
- Grant or revoke Plus manually (until payments exist): **Admin → Overview → Ops tools** (`grantMemberPlan` callable) or CLI `node functions/scripts/grantPlan.js <uid> plus [days]`.
- Smoke registration email: **Admin → Overview → Ops tools** (also accepts Firestore `superAdmin`/`staff` roles).
- Deploy `firestore.rules` together with Functions so clients cannot write `planTier`.

## Support path
- In-app feedback / Email operators → callable `submitFeedback` → Firestore `feedback` + Admin staff inbox
- **Admin Alerts (Dashboard bell):** every ops event writes `adminNotifications`. Staff choose categories under **Staff settings → Notifications** (`users/{uid}.opsEmailAlerts`; missing = off). Super admin with no saved prefs map sees every alert (seeded all-on once); after prefs exist, the same toggles gate in-app Alerts and personal ops email. Per-user clear: tap or swipe-right marks read (`adminNotifReadIds` / watermark); swipe-left dismisses for that user only (`adminNotifDismissedIds`) — shared alert docs are never deleted by the client.
- Ops email fan-out: opted-in super admin + staff personal inboxes; bootstrap email then **`team@gudgide.com`** when nobody opted in
- Each feedback submission also emails a branded ops report (super admin / opted-in staff) with the user's full details (name, email, phones, addresses, corridor/pathway, identity level, ID numbers when present, message)
- Moderation flags → `moderationFlags` (three-strike ban; strike 2 and 3 email `[alert:moderation]` and need staff review — **Admin → Safety**; runbook in [design/moderation-strikes.md](./design/moderation-strikes.md))
- HITL escalations → Firestore `escalations` + **Admin → Safety** (member reports + HITL/AI queue)
- Feedback inbox → **Admin → Overview** (mark reviewed/closed)
- Keyword Layer A → `keywordHits` / `problemClusters` + **Admin → Insights**
- Ask Insights (`staff_insights`) → tool-grounded analyst; sessions in `adminAgentSessions` + BigQuery `gudgide_analytics.admin_agent_turns` — [design/admin-intelligence-layer.md](./design/admin-intelligence-layer.md)
- Chat → BigQuery stream (`onChatMessageBigQueryStream`) → `gudgide_analytics.chat_messages`
- Weekly: Layer B emerging signals, relocation gap k-anon agg, journey insight enrichment
- Developer Build Solution: Keywords filter → Yuzu task id on cluster → mark shipped → prove 30d
- **Reporting email:** `team@gudgide.com` (BCC / dedicated ops copies for signup, payments, alerts, feedback)

## Branded email + ops reporting

All important outbound mail shares the **gold** branded HTML shell (`functions/lib/brandedEmail.js` + registration OTP builder) with CID assets from `functions/assets/email/` (logo, Nigerian cultural-hat travel bots, copy icon).

**Security mail** (reset, email change, confirmation codes) uses a different hero — guardian shapes dressed as African warriors with shields and spears (`gudgide-email-warriors-hero.jpg`, `heroVariant: "security"`). **Account deletion** uses the panic-office GIF (`heroVariant: "deletion"`). **Plus expiry renew** uses the continue-the-path GIF (`gudgide-email-renew-journey-hero.gif`, `heroVariant: "renew"` — see [plus-renewal-nudges.md](./design/plus-renewal-nudges.md)). Everything else keeps the bots hero.

Firebase Auth's default templates are **not used**: Functions mint the action link with the Admin SDK (`generatePasswordResetLink`, `generateVerifyAndChangeEmailLink`) and send it through our SMTP. Links open Firebase's hosted action page; only the email is branded. Firebase still sends its own "your email was changed" recovery notice, which cannot be restyled from code.

| Event | User mail | team@gudgide.com |
| --- | --- | --- |
| Password reset | Branded reset link (`sendPasswordResetEmail`, public callable, security hero) | — (the link is a credential, never BCC'd) |
| Sign-in email change | Branded verify link to the new address (`sendEmailChangeVerification`, needs re-auth within 10 min, security hero) | — |
| Registration OTP | Branded confirmation (`sendRegistrationOtp`, security hero) | Separate `[otp-sent]` ops report (no code, no customer replica) |
| Login email OTP (opt-in) | Branded sign-in code (`sendLoginOtp` / `verifyLoginOtp`, purpose=`login` on `emailOtps`) when `users.emailLoginOtpEnabled` | Admin Inbox `otp_sent` notice; no customer BCC |
| Signup verified | Welcome after `verifyRegistrationOtp` | Separate `[signup]` ops report |
| Payment / Plus / advisor | Branded receipt via `reportPaymentEvent` | Separate `[payment]` ops report |
| HITL escalation / distress | — | Branded `[alert:escalation]` |
| Moderation strike 2 (final warning) / strike 3 (ban) | In-app inbox notice | Branded `[alert:moderation]` |
| Feedback / Email operators | — | Branded `[feedback]` / `[email_operators]` via `submitFeedback` |
| Account deletion scheduled | Cooling-off (`requestAccountDeletion`, security hero) | — (audit is Firestore/BQ, not ops mail) |

Customer marketing HTML is **never BCC’d** to team@. Ops mails are dedicated reports with user details. Confirmation codes are omitted from ops mail.

**Reset abuse controls:** `sendPasswordResetEmail` answers `{ sent: true }` for every well-formed address (known, unknown, per-email throttled, SMTP failure) so it cannot reveal accounts; only a per-IP flood returns `resource-exhausted`. Limits: 3 per email and 10 per IP per hour, counted in `passwordResetThrottle` (hashed keys, `expireAt` — add a Firestore TTL policy like `onboardingThrottle`). Watch Functions logs for `password_reset_mail_failed`.

## Account deletion (GDPR)

- Design: [docs/design/account-deletion.md](./design/account-deletion.md) · perimeter: [docs/design/compliance-perimeter.md](./design/compliance-perimeter.md)
- Callables: `requestAccountDeletion`, `cancelAccountDeletion` (Auth required; soft-delete fields are Functions-owned)
- Staff Deletions queue: `markDeletionContacted`, `dismissDeletionRequest` (leave for auto timeline), `cancelDeletionConvincedToStay` (retention save), `adminEraseAccountNow`
- Staff erase-now: `adminEraseAccountNow` (deletions privilege; confirmPhrase `ERASE NOW`; same `hardAnonymizeAccount` map; blocked by rights `legalHold`)
- Scheduler: `processScheduledAccountDeletions` — `15 4 * * *` UTC, batch of 5 due accounts (skips legal-hold accounts)
- Cooling-off email uses branded shell (`buildAccountDeletionCoolingOffEmail`)
- Audit: `accountDeletionEvents` + BigQuery `gudgide_iso.account_deletion_events` (no email/name)
- Residual copies: previously sent branded emails cannot be recalled; document in DPIA if needed

## Rights desk (DSAR / Art 15–22 + Art 19)

- Callables: `createRightsRequest` (member), `fulfilRightsExport`, `updateRightsRequest` (staff with deletions or safety)
- Collections: `accountRightsRequests`, `accountRightsEvents` (+ BQ `account_rights_events`)
- Admin UI: Safety → Rights; member: Help → Your data & rights
- Export: time-limited Storage signed URL under `rightsExports/{uid}/`
- Legal hold pauses scheduled and admin erasure for that uid

| Item | Value |
| --- | --- |
| SMTP user | `team@injectgroup.com` (App Password that works today; override `MAIL_USER`) |
| From | `gudgide <team@injectgroup.com>` (must match SMTP mailbox) |
| Secret | `MAIL_PASS` — Google Workspace **App Password** for the SMTP user |
| Reporting inbox | `team@gudgide.com` |
| OTP template | `functions/lib/registrationEmailHtml.js` (pathway-aware) |
| Shared shell | `functions/lib/brandedEmail.js` |
| Payment callable | `reportPaymentEvent` |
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

## FCM / APNs (GudGuide iOS closed-app push)

Closed-app banners (mentions, replies, inbox) need an **APNs Authentication Key** on Firebase project `gudgide`. App code already has Push entitlements + `remote-notification` background mode; this Console step is what completes delivery.

| Field | Value |
| --- | --- |
| Firebase project | `gudgide` (771833180978) |
| iOS app | GudGuide iOS |
| App ID | `1:771833180978:ios:f3426b40314900d3c0dd2b` |
| Bundle ID | `com.gudgide.gudgide` |
| Apple Team ID | `69Q8G9XLBL` (INJECT GROUP LTD) |
| APNs Auth Key | Name **Gudgide** · Key ID **`4P9JPVB74U`** · service APNs |
| Firebase status | Uploaded to **both** development and production APNs auth-key rows (2026-11-28) |
| Force-quit smoke | **2026-11-28** — Inject iPhone (`00008030-…`); current FCM build via `flutter run --release`; `node functions/scripts/smokeFcmPush.js <uid>` → `{ ok: true, sent: 1 }` after process kill. TestFlight **63** predates FCM — use a build that includes `FcmPushService`. |
| Console | [Cloud Messaging settings](https://console.firebase.google.com/project/gudgide/settings/cloudmessaging) |
| Smoke script | `cd functions && node scripts/smokeFcmPush.js --list` then `node scripts/smokeFcmPush.js <uid>` |

### Upload checklist

1. **Apple Developer → Keys** → [https://developer.apple.com/account/resources/authkeys/list](https://developer.apple.com/account/resources/authkeys/list) (team `69Q8G9XLBL`).
2. Create a key with **Apple Push Notifications service (APNs)** enabled — or reuse an existing org APNs key.  
   Do **not** use an App Store Connect API key from `~/.appstoreconnect/private_keys/` unless that same key also has APNs enabled (ASC API keys and APNs keys are different products).
3. Download the `.p8` once (file is typically `AuthKey_4P9JPVB74U.p8`). Store it outside the repo (never commit).
4. Firebase Console → **Project settings → Cloud Messaging → Apple app configuration** for GudGuide iOS → **Upload** under **APNs Authentication Key** (not Certificates).
5. Upload the **same** `.p8` to **both** development and production auth-key rows. Enter:
   - **Key ID:** `4P9JPVB74U`
   - **Team ID:** `69Q8G9XLBL`
   - **File:** `AuthKey_4P9JPVB74U.p8`
6. **Verify** on a real iPhone (Simulator is unreliable): sign in → allow notifications → force-quit GudGuide → trigger an `@mention` / reply from another account → confirm shade banner + badge.

Design reference: [design/notification-center.md](./design/notification-center.md) § FCM / APNs.

## iOS device debug (wireless)

`flutter run` on a physical iPhone (e.g. Tangarine Ltd wireless) can fail with:

- `Timed out waiting for CONFIGURATION_BUILD_DIR to update` — Flutter fell back to **Xcode UI automation**. Keep `flutter.config.enable-lldb-debugging: true` (Xcode 26+) so CoreDevice+LLDB is used instead. If you still hit this, **Quit Xcode** (`killall Xcode`) and re-run, or use USB.
- `Unable to launch … because the device was not, or could not be, unlocked` — unlock the phone (passcode/Face ID) and keep it awake during install.
- Dart VM Service not discovered — allow **Local Network** for gudgide (Settings → gudgide → Local Network). Source `ios/Runner/Info.plist` declares `NSLocalNetworkUsageDescription` + `_dartVmService._tcp`. If the prompt never appears, delete the app and re-run so iOS asks again.

Quick recovery:

```bash
./tool/ios_wireless_run.sh <UDID>
# or:
killall Xcode 2>/dev/null || true
xcrun devicectl device info lockState --device <UDID>
flutter run -d <UDID>
```

## Patch cadence
- Weekly dependency review (`flutter pub outdated`)
- Security rules review before enabling production PII (ICO/DPIA gate)
- Firebase Functions: redeploy after RAG corpus updates
- **RAG / Document Control:** ISO tiers on live KB — Tier 1 regulatory (7d, HITL on change), Tier 2 partner (30–90d, HITL if price jump >15%), Tier 3 evergreen (180d, quarterly top-50 audit). Fields: `isoTier`, `versionNumber`, `ownerId`, `approvedBy`, `nextReviewDate`, `contentHash`, `status`. Legacy ceiling: `RAG_FRESHNESS_DAYS` (default 90). Bootstrap: `cd functions && npm run seed:corpus` (and `npm run seed:directory`). Daily **corpus watcher** (`watchCorpus`, Cloud Scheduler) bumps `lastVerifiedAt` or opens HITL — see [design/iso-document-control.md](./design/iso-document-control.md) and [design/ai-verification-cache.md](./design/ai-verification-cache.md)
- **Knowledge audit:** overwrites write prior snapshots to `knowledgeVersions`; export/stream to BigQuery when the chat archive extension path is live (prove “what the AI knew on date X”)
- **Chat hot path:** Firestore messages carry `expireAt` (~30d TTL). Soft-delete only. Lifetime analytics/legal via BigQuery stream + GCS archive — enable Bucket Lock only after DPIA. Design: [design/chat-data-tiers.md](./design/chat-data-tiers.md)
- **Vertex:** Functions use Application Default Credentials on project `gudgide`. **Vertex AI API** (`aiplatform.googleapis.com` / Agent Platform) must be **ENABLED** or `ragChat` falls back to offline mode (`vertex_agent_failed` in Functions logs; response may include `vertexError`). Enable: https://console.developers.google.com/apis/api/aiplatform.googleapis.com/overview?project=gudgide — or `gcloud services enable aiplatform.googleapis.com --project=gudgide`. Defaults: `VERTEX_LOCATION=global`, `VERTEX_MODEL=gemini-3.8-flash` (retired `gemini-2.0-flash-001` / regional 2.5 IDs return 404 and trigger offline). Firebase console: **AI Services → AI Logic** Get started if publisher models still 404 after API enable. Live Google Search grounding is **conditional** (miss/expired TTL), not every request — including Journey companion (always-on Search + JSON mime previously truncated replies at `MAX_TOKENS`).

## Seed commands
```bash
cd functions
npm run seed:corpus      # ragCorpus GOV.UK / NHS / credit
npm run seed:directory   # directoryListings Near Me (UK-wide curated + NG) + Settlement Essentials
# Daily: watchDirectoryListings (06:30 UTC) re-checks allowlisted sourceUrl hashes
npm run seed:partners    # researched ecosystem orgs as unverified partner prospects (dry run; add -- --apply to write)
```

## Cost / platform runbooks (when wired)

| Job | What to check |
| --- | --- |
| Firestore TTL on `messages.expireAt` | TTL policy enabled; archive stream healthy before purge |
| Stream Firestore → BigQuery | Extension/job lag; soft-delete rows present |
| Nightly GCS archive | Export succeeded; retention / Bucket Lock only post-DPIA |
| Corpus watcher (`watchCorpus`) | Scheduler fired; Tier 1 material changes keep the last approved text `active`, set `reviewState: "pending"` and open a plain-English `escalations` / alert email; unchanged → cheap `lastVerifiedAt` bump. Staff act in **Admin → Knowledge reviews** (`approveKnowledgeDoc` / `deferKnowledgeReview`) |
| Knowledge versions | `knowledgeVersions` grows on overwrite; mirrored to BigQuery `gudgide_iso.knowledge_versions` via `onKnowledgeVersionCreated` |
| Topic research (`refreshTopicResearchDue`) | Daily 03:00 UTC; researches up to 8 never-researched or due chat topics with live search into `topicResearch/{tag}`. Failures show as `lastError` in **Admin → Topic research** and retry after 24h. See [design/topic-research.md](./design/topic-research.md) |
| Diaspora brief watch (`watchDiasporaBriefChannels`) | Daily 07:00 UTC; Gemini + Search across `diasporaBriefChannels`, drafts `diasporaBriefings` (`origin: ai_watch`) for **Admin → Knowledge → Briefs**. Staff approve (AI fills next free calendar day — morning 08:00 or evening 18:00 UTC if unset) then `publishDueDiasporaBriefs` dual-writes Lounges (one brief / day, ~20h stagger). Manual: `runDiasporaBriefWatchNow`. See [design/diaspora-lounge-briefs.md](./design/diaspora-lounge-briefs.md) |
| Knowledge GCS export | Nightly `exportKnowledgeArchive` → `gs://gudgide-knowledge-archive/…` (Bucket Lock deferred until DPIA) |
| Vector retrieve | Vertex `text-embedding-004` on `ragCorpus.embedding`; backfill `npm run embed:corpus` or staff callable `embedKnowledgeDocs`. Create the vector index once (CLI currently rejects vectorConfig in `firestore.indexes.json`): `gcloud firestore indexes composite create --project=gudgide --collection-group=ragCorpus --query-scope=COLLECTION --field-config=field-path=embedding,vector-config='{"dimension":"768","flat":"{}"}'` |
| Partner Tier 2 | Callable `partnerUpsertRule` (invited partner user with verified email, or staff). Partner must be `integrating`/`active` with rule pushes enabled; >15% price jump → HITL |
| Partner CRM | **Admin → Partners**. Staff negotiate; only a super admin activates, pauses or ends. Callables `partnerUpsert`, `partnerSetStatus`, `partnerAddNote`, `partnerInviteUser`, `partnerSendRequest`, `partnerTestConnection`; HTTP `partnerWebhook`. Design: [design/partners.md](./design/partners.md) |
| Allowlist | `config/aiAllowlist` domains match product corridors. Seeded with the built-in defaults the first time a partner is activated; partner domains come and go with activation |
| Tier 3 quarterly audit | Staff review top 50 evergreen guides every 90 days |

### Seed / embed / partner curl

```bash
# After ADC reauth:
gcloud auth application-default login
gcloud auth application-default set-quota-project gudgide
cd functions
npm run seed:corpus
npm run embed:corpus   # needs Vertex AI API enabled
```

### Partner secrets (API checks and webhooks)

Keys live only in Secret Manager, named `partner-<something>` (the admin refuses other names). The partner record stores the name, never the value.

```bash
# Create the secret (paste the key when prompted, then Ctrl-D):
gcloud secrets create partner-acme-key --project=gudgide --replication-policy=automatic
gcloud secrets versions add partner-acme-key --project=gudgide --data-file=-

# Let the Functions service account read it (once per secret):
gcloud secrets add-iam-policy-binding partner-acme-key --project=gudgide \
  --member="serviceAccount:771833180978-compute@developer.gserviceaccount.com" \
  --role="roles/secretmanager.secretAccessor"
```

Check the service account in the Cloud Run service for `partnerTestConnection` if reads are refused. For a webhook partner, share the same secret with them out of band; they sign `<timestamp>.<raw body>` with HMAC-SHA256 (protocol in [design/partners.md](./design/partners.md)). The webhook URL is the `partnerWebhook` function URL from `firebase deploy` output.

### One-off: repair Tier 1 sources the old watcher hid from chat

Run **after** the new Functions, rules and app are deployed (an older app would not list the repaired documents in Knowledge reviews):

```bash
cd functions
node scripts/migrateReviewState.js            # dry run: lists what would change
node scripts/migrateReviewState.js --apply    # writes
```

Then trigger the watcher once so pending text is re-fetched cleanly, and have staff approve each source in **Admin → Knowledge reviews**.

**BigQuery audit sample** (after first `knowledgeVersions` write):

```sql
SELECT documentId, versionNumber, reason, archivedAt, sourceUrl
FROM `gudgide.gudgide_iso.knowledge_versions`
WHERE documentId = 'govuk-skilled-worker'
ORDER BY archivedAt DESC
LIMIT 20;
```

**Partner upsert** (signed-in partner/staff via client SDK callable `partnerUpsertRule`):

```js
// fields: partnerId, ruleKey, value, numericValue, summary, sourceUrl
await functions.httpsCallable('partnerUpsertRule')({
  partnerId: 'acme-law',
  ruleKey: 'consultation_fee_gbp',
  value: '150',
  numericValue: 150,
  summary: 'Acme Law initial consult GBP',
  sourceUrl: 'https://partner.example/pricing',
});
```

## Backlog (revenue-gated)
- ISO 27001 / 42001 certification programme
- IAA-regulated adviser partnership contracts (after the Apple App Store gate)
- B2B offering (after the Apple App Store gate)
- Live checkout (Paystack, Stripe, Play Billing) and App Check — iOS Plus IAP already live
- University recruitment referral agreements
- Companies House SIC adds: 85609, 78109, 78300
