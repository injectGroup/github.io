# Journey stage curriculum

**Product:** gudgide  
**Related:** [architecture.md](../architecture.md) · Journey tab in Flutter

## Purpose

Replace the MVP linear checklist with a **deliverable-driven Journey**: users advance by learning, chatting in the task sheet when needed, submitting proof, and receiving verification. Catalogue copy keeps **one job per surface** (why = purpose; body = unique step content; greeting = short invite).

## Vocabulary (product language)

| Term | Meaning |
| --- | --- |
| **Journey** | The user’s end-to-end relocation + settlement progression |
| **Pathway** | `MigrationPathway` chosen in onboarding (Student, Worker, …) |
| **Stage** | One of seven macro phases (`stage-1` … `stage-7`) |
| **Task** | Micro unit inside a stage (learn → submit → AI verify) |
| **Track** | Optional branch inside a stage (e.g. funding track) |
| **Relocation vault** | Stored submissions (files + text) under Cloud Storage |
| **Relocation dossier** | Live portfolio of Journey progress; invite others on-platform (advisor / family / partner). Markdown export is secondary for offline / non-users |
| **Advisor checkpoint** | Paid HITL gate before irreversible actions |

Do **not** use external program branding or borrowed lifecycle jargon in UI, code, or docs.

## Seven Journey stages

| Id | Title | Notes |
| --- | --- | --- |
| `stage-1` | First steps to travelling and living abroad | Pathway-specific |
| `stage-2` | Capital, funding and credentialing | Pathway-specific; funding **tracks** |
| `stage-3` | Application, visa and pre-departure | Includes **Advisor checkpoint: pre-visa** |
| `stage-4` | First 90 days | Unlocks after `arrivedAt`; shared settlement |
| `stage-5` | Career acceleration and income growth | Shared |
| `stage-6` | Cross-border life and family | **Education only** (no remittance product) |
| `stage-7` | Diaspora wealth and trade | **Education only** (no invest/trade marketplace) |

Stages 6–7 are interactive learn/submit education after Stage 5. Live remittance, cargo, and home-country investment **products** stay **Won’t** per SRS.

## Task kinds

| Kind | Behaviour |
| --- | --- |
| `learn` | Short briefing; mark verified after acknowledge |
| `submit_text` | Reflection / plan text → AI audit |
| `submit_file` | Upload to Relocation vault → AI audit |
| `calculator` | Structured inputs (budget / runway) → may set a **track** |
| `advisor_checkpoint` | Opens Plan / HITL; does not auto-verify |

## Tracks (examples)

- `funding_track`: `self_funded` \| `capital_sponsorship`
- `career_track`: `corporate_clinical` \| `side_hustle` (Stage 5)
- `arrival_track`: `solo` \| `family` (Stage 4)

Tracks are stored on `journeys/{uid}.selectedTracks` and filter which catalog tasks appear.

## Corridor + destination scope

`JourneyTaskDef.corridorScope` is `all` (default) or a `Corridor` name (`nigeria`, `uk`). Origin-country steps (NIN–passport link, certificates, visa-centre appointment) therefore never reach UK-corridor members. A `null` corridor keeps every corridor-scoped task (tests, anonymous previews).

`JourneyTaskDef.destinationScope` is `GB` (default for the legacy UKVI catalog), `NG`, or `all`. `JourneyCatalog.tasksFor(pathway:, corridor:, destinationCountry:, selectedTracks:)` drops tasks that do not match. A null/empty destination is treated as **GB** so existing members keep UK Journey behaviour. Destination NG ships an end-to-end pack (`s*-ng-dest-*` / `s*-ng-citizen-*` / UK-origin `s*-uk-*` helpers) across Stages 1–7 — registration/prep → funding → entry/arrive → first 90 days → career → family education → wealth education.

## Gap tasks (31 learn / submit steps)

Added to close the gaps between the curriculum and the full diaspora journey. All are `learn` except `s1-students-school-apply` (`submit_text`). Copy never hardcodes fees, thresholds or dates — it points to the current GOV.UK rule instead.

| Stage | New task ids |
| --- | --- |
| 1 | `s1-scam-visa-fraud`, `s1-data-protection` (early, before school apply / agent payments), `s1-students-atas`, `s1-workers-dbs`, `s1-students-school-apply`, `s1-sponsorship-edge-profile` (Worker-only; Student sponsorship moves to Stage 5), `s1-ng-nin-passport-link`, `s1-ng-certificates` |
| 2 | `s2-translations` (before PoF / funding evidence), `s2-workers-salary-threshold`, `s2-students-maintenance-period`, `s2-sponsorship-grants` |
| 3 | `s3-tb-test`, `s3-ng-visa-appointment`, `s3-scam-documents`, `s3-documents-vault`, `s3-visa-decision` (interview/decision before housing), `s3-scam-housing` (before search), `s3-housing-lease` (written-terms AI + RTR before FX), `s3-deposit-protection` (know schemes before pay); NG: `s3-ng-dest-scam-agents` before temp housing / flights |
| 4 | `s4-mobile-phone`, `s4-utilities`, `s4-council-tax`, `s4-tenancy-rights` (confirm scheme after keys), `s4-scam-housing-job` (week-one refresh), `s4-tv-licence`, `s4-driving-licence`, `s4-dentist`, `s4-scam-remittance` (scam-refusal only — no provider brand pick) |
| 5 | Student work pack before payroll; `s5-payslip` before `s5-tax-code` / `s5-pension`; `s5-self-assessment` |
| 6 | Family briefing before sponsor/ILR worksheets; `s6-remittance-edu` immediately before `s6-remittance-comparison`; `s6-child-benefit`, `s6-school-transition`, `s6-scam-investment` |

The copy of five existing tasks was extended instead of duplicated: `s1-innovator-endorsement`, `s3-workers-cos`, `s3-students-cas`, `s4-financial-rails` (and Stage 3 landing logistics later split into `s3-flights-book` / `s3-landing-cash` / `s3-tb-test`).

Rules kept: every id starts with its stage prefix (`s1-…` is the Free-tier write rule in `firestore.rules` and `functions/lib/aiQuota.js`); stage 1 stays Free, stage 2+ stays Plus.

### Existing members

New tasks **gate stage completion**. `_mergeMissingTrackTasks` adds them on load and `repairJourneyStageStatuses` reopens a stage that was Completed but now has an unverified task. Stage 4 grows from about 8 to about 17 tasks.

### Tier 1 content review

Visa, tax and benefit copy is ISO Tier 1 ([iso-document-control.md](./iso-document-control.md)): staff review before it is treated as released.

## Chat topics

Chat `#topics` map to stages and tasks: see [chat-tagging.md](./chat-tagging.md).

## Advisor checkpoints

1. **Pre-visa** (Stage 3) — before non-refundable visa fees  
2. **Lease / job contract** (Stage 4 advisor checkpoint) — **deferred** behind `FeatureFlags.advisors` / Apple gate; Path A uses Stage 3 `s3-housing-lease` AI red-flags + ask-only Private AI support  
3. **Tax structuring** (Stage 5 placeholder; Stage 6 product deferred)

## Firestore

See architecture: `journeys/{uid}` + `journeys/{uid}/tasks/{taskId}`.

## UI IA

- Experience toggle (flag `FeatureFlags.journeyGuidedPath`): **Overview** (default list / canonical route) | **Stages** (JRN-002 guided story lane — member label matches stage rows, not “Chapters”; → existing `TaskWorkspaceSheet`; advance only on verified; Between Stages WaitingBeat; toggle opens ChapterShell — no Overview resume strip). Firestore `experienceMode` values remain `overview` \| `guided`. See [journey-chapters.md](./journey-chapters.md). Member copy in `GudgideJourneyVoice`.
- Header: pathway · corridor; **Share dossier** lives under Actions (invite + link primary; Markdown export secondary)
- Overview intro: active stage title only; optional target relocation label when set (no readiness dump or phase strip)
- Full-bleed expandable stage rows (heading on scaffold): Expand/Collapse stacked above the stage title; status pills: Completed / Active / Locked / Skipped (Unverified) / Coming soon
- Only the active stage expanded by default; veteran / Trailblazer CTA stays on skipped stage rows
- Task workspace: Progress strip → Journey companion (Agency bot) → message / Send → learn auto-complete / Finish briefing (confirm) or Submit for AI verification
- There is **no** `whyItMatters` field. `learnBody` / `openingAsk` are companion LLM fuel only — **never** under-nav sheet chrome

## Flexible entry (Veteran fast-track)

Onboarding asks **Where are you in your Journey?** (`stage-1` … `stage-5`). Prior stages are **Skipped (Unverified)** — not locked forever. Users backfill via “Contribute your experience” to earn **Visa Veteran** / **Trailblazer** and unlock mentorship-style community stage-win sharing.

**Completed** is only for stages whose tasks are all verified. Marking arrived (or a leftover `arrivedAt`) must not stamp Stages 1–3 Completed while tasks stay locked — `repairJourneyStageStatuses` demotes fake Completed and clears stale arrival when the member is still on the pre-arrival curriculum.

## Journey companion

Task workspace opens lean: the Journey is **welcomed once** (overview `openingWelcome`, or a short Journey greeting on the first companion open). Later steps have **no local Welcome / scope dump** — the companion LLM cold-opens with character (callback, curiosity, light humour) via `[JOURNEY_HOST_START]`. Catalogue `learnBody` / `openingAsk` are **LLM fuel only** (never sheet chrome or a canned quiz). Do **not** reintroduce `whyItMatters` or gray purpose/privacy copy under the nav. Persist `companionHostStarted` so reopen does not re-bootstrap. Input label is **Reply here**. Heal strips leftover Welcome/scope/canned asks on later steps before the member has replied. Companion avatar is always the **Agency** circle bot. Opening beats persist on `companionHistory` so reopen does not re-play. Companion never re-asks onboarding/profile fields. Every `submit_text` / `submit_file` task has a `collectFields` contract (`JourneyTaskDef` and/or `journey_collect_fields.dart`); calculators and advisor checkpoints stay empty. The companion may only ask missing keys for **that** task; the server drops out-of-scope extract keys. Already-known `relocationProfile` is injected into Journey, community, and workspace prompts so free chat does not re-interview — community/workspace never persist `relocationProfile` extracts.

**Path A logistics ownership:** volunteered TB / VAC / visa-interview windows persist on `users/{uid}.relocationMilestones` (`provisional` until the member says booked/done). The Journey prompt injects a WORKING LOGISTICS PLAN and may open with one short bridge beat on time-sensitive provisional items, then return to this step. New provisional windows should `propose_workspace_action` (confirm-before-write). Lead-time realism applies on learn steps too (availability ranges from `verifiedRules`, never invented queues). This is appointment/calendar planning only — not route recommendation or personalised immigration advice (OISC/IAA Path A). **Cascade:** verifying `s3-visa-decision` (or merging `visa_decision` booked/done) also closes harvested `visa_interview`, and companion scrub/heal strips provisional interview-window nags on later housing/FX steps — same pattern as CLOSED TB/VAC.

**Prepare → instruct (Journey-wide):** Stages 1–2 prepare; Stage 3 act (file/book/pack); Stage 4 settle ACTs; Stages 5–7 practice ACTs (career, student retention, family, wealth). Every companion turn should briefly prepare then give **one** clear next action for THIS step. Long runway (months/years to travel): store `timelineNote`, optional Workspace Goal, keep act milestones provisional — do not force same-week booking.

**Act-loop (hard gates, Stages 3–7):** Act contracts (`journey_act_contracts.dart` / `journeyActContracts.js`) map ACT steps to `relocationMilestones` keys. **Appointment** `proofMode` (Stage 3 TB/flights/VAC/interview…): brief → instruct (book/hold + warm **stuck-help** invite: reply here if the official page confuses them) → wait for date/ref → `add_event` critical → state default remind datetime (~**2 days** before) → ask preferred remind date/time → store `remindAt` when they choose (else default lead) → gate `booked`/`done`. **Already confirmed:** if THIS step’s milestone is already `booked`/`done` on the logistics plan, do **not** re-ask to book — acknowledge, cover only remaining unique work (e.g. VAC bring-pack), or close with `stageComplete`. **Completion** `proofMode` (Stage 4 housing/scams/GP/bank/council tax/campus; Stage 5 CV/tax/work rights + student work hours / land job search / network-compete / sponsor-ready; Stage 6 sponsor/ILR/remittance/scam; Stage 7 wealth/trade practice): brief → instruct → member proof → milestone `done` → then `stageComplete`. Soft coach without hard gate: landing cash, CAS/CoS/dossier Draft packs. Advisor checkpoints stay behind `FeatureFlags.advisors` (Apple v1 off). Legacy verified `s3-landing-plan` / `s3-citizen-landing-plan` promote onto flights + cash.

**Stage 3 end-to-end (dependency order):** visa filing + TB + VAC/biometrics + vault → `s3-visa-decision` (interview done + granted/refused/waiting — excludes British citizen / asylum) → pathway-scoped **pre-travel** (`s3-students-purpose-prep` school checklist / `s3-workers-purpose-prep` employer checklist / `s3-family-purpose-prep` / settle `s3-purpose-prep`) → `s3-scam-housing` (overseas advance-fee checklist **before** search) → pathway-scoped housing search (`s3-students-housing-search` / `s3-workers-housing-search` / shared `s3-housing-search`) → `s3-housing-lease` (real written terms for Path A AI red-flags **+ right-to-rent / share-code readiness** — not a generic web sample; halls skip) → `s3-fx-transfer` (rate buffer **before** large GBP send) → `s3-deposit-protection` (know approved schemes / prescribed info **before** holding deposit or first rent) → `s3-landing-cash` (90-day budget including FX contingency) → `s3-housing-move-in` (written available-from only after housing is real) → `s3-flights-book` (land ~1–2 days after move-in) → `s3-travel-day` (docs, phone, contactless, float) → `s3-airport-transit` (Citymapper / Tube/bus, no black cab) → `s3-confirm-arrived` (stamps `arrivedAt`). Completing Stage 3 unlocks Stage 4 — no separate Overview Mark arrived gate. **Do not** place housing search while the visa outcome is still open.

**Stage 4 day-one order:** briefing → arrival track → `s4-students-campus-first` (students) → `s4-mobile-phone` → digital status / NI → `s4-housing` move-in pack → `s4-utilities` → `s4-council-tax` → `s4-tenancy-rights` (scheme confirm) → `s4-scam-housing-job` → GP → bank → family school / electoral → advisor → TV / driving / dentist → remittance scam (**refuse unsafe offers / regulated-only — do not lock a provider brand; Stage 6 compares**).

**Teach-before-commit (Stages 5–7):** Stage 5 — student work rules / search before payroll loops; **payslip → tax code → pension**. Stage 6 — family briefing → sponsor / ILR worksheets → child benefit / school → **remittance edu → remittance comparison** → investment scam. Stage 7 — host wealth basics → **wealth plan** → home invest / import-export education. Import/export (`s7-trade` / `s7-citizen-trade`) covers **commercial** HS/freight basics **plus** personal **send-home** and **bring-from-home** awareness (clothes, food, meds, etc.) — education only; verify customs on official pages; no marketplace or invented duty amounts.

**Housing jobs (do not conflate):** Stage 3 `s3-scam-housing` = overseas search safety (Action Fraud advance-fee pattern) **before** housing search. Stage 3 `s3-housing-lease` = **Get written terms for AI red-flag check** + right-to-rent readiness (real draft/terms only; ask-only Private AI support pointer; Path A). Stage 3 `s3-fx-transfer` then `s3-deposit-protection` = FX buffer then **know-before-you-pay** deposit protection. Stage 4 `s4-housing` = **Move-in day pack** (inventory / meters / contacts — not lease review) early in settle. Stage 4 `s4-tenancy-rights` = **confirm** scheme details soon after keys (not the first intro to deposit protection / RTR). Coach **urges capture now**; **prefer** Reply here paperclip attach so the AI can verify; **decline upload → clear confirmation is OK**. Draft is a short summary helper. Stage 4 `s4-scam-housing-job` = in-UK / ongoing offer refresh in week one. Human lease advisor checkpoint (`s4-advisor-lease`) stays behind `FeatureFlags.advisors` — deferred to `[After Apple gate] Human lease / tenancy support`.

**ACT proof policy (guided freedom):** On every action ask, urge the real-world step. Prefer chat attach when media helps; if they decline, accept clear Reply here confirmation. Appointments: ask date/ref → calendar + preferred remind. Do not invent a mandatory upload gate — guide the LLM; do not script-lock it. Canonical coach copy: `ACT PROOF POLICY` in `functions/lib/vertexAgent.js`.

**Conditional settle/career completion:** Many Stage 2–6 steps (Council Tax, utilities, tenancy deposit, dentist, driving, translations, licence conversion, pension/payslip/tax code, Self Assessment title, family sponsor, ILR tracker, family school) complete via **do the action** *or* a clear **not applicable / included / not needed / not planning** confirmation — same pattern as TV Licence and TB not-required. Keep tasks visible; do not hide by rent type. Titles and act `proofHint`s must stay in sync across `journey_catalog.dart` and Dart/JS act contracts.

**Pathway purity:** Student titles and companion scripts stay study/enrolment framed through Stages 1–4. Worker employment framing stays on Worker tasks. Intentional Student career steps live in Stage 5 (`s5-students-work-rules`, `s5-students-land-job-search`, …) — not mixed into Stage 3 slash titles.

**Pathway depth (Stage 1–3 audit):** Journey-complete = Student, Worker, Family, British citizen, Nigerian citizen. Chat-assisted = Asylum, Visitor, Temporary/Religious, Innovator, Ancestry/YMS, Other (`s1-chat-assisted-pathway` + Overview banner). See `journey_pathway_completeness.dart`.

**Pathway re-route:** Settings pathway change runs `planPathwayReroute` → carry matching verified tasks, retire pathway-scoped mismatches, drop purpose/housing milestones, keep shared travel milestones (`journey_pathway_reroute.dart`). Member sees a summary SnackBar + Overview line.

**Opening honesty:** Companion may set `extract.openingKind` = `process_bridge` | `chat_route` for routing judgement only. Never invent a new pathway curriculum — and never render opening honesty (or fee / official-source disclaimers) as sheet body Text above the companion.

**No per-step HITL disclaimer chrome:** Do **not** show “Check the official source before you pay fees…” (or equivalent Path A fee/disclaimer paragraphs) on Journey task sheets or as injected companion process copy. Global Path A / legal surfaces remain elsewhere; irreversible ACT steps stay Progress → companion.

**Destination NG:** End-to-end Stages 1–7 pack for UK→Nigeria (and other → NG): pathway-scoped prep, UK-exit helpers when `corridor=uk`, entry/travel/confirm-arrived (`s3-ng-dest-confirm-arrived` stamps `arrivedAt`), first-90 settlement ACTs, career/family/wealth education. Still information-only (Path A); no invented fees.

**Landing cash (`s3-landing-cash`):** Draft = first-90-days cash including the FX buffer from `s3-fx-transfer`. Housing search, move-in, transit, and mark-arrived live on their own steps. Booked/done TB/VAC/visa/flight are CLOSED and must not reappear as todos here.

**Student ACT pack (Apple-safe):** `s4-students-campus-first` (campus settle / first-week essentials after Stage 3 housing ownership), `s5-students-work-rules`, `s5-students-land-job-search`, `s5-students-network-compete`, `s5-students-sponsor-ready`. No in-app job board or company listings — member researches the official sponsor register and applies themselves.

**Apple App Store v1:** Keep `FeatureFlags.advisors`, `companyListings`, and `organization` false. No paid human advisors, partner desks, Meet & Greet venues, assisted filing products, or Path B personalised immigration advice in Journey companion copy.

**Apply-with-you (Stage 3 action-coach steps):** flights, TB, VAC/biometrics, landing cash, visa filing packs, and related ids flagged by `isJourneyActionCoachTask`. Act-contract steps must **not** cite-and-close: one command, ask for proof, calendar, then debrief. Citations support the command — they are not the product. Filled `collectFields` alone must not force END OF PROCESS on act ids.

Live turns receive a prior-answers digest + harvest heuristics (uni names, tight timelines), must challenge availability-dependent TB/VAC claims gently, keep chat on **this** step with an allowed logistics bridge (PROCESS DRIFT → map / Chat), and on insist about product changes point to Help → Contact feedback (`help.contact` appAction). **Send** uses `ragChat` surface `journey` (same Vertex brain as Chat; trimmed tools). May return `extract.autofillText`, `extract.relocationProfile`, and `extract.relocationMilestones`.

**Draft vs chat:** submit / calculator / file steps stay chat-first. **Draft** is always a text action next to **Report this reply** on every companion bubble. The companion sets `extract.autofillText` (and usually `stageComplete`) when ready; the client applies that into the shared draft store without auto-expanding. The member taps **Draft** to open the inline editor + **Submit for a check**, or ignores it and keeps using **Reply here**. **Hide draft** collapses. Stage 3 **Visa filing** (`s3-learn-visa`) and **CAS shield** (`s3-students-cas`) are `submitText` for this reason. Every Journey `ragChat` turn sends live `journeyFormDraft`. Idle form edits debounce into `[JOURNEY_FORM_UPDATE]`. Companion copy must say **Draft** (next to Report), never “step sheet”.

**Attach from Reply here:** the pinned composer includes a paperclip. Capture-first: **Upload document** (scan / photo / video / gallery / file) → capture → **Save to Documents** (checklist categories, with a Suggested chip when the Journey step maps; or **Add other** + typed name / segment) → `uploadDocument`. Success shows a chat confirmation + `[JOURNEY_DOCUMENT_ATTACHED]` host notice so the companion can `list_workspace_summary` / analyse without telling the member to leave chat. Documents section remains a second door into the same vault (category row already chosen → capture).

When a **live** interview/help/draft is finished, the companion closes with a short acknowledgement only — it must **not** tell the member to tap sheet CTAs. On submit/calculator closing turns it may say Draft has the text and they can open, edit, or ignore it; a saved copy will live in Workspace → Notes after Submit. For **`learn`** tasks, `stageComplete=true` triggers client auto-verify (no always-on Mark as read); a confirm-gated **Finish briefing** escape remains for offline/skip. Once the briefing is verified the escape is grayed out as **Briefing complete** and the chat stays open for follow-ups — the sheet must **not** auto-dismiss; the member exits via Back/Close (or drag). The same stay-open rule applies after Submit for a check (CTA becomes **Step complete**). `AppSheetHeader` scrolls with the body and floats back on scroll-up (`ScrollRevealHeaderBody`) so exit stays reachable without a permanently sticky header. A finished briefing never re-verifies from chat. Only when the member tells the companion they made a mistake or want to re-edit does the model return `reopenBriefing=true`, which unlocks Finish briefing for one more finish (local to that sheet open; stored status stays verified). For submit / calculator, `stageComplete` / `autofillText` **enables** Submit inside the expanded Draft — it stays grayed out until then. The member still taps the CTA; the client never auto-submits those kinds. On save, the client also creates a Workspace Notes copy.

**Process drift:** the companion receives a stage → step outline (`journeyProcessMap`, built by `JourneyCatalog.processMapForCompanion` for the member's pathway). When a member asks about another stage, another step, or something off-topic, the prompt guides it (judgement, not a fixed script) to acknowledge briefly, remind them this is a step-by-step process, and offer one of: finish this step, move to a related step from the map, or point to the Chat section for topics outside the Journey. It must never refuse to talk or change progress itself.

**Upstream re-finish impact:** when a member re-finishes an already **verified** step with a meaningful change (learn re-finish, or submit text that actually changed), `journey_upstream_impact.dart` plans later affected verified steps via collect-field overlap plus a small explicit edge map (e.g. visa decision → housing/flights). Those steps move to `needsRevision`, completed stages reopen to `active`, and Journey shows an actionable **Updates needed** card with deep links. The companion receives `journeyImpactAdvisory` and should advise what to redo and where — without changing progress itself. Booked/done relocation milestones are **not** auto-downgraded.

Companion turns persist on `journeys/{uid}/tasks/{taskId}.companionHistory` (capped) so refresh keeps the thread. UI renders replies via `AiMessageText` / strips leftover markdown markers so members never see raw `**`.

Community Chat merges recent `communityWisdom` / Journey harvest snippets into retrieval for bank/timeline questions.

## Insight harvest (low cost)

Verified submissions call `extractJourneyInsight`: heuristic first, Vertex Flash only when needed. Writes `journeyInsights` + short `communityWisdom` text (Firestore only — no AlloyDB/pgvector).

## Chat

On stage complete: award a badge on the journey doc; optionally post a milestone win when identity is 100, the user opts in, and Journey credibility is ready (no open skipped stages or Trailblazer earned).
