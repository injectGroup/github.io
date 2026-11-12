# GudGuide — Maintenance and Operations

**SDLC:** Phase 7 ops pack — [docs/sdlc/07-maintenance.md](./sdlc/07-maintenance.md) · index [docs/sdlc/README.md](./sdlc/README.md)

## Monitoring
- Firebase Console → project `gudgide` (771833180978): Crashlytics (enable next), Functions logs, Auth abuse
- Hosting URL: https://gudgide.web.app
- App banners show `gudgide` when Firebase init succeeds

## Support path
- In-app feedback → Admin feedback inbox
- Moderation flags → Admin moderation list (2-strike ban)
- HITL escalations → Firestore `escalations` + staff review

## Patch cadence
- Weekly dependency review (`flutter pub outdated`)
- Security rules review before enabling production PII (ICO/DPIA gate)
- Firebase Functions: redeploy after RAG corpus updates

## Backlog (revenue-gated)
- ISO 27001 / 42001 certification programme
- IAA-regulated adviser partnership contracts
- University recruitment referral agreements
- Companies House SIC adds: 85609, 78109, 78300
