# Partner CRM — who we work with, and what that unlocks

**Product:** gudgide Admin dashboard (**Admin → Partners**, **Admin → Knowledge library**)
**Status:** Built; Functions, rules and indexes deploy together
**Parents:** [iso-document-control.md](./iso-document-control.md) · [../architecture.md](../architecture.md)

## What it does

Staff keep one record per organisation: where the relationship stands, who to talk to, notes and links, the agreement, regulator checks, and how (if at all) it connects to gudgide. Staff can negotiate and send a partnership request. **Only a super admin can make a partner live**, which is the step that changes what members see and what the AI may cite.

## Data model

| Path | Who reads | Who writes | Holds |
| --- | --- | --- | --- |
| `partners/{partnerId}` | staff | Functions only | The record (see below). The id is a slug of the name. |
| `partners/{partnerId}/activity/{id}` | staff | Functions only | Append-only history: `created`, `edited`, `note`, `status_change` (`from`/`to`), `outreach`, `api_check`, `invited`. |
| `directoryListings/partner_{partnerId}` | signed-in members | Functions only | Public projection, present only while the partner is `active` with `publicProfile.enabled`. |
| `config/aiAllowlist` | staff | Functions only | Websites the AI may cite. Partner domains are merged in on activation and removed on pause or end; the built-in defaults and hand-added domains are never dropped. |
| `verifiedRules/partner_{partnerId}_{key}` | signed-in | Functions only | Tier 2 rules the partner pushes. Suspended (not deleted) when the partner is paused. |
| `adminInvites/{email}` | super admin | Functions only | `{ role: "partner", partnerId }` for a partner user. |

Partner records never hold secrets. `integration.secretRef` is only the **name** of a Secret Manager secret.

### Partner record

| Group | Fields | Notes |
| --- | --- | --- |
| Identity | `name`, `legalName`, `description`, `category`, `relationship`, `corridor`, `hubs` | `relationship` is `partner`, `listed_resource`, `competitor` or `context`. Only the first two can ever go live. |
| Pipeline | `status`, `statusChangedAt/By`, `nextAction`, `nextActionAt`, `lastContactedAt`, `lastOutreachAt` | `status` is set only by `partnerSetStatus`. |
| People and links | `contacts[]`, `links[]` | Outreach can only go to a saved contact with an email. |
| Agreement | `agreement.type/signedAt/expiresAt/documentUrl/commercialSummary` | |
| Compliance | `compliance.regulator/regulatorNumber/source`, server-set `verifiedAt/By`; `dataVerified` | Immigration advisers and legal services must have a regulator, number and check date before going live. |
| Integration | `integration.mode/apiHosts/healthUrl/secretRef`, server-set `apiStatus/lastCheckAt/lastCheckDetail` | |
| Public face | `publicProfile.enabled/blurb/area/hub`, `aiAccess.citeDomains/mayPushRules` | Take effect only when `active`. |
| Derived | `activationChecklist[]` | Recomputed on every save so the admin shows what is missing without re-implementing the rules. |

Editing the name, legal name or category clears `dataVerified`; changing the regulator or number clears the register check. Both must be ticked again.

## Pipeline

```mermaid
stateDiagram-v2
  [*] --> prospect
  prospect --> contacted
  contacted --> negotiating
  negotiating --> agreed
  agreed --> integrating
  agreed --> active: super admin
  integrating --> active: super admin
  integrating --> agreed
  active --> paused: super admin
  paused --> active: super admin
  active --> ended: super admin
  paused --> ended: super admin
  prospect --> declined
  contacted --> declined
  negotiating --> declined
  agreed --> declined
  integrating --> declined
  declined --> prospect: reopen
```

`ended` is terminal: add a new record to restart a relationship so the history stays honest. `agreed → active` is allowed directly for partners with nothing to integrate.

| Move | Who | Side effects |
| --- | --- | --- |
| Any move except the three below | staff or super admin | Logged in `activity`. |
| → `active` | super admin, checklist complete | Publishes the listing (if the public profile is on), merges cite-domains into the allowlist, resumes rules suspended by a pause. |
| → `paused`, → `ended` | super admin | Removes the listing and the domains, suspends the partner's active rules. |

Side effects run before the status is written and are idempotent, so a failed move keeps the old status and can be retried.

### Activation checklist

All must be true: relationship is `partner` or `listed_resource`; details verified against an official source; at least one contact with an email; for `partner`, an agreement type and signed date; for regulated categories, regulator, number and check date; and, if the public profile is on, a 20–280 character description.

## Outreach

**Send partnership request** (staff). The admin first calls the server in preview mode and shows the recipient and wording; staff can edit the message, then send.

- Recipient must be a saved contact with an email; free-text addresses are rejected.
- Allowed while `prospect`, `contacted` or `negotiating`, for partners and listed resources only.
- One request per partner per 7 days. The slot is claimed in a transaction before sending (so two staff cannot both send) and released if the send fails.
- Sent in the branded gudgide email design, BCC to the team inbox. A successful send stamps `lastOutreachAt`, moves a `prospect` to `contacted`, and logs the message.

## Connecting to a partner's API

**Test connection** (staff) checks the partner's health URL with the key from Secret Manager. Because staff supply the URL and host, the call is locked down:

- https only, default port, no credentials in the URL.
- The URL's host must be in that partner's own `apiHosts`.
- Every resolved address must be public; the check runs on the live connection, so a DNS answer that changes between check and connect cannot reach a private address.
- Redirects are not followed. Eight second timeout.
- `secretRef` must start with `partner-`, so the check can never be pointed at an unrelated project secret such as the SMTP password.
- The secret is read only to build the `Authorization: Bearer` header; it is never stored, logged or returned. The result stored is `ok`, `auth_failed` or `error` plus a short reason.

## Letting a partner push rules

Two routes, both ending in `upsertPartnerRule` (so Tier 2 price-jump review still applies):

1. **Signed in.** A super admin invites a person (`partnerInviteUser`). They sign up with that email and verify it. `partnerUpsertRule` takes the partner id from the invite for their **verified** email, never from their user document, and refuses unless the partner is `integrating` or `active` with `aiAccess.mayPushRules` on. (`users.partnerId` is now Functions-owned in the rules; it used to be client-writable.)
2. **Webhook.** The partner's server posts to the `partnerWebhook` function with an HMAC. Requires `integration.mode = webhook`, a `secretRef`, the same live-and-opted-in checks.

### Webhook protocol

`POST` JSON to the function URL with:

| Header | Value |
| --- | --- |
| `X-Gudgide-Partner` | the partner id |
| `X-Gudgide-Timestamp` | unix seconds; must be within 5 minutes of server time |
| `X-Gudgide-Signature` | `sha256=` + hex HMAC-SHA256, key = the Secret Manager secret, message = `<timestamp>.<raw body>` |

Body: `{ "ruleKey", "value" or "summary", "sourceUrl", "sourceDomain", "numericValue", "country", "topic" }`. Every authentication failure returns the same `401`, so the endpoint does not reveal which partner ids exist. A captured request can be replayed only inside the five-minute window, and a replay re-applies the same value.

## Who can do what

| Action | Staff | Super admin |
| --- | --- | --- |
| Read partners and history | yes | yes |
| Add, edit, note | yes | yes |
| Edit the public listing or AI access of an **active** partner | no | yes |
| Send a request, test a connection | yes | yes |
| Negotiate (prospect → agreed, decline, reopen) | yes | yes |
| Activate, pause, end | no | yes |
| Invite a partner user | no | yes |

## Knowledge library additions

**Admin → Knowledge library** also shows every verified rule, a "Chat uses this" flag on sources and rules (mirrors `isGroundable`: active and verified or approved), the number of live Discover listings, and which websites the AI may cite.

## Grounding fix shipped with this

The corpus watcher used to set a changed Tier 1 source to `pending_review`, which removes it from chat until approved, so most official sources were silently missing from answers. It now keeps the last approved text `active` and tracks the open review in `reviewState: "pending"`. `approveKnowledgeDoc` clears it. `migrateReviewState.js` repairs documents the old watcher left behind. See [iso-document-control.md](./iso-document-control.md).

## Seed data

`functions/scripts/seedPartnerProspects.js` loads the researched ecosystem organisations as **unverified** `prospect` records (competitors and policy context included, never activatable). It adds no emails, people or websites beyond the research list, and does not load the 15 placeholder directory listings. Dry run by default; safe to re-run.

## Due diligence before activation (deferred until `companyListings`)

Path A keeps Discover company/partner contact flows behind `FeatureFlags.companyListings`. Before any advice-giving or rate-display partner goes live:

| Check | Requirement |
| --- | --- |
| Immigration advice | OISC/IAA (or SRA/exempt) registration number on record **and** shown on listing |
| Data processing | DPA / IDTA if personal data shared |
| Insurance | PI where advice is given |
| Complaints route | Partner’s published complaints process |
| Financial rates | Counsel classifies FCA perimeter (credit / insurance / remittance vs travel prices) before display |
| Travel agency | ATOL/ABTA/IATA (UK) or NCAA (NG) as applicable; show registration |
| Listing accuracy | Substantiation file for any “rates” or capability claims (CAP Code) |

See [compliance-perimeter.md](./compliance-perimeter.md).
