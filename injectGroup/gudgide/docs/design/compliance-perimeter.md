# Compliance perimeter (pre-launch register)

**Status:** Product spine shipping for App Store Path A; counsel/DPO sign-offs remain human gates  
**Related:** [account-deletion.md](./account-deletion.md) · [reporting-and-risk.md](./reporting-and-risk.md) · [legal-and-subscriptions.md](./legal-and-subscriptions.md) · [../operations.md](../operations.md) · [../architecture.md](../architecture.md)

Not legal advice. Status columns must be confirmed by counsel/DPO before production launch claims.

## 1. Regulatory perimeter

| Regime | Applies? | Status | Owner | Evidence |
| --- | --- | --- | --- | --- |
| UK GDPR / DPA 2018 | Yes | In scope — product rights desk + erasure | DPO / counsel | ICO registration, RoPA, DPIA, privacy notice |
| NDPA 2023 / NDPC | Yes (Nigeria corridor) | In scope — ops gate | Counsel (NG) | NDPC registration if DCPMI |
| PECR | Yes | In scope — device ID + marketing; cookie banner deferred if no non-essential web analytics in review build | DPO | SDK inventory; Consent Mode only if GA/Ads added |
| Immigration and Asylum Act 1999 s.84 / OISC (IAA) | **Path A** | Critical — v1 is **information-only** | Counsel + product | Copy audit; FeatureFlags.advisors/companyListings false |
| Online Safety Act 2023 | Yes (Community Chat U2U) | In scope | Trust & Safety | Illegal content risk assessment; Community Rules; appeals |
| CRA 2015 / UCTA 1977 | Yes | Counsel review pending | Counsel | ToS unfair-terms audit |
| CCR 2013 / DMCCA 2024 | When Plus billing ships | **Deferred** | Counsel | [pricing-and-billing.md](./pricing-and-billing.md) |
| FCA financial promotion | Partner rates | **Deferred** until companyListings | Counsel | [partners.md](./partners.md) |
| ATOL / ABTA / NCAA travel | Travel partner desk | **Deferred** | Counsel | [partners.md](./partners.md) |
| Employment (ERA, WTR, NMW, pensions) | When UK staff hired | **Deferred** product; checklist in org layer | Ops / counsel | [organization-layer.md](./organization-layer.md) |
| Equality Act 2010 | Yes | Vulnerable customer + safeguarding | Counsel | This doc §4; Help signposts |
| CAP Code / ASA | Yes | Advertising substantiation | Marketing | “Checked against source · date” framing |
| App Store / Google Play privacy | Yes | In scope for submission | Engineering | Public `/privacy`, Privacy Manifest, Data Safety |
| Insurance (PI + cyber) | Yes | Ops launch gate | Ops | Quotes before advice-adjacent features |

## 2. Immigration advice boundary (OISC / s.84)

### Decision for v1 — Path A (information-only)

- No personalised route recommendation (“you should apply under X”).
- AI answers cite published official sources with source + date; refuse “should I apply?” and signpost the OISC/IAA register.
- **Pre-LLM gate:** `functions/lib/pathAIntentGate.js` classifies advice-seeking / distress before Vertex; refusal includes Chat (lived logistics), Feedback (`help.contact`), and Discover essentials — not a route recommendation.
- High-stakes facts ground only on **active** `verifiedRules` / corpus; unsure → official page + community logistics check (not eligibility polling).
- Apple 1.2: **Report this reply** on Chat, Journey companion, and Workspace day AI.
- **Goals** (Workspace): savings/life planning with member-stated numbers only — never eligibility or route advice. Path B personalised advice remains deferred; advice-seeking continues to refuse and signpost community Chat + IAA register.
- “Verified” member-facing label reframed to **Checked against [source] · [date]**.
- Human adviser sessions and partner advice listings stay behind `FeatureFlags.advisors` / `companyListings`.
- Persistent disclaimer: gudgide provides information about published rules; it does not provide immigration advice.

### Path B (deferred)

OISC/IAA registration or regulated partnership, PI insurance, adviser sessions, personalised recommendations — see [assisted-applications.md](./assisted-applications.md) and [legal-and-subscriptions.md](./legal-and-subscriptions.md). Do not enable FeatureFlags until counsel confirms.

## 3. Rights spine (UK GDPR Art 15–22 + Art 19)

| Case type | Member entry | Fulfilment |
| --- | --- | --- |
| Access / portability | Help → Your data & rights | Machine-readable export (JSON); secure download |
| Rectification | Rights form | Profile / CRM correction |
| Erasure | Settings delete (30-day) or admin erase-now | `hardAnonymizeAccount` |
| Restriction | Rights form | `restrictProcessing` flag; pause non-essential use |
| Objection | Rights form | AI consent off; emailNotifications off where applicable |
| Automated-review | Rights form / appeal | Human review of strike/restriction/ban (14-day SLA) |
| Complaint | Rights form | Log + ICO/NDPC signpost |

Also: **Art 19** recipient notification tasks (or documented disproportionate effort); **legalHold** pauses scheduled erasure for linked evidence.

Collections: `accountRightsRequests`, `accountRightsEvents` (PII-free audit). Privilege: `deletions` (rights desk shares the deletions queue privilege) or assigned `safety` for appeals.

DSAR mechanics: 1 calendar month from receipt; +2 months extension with notice in month 1; DUAA clock-stop while awaiting identity/clarification; logged-in request = primary verify; free unless manifestly unfounded/excessive.

## 4. Vulnerable customers & safeguarding (summary)

Immigration applicants are a vulnerable cohort. Staff training covers modern slavery, domestic abuse, destitution, under-18 despite age gate, and mental-health crisis. Response is **signpost + escalate**, not investigate. Helplines are listed permanently in Help. Full protocol: [reporting-and-risk.md](./reporting-and-risk.md) safeguarding appendix.

## 5. Online Safety Act (minimum)

- Illegal content risk assessment (ops doc): [osa-illegal-content-risk-assessment.md](../ops/osa-illegal-content-risk-assessment.md)
- Community Rules prohibit illegal content and member-to-member immigration advice
- Report/block + moderation + appeals (14-day target)
- Children’s access assessment: hard 18+ onboarding gate
- Named Trust & Safety contact for Ofcom (ops)

## 6. Ban retention after erasure — Option A

Retain a **minimal** ban record: keyed hash of identifier + date + reason code (**no** name/email/phone/ID). Lawful basis: legitimate interests (fraud/safety) with LIA. Target retention 2 years, reviewable. Disclose in Privacy Policy. DPO/counsel must sign the LIA before claiming compliance. See [reporting-and-risk.md](./reporting-and-risk.md) §8.

## 7. Ops launch gates (not code)

| Gate | Blocks |
| --- | --- |
| ICO registration (Tier 1 ~£52) + DPIA + LIA sign-off | Production launch claims |
| RoPA + TIAs (UK→US Google; UK↔Nigeria) | Data flows to processors / RECAPTURE LTD |
| Insurance PI + cyber | Advice-adjacent / high-trust launch |
| NDPC registration | Nigeria-corridor marketing |
| ToS CRA/UCTA counsel review | Consumer launch wording |
| Path B OISC | Advisors / personalised advice features |

## 8. Critical path

| Gate | Blocks | Can ship Path A App Store first? |
| --- | --- | --- |
| Path A copy + disclaimers | Misleading “advice” framing | Required |
| Public `/privacy` + Privacy Manifest | Store submission | Required |
| OSA risk assessment + Rules + appeal | Chat as U2U | Required (assessment may be draft) |
| Rights desk + admin erase-now | GDPR honesty vs Privacy Policy | Required |
| Path B / billing / org / partner rates | Those features | Yes — keep FeatureFlags false |
| ICO/NDPC/insurance fees | Ops “launched” claim | Engineering can submit; ops pays in parallel |

## 9. Deferred pointers

| Topic | Doc |
| --- | --- |
| Path B OISC / advisers | [assisted-applications.md](./assisted-applications.md) |
| Partner OISC/FCA/travel DD | [partners.md](./partners.md) |
| CCR / DMCCA / unfair terms | [legal-and-subscriptions.md](./legal-and-subscriptions.md) |
| Employment / RTW | [organization-layer.md](./organization-layer.md) |
| Plus billing UX | [pricing-and-billing.md](./pricing-and-billing.md) |
