# Assisted applications — ID pause, subscribe-first, guided registration

**Status:** Proposed — design only (no code, no new dependencies). **Deferred until after the Apple App Store gate** (paid assisted services are hidden in v1; see [pricing-and-billing.md](./pricing-and-billing.md)). B2B is a future goal after the same gate.  
**Stack:** Flutter + Cloud Firestore + Cloud Functions + Vertex Gemini  
**Related:** [architecture.md](../architecture.md) · [workspace.md](./workspace.md) · [journey-curriculum.md](./journey-curriculum.md) · [account-deletion.md](./account-deletion.md) · [notification-center.md](./notification-center.md)

## Goal

1. Stop members who have no passport or national ID yet from hitting a dead end ("Saved for later").
2. Offer a paid service where gudgide helps members complete online registrations together, then plans and schedules the physical steps.
3. Keep a clear record of what was done, on the member's profile, without putting their accounts at risk.

## Summary of decisions

| Idea | Decision | Why |
| --- | --- | --- |
| Save progress when ID is missing | **Build first** | Low risk, fixes a real dead end |
| Ask the member to subscribe first | **Yes, but not at the pause moment** — see below | Paywall at the point of friction raises drop-off |
| "Gather everything first" check | **Build** | Cuts failed applications and wasted fees |
| AI opens the site and fills it in for the member | **Not at launch.** Build a guided co-pilot; gate autonomous filling per service | Terms of service, security, legal, and platform limits — see section 4 |
| Store the site username **and password** on the profile, visible to admin | **No** | Account-takeover and insider risk; see section 6 |
| Store what was done, reference numbers, receipts | **Yes** | Safe, useful, auditable |
| Help the member write a note of what was done | **Yes**, reuse Workspace notes | Already built, already PII-masked |

## 1. Saved for later (the pause)

"Paused" is an internal name. The member sees **Saved for later**.

- Triggered by an explicit choice ("I don't have my ID yet"), not by the AI guessing. The transition is deterministic; the AI only phrases the conversation.
- Copy is fixed and reviewed; the AI does not improvise the "why" text. Draft (British English, corridor links to be added and checked, legal to approve):

  > **Let's get your ID sorted.** No problem. If you haven't got your passport or national ID yet, now is a good time to apply. Moving abroad involves a lot of paperwork, and starting early will save you time later.
  > **Why we ask:** we check ID to reduce fraud and help keep the community trustworthy; most visa applications and international travel need a valid passport.
  > **Next steps:** apply on your country's official government website; we will save your place (only say this once resume and retention are built); come back when you have it, upload a clear photo, and carry on where you stopped.
- Shape on `users/{uid}` (Functions-owned except the opt-out):

```
onboarding: {
  status: "awaiting_identity_document",
  pausedAt, resumeStep,
  reminderSentAt, remindersOptedOut
}
```

- One reminder after 14 days, at most one more later, then stop. A daily scheduled function (same pattern as `processScheduledAccountDeletions`) sends it, sets `reminderSentAt` in the same step so retries cannot double-send, and also writes an in-app notification.
- Reminder content is about their own application only. No marketing. Legal confirms the email basis.
- **Retention:** a paused profile is anonymised after a fixed period (owner decision, see open decisions), disclosed to the member, using the existing account-deletion path.
- Do not lock everything. Paused members keep learning content and any identity steps they can already complete. Only document-dependent actions wait.
- Always give a human route for "I can't get an ID at all" (advisor / support). The pause must never be a trap.

## 2. Subscribe first

Recommended placement: **free** pause and ready-check, then offer the paid **Assisted registration** service when the member has a concrete task to do (for example "register for X").

Reasons:
- Asking for payment at the exact moment someone is blocked looks like a penalty, not help.
- A subscription for a service we cannot yet deliver reliably is a refund and trust risk.

Facts to respect:
- `lib/services/payments.dart` is a stub (`ready_for_sdk`). There is no live checkout, so subscribing needs a real UK (GBP) and Nigeria (NGN) payment integration first. That is its own task.
- App-store rules differ for in-app digital features and for real-world services. Confirm current Apple and Google policy before choosing in-app purchase or external checkout.
- UK consumer law applies to subscriptions (pre-contract information, cooling-off, easy cancellation). Counsel to review.

Suggested copy shape: "We can do the online registrations with you, then plan and guide anything you need to do in person." Say what is included and what is not (we guide; you confirm and submit).

## 3. Assisted registration — three tiers

| Tier | What happens | Who acts on the government site | Launch? |
| --- | --- | --- | --- |
| **A. Guided co-pilot** | AI walks the member through each screen, explains each field, and gives a ready-to-copy data sheet. Optional voice later. | **The member**, in their own browser or app | **Yes** |
| **B. Assisted fill** | In an in-app webview (mobile only), AI proposes a value for a field; the member taps to confirm each fill. | Member confirms every fill; member submits | Later, per approved service |
| **C. Autonomous agent** | AI logs in, reads screens, and enters data alone | AI | **No** — only for a service with written permission or an official partner/API route |

### Ready check (before any tier)

For each service, a short checklist of exactly what the member must gather: documents, photos, reference numbers, an email address and phone for codes, a payment method, and anything physical. The member ticks items; nothing starts until the list is complete. Service definitions are data (title, official URL, requirements, steps, who may submit), reviewed per service and per corridor — no free-form AI claims about requirements; cite official sources.

### Always done by the member

Identity checks and liveness, one-time codes, payments, and the **declaration or statement of truth**. The member makes these, not us.

## 4. Why not an autonomous webview agent at launch

- **Terms of service:** many government services restrict automated access or third-party submission. This must be checked per service, in writing, before any tier B or C.
- **Platform:** Flutter web cannot embed most government sites; they block framing. A webview exists only on iOS and Android. A server-side remote browser would appear as a datacentre client, which these sites often flag, and would clash with our own strict VPN stance for members.
- **Hurdles:** CAPTCHAs, one-time codes, and liveness checks are designed to stop exactly this.
- **Accuracy and liability:** a misread field can cause a rejected application or a lost fee, and a false statement on a government form is the applicant's responsibility. Autonomous entry makes errors harder to catch.
- **Privacy:** reading screens means sending pages that contain personal data to a model provider. That needs a DPIA, a processor review, and a retention decision.
- **Regulation:** in the UK, giving immigration advice or services is regulated. Visa-related assistance may need OISC registration or an exemption. Counsel decides what tier A/B may cover. The existing advisor checkpoints (HITL) are the safer route for visa steps.
- **Platform stack:** voice (speech in/out) and any webview-automation package are new dependencies and need explicit owner approval.

## 5. Records on the profile

Owner read/write on safe fields; Functions write status changes. Admin sees **metadata only**.

`users/{uid}/applications/{applicationId}`:

```
{
  serviceId, serviceTitle, officialUrl,
  status: "ready_check" | "in_progress" | "submitted" | "completed" | "needs_attention",
  startedAt, submittedAt, completedAt,
  referenceNumber?,          // only if the member chooses to record it
  accountEmailHint?,         // optional; never the password
  activity: [ { at, actor: "member"|"ai", summary } ],
  vaultFileIds: [],          // receipts, confirmation pages
  noteId?                    // link to the Workspace note
}
```

- Receipts and confirmations go to the existing Relocation vault.
- Included in account deletion and anonymisation (extend the erasure map when built).
- Activity log entries are plain-language summaries ("Created account", "Entered address") with no ID numbers.

## 6. Credentials policy

- **Do not store government-site passwords at launch.** Not on the profile, not in an admin-visible field, not in logs.
- Why: one breach or one misused admin permission would expose members' government accounts, which is far worse than losing a gudgide login. Sharing credentials also often breaks the site's own terms. The repo has no per-user key infrastructure (per-user DEK crypto-shredding is listed as out of scope in account-deletion.md).
- Instead: the member saves the password in their own password manager. The app records **that** an account exists, which email was used (optional), and when.
- If the owner later insists, the minimum bar is: client-side encryption or per-user envelope keys, never rendered in any admin UI, reveal only to the member after re-authentication, every access logged, included in erasure, and approved by the DPIA. Treat that as a separate, security-reviewed task.

## 7. Notes

Reuse `users/{uid}/workspaceNotes` (see workspace.md).

- At the end of each application, the AI drafts a "What we did" note from the activity log: service, dates, steps done, reference number if recorded, what is still to do.
- Default to **propose then confirm** (the existing `propose_workspace_action` behaviour). The member edits and saves.
- Existing PII masking applies (client regex plus `organizeWorkspaceNote` re-redaction). Passwords and full ID numbers must never reach a note.

## 8. Physical steps

- Each in-person step becomes a Journey task and a Workspace calendar event (`source: journey` or `ai_rule`), with lead times from `verifiedRules`, not invented dates.
- AI explains the step and what to bring, using cited official sources. Reminders follow `notificationsEnabled`.

## 9. Delivery slices

| Slice | Content | Depends on |
| --- | --- | --- |
| 1 | Saved-for-later state, fixed copy, resume path, retention rule | Owner: retention period |
| 2 | 14-day reminder (scheduled function, in-app + email) and metrics | Slice 1 |
| 3 | Service catalogue + ready check (data-driven, reviewed content) | Legal: wording |
| 4 | Live payments (GBP / NGN) and subscription state | Owner: pricing, store policy |
| 5 | Guided co-pilot (tier A) + applications records + "What we did" note | 3, 4 |
| 6 | Voice guidance (optional) | Owner: new dependency approval |
| 7 | Tier B for individually approved services (mobile) | Per-service terms review, DPIA |

Tier C is not scheduled.

## Open decisions (owner / counsel)

1. Retention period for paused profiles and applications.
2. Whether any visa-related help is in scope, and OISC status.
3. App-store payment route and subscription pricing per corridor.
4. DPIA scope for screen reading and model-provider processing.
5. Which services are in the first catalogue, and written permission status for each.
6. Whether members may opt in to storing an account email hint and reference numbers.
