# gudgide — Software Development Life Cycle (SDLC-7)

**Product:** gudgide Community  
**Yuzu project:** `gudgide` (`bQ5EEWiEtTxsf1QiguEw`)  
**Firebase:** `gudgide` / `771833180978` · Hosting: https://gudgide.web.app  
**Legal:** Recapture Me Ltd (UK, 15110753) operates gudgide; RECAPTURE LTD (Nigeria, RC 7734270) is a separate company for Nigeria web customers; trading name gudgide  
**Framework:** Classic 7-phase SDLC (`lifecycle.framework: sdlc-7` in `.yuzuup/auto-mode.json`)

This folder is the **source of truth** for phase purpose, inputs, outputs, and board card inventory. Each Yuzu phase (`sdlc-1-planning` … `sdlc-7-maintenance`) points here via `docPath`.

## How to read the board

| Layer | What you see in Yuzu |
| --- | --- |
| **Phases** | Seven SDLC stages with gudgide-specific `planMarkdown` |
| **Anchor cards** | One `sdlc-anchor-N-*` card per phase (go/no-go, SRS, design, etc.) |
| **Extra cards** | Corporate, SRS slices, design deliverables, 10 implementation verticals, QA, deploy, ops |
| **Status** | `done` = shipped or decided; `todo` = remaining / revenue-gated backlog |

Filter by **phase** in the Yuzu UI to see the full corridor for that stage. Open/todo filters hide closed anchors — switch to Done or clear status filters to audit history.

## Phase index

| # | Phase id | Doc | Focus |
| --- | --- | --- | --- |
| 1 | `sdlc-1-planning` | [01-planning.md](./01-planning.md) | Scope, corporate gates, Firebase/Flutter feasibility, GO |
| 2 | `sdlc-2-requirements` | [02-requirements.md](./02-requirements.md) | SRS, MoSCoW MVP musts, Won’t/deferred |
| 3 | `sdlc-3-design` | [03-design.md](./03-design.md) | HLD/LLD, IA, schema, RBAC, RAG/HITL, dual client |
| 4 | `sdlc-4-implementation` | [04-implementation.md](./04-implementation.md) | Ten vertical slices (`gudgide-*`) |
| 5 | `sdlc-5-testing` | [05-testing.md](./05-testing.md) | Unit, rules integration, smoke, UAT |
| 6 | `sdlc-6-deployment` | [06-deployment.md](./06-deployment.md) | Firebase Hosting + mobile track docs |
| 7 | `sdlc-7-maintenance` | [07-maintenance.md](./07-maintenance.md) | Monitoring, support, patches, ISO/IAA backlog |

## Related artefacts

| Path | Role |
| --- | --- |
| [../architecture.md](../architecture.md) | HLD/LLD, Firestore, RAG contract |
| [../operations.md](../operations.md) | Ops / patch / revenue-gated backlog |
| `.yuzuup/auto-mode.json` | Host/ship/git prefs + `lifecycle.seeded` |
| `docs/project-metadata/bQ5EEWiEtTxsf1QiguEw/phases.json` | Local phase mirror |

## UI / product constraints (all phases)

- No purple-on-white / purple–indigo cliché themes; no emoji UI chrome
- 4/8 spacing grid; lucide-style icons
- Honour `prefers-reduced-motion` / `MediaQuery.disableAnimations`
- Baseline target: **Widely available** (see `AGENTS.md`)
- Compliance: AI may surface **general GOV.UK facts only**; personalised immigration advice → HITL / IAA partner booking

## Sequencing rule

Execute **1 → 7**. Extra cards under a phase may run in parallel once that phase’s anchor is accepted. Do not treat revenue-gated ISO/IAA or remittance/cargo as MVP blockers.
