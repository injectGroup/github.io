# Journey stage curriculum

**Product:** gudgide  
**Related:** [architecture.md](../architecture.md) · Journey tab in Flutter

## Purpose

Replace the MVP linear checklist with a **deliverable-driven Journey**: users advance by learning, submitting proof, and receiving AI verification — not by tapping “Complete”.

## Vocabulary (product language)

| Term | Meaning |
| --- | --- |
| **Journey** | The user’s end-to-end relocation + settlement progression |
| **Pathway** | `MigrationPathway` chosen in onboarding (Student, Worker, …) |
| **Stage** | One of seven macro phases (`stage-1` … `stage-7`) |
| **Task** | Micro unit inside a stage (learn → submit → AI verify) |
| **Track** | Optional branch inside a stage (e.g. funding track) |
| **Relocation vault** | Stored submissions (files + text) under Cloud Storage |
| **Relocation dossier** | Exportable Markdown portfolio of verified tasks |
| **Advisor checkpoint** | Paid HITL gate before irreversible actions |

Do **not** use external program branding or borrowed lifecycle jargon in UI, code, or docs.

## Seven Journey stages

| Id | Title | Notes |
| --- | --- | --- |
| `stage-1` | Diagnostic and route clarity | Pathway-specific |
| `stage-2` | Capital, funding and credentialing | Pathway-specific; funding **tracks** |
| `stage-3` | Application, visa and pre-departure | Includes **Advisor checkpoint: pre-visa** |
| `stage-4` | First 90 days | Unlocks after `arrivedAt`; shared settlement |
| `stage-5` | Career acceleration and income growth | Shared |
| `stage-6` | Cross-border life and family | **Coming soon** in app (no remittance product) |
| `stage-7` | Diaspora wealth and trade | **Coming soon** in app (no invest/trade marketplace) |

Stages 6–7 remain fully inventoried on the Yuzu board and in the catalog with `coming_soon` status. Live remittance, cargo, and home-country investment products stay **Won’t** per SRS.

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

## Advisor checkpoints

1. **Pre-visa** (Stage 3) — before non-refundable visa fees  
2. **Lease / job contract** (Stage 4) — upon arrival  
3. **Tax structuring** (Stage 5 placeholder; Stage 6 product deferred)

## Firestore

See architecture: `journeys/{uid}` + `journeys/{uid}/tasks/{taskId}`.

## UI IA

- Header: pathway badge, corridor, target relocation label, **Download Relocation Dossier**
- Expandable stage cards with status pills: Completed / Active / Locked / Coming soon
- Only the active stage expanded by default
- Task workspace: Why it matters → input → Submit for AI verification

## Chat

On stage complete: award a badge on the journey doc; optionally post a milestone win to the country community room when identity is 100 and the user opts in.
