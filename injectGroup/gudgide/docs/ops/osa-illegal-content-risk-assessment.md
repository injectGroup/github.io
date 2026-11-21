# OSA illegal content risk assessment (U2U) — stub

**Service:** gudgide Community Chat (user-to-user)  
**Status:** Draft — Trust & Safety / counsel to complete against Ofcom U2U checklist  
**Related:** [compliance-perimeter.md](../design/compliance-perimeter.md) · [reporting-and-risk.md](../design/reporting-and-risk.md)

## Children’s access assessment

- Hard **18+** confirmation at onboarding (`under_18` blocks account creation).
- No child-specific features or under-18 rooms.
- Residual risk: false age declaration — mitigated by identity verification for chat unlock and staff escalation if under-18 indicators appear.

## Priority illegal content (summary)

| Harm area | Likelihood | Severity | Measures |
| --- | --- | --- | --- |
| Fraud / scams / upfront payment | Medium | High | Keywords, reports, strikes, R2 |
| Contact exfiltration / off-platform | Medium | High | R1 automation, flags |
| Threats / CSE / doxxing | Low–medium | Critical | R7 one-report hide + staff |
| Unregulated immigration advice (s.84) | Medium | High | Community Rules; AI refuse + OISC signpost; moderator remove |
| Modern slavery / trafficking facilitation | Low | Critical | Safeguarding signposts; escalate to helplines |

## Proactive technology

Hash-matching for known CSAM not required at current scale; reassess if volume or risk rises. Documented reasoning for Ofcom record-keeping.

## Complaints

In-app report/block; rights type `automated_review` / appeal with **14-day** target SLA; record outcomes in escalations / rights cases.

## Review cadence

Quarterly and on major Chat/moderation product changes. Retain records ≥ 3 years.
