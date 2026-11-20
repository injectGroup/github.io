# Phase 7 · Maintenance and Operations

**Phase id:** `sdlc-7-maintenance`  
**Anchor:** `sdlc-anchor-7-maintenance`  
**Canonical ops doc:** [../operations.md](../operations.md)

## Purpose

Operate the live gudgide system: monitoring, support/flagged review path, patch cadence, and a clear backlog for ISO/IAA when revenue unlocks.

## Board cards

| Card id | Focus | Typical status |
| --- | --- | --- |
| `gudgide-ops-monitoring` | Crashlytics / App Check / console health | todo → done when enabled |
| `gudgide-ops-support-path` | Feedback + moderation + HITL ops path | done when documented |
| `gudgide-ops-patch-cadence` | Weekly deps + rules review cadence | done when documented |
| `gudgide-backlog-iso-iaa` | ISO / IAA / SIC partner backlog | todo (revenue-gated) |

## Monitoring

- Firebase Console → `gudgide` (771833180978): Auth abuse, Functions logs, Hosting
- Enable Crashlytics + App Check when production PII risk rises
- Watch moderationFlags / escalations volume after community launch

## Support / flagged review

1. In-app feedback / Email operators → `submitFeedback` → Admin inbox + team@gudgide.com
2. Moderation flags → CS list; 3-strike ban enforcement  
3. HITL escalations → `escalations` collection + staff review  
4. Escalate personalised immigration cases to IAA partners **only when contracted**
5. Partners: staff work **Admin → Partners**; a super admin activates, pauses or ends. Weekly, clear overdue follow-ups (flagged in the list) and re-check regulator registrations before they go stale. Secrets and webhook steps: [operations.md](../operations.md#partner-secrets-api-checks-and-webhooks)

## Patch cadence

| Cadence | Action |
| --- | --- |
| Weekly | `flutter pub outdated`; triage CVEs |
| Pre-PII prod | Firestore rules + ICO/DPIA gate review |
| On corpus change | Redeploy RAG Functions |
| Post-incident | Write blameless note; patch card on board |

## Revenue-gated backlog

- ISO 27001 / 42001 certification programme  
- IAA-regulated adviser partnership contracts (after the Apple App Store gate)  
- B2B offering (after the Apple App Store gate)  
- Live checkout: Paystack, Stripe, Play Billing, iOS IAP; App Check  
- University recruitment referral agreements  
- Companies House SIC adds: 85609, 78109, 78300  
- Live Meet & Greet venues; remittance/cargo/investments (from SRS Won’t)

## Done when (phase operating posture)

- [x] Ops path documented (`docs/operations.md` + board cards)
- [ ] Crashlytics/App Check enabled when owner approves
- [x] ISO/IAA backlog visible as non-MVP todo card
