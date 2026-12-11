# Workspace — accountability calendar + smart notes + documents vault

**Status:** design lock (implementation epic)  
**Stack:** Flutter + Cloud Firestore + Cloud Functions + Vertex Gemini  
**Shell contract:** [`shell-section-cards.md`](./shell-section-cards.md)

## Goal

Give members a dedicated **Workspace** tab with three peer sections under one primary nav item:

1. A live, month-keyed relocation **calendar** (Journey deliverables + deterministic rule-based deadlines)
2. A structured research **scratchpad** (Smart Notes — ISO-minded PII redaction)
3. A **Documents** vault — curated checklist of high-value papers, one canonical store with pathway segment views, optional Plus consistency checks

## Non-goals

- FCM / paid push for routine reminders (including document expiry FCM)
- Writing into the device Apple/Google Calendar app
- Replacing Journey `TaskWorkspaceSheet` (per-task companion sheet stays)
- Inventing legal cutoffs without `verifiedRules` lead-time fields
- AlloyDB / Vector Search / new cloud vendors
- User-created document folders; separate vaults per Student/Work/Travel
- Required “validation” before upload; new Journey upload stage
- Claiming AI “verified” or “approved” a government document
- Staff browsing member vaults; assisted-application packs (see [assisted-applications.md](./assisted-applications.md))

## Information architecture

Bottom nav: **Chat · Discover · Journey · Workspace · Profile** (+ Admin when present).

**Workspace bottom bar** (Admin / Discover category-bar language): **Calendar** (default landing) · **Goals** · **Notes** · **Documents**.

| Section | Widget | Content |
| --- | --- | --- |
| Calendar chrome | `WorkspaceCalendarChrome` (page background) | Day (default) / Week / Month; month label + streak only (Notes lives in the bottom bar) |
| Falling behind | `AppSectionCard` (conditional) | Rescue CTA → `PlanScreen` |
| Day AI | `WorkspaceDayChatPane` | Day-scoped conversation (`surface: workspace`); collapsed by default — Bot head in the action bar toggles it |
| Agenda | `WorkspaceCalendarSection` (flat, not card-wrapped) | Filter chips (Items · Due soon · Done) then scoped tiles — **no tasks above chips**. Day = selected day; Week = that week; Month = whole month until a day is pinned (tap again to clear). Default filter = Due soon. Pure helpers in `workspace_calendar_agenda.dart`. |
| Calendar actions | `WorkspaceScreen` one-line icon bar | **Bot** (day conversation) · **+** (add task) · **Flag** (arrival target) · **Refresh** — tooltips carry full labels |
| Goals | `WorkspaceGoalsSection` | Path A planning: “Your goals” on scaffold; one card per goal; sticky New goal; tap → tall sheet with clear strategy/notes + check-ins (not ExpansionTile); not immigration advice |

**Goals (Phases 2–3):** `users/{uid}/workspaceGoals|workspacePlans|workspaceCheckins`. Member-owned. Creating a goal can add a calendar check-in (`linkedGoalId` on the manual event; legacy rows match `Goal check-in · {title}`). Cards show progress (sum of check-in `actualValue` vs target) and next/overdue cadence. Detail supports edit, pause/complete/delete, and log check-in; Calendar Goal events offer **Log check-in**. Contingencies are notes fields, not route recommendations. Phase 4 Path B (personalised advice) is **deferred** — refuse + community + IAA register only.

**Notes→Goals backfill:** `functions/scripts/backfillWorkspaceGoalsFromNotes.js` (dry-run default; `--write` to apply). Moves Path A funding/savings *plan* notes into Goals and archives them (`migratedToGoalId` + `archivedAt`). Process `- [ ]` checklists stay in Notes. Idempotent.

**Add / edit / delete:** member writes `source: manual` events (`manual_{id}`) via **+**. Tap any event → Edit (title, due, optional `remindAt`), Delete (confirm), Mark done, or Open Journey when linked. `rebuildWorkspaceCalendar` merges journey + `ai_rule` rows and **preserves** existing manual events plus sticky `remindAt` / title / due overlays so Refresh / arrival-target rebuild does not wipe member edits.

**Reminders:** local OS one-shots use per-event `remindAt` when set; otherwise ~2 days before (critical) or ~12 hours (non-critical). Booking ACT companion asks preferred remind time after stating the default.
| Notes | Embedded Notes body (peer section) | Intro + Scratchpad title on scaffold; **full-bleed note rows** (no outer card); sticky Paste · Save; tap opens tall sheet (view/edit + interactive `- [ ]` checklists); Journey companion auto-adds research notes (deduped by topic/body) — not savings/life goals |
| Documents | `WorkspaceDocumentsSection` | Focus band · KPI tiles · primary actions · segment filter · full-bleed checklist rows (last in bottom bar) |

### Documents UI (not a card pile)

1. `AppSectionIntro` — first-view-only pitch: frustration of needing a paper you forgot → won’t happen again (hides after first open)
2. Focus band — vault readiness progress (“N of M ready”)
3. Bento KPI tiles — Missing · Ready · Needs re-check (tap filters); **Expiring soon** chip when any vault `expiresAt` is ≤30 days out
4. Primary strip — **Add document** · **Check names and dates** (Plus)
5. Segment bar — All / Shared / Student / Work / Travel (pathway-driven; only applicable segments)
6. Passport strip on **All** and **Travel** (single Add → any country → upload; delete supported) — see [`digital-passports.md`](./digital-passports.md)
7. Licences strip on **All**, **Travel**, and **Shared**; National IDs strip on **All** and **Shared** — see [`digital-id-cards.md`](./digital-id-cards.md)
8. Checklist body — scaffold titles + **full-bleed rows** (Journey Stages exception style); per-row Add for catalog items
9. Top **Add other** — custom labelled paper + category (Shared/Student/Work/Travel); tall near-full-height sheet
10. `AppSectionCard` only for consistency-check results and optional help

### Document segments (views over one vault)

| Segment | When shown |
| --- | --- |
| All | Always |
| Shared | Always (identity / status papers) |
| Student | Always (view over one vault) |
| Work | Always (view over one vault) |
| Travel | Always |

Default segment = Student or Work when that is the member’s pathway; else Shared. Uploads from Journey, Profile, or Documents stay in the same vault and appear in Ready (list or grid) with full-screen view + system share.

A passport may appear under Student, Work, and Travel via **tags** — never duplicate uploads.

**Digital passport books (Travel):** UK and Nigeria booklet experiences (passport-shaped strip, Pages + Flip book, sample → upload) are specified in [`digital-passports.md`](./digital-passports.md). Full-book pages live under `users/{uid}/digitalPassports` — separate from the Profile bio identity tile.

**Digital ID cards (licences + national IDs):** Card-shaped strips (front/back sample → upload, Pages + card flip; NINO is one page) are specified in [`digital-id-cards.md`](./digital-id-cards.md). Copies live under `users/{uid}/digitalLicences` and `users/{uid}/digitalNationalIds` — separate from Profile UK ID / NIN verification tiles.

### Profile identity link

Profile identity tiles remain the verification store. Documents **reads** Profile passport/NIN/UK ID presence for Shared checklist items and deep-links to Profile to complete them. Documents does **not** create a second identity Storage path.

## Firestore

Owner-only under `users/{uid}`:

| Path | Shape |
| --- | --- |
| `workspaceCalendar/{yyyy-MM}` | `events[]`, `updatedAt`, `schemaVersion` |
| `workspaceNotes/{noteId}` | `body`, `topic`, `tags[]`, `links[]`, `piiRedacted`, timestamps |
| `workspaceDocuments/{docId}` | Checklist-linked vault rows (see below) |
| `workspaceMeta/state` | target sync + **Functions-owned** streak / miss / fallingBehind |

### Calendar event

```
{
  id, title, dueAt (ISO), source: journey|ai_rule|manual,
  journeyTaskId?, ruleKey?, status: pending|done|missed,
  critical: bool, colorState: normal|missed|done,
  remindAt?: ISO (optional local-reminder override; omit = default lead),
  notes?: string (member context; sticky across rebuild / Journey mirror)
}
```

**Task tap:** detail-first sheet (status, due, reminder, source, Journey stage/step when linked, notes) then Edit / Mark done / Open Journey / Delete. Add/Edit includes optional notes.

### Workspace document

```
{
  checklistItemId, title, sectionTags: string[],
  status: uploaded | needs_recheck,
  storagePath, downloadUrl, contentType,
  journeyTaskId?, profileField?,
  memberPurpose?, memberPurposeNote?,
  expiresAt?, lastCheckAt?, lastCheckSummary?,
  createdAt, updatedAt, schemaVersion
}
```

**Media:** Images, PDF, and short video (~9 MB client / ~12 MB decoded server budget). Capture sheet (same five rows everywhere): Scan · Take photo · Record video (≤45s) · Choose from gallery (images/video) · Choose a file (PDF). Chat / Journey paperclip and Documents upload all land in the Workspace Documents vault — browse and open from the Documents UI. Video opens/shares via the device player — no in-app video_player dependency in v1. OCR / `analyseWorkspaceDocument` remains image/PDF only; for video the companion uses `memberPurpose` / `memberPurposeNote` from `list_workspace_summary`.

**Add other:** typed name + Shared/Student/Work/Travel section + required purpose chips (`application_evidence` | `housing_inventory` | `identity_status` | `study` | `work` | `travel_prep` | `other`) + optional what-for note. Purpose lands on the vault row so Documents and AI know what the custom file is for.

**Missing** is computed: catalog item with no doc and no satisfied Profile link.

Statuses at checklist level: `missing` | `uploaded` | `needs_recheck`. Replacing a doc or changing pathway can set `needs_recheck` when a prior consistency check exists.

### Scheduling rules

Extend `verifiedRules/{id}` with optional:

- `leadTimeDays` (int)
- `anchor`: `arrival` | `visa_submit` | `intake`
- `critical` (bool)
- `appliesToPathways` (string[])

**Deterministic plot:** `dueAt = targetArrivalAt - leadTimeDays`. Vertex may explain; it must not invent cutoffs.

Journey “sprint” on the calendar = **active stage tasks with a confirmed due**
(`completedAt`, or a future explicit Journey `dueAt`) — never hash-invented
placeholder dates. Pending stage work stays on Journey until the member
schedules or completes it. Arrival **`ai_rule`** rows still plot when
`targetArrivalAt` is set.

Also on `journeys/{uid}`: `targetArrivalAt` (Timestamp) + existing `targetRelocationLabel`.

## Security / ISO

1. **Workspace Notes are private (owner-only).** Personal details are kept — PII stripping belongs to **public community chat**, not the scratchpad.
2. Callable `organizeWorkspaceNote` (Gemini Flash) tags topics and extracts URLs; it must **not** redact personal details from private notes.
3. Clients may update `workspaceMeta` target fields only; **cannot** write `consistencyStreak`, `streakPaused`, `criticalMissCount`, `fallingBehindAt`.
4. Document uploads go through Admin callable `uploadWorkspaceDocument` (EXIF strip / size discipline); owner-only Firestore on `workspaceDocuments`.
5. Offline: Firestore persistence (already enabled in `main.dart`).

## Cloud Functions

| Callable | Role |
| --- | --- |
| `rebuildWorkspaceCalendar` | Merge Journey tasks + rule lead times into month docs; mark missed; update momentum meta |
| `organizeWorkspaceNote` | Flash: topic, tags, link list; keep personal details (private notes) |
| `applyWorkspaceAction` | Confirm or discard a pending AI Workspace proposal |
| `uploadWorkspaceDocument` | Store bytes under `users/{uid}/workspaceDocs/{docId}/…`; upsert Firestore row |
| `checkWorkspaceDocumentConsistency` | Plus-gated Flash: name/DOB/ID diffs only — never “approved” |
| `analyseWorkspaceDocument` | Plus-gated + AI consent: `read_fields` (OCR suggest holder/expiry) or `understand` (open Gemini-style read of any vault PDF/image; checklist slot ≠ kind). `lease_review` is a `housing_lease`-slot alias. Confirm-before-write on the client. Path A — never authenticity / “approved” / “you should sign” |

### Chat / Journey companion tools

| Tool | Behaviour |
| --- | --- |
| `list_workspace_summary` | Read-only month events + recent notes + goals + **Documents vault rows** (checklist / section tags / hasFile / contentType / memberPurpose / memberPurposeNote / lastCheckSummary) |
| `analyse_workspace_document` | Path A `read_fields` or `understand` (open read; prefer); `lease_review` = housing_lease alias; Plus + AI consent + allowance |
| `propose_workspace_action` | Default **propose** (Confirm UI). Ops: calendar events, `add_note` / `update_note` / `delete_note`, `add_goal` (Path A savings/life targets → `workspaceGoals` + plan), and `update_document` (retag checklist / sectionTags). `userExplicitlyRequested=true` when the member clearly asked this turn, or on Journey for durable research notes / co-created goals — then apply immediately. Never route savings goals through `add_note` |

Pending proposals: `users/{uid}/workspacePending/{id}` (Functions write; owner read). Flutter: `WorkspaceActionCard`.

### Journey bridge

`submit_file` still sets `attachedFileUrl` on the Journey task and stores under the Relocation vault path. When the task maps to a checklist item, it also **upserts** `workspaceDocuments` (same download URL). One logical store from the member’s view; doors: Documents tab, Journey Draft upload, and **Reply here / chat paperclip** (`JourneyChatDocumentAttach` → capture-first: Upload document → capture → Save to Documents → `uploadDocument`). Documents tab keeps category-then-capture because the checklist row is already chosen.

Stage 3 task `s3-documents-vault` explicitly steers members to Workspace → Documents (`workspace.documents` chip) and requires a confirmation that important papers are saved digitally before the step completes.

## Reminders

- **Mobile:** `flutter_local_notifications` from month events; honour `notificationsEnabled`
- **Web:** in-app due chips only (no FCM)
- **Document `expiresAt`:** member sets on upload or from the document viewer
  - Documents row chip + **Expiring soon** filter (≤30 days or already expired)
  - Mirrors a manual Calendar event (`doc_expiry_{docId}`, survives rebuild)
  - **Mobile:** daily local OS reminder at 09:00 in the last 30 days (and after expiry until the date changes); one early nudge ~90 days out
  - Reminder tap → `workspace.documents` (no FCM)

## Document analysis (assistive)

- After upload (Plus + AI consent): callable `analyseWorkspaceDocument` mode `read_fields` reads the image/PDF and **suggests** holder name, DOB, document number, and `expiresAt`
- Member sees **Confirm extracted details** (Accept / Edit / Skip) — nothing is written until Accept
- Manual expiry dialog remains the fallback when OCR finds nothing or the member is not Plus
- **Housing lease / tenancy** (`housing_lease`, Journey `s3-housing-lease` **Get written terms for AI red-flag check**): **conversation-only**. Overseas advance-fee search safety is `s3-scam-housing`. Stage 4 `s4-housing` is **Move-in day pack** (not lease review). There is no Review lease button and no client auto-review. Prefer **attach from Reply here** (paperclip) so the file lands in Documents without leaving chat; Documents section still works. **Freedom + coaching:** checklist id is a filing slot only. When the member says they uploaded — after `[JOURNEY_DOCUMENT_ATTACHED]` — or `list_workspace_summary` shows a vault file — the guide calls `analyse_workspace_document` mode `understand` (open multimodal read of the bytes, same freedom as Gemini chat). Returns `reading` plus `documentKind` / `isWrittenTerms` / `neededDocument`. Coach then names wrong-type paperwork, advises on that form, still asks for real draft AST/tenancy/offer/holding-deposit terms, and does **not** complete the ACT on application-only; only written terms get a full red-flag framing. Ask-only Private AI / staff support pointer (not legal sign-off). Documents vault keeps OCR confirm only. Persists `lastCheckSummary` / `lastDocumentKind` / `lastIsWrittenTerms`
- Never claims authenticity, legal approval, or that the member should/should not sign
- Human advisor lease checkpoint stays behind `FeatureFlags.advisors` (off for App Store Path A; tracked as `[After Apple gate] Human lease / tenancy support`)

## Consistency check (assistive)

- UI label: **Check names and dates** (not “validation”)
- Save first; check is optional (post-upload offer + primary strip)
- Plus-gated; human-readable diffs; disclaimer that this does not confirm authenticity or replace official checks

## Gamification + revenue

- Consistency streak on `workspaceMeta` (Functions): check off calendar tasks on time + weekly notes activity
- Missed deliverable → event red + streak pause
- `criticalMissCount >= 2` → falling-behind banner → reset dates and ask the guide to re-plan (advisor path hidden in v1; `PlanScreen` for plans)
- Document checks included on Plus (see [pricing-and-billing.md](./pricing-and-billing.md))

## Related

- [`../architecture.md`](../architecture.md)
- [`digital-passports.md`](./digital-passports.md)
- [`journey-curriculum.md`](./journey-curriculum.md)
- [`community-trust-gamification.md`](./community-trust-gamification.md)
- [`iso-document-control.md`](./iso-document-control.md)
- [`account-deletion.md`](./account-deletion.md)
