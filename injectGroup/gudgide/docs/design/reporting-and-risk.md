# Member reports, strike triggers and ban-evasion risk

**Product:** gudgide Community  
**Status:** P0 policy drafted — **owner / DPO / counsel sign-off pending** (sections marked *Draft*)  
**Board:** epic `MIDNnJEDXeCLlej09H8O`; tasks P0 `task-1795007787749` … P5 `task-1795007819147`  
**Related:** [moderation-strikes.md](./moderation-strikes.md) · [account-deletion.md](./account-deletion.md) · [keyword-analytics.md](./keyword-analytics.md) · [../architecture.md](../architecture.md)

Not legal advice. Items that need a lawyer or the data-protection lead are called out; none of them is treated as approved until the sign-off table at the end is filled in.

## 1. Decisions

| # | Decision | Owner call |
| --- | --- | --- |
| D1 | **Provisional strikes stand.** A report-driven strike counts at once (−10 Trust Score, warning only). It tops the staff queue, raises a staff alert if unreviewed at **72 hours**, and **auto-lifts at 14 days** if still unreviewed (Trust Score restored). The member can appeal at any time. | Set at the owner's request; the 14-day lift is an addition the owner can drop |
| D2 | **Strikes never expire.** Only a staff review (appeal or overturn) removes one. Evidence behind a strike is deleted on the retention schedule (section 7); the strike count stays. | Owner |
| D3 | **A ban is chat-only.** It removes community chat, reactions and mentorship messaging. The account, Journey, Discover, Workspace and any paid service stay available. | Owner |
| D4 | **Raw IP address and email are kept in ban evidence** (`bans/{id}`, superAdmin read only), with the hashed forms used for matching. | Owner |
| D5 | **Device identifiers are captured automatically** from P3 (random per-install ID, hashed server side). Not deferred until counsel decides; see section 6 for the PECR risk the owner is accepting. | Owner |
| D6 | **Report-driven strikes** need several *different* qualified members (thresholds in section 4). They can take a member to 2 strikes at most. | Owner |
| D7 | **IP match alone is amber** (staff-visible, no restriction). Red needs a strong signal or a staff-confirmed link. | Owner |
| D8 | **Strike 3 stays automatic only for deterministic rules** (today: R1 contact sharing, already live, staff alerted). Strike 3 that involves any report-driven strike needs a staff decision. P2 revisits R1 once precision data exists. | Proposed |

## 2. Community Rules v1

Every strike and report cites one rule. Rule numbers are what members see in the app (`LegalDocuments.communityRules`); trigger ids are internal.

| Rule | Members see | Trigger id | Severity | How it is detected |
| --- | --- | --- | --- | --- |
| R1 | Keep conversations on gudgide | `contact_exfiltration` | S1 | Pattern on app and server (live) |
| R2 | No scams or upfront-payment requests | `safety.scam_finance`, `safety.scam_housing_job` | S1; repeat or organised = S2 | Keywords (P2) + reports |
| R3 | No fake documents or visa selling | `safety.scam_immigration` | S2 (staff confirms) | Keywords (P2) + reports |
| R4 | No spam or unauthorised promotion | `health.spam` | S1 | Flood and repeat limits (P2) + reports |
| R5 | Be respectful | `health.harassment` | S1 (subjective) | Reports; keywords only queue for review |
| R6 | Do not share other people's personal data | `health.pii` | S4 nudge, repeat S1 | Pattern (P2) + reports |
| R7 | No threats, child-safety harm, sexual exploitation or doxxing | `report.severe` | S2 (staff) | Reports: 1 report hides and alerts staff |
| R8 | Do not impersonate anyone | `account.impersonation` | S1 (subjective) | Reports |
| R9 | Do not evade a restriction with another account | `account.evasion` | S2 (staff confirms) | Risk review (P4) |
| R10 | Do not present personal immigration or legal opinion as advice | `advice.unverified` | S3 review only | Reports + sampling |
| R11 | Do not file false or malicious reports | `report.false` | S1 after a staff finding | Reporter accuracy (P1) |

Severity meanings:

| Severity | Effect |
| --- | --- |
| S1 | Counts as a strike (warning, then final warning, then chat ban at strike 3) |
| S2 | Immediate chat ban, **only after a staff member confirms** |
| S3 | Review only — no automatic effect on the member |
| S4 | Message blocked or nudged, no strike |

## 3. Enforcement policy

- **Evidence:** every action stores a snapshot (message plus 3 either side for reports), the rule id, who or what decided, and the time.
- **Who decides:** automation may hide a message or apply a strike. The one automatic ban is strike 3 from a deterministic rule (R1 today, D8), which staff are alerted to and check afterwards. Every other ban, S2 action, red restriction or "same person" finding is a named staff decision (bans: `superAdmin`).
- **Reporter privacy:** the reported member sees the rule and outcome, never who reported.
- **Review times (targets):** urgent (R7) within 4 hours; provisional strikes and red cases within 72 hours; appeals within 14 days, reviewed by a different person from the original decision.
- **Appeals:** any member can ask in-app support to review any strike, restriction or ban. Overturning restores the strike count, Trust Score and `banned` flag, and clears any risk link made because of it.
- **Provisional strikes (D1):** stand, alert staff at 72 hours, auto-lift at 14 days if still unreviewed.
- **No expiry (D2):** confirmed strikes stay for the life of the account. This makes accuracy and appeal rights more important, which is why the evidence standard and the 2-strike cap on automation exist.
- **Chat-only ban (D3):** `banned` already blocks chat in `firestore.rules` and `assertCanWriteChatRoom`. P4 adds a separate `restricted` state for red cases (posting paused pending review).

## 4. Report thresholds (used from P1, shadow mode first)

| Case | Needed | Result |
| --- | --- | --- |
| Any rule | Weighted ≥ 2.0 from ≥ 2 people | Message hidden pending review |
| R1, R2, R4 (clear rules) | Weighted ≥ 4.0 from ≥ 3 people | Provisional S1 strike |
| R5, R8 (subjective) | Weighted ≥ 5.0 from ≥ 4 people | Provisional S1 strike + priority queue |
| R7 | 1 report | Hide + urgent staff alert, no automatic strike |

Reporter weights: 1.0 default; 1.5 for Silver or above, or more than 70% upheld after 5 reports; 0.5 if under 40% upheld after 5; 0 if linked to the target or other reporters, or account under 7 days old. Limits: 10 reports a day, 7-day counting window, one automatic strike per member per 7 days, automation never above 2 strikes, brigade guard (3 or more reporters within 10 minutes who are new or linked go to staff). The first 30 days run in shadow mode (log only).

Why these numbers: [Stack Overflow](https://stackoverflow.com/help/privileges/flag-posts) auto-deletes at 4 spam or abusive flags and gives new flaggers 10 flags a day; [Discourse](https://meta.discourse.org/t/understanding-post-flags-in-discourse/275) uses weighted flags, 3 unique spam flaggers to silence a new user, and 5 unique flaggers to close a topic. Both are far larger communities, so P5 tunes the numbers from shadow data.

## 5. Risk tiers (used from P4)

| Tier | When | Effect |
| --- | --- | --- |
| Logged only | Weak signal, or IP on a shared network (about 5 or more accounts on one IP) | None |
| **Amber** | Exact IP match with a banned account seen in the last 30 days; or device or similar-email match | Staff-visible and extra logging only; expires after 30 days with no new signal; no restriction and nothing shown to the member |
| **Red** | Strong signal: ID-document hash, verified phone seen in the last 12 months, payment fingerprint; or a staff-confirmed link | Posting paused (`restricted`), mentorship off, reactions not counted, review within 72 hours, neutral member notice with an appeal link |

An IP match on its own can never restrict anyone. Phone numbers are medium strength because carriers recycle numbers. Staff outcomes: confirm same person (S2 ban), clear (the link is suppressed and not raised again), or ask for ID verification.

## 6. Signals and lawful basis (*Draft*)

| Signal | Stored as | Used for | Notes |
| --- | --- | --- | --- |
| IP address | Keyed hash of exact IP and /24 (/56); raw IP **only** in ban evidence (D4) | Amber link, sign-in review | Personal data under [UK GDPR online identifiers](https://ico.org.uk/for-organisations/uk-gdpr-guidance-and-resources/personal-information-what-is-it/what-is-personal-data/what-are-identifiers-and-related-factors) |
| Device identifier (D5) | Random per-install ID generated by the app, sent over TLS, hashed with a secret on the server | Medium-strength link | Not an advertising ID, not hardware IDs, no fingerprinting; reinstall resets it |
| Email, phone, ID number | Keyed hashes (normalised email; E.164 phone; upper-case ID without spaces) | Strong or medium link to a banned person | Raw email also in ban evidence (D4) |
| Sign-in context | Country, network owner, VPN flag, user-agent family, App Check result | Context for review | Existing VPN risk logic reused |

**Lawful basis (UK):** legitimate interests (fraud, abuse and ban-evasion prevention), recorded in the legitimate-interests assessment below. **Device identifier and PECR:** [ICO guidance](https://ico.org.uk/for-organisations/direct-marketing-and-privacy-and-electronic-communications/guidance-on-the-use-of-storage-and-access-technologies/How-Do-the-pecr-rules-relate-to-the-uk-gdpr/) says storing or reading information on a device needs consent unless an exemption applies, and PECR is considered before UK GDPR. Whether "strictly necessary" covers security-only use of an install ID is uncertain. **The owner has decided to capture automatically (D5) and accepts that risk.** Mitigations built in: a plain notice at sign-up and in Terms section 7, use for security only (never advertising), hashed on the server, 90-day retention for people who are not banned, and a link is never red on a device match alone. If counsel later requires consent, P3 switches the notice to an explicit tick box and the capture is gated on it; the rest of the design does not change. Counsel review runs in parallel and does not block P3.

### Legitimate-interests assessment (*Draft*)

- **Purpose:** protect members from scams, harassment and repeat offenders after a ban; enforce published rules. Fraud prevention is a recognised interest.
- **Necessity:** email-only checks are trivially bypassed with a new email, so identity-based and network signals are needed. Data is minimised: hashes for matching, raw IP and email only for banned members, short retention for everyone else.
- **Balancing:** members expect rules and enforcement and are told at sign-up. Effects are graded: amber has no effect; red pauses posting for review; bans are human decisions with an appeal. Shared networks are suppressed so flatmates, families and universities are not caught by IP alone.
- **Draft outcome:** proceeds with these safeguards. Needs DPO sign-off.

### DPIA summary (*Draft*)

| Risk to people | Likelihood | Severity | Mitigation | Residual |
| --- | --- | --- | --- | --- |
| Innocent person linked to a banned person (shared IP, recycled phone) | Medium | Medium | Tiering, shared-network suppression, human review, clear-link, appeal | Low–medium |
| Brigading to trigger strikes | Medium | Medium | Weighted distinct reporters, linked-reporter weight 0, brigade guard, 2-strike cap, shadow mode, auto-lift at 14 days | Low–medium |
| Solely automated decision with significant effect | Low | High | Automation limited to hide and S1 strikes (plus the existing strike-3 ban for R1, staff-checked afterwards, D8); every other ban, S2 and red restriction is a named human decision; appeal on request. Counsel to confirm current Article 22 wording as amended by the Data (Use and Access) Act 2025 | Low |
| Breach of the risk registry | Low | High | Hashes with versioned secret, Functions-only access, raw IP and email superAdmin only, audit of access | Low–medium |
| Over-retention (no strike expiry, raw IP and email in ban evidence) | Medium | Medium | Retention schedule below with outer limit; evidence deleted while the strike count stays | Medium until DPO sign-off |
| Device ID collected without valid consent (PECR) | Medium | Medium | Notice, security-only use, short retention, consent switch ready (D5) | Medium — owner accepted |
| Cross-border handling (UK and Nigeria) | Low | Medium | Nigerian counsel to confirm regulator registration and transfer rules | Open |

## 7. Retention schedule (*Draft — DPO to confirm*)

| Data | Keep for |
| --- | --- |
| Sign-in signal events (hashed IP, device hash, user-agent family) | 90 days |
| Amber links | 30 days after the last matching signal |
| Red case record | Until reviewed, then 12 months |
| Cleared-link suppression (so a cleared person is not re-flagged) | 12 months |
| Report snapshot and case evidence | 12 months after the decision; the strike count stays (D2) |
| Strike count and Trust Score effect | Life of the account (D2) |
| Ban evidence: raw IP, raw email, country, hashes, device hash (D4) | Ban in force plus 12 months after it is lifted; outer limit 6 years from the ban date unless a legal claim is live |
| Appeal records | 12 months after the outcome |

## 8. Account deletion and bans

A banned member can still ask to delete their account. Deleting the account must not clear the ban, or the ban means nothing.

**Option A (recommended for Path A):** retain a **minimal** ban record after erasure — keyed hash of identifier + date + reason code, **no** raw name/email/phone/ID — under legitimate interests (fraud/safety) with a signed LIA; target retention **2 years**, reviewable. Disclose in the Privacy Policy. Until the LIA is signed, keep existing `bans/{id}` fields as designed but treat Option A as the compliance target ([compliance-perimeter.md](./compliance-perimeter.md)).

Policy: on deletion, keep the ban record for the retention in section 7 (moving toward Option A minimisation), and delete everything else under [account-deletion.md](./account-deletion.md). The member is told this in Terms section 7 and Customer Protection section 5, and can still ask for a review.

### Required LIAs (draft — DPO)

| Processing | Basis |
| --- | --- |
| Fraud prevention / ban retention after erasure | LI |
| Moderation / safety | LI |
| Security logging / rate limiting | LI |
| Product analytics (if not consent / DUAA exempt) | LI or consent |
| AI guide | Consent (no LI) |

### Safeguarding appendix

See Help signposts and [compliance-perimeter.md](./compliance-perimeter.md) §4. Escalations for modern slavery / domestic abuse / under-18 / suicidal ideation → helplines + Trust & Safety lead; do not investigate in-app.

## 9. Who is affected, build order, and what P0 changes in the app

- **App (this task):** Terms sections 3, 4 and 7 and Customer Protection section 5 updated; new in-app **Community Rules** document (Help → Legal and the legal footer). The in-app rules do not yet describe member reports; **P1 must add a "Reporting" section** when reporting ships.
- **P3 starts capture** as soon as P0 is signed off, because linking only works with signals captured before a ban.
- Order: P0 → P1 → P2 → P3 → P4 → P5 (P3 can overlap P1 and P2).

## 10. Sign-off

| Item | Owner | Status |
| --- | --- | --- |
| Community Rules v1 and enforcement policy (sections 2–3) | Product owner | Draft |
| Decisions D1–D8 | Product owner | D2–D7 confirmed in chat on 18 Nov 2026; D1 set at owner's request; D8 proposed |
| Legitimate-interests assessment and DPIA | DPO | Draft — not signed |
| Retention schedule | DPO | Draft — not signed |
| Device-ID / PECR position | Counsel | Not started (does not block P3, per D5) |
| Nigeria obligations | Nigerian counsel | Not started |
| Terms and Customer Protection wording | Counsel | Drafted in app; counsel review pending |
