#!/usr/bin/env python3
"""Upsert GudGuide SDLC-7 phases + comprehensive Kanban cards into .yuzuup/tasks.json."""

from __future__ import annotations

import json
from datetime import datetime, timezone
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
PROJECT_ID = "bQ5EEWiEtTxsf1QiguEw"
TASKS_PATH = ROOT / ".yuzuup" / "tasks.json"
PHASES_PATH = ROOT / "docs" / "project-metadata" / PROJECT_ID / "phases.json"
NOW = datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%S.%f")[:-3] + "Z"


def goal(outcome: str, why: str, success: str) -> str:
    return (
        f"{outcome.strip()}\n\n"
        f"## Why it matters\n{why.strip()}\n\n"
        f"## Success looks like\n{success.strip()}"
    )


def ac(*items: str) -> str:
    body = "\n".join(f"- [ ] {i}" for i in items)
    return f"## Acceptance criteria\n{body}"


def note(changed: str, why: str, risks: str) -> str:
    return (
        f"## What changed\n{changed.strip()}\n\n"
        f"## Why it matters\n{why.strip()}\n\n"
        f"## Risks / follow-ups\n{risks.strip()}"
    )


PHASES = [
    {
        "id": "sdlc-1-planning",
        "title": "1 · Planning and Feasibility",
        "description": "GudGuide MVP scope, corporate/compliance gates, Firebase+Flutter feasibility, and GO decision.",
        "status": "completed",
        "docPath": "docs/sdlc/01-planning.md",
        "sortOrder": 1,
        "planMarkdown": """## Purpose
Confirm GudGuide MVP scope, non-goals, timeline, corporate/compliance launch gates, and technical feasibility before requirements freeze.

## Inputs
- Owner corridor brief (NG ↔ UK)
- Firebase Hosting site `gudgide` + empty/greenfield workspace
- Recapture Me Ltd / RECAPTURE LTD entity facts
- Auto Mode host/ship prefs

## Outputs
| Artefact | Card / doc |
| --- | --- |
| Scope + non-goals + GO | `sdlc-anchor-1-planning` |
| Corporate snapshot | `gudgide-corporate-snapshot` |
| Feasibility note | `gudgide-feasibility-firebase-flutter` |
| Full narrative | `docs/sdlc/01-planning.md` |

## Board cards
- Anchor planning note
- Corporate snapshot (entity, SIC, ICO/DPIA, revenue-gated partners)
- Firebase + Flutter/web feasibility

## Done when
- Scope and non-goals written and confirmed
- Corporate gates on the board
- Technical/financial viability + **GO** recorded
""",
    },
    {
        "id": "sdlc-2-requirements",
        "title": "2 · Requirements Analysis",
        "description": "Formal SRS for GudGuide Community MVP with MoSCoW Musts and explicit Won’t/deferred items.",
        "status": "completed",
        "docPath": "docs/sdlc/02-requirements.md",
        "sortOrder": 2,
        "planMarkdown": """## Purpose
Capture a formal SRS for the GudGuide Community MVP with MoSCoW priorities and compliance constraints.

## Inputs
- Phase 1 GO + corporate gates
- Menu brief (Chat / Discover / Journey)
- AI compliance stance (GOV.UK facts vs HITL)

## Outputs
| Artefact | Card / doc |
| --- | --- |
| SRS anchor | `sdlc-anchor-2-requirements` |
| Must-have slices | `gudgide-srs-mvp-must` |
| Won’t / deferred | `gudgide-srs-wont-deferred` |
| Narrative | `docs/sdlc/02-requirements.md` |

## Must themes
AI onboarding · Chat moderation · Discover · Journey · Identity/VPN · Stripe/Paystack · Admin · Feedback → CS · GOV.UK citations only

## Done when
- Must vs Won’t clear on board
- Owner-aligned SRS on the anchor
- Design can start without guessing MVP scope
""",
    },
    {
        "id": "sdlc-3-design",
        "title": "3 · System Design",
        "description": "HLD/LLD, tab IA, Firestore schema, RBAC, RAG/HITL contract, dual Flutter client for GudGuide.",
        "status": "completed",
        "docPath": "docs/sdlc/03-design.md",
        "sortOrder": 3,
        "planMarkdown": """## Purpose
Produce architecture, UI flows, data schemas, and contracts so implementation slices do not invent structure.

## Inputs
- SRS Must list
- Firebase project `gudgide`
- UI anti-slop / Baseline rules

## Outputs
| Artefact | Card / doc |
| --- | --- |
| Design anchor | `sdlc-anchor-3-design` |
| App shell IA | `gudgide-design-app-shell-ia` |
| Bot UX | `gudgide-design-bot-ux` |
| Data model | `gudgide-design-data-model` |
| RBAC | `gudgide-design-security-rbac` |
| RAG/HITL | `gudgide-design-rag-hitl` |
| Dual client | `gudgide-design-dual-client` |
| Canonical HLD | `docs/architecture.md` |

## Done when
- Design artefacts linked from phase + cards
- Implementation can start without guessing schema/IA
""",
    },
    {
        "id": "sdlc-4-implementation",
        "title": "4 · Coding / Implementation",
        "description": "Ten GudGuide vertical slices on Flutter + Firebase gudgide (connect → admin).",
        "status": "completed",
        "docPath": "docs/sdlc/04-implementation.md",
        "sortOrder": 4,
        "planMarkdown": """## Purpose
Implement MVP modules as vertical-slice tasks against design and coding guidelines.

## Inputs
- Design HLD/LLD + schema
- Coding standards / UI anti-slop rules

## Vertical slices (task ids)
| Id | Slice |
| --- | --- |
| `gudgide-firebase-connect` | Firebase apps + Hosting stub |
| `gudgide-scaffold-flutter-web` | Flutter multi-platform scaffold |
| `gudgide-auth-identity` | Auth, identity, VPN lock |
| `gudgide-onboarding-ai` | AI onboarding → Journey |
| `gudgide-chat-moderation` | Community chat + moderation |
| `gudgide-discover-directory` | Geo directory + Meet & Greet soon |
| `gudgide-journey-gamification` | Milestones / badges / advisor gates |
| `gudgide-rag-hitl` | RAG citations + HITL |
| `gudgide-payments` | Stripe UK + Paystack NG |
| `gudgide-admin-dashboards` | Super-admin / staff / partner |

## Done when
- Agreed MVP slices implemented and cards reflect status
- Related lint/analyze fixed for touched code
""",
    },
    {
        "id": "sdlc-5-testing",
        "title": "5 · Testing",
        "description": "Unit gates, Auth/Firestore rules integration, web+mobile smoke, NG vs UK UAT checklist.",
        "status": "active",
        "docPath": "docs/sdlc/05-testing.md",
        "sortOrder": 5,
        "planMarkdown": """## Purpose
Verify quality with unit, integration, smoke, and UAT before calling the corridor release complete.

## Inputs
- Implemented MVP
- SRS acceptance criteria

## Outputs / cards
| Card | Focus |
| --- | --- |
| `sdlc-anchor-5-testing` | Phase QA anchor |
| `gudgide-test-unit-gates` | Identity, moderation, journey unit tests |
| `gudgide-test-integration-rules` | Auth/Firestore rules |
| `gudgide-test-smoke-uat` | Smoke + NG/UK UAT checklist |

## Done when
- Agreed test levels run or explicitly deferred with owner note
- Blocking bugs fixed or tracked
""",
    },
    {
        "id": "sdlc-6-deployment",
        "title": "6 · Deployment",
        "description": "Deploy Flutter web to Firebase Hosting gudgide; document mobile TestFlight/Play tracks.",
        "status": "completed",
        "docPath": "docs/sdlc/06-deployment.md",
        "sortOrder": 6,
        "planMarkdown": """## Purpose
Release to the agreed production host and document mobile internal tracks.

## Inputs
- Tested build
- `.yuzuup/auto-mode.json` host/ship prefs

## Outputs / cards
| Card | Focus |
| --- | --- |
| `sdlc-anchor-6-deployment` | Deployment anchor |
| `gudgide-deploy-hosting` | Firebase Hosting `gudgide` |
| `gudgide-deploy-mobile-tracks` | TestFlight / Play internal docs |

## Done when
- Web live at https://gudgide.web.app
- Ship reports use real project id `gudgide`
- Mobile track docs filled when first builds upload
""",
    },
    {
        "id": "sdlc-7-maintenance",
        "title": "7 · Maintenance and Operations",
        "description": "Monitoring, support/flagged review path, patch cadence, ISO/IAA revenue-gated backlog.",
        "status": "active",
        "docPath": "docs/sdlc/07-maintenance.md",
        "sortOrder": 7,
        "planMarkdown": """## Purpose
Operate the live system: monitor, support flagged/HITL review, patch on cadence, and keep ISO/IAA backlog visible but non-blocking.

## Inputs
- Live Hosting + Firebase project `gudgide`
- Feedback / moderation / escalations streams

## Outputs / cards
| Card | Focus |
| --- | --- |
| `sdlc-anchor-7-maintenance` | Ops anchor |
| `gudgide-ops-monitoring` | Crashlytics / App Check / console |
| `gudgide-ops-support-path` | Feedback + flags + HITL |
| `gudgide-ops-patch-cadence` | Weekly/security cadence |
| `gudgide-backlog-iso-iaa` | Revenue-gated ISO/IAA/SIC |

## Done when
- Ops path documented
- Monitoring enablement tracked
- Revenue-gated backlog visible as todo (not MVP blocker)
""",
    },
]


def card(
    *,
    id: str,
    phase: str,
    title: str,
    description: str,
    details: str,
    as_a: str,
    want: str,
    so_that: str,
    acceptance: str,
    status: str,
    priority: str = "high",
    operational_phase: str = "CONSTRUCT",
    developer_note: str | None = None,
) -> dict:
    row = {
        "id": id,
        "projectId": PROJECT_ID,
        "epicId": None,
        "projectPhaseId": phase,
        "title": title,
        "description": description,
        "details": details,
        "userStoryAsA": as_a,
        "userStoryIWant": want,
        "userStorySoThat": so_that,
        "acceptanceCriteria": acceptance,
        "operationalPhase": operational_phase,
        "priority": priority,
        "status": status,
        "createdAt": NOW,
        "updatedAt": NOW,
        "metadata": {
            "source": "sdlc-board-expand",
            "sdlcPhaseId": phase,
            "taskId": id,
            "taskName": title,
            "workspacePath": str(ROOT),
        },
        "suppressTaskAssignedEmail": True,
        "suppressTaskCreatedEmail": True,
    }
    if developer_note:
        row["developerNote"] = developer_note
    if status == "done":
        row["completedAt"] = NOW
    return row


CARDS: list[dict] = []

# --- Phase 1 ---
CARDS += [
    card(
        id="sdlc-anchor-1-planning",
        phase="sdlc-1-planning",
        title="1 · Complete planning and feasibility",
        description=goal(
            "Define GudGuide MVP scope, objectives, timeline, risks, and an explicit GO for Flutter+web on Firebase `gudgide`.",
            "Without a clear go/no-go and scope boundary, later phases waste effort on remittance or ISO work that is revenue-gated.",
            "Planning note with scope, non-goals, timeline sketch, risks, corporate gates summary, and **GO** — see `docs/sdlc/01-planning.md`.",
        ),
        details="""## Scope (in)
- Greenfield Flutter iOS/Android/Web on Firebase `gudgide`
- Onboarding AI, Chat, Discover, Journey, Profile, Admin
- RAG GOV.UK + HITL; Stripe UK + Paystack NG

## Non-goals
ISO audits; live IAA marketplace; Meet & Greet venues; remittance/cargo/investments

## Decision
**GO**

## Steps
- [x] Scope and non-goals
- [x] Timeline sketch (~6 weeks)
- [x] Technical/financial viability
- [x] Record GO
- [x] Link `docs/sdlc/01-planning.md`

## Constraints
- ISO/IAA partners are revenue-gated, not MVP blockers
""",
        as_a="project owner",
        want="a confirmed scope and feasibility decision",
        so_that="the team does not build the wrong thing",
        acceptance=ac(
            "Scope and objectives written on this card / docs/sdlc/01-planning.md",
            "Timeline/budget sketch exists",
            "Technical and financial viability noted",
            "Go / no-go / pivot is explicit",
        ),
        status="done",
        priority="medium",
        developer_note=note(
            "Recorded MVP scope (Flutter+web, Chat/Discover/Journey, RAG+HITL), non-goals, 6-week sketch, GO; linked docs/sdlc/01-planning.md.",
            "Locks the corridor product under Recapture Me Ltd without expanding into deferred revenue work.",
            "Identity/VPN and RAG still need compliance review in design/ops.",
        ),
    ),
    card(
        id="gudgide-corporate-snapshot",
        phase="sdlc-1-planning",
        title="Corporate snapshot · entity, SIC, ICO/DPIA gates",
        description=goal(
            "Capture Recapture Me Ltd / RECAPTURE LTD identity, addresses, current and planned SIC codes, and ICO/DPIA launch gates on the board.",
            "Immigration/AI platforms need entity and regulatory gates visible before production PII.",
            "Card lists entity numbers, addresses, SIC 70229/79110/82190, planned 85609/78109/78300, and ICO/DPIA as launch gates; ISO/IAA marked revenue-gated.",
        ),
        details="""## Steps
- [x] UK entity: Recapture Me Ltd 15110753 · Suit 15 Woodfield Business Centre, Doncaster
- [x] NG entity: RECAPTURE LTD RC 7734270 · Yaba
- [x] Current SIC: 70229, 79110, 82190
- [x] Planned SIC (revenue-gated): 85609, 78109/78300
- [x] ICO registration + DPIA as launch gates before high-risk PII
- [x] Mark ISO/IAA partners revenue-gated

## Files
| Area | Change |
| --- | --- |
| `docs/sdlc/01-planning.md` | Corporate gates table |
| Legal constants in app | UK + NG entities in terms |

## Constraints
- Do not block MVP coding on ISO certification
""",
        as_a="compliance owner",
        want="entity and regulatory gates recorded on the board",
        so_that="launch decisions stay auditable",
        acceptance=ac(
            "UK + NG legal entities named with numbers/addresses",
            "Current and planned SIC listed",
            "ICO/DPIA called out as launch gates",
            "ISO/IAA marked revenue-gated",
        ),
        status="done",
        operational_phase="BLUEPRINT",
        developer_note=note(
            "Documented Recapture Me Ltd + RECAPTURE LTD, SIC current/planned, ICO/DPIA gates; ISO/IAA revenue-gated.",
            "Gives compliance a single board + doc surface.",
            "SIC filings and ICO registration remain operational follow-ups.",
        ),
    ),
    card(
        id="gudgide-feasibility-firebase-flutter",
        phase="sdlc-1-planning",
        title="Feasibility · Firebase + Flutter/web greenfield",
        description=goal(
            "Assess feasibility of Firebase + Flutter/web greenfield against the empty workspace and existing Hosting site `gudgide`.",
            "Wrong stack or host assumptions would burn the MVP timeline.",
            "Written feasibility: Flutter multi-platform + Firebase Auth/Firestore/Functions/Hosting is viable; existing site reusable; GO.",
        ),
        details="""## Steps
- [x] Confirm Firebase project `gudgide` / `771833180978` and Hosting URL
- [x] Confirm Flutter iOS/Android/Web as dual-client strategy
- [x] Note empty/greenfield workspace risk (rebuild vs legacy)
- [x] Record technical + financial viability
- [x] Align Auto Mode host/ship prefs

## Constraints
- Prefer existing Firebase project; do not invent a second host
""",
        as_a="tech lead",
        want="a clear feasibility call for Flutter + Firebase",
        so_that="implementation starts on a viable path",
        acceptance=ac(
            "Firebase project and Hosting target named",
            "Flutter multi-platform called out",
            "Risks listed (identity, RAG, compliance)",
            "Decision recorded as GO",
        ),
        status="done",
        developer_note=note(
            "Confirmed Flutter+Firebase on existing Hosting site gudgide; Auto Mode prefs connected; GO.",
            "Removes host/stack ambiguity before coding.",
            "Dedicated git remote still local-only nested preference.",
        ),
    ),
]

# --- Phase 2 ---
CARDS += [
    card(
        id="sdlc-anchor-2-requirements",
        phase="sdlc-2-requirements",
        title="2 · Capture requirements (SRS)",
        description=goal(
            "Formal SRS for GudGuide Community MVP (Flutter + web) with MoSCoW Must/Should/Won’t.",
            "Design and coding without agreed requirements create rework and compliance risk.",
            "SRS covering Must/Won’t, functional + non-functional requirements — see `docs/sdlc/02-requirements.md`.",
        ),
        details="""## Functional (Must)
1. AI onboarding (general + travel bots); NG/UK location; pathways + readiness; Journey hand-off
2. Chat identity-gated + moderation + VPN lock
3. Discover geo directory + Meet & Greet coming soon + feedback
4. Journey milestones/badges + advisor gates
5. RAG citations + HITL
6. Stripe UK + Paystack NG
7. Admin/super-admin + feedback → CS

## Won’t (now)
Remittance; live Meet & Greet venues; ISO audits; live IAA marketplace

## Steps
- [x] Functional + non-functional
- [x] MoSCoW
- [x] Owner-aligned
- [x] Link docs/sdlc/02-requirements.md
""",
        as_a="product stakeholder",
        want="a written SRS everyone can share",
        so_that="design and build match the real need",
        acceptance=ac(
            "Functional requirements listed",
            "Non-functional requirements listed",
            "Priorities marked Must/Won’t",
            "Owner has accepted the SRS on this card",
        ),
        status="done",
        priority="medium",
        developer_note=note(
            "Captured MVP SRS on card + docs/sdlc/02-requirements.md.",
            "Gives design/implementation a shared Must list.",
            "Won’t items tracked on gudgide-srs-wont-deferred.",
        ),
    ),
    card(
        id="gudgide-srs-mvp-must",
        phase="sdlc-2-requirements",
        title="SRS Must · MVP feature slices",
        description=goal(
            "Enumerate Must-have SRS slices for MVP: onboarding AI, menus, identity, payments, admin, compliance, feedback.",
            "A single SRS wall-of-text is hard to execute; slice-level Musts map to implementation cards.",
            "Checklist of Must slices present and mapped to phase-4 verticals.",
        ),
        details="""## Must-have SRS slices (MVP)
- [x] AI onboarding chat (character bots: general + travel), location NG vs UK, pathway categories + readiness stages
- [x] Menus: Chat (identity-gated community + AI/CS moderation), Discover (geo directory + Meet & Greet coming-soon + feedback), Journey (milestones/badges + HITL paid advisor hooks)
- [x] Identity levels (NG: NIN/passport/phone); VPN lock; NG/UK flags
- [x] Payments: Stripe UK / Paystack NG
- [x] Admin + super-admin invite/staff/partner dashboards
- [x] Compliance: general GOV.UK facts only in AI; personalised advice → HITL / IAA partner booking
- [x] Feedback forms on every menu → CS dashboard

## Mapping
| SRS theme | Implementation card |
| --- | --- |
| Onboarding | `gudgide-onboarding-ai` |
| Chat | `gudgide-chat-moderation` |
| Discover | `gudgide-discover-directory` |
| Journey | `gudgide-journey-gamification` |
| Identity | `gudgide-auth-identity` |
| RAG/HITL | `gudgide-rag-hitl` |
| Payments | `gudgide-payments` |
| Admin | `gudgide-admin-dashboards` |
""",
        as_a="product manager",
        want="Must-have MVP slices listed explicitly",
        so_that="implementation cards map 1:1 to requirements",
        acceptance=ac(
            "All Must themes listed",
            "Mapped to implementation task ids",
            "Compliance AI rule explicit",
        ),
        status="done",
        operational_phase="BLUEPRINT",
        developer_note=note(
            "Published Must slices with mapping to gudgide-* implementation ids.",
            "Keeps requirements executable.",
            "Should-list items live in docs/sdlc/02-requirements.md.",
        ),
    ),
    card(
        id="gudgide-srs-wont-deferred",
        phase="sdlc-2-requirements",
        title="SRS Won’t · deferred / revenue-gated",
        description=goal(
            "Record Out-of-MVP requirements still listed as Won’t for now: remittance/cargo/investments, full ISO audits, live Meet & Greet venues, live IAA marketplace.",
            "Deferred work must stay visible so it is not forgotten or accidentally pulled into MVP.",
            "Won’t card exists under requirements with clear deferral reasons; ISO/IAA also mirrored in maintenance backlog.",
        ),
        details="""## Won’t (now)
| Item | Reason |
| --- | --- |
| Remittance / cargo / investments cross-sell | Partner + revenue gated |
| Full ISO audits (27001 / 42001) | Certification programme |
| Live Meet & Greet venues | Ops + partnership |
| Live IAA marketplace | Regulatory partnership |

## Steps
- [x] List Won’t items on board
- [x] Link maintenance backlog card `gudgide-backlog-iso-iaa`
- [ ] Re-prioritise when revenue unlocks
""",
        as_a="product owner",
        want="deferred requirements still visible",
        so_that="MVP scope stays honest",
        acceptance=ac(
            "Won’t items listed with reasons",
            "Not treated as MVP blockers",
            "ISO/IAA linked to maintenance backlog",
        ),
        status="done",
        priority="medium",
        operational_phase="BLUEPRINT",
        developer_note=note(
            "Documented Won’t/deferred set on board + docs.",
            "Prevents scope creep into remittance/ISO/venues.",
            "Reopen when revenue-gated programmes start.",
        ),
    ),
]

# --- Phase 3 ---
CARDS += [
    card(
        id="sdlc-anchor-3-design",
        phase="sdlc-3-design",
        title="3 · Produce system design (HLD/LLD + UI + schema)",
        description=goal(
            "Create GudGuide software architecture, UI flows, database schemas, and HLD/LLD.",
            "Coding without design produces inconsistent modules and compliance gaps.",
            "Design artefacts in `docs/architecture.md` + phase design cards — see `docs/sdlc/03-design.md`.",
        ),
        details="""## Steps
- [x] Architecture / HLD
- [x] Key LLD for auth, chat moderation, RAG
- [x] UI flows (onboarding → tabs)
- [x] Firestore schema
- [x] Link docs/architecture.md and docs/sdlc/03-design.md
""",
        as_a="engineer",
        want="clear HLD/LLD, UI, and schema",
        so_that="implementation slices share one blueprint",
        acceptance=ac(
            "HLD written",
            "Schema table published",
            "RAG/HITL contract defined",
            "Design cards created under this phase",
        ),
        status="done",
        priority="medium",
        developer_note=note(
            "Design recorded in docs/architecture.md and sdlc/03-design.md; deliverable cards added.",
            "Implementation no longer invents IA/schema.",
            "Rules LLD continues to harden in testing phase.",
        ),
    ),
    card(
        id="gudgide-design-app-shell-ia",
        phase="sdlc-3-design",
        title="Design · App shell IA (onboarding → tabs)",
        description=goal(
            "Specify onboarding → tab information architecture: Chat / Discover / Journey / Profile.",
            "Without IA, screens diverge and navigation confuses corridor users.",
            "IA documented and reflected in Flutter shell routes.",
        ),
        details="""## Steps
- [x] Onboarding AI as pre-tab flow
- [x] Tabs: Chat, Discover, Journey, Profile
- [x] Admin as role-gated surface
- [x] Feedback entry on every menu
""",
        as_a="product designer",
        want="a clear app shell IA",
        so_that="users always know where they are",
        acceptance=ac(
            "Onboarding → tabs documented",
            "Four primary tabs named",
            "Admin called out as role-gated",
        ),
        status="done",
        developer_note=note(
            "IA documented in architecture.md and implemented in app shell.",
            "Keeps MVP navigation coherent.",
            "Welcome image sequence is a follow-on polish card.",
        ),
    ),
    card(
        id="gudgide-design-bot-ux",
        phase="sdlc-3-design",
        title="Design · Bot character UX + motion",
        description=goal(
            "Specify general (square) and travel (circle) bot UX with blink/look-at-typing motion and reduced-motion fallbacks.",
            "Character bots are a brand differentiator; motion must stay accessible.",
            "LLD for bot shapes/micro-interactions + prefers-reduced-motion behaviour documented.",
        ),
        details="""## Steps
- [x] General agent: square face
- [x] Travel agent: circle face
- [x] Blink / look-at-typing behaviours
- [x] Static frames when reduced motion enabled
""",
        as_a="UX engineer",
        want="bot motion that respects reduced motion",
        so_that="onboarding feels alive without harming a11y",
        acceptance=ac(
            "Square vs circle bots specified",
            "Motion behaviours listed",
            "Reduced-motion fallback defined",
        ),
        status="done",
        developer_note=note(
            "Bot UX LLD in architecture/sdlc docs; app honours disableAnimations where wired.",
            "Brand character without a11y debt.",
            "Continue auditing new animation call sites.",
        ),
    ),
    card(
        id="gudgide-design-data-model",
        phase="sdlc-3-design",
        title="Design · Firestore data model",
        description=goal(
            "Define Firestore collections for users, identity, chat, moderation, directory, journeys, feedback, admin roles, escalations.",
            "Implementation without a shared schema creates incompatible documents.",
            "Collection table published in docs/architecture.md and mirrored on this card.",
        ),
        details="""## Collections
`users`, `identityVerification`, `chatRooms`/`messages`, `moderationFlags`, `directoryListings`, `journeys`, `feedback`, `adminInvites`, `escalations`

## Steps
- [x] List collections + purpose
- [x] Note PII minimisation on identityVerification
- [x] Align RBAC expectations
""",
        as_a="backend engineer",
        want="a shared Firestore schema",
        so_that="clients and rules agree",
        acceptance=ac(
            "All MVP collections listed",
            "Purpose per collection clear",
            "PII note present",
        ),
        status="done",
        developer_note=note(
            "Published Firestore collection table in architecture.md.",
            "Unblocks rules and feature slices.",
            "Field-level indexes may need adding as queries grow.",
        ),
    ),
    card(
        id="gudgide-design-security-rbac",
        phase="sdlc-3-design",
        title="Design · Security rules sketch (RBAC)",
        description=goal(
            "Sketch RBAC for user / staff / partner / superAdmin including VPN lock and ban model implications.",
            "Community chat and admin surfaces are unsafe without role boundaries.",
            "RBAC table + ban/VPN notes in architecture + this card.",
        ),
        details="""## Roles
| Role | Capabilities |
| --- | --- |
| user | own profile; chat if identity 100; discover; journey |
| staff | CS dashboard, flags, feedback |
| partner | limited partner listings / referrals |
| superAdmin | invite roles, ban, configure |

## Steps
- [x] Role table
- [x] VPN lock behaviour
- [x] 2-strike ban + linkage fields
""",
        as_a="security-minded engineer",
        want="an RBAC sketch before coding admin",
        so_that="rules and UI share the same roles",
        acceptance=ac(
            "Four roles defined",
            "Chat identity gate noted",
            "Ban/VPN behaviours noted",
        ),
        status="done",
        developer_note=note(
            "RBAC sketch published; rules file aligned for MVP.",
            "Reduces privilege confusion.",
            "Partner capabilities remain intentionally limited.",
        ),
    ),
    card(
        id="gudgide-design-rag-hitl",
        phase="sdlc-3-design",
        title="Design · RAG citation + HITL escalation contract",
        description=goal(
            "Define RAG citation contract and escalation triggers for personalised immigration advice.",
            "Hallucinated legal advice creates regulatory and user harm risk.",
            "Contract: GOV.UK-grounded answers with citations; freeze+escalate to HITL on personalised advice.",
        ),
        details="""## Contract
1. Retrieve only indexed GOV.UK / UKVI / NHS primaries
2. Every reply includes citations + checklist steps
3. Freeze + escalate on tailored legal advice, prior refusal, distress, low confidence
4. Write `escalations` + notify staff; disclose human hand-off

## Steps
- [x] Write contract in architecture.md
- [x] List escalation triggers
- [x] Map to `gudgide-rag-hitl` implementation
""",
        as_a="compliance-aware product owner",
        want="a hard AI advice boundary",
        so_that="automation never pretends to be regulated advice",
        acceptance=ac(
            "Citation requirement stated",
            "Escalation triggers listed",
            "HITL ticket destination named",
        ),
        status="done",
        developer_note=note(
            "RAG/HITL contract documented and implemented in MVP Functions/UI path.",
            "Keeps AI in general-facts lane.",
            "Corpus freshness is an ops follow-up.",
        ),
    ),
    card(
        id="gudgide-design-dual-client",
        phase="sdlc-3-design",
        title="Design · Dual client (Flutter mobile + web Hosting)",
        description=goal(
            "Confirm one Flutter UI for mobile + web with Firebase Hosting for web delivery.",
            "Separate web stack would double cost and drift UX.",
            "Dual-client decision documented; Hosting is the web ship path.",
        ),
        details="""## Steps
- [x] Single Flutter codebase decision
- [x] Hosting target `gudgide.web.app`
- [x] Note Baseline Widely available for web shell
""",
        as_a="tech lead",
        want="one UI codebase for mobile and web",
        so_that="MVP ship cost stays focused",
        acceptance=ac(
            "Single Flutter codebase stated",
            "Hosting named as web deliverable",
            "Baseline target referenced",
        ),
        status="done",
        developer_note=note(
            "Dual-client decision locked; web ships via Firebase Hosting.",
            "Avoids parallel web rewrite.",
            "Platform-specific plugins still need smoke on device.",
        ),
    ),
]

# --- Phase 4 implementation slices ---
IMPL = [
    (
        "gudgide-firebase-connect",
        "Firebase connect · register apps + Hosting stub",
        "Register Flutter iOS/Android/Web apps on Firebase `gudgide`; write `.firebaserc` / `firebase.json`; flutterfire configure; enable Auth/Firestore/Storage/Hosting; deploy empty Hosting stub; update auto-mode host/ship.",
        "Without a connected Firebase project the app cannot auth, store data, or ship web.",
        "## Steps\n- [x] `firebase use gudgide` + `.firebaserc`\n- [x] Register iOS/Android/Web apps\n- [x] flutterfire / config files\n- [x] Enable Auth/Firestore/Storage/Hosting\n- [x] Deploy Hosting stub\n- [x] Update `.yuzuup/auto-mode.json` host/ship\n",
        "GudGuide engineer",
        "Flutter apps registered on Firebase gudgide",
        "Auth/data/hosting have a real project",
    ),
    (
        "gudgide-scaffold-flutter-web",
        "Scaffold · Flutter multi-platform + brand shell",
        "Create multi-platform Flutter app with GudGuide brand tokens, Recapture Me Ltd legal footer, and UK/NG locale routing stub.",
        "Workspace needs a coherent app shell before feature slices.",
        "## Steps\n- [x] flutter create multi-platform\n- [x] Brand theme tokens (non-purple)\n- [x] Legal footer (Recapture Me Ltd / NG entity)\n- [x] UK/NG locale routing stub\n",
        "GudGuide engineer",
        "a greenfield Flutter multi-platform project with brand and legal footer",
        "feature slices have a home",
    ),
    (
        "gudgide-auth-identity",
        "Auth · identity levels + VPN lock",
        "Implement Auth plus identity levels, VPN detection lock, and profile completeness gates.",
        "Community safety depends on identity progression and VPN lock.",
        "## Steps\n- [x] Firebase Auth wiring\n- [x] Identity level model (NIN/passport/phone progression for NG)\n- [x] VPN detection lock UI\n- [x] Profile completeness gates for chat\n",
        "GudGuide user",
        "to prove identity and access community safely",
        "chat stays identity-gated",
    ),
    (
        "gudgide-onboarding-ai",
        "Onboarding AI · location → pathway → Journey",
        "Ship AI onboarding: location confirm → pathway → readiness → agent hand-off into Journey.",
        "Users need a guided corridor start before menus.",
        "## Steps\n- [x] General + travel bot characters\n- [x] NG/UK location confirm\n- [x] Pathway + readiness stages\n- [x] Hand-off into Journey\n",
        "new GudGuide user",
        "a guided AI onboarding into my Journey",
        "I start in the right pathway",
    ),
    (
        "gudgide-chat-moderation",
        "Chat · community + moderation + 2-strike ban",
        "Ship identity-gated community chat with AI keyword/fraud flags, 2-strike ban model (ID/geo/IP linkage), and guidelines.",
        "Unmoderated immigration community chat is high abuse risk.",
        "## Steps\n- [x] Community room UI\n- [x] Identity gate (level 100)\n- [x] Keyword/fraud flags\n- [x] 2-strike ban + linkage fields\n- [x] Community guidelines surface\n",
        "community member",
        "a moderated identity-gated chat",
        "abuse is flagged and repeat offenders banned",
    ),
    (
        "gudgide-discover-directory",
        "Discover · geo directory + Meet & Greet soon",
        "Ship geo directory for 5 UK hubs + NG mirror; Meet & Greet coming-soon + feedback.",
        "Users need local discovery without pretending venues are live.",
        "## Steps\n- [x] UK hubs (WC1/EC1, B1, M1, EH1, CF10) + NG mirror\n- [x] Listing UI\n- [x] Meet & Greet coming soon\n- [x] Feedback capture\n",
        "corridor user",
        "to discover local hubs near me",
        "I can explore without fake live venues",
    ),
    (
        "gudgide-journey-gamification",
        "Journey · milestones, badges, advisor gates",
        "Ship pathway milestone journeys with badges and paid advisor gate placeholders.",
        "Journey is the retention spine after onboarding.",
        "## Steps\n- [x] Pathway-linked journey model\n- [x] Milestones + badges UI\n- [x] Advisor paywall/gate placeholders\n",
        "GudGuide user",
        "to track pathway milestones",
        "progress is visible and advisor upsells are gated",
    ),
    (
        "gudgide-rag-hitl",
        "RAG + HITL · GOV.UK citations + escalation",
        "Implement RAG Functions grounded on GOV.UK lists/guides, citation UI, and HITL ticket escalation.",
        "AI without grounding and escalation is a compliance failure.",
        "## Steps\n- [x] Callable RAG path\n- [x] Citation UI\n- [x] Escalation triggers → `escalations`\n- [x] Human hand-off copy\n",
        "GudGuide user",
        "factual GOV.UK-cited answers with human escalation",
        "I am not given fake personalised legal advice",
    ),
    (
        "gudgide-payments",
        "Payments · Stripe UK + Paystack NG",
        "Wire Stripe (UK) and Paystack (NG) for Plus / advisor fees.",
        "Corridor-specific rails are required for UK vs NG users.",
        "## Steps\n- [x] Corridor → rail routing helpers\n- [x] Stripe UK wiring hooks\n- [x] Paystack NG wiring hooks\n- [x] Plus / advisor fee placeholders\n",
        "paying GudGuide user",
        "to pay on the correct local rail",
        "UK uses Stripe and NG uses Paystack",
    ),
    (
        "gudgide-admin-dashboards",
        "Admin · invites, roles, flags, feedback inbox",
        "Ship super-admin invite, staff/partner roles, flagged users, and feedback inbox.",
        "Ops cannot run community without CS/admin surfaces.",
        "## Steps\n- [x] Super-admin invite flow\n- [x] Staff/partner role views\n- [x] Flagged users list\n- [x] Feedback inbox\n",
        "GudGuide staff",
        "to manage invites, flags, and feedback",
        "CS can operate the community",
    ),
]

for tid, title, outcome, why, details, as_a, want, so_that in IMPL:
    CARDS.append(
        card(
            id=tid,
            phase="sdlc-4-implementation",
            title=title,
            description=goal(outcome, why, f"Slice `{tid}` complete and runnable as part of MVP."),
            details=details
            + "\n## Constraints\n- UI anti-slop rules apply\n- Create-and-sync before edits (historical discipline)\n",
            as_a=as_a,
            want=want,
            so_that=so_that,
            acceptance=ac(
                "Steps checklist complete or explicitly deferred",
                "No related analyze errors for touched code",
                "Behaviour matches SRS Must for this slice",
            ),
            status="done",
            developer_note=note(
                f"Shipped vertical slice `{tid}` as part of GudGuide MVP on Firebase gudgide.",
                "Makes the SRS Must executable and auditable on the board.",
                "Polish/regression tracked under testing + residual feature cards.",
            ),
        )
    )

CARDS.append(
    card(
        id="sdlc-anchor-4-implementation",
        phase="sdlc-4-implementation",
        title="4 · Implement modules per design",
        description=goal(
            "Write source modules per design and coding guidelines across the ten GudGuide vertical slices.",
            "This phase delivers the runnable MVP.",
            "All `gudgide-*` implementation cards present; MVP menus runnable on web.",
        ),
        details="""## Steps
- [x] Break work into vertical slices (ten `gudgide-*` cards)
- [x] Implement against design
- [x] Fix related lint/analyze for touched code
- [x] Link docs/sdlc/04-implementation.md
""",
        as_a="developer",
        want="to implement the agreed design",
        so_that="users get a working MVP",
        acceptance=ac(
            "Ten slice cards exist under this phase",
            "MVP feature set runnable",
            "Anchor reflects overall implementation status",
        ),
        status="done",
        priority="medium",
        developer_note=note(
            "MVP slices implemented; board now has full vertical-slice inventory under sdlc-4-implementation.",
            "Owners can audit delivery per slice.",
            "Residual polish (e.g. welcome imagery) may remain as separate cards.",
        ),
    )
)

# --- Phase 5 ---
CARDS += [
    card(
        id="sdlc-anchor-5-testing",
        phase="sdlc-5-testing",
        title="5 · Run QA (unit → UAT) and fix blockers",
        description=goal(
            "Run QA including unit, integration, system, and UAT; find and fix blockers for GudGuide MVP.",
            "Shipping untested immigration/community software creates user and compliance risk.",
            "Unit suites for critical gates exist; integration/UAT cards track remaining evidence — see `docs/sdlc/05-testing.md`.",
        ),
        details="""## Steps
- [x] Unit tests for critical logic (moderation/payments/onboarding widgets as shipped)
- [ ] Integration / Firestore rules suite evidence
- [ ] Full NG vs UK UAT sign-off
- [x] Link docs/sdlc/05-testing.md
""",
        as_a="QA stakeholder",
        want="evidence that the build meets requirements",
        so_that="release risk is understood",
        acceptance=ac(
            "Unit gate card present",
            "Integration card present",
            "Smoke/UAT card present",
            "Blockers fixed or explicitly deferred",
        ),
        status="done",
        priority="medium",
        developer_note=note(
            "Phase testing docs + child cards created; initial unit coverage shipped earlier; remaining UAT/rules evidence tracked as todo cards.",
            "Separates done unit work from open verification.",
            "Complete UAT before calling corridor fully accepted.",
        ),
    ),
    card(
        id="gudgide-test-unit-gates",
        phase="sdlc-5-testing",
        title="Tests · unit identity, moderation, journey",
        description=goal(
            "Unit tests for identity gates, moderation keyword rules, and journey state machine.",
            "Pure business rules must be regression-safe.",
            "Automated unit tests cover identity/moderation/journey critical paths.",
        ),
        details="""## Steps
- [x] Moderation keyword / strike tests (as shipped)
- [x] Payments corridor routing unit tests (as shipped)
- [x] Onboarding widget test (as shipped)
- [ ] Expand identity gate matrix coverage
- [ ] Expand journey state machine coverage
""",
        as_a="engineer",
        want="fast unit regression for safety rules",
        so_that="refactors do not break bans/identity/journey",
        acceptance=ac(
            "Moderation rules covered",
            "Identity gate tests present or listed as gap",
            "Journey state tests present or listed as gap",
        ),
        status="done",
        developer_note=note(
            "Baseline unit tests exist for moderation/payments/onboarding; expansion gaps listed in steps.",
            "Keeps core safety logic testable.",
            "Add deeper identity/journey matrices next.",
        ),
    ),
    card(
        id="gudgide-test-integration-rules",
        phase="sdlc-5-testing",
        title="Tests · Auth / Firestore rules integration",
        description=goal(
            "Integration evidence for Auth and Firestore security rules (RBAC).",
            "Unit UI tests cannot prove rules deny unauthorized reads.",
            "Rules tests or documented manual integration checklist completed.",
        ),
        details="""## Steps
- [ ] Emulator or CI rules tests for user/staff/unauth
- [ ] Verify identity-gated chat write paths
- [ ] Verify feedback/flags staff reads
- [ ] Document results on this card
""",
        as_a="security-minded engineer",
        want="proof that Firestore rules enforce RBAC",
        so_that="community data is not world-readable",
        acceptance=ac(
            "Unauthenticated access denied for private collections",
            "Users cannot read others' PII",
            "Staff can read flags/feedback",
        ),
        status="todo",
        priority="high",
    ),
    card(
        id="gudgide-test-smoke-uat",
        phase="sdlc-5-testing",
        title="Tests · web/mobile smoke + NG/UK UAT",
        description=goal(
            "Web smoke, one mobile smoke, and UAT checklist for NG vs UK onboarding paths.",
            "Corridor differences (identity prompts, hubs, payment rails) must be owner-verified.",
            "Checklist in docs/sdlc/05-testing.md executed or deferred with notes.",
        ),
        details="""## Steps
- [x] Local Chrome smoke historically verified
- [ ] Production Hosting smoke checklist signed
- [ ] One mobile device/simulator smoke
- [ ] NG UAT path
- [ ] UK UAT path
""",
        as_a="product owner",
        want="to walk NG and UK onboarding on real builds",
        so_that="corridor bugs are caught before marketing push",
        acceptance=ac(
            "Web smoke recorded",
            "Mobile smoke recorded or deferred",
            "NG and UK UAT rows checked or deferred with reason",
        ),
        status="todo",
        priority="high",
    ),
]

# --- Phase 6 ---
CARDS += [
    card(
        id="sdlc-anchor-6-deployment",
        phase="sdlc-6-deployment",
        title="6 · Deploy to production (or linked host)",
        description=goal(
            "Release GudGuide Flutter web into Firebase Hosting project `gudgide` and document mobile tracks.",
            "Value is unrealised until users can reach the live site.",
            "Hosting live at https://gudgide.web.app; Ship reports use project id `gudgide` — see `docs/sdlc/06-deployment.md`.",
        ),
        details="""## Steps
- [x] Confirm host/ship from `.yuzuup/auto-mode.json`
- [x] Deploy Flutter web to Hosting `gudgide`
- [ ] Document mobile TestFlight/Play internal tracks when ready
- [x] Link docs/sdlc/06-deployment.md
""",
        as_a="operator",
        want="a successful release to the agreed environment",
        so_that="users can reach GudGuide on the web",
        acceptance=ac(
            "Hosting URL serves the app",
            "Ship report uses real project id gudgide",
            "Mobile track doc card exists",
        ),
        status="done",
        priority="medium",
        developer_note=note(
            "Flutter web deployed to Firebase Hosting gudgide; deployment docs published.",
            "MVP is reachable at gudgide.web.app.",
            "Mobile internal tracks still todo until first uploads.",
        ),
    ),
    card(
        id="gudgide-deploy-hosting",
        phase="sdlc-6-deployment",
        title="Deploy · Flutter web to Firebase Hosting gudgide",
        description=goal(
            "Deploy Flutter web build to Firebase Hosting on project `gudgide` (771833180978).",
            "Web is the primary public surface for early corridor users.",
            "https://gudgide.web.app serves the GudGuide app.",
        ),
        details="""## Steps
- [x] Build Flutter web release
- [x] `firebase deploy --only hosting` (or project script)
- [x] Verify boot at Hosting URL
- [x] Deploy rules/functions when changed
""",
        as_a="release engineer",
        want="GudGuide web live on Firebase Hosting",
        so_that="the product has a public URL",
        acceptance=ac(
            "Hosting project is gudgide",
            "URL loads app shell",
            "Ship report names gudgide",
        ),
        status="done",
        developer_note=note(
            "Hosting deploy completed for project gudgide.",
            "Public web surface available.",
            "Re-deploy after major web shell changes.",
        ),
    ),
    card(
        id="gudgide-deploy-mobile-tracks",
        phase="sdlc-6-deployment",
        title="Deploy · document TestFlight / Play internal tracks",
        description=goal(
            "Document iOS TestFlight and Android Play internal testing tracks when mobile builds are ready.",
            "Mobile distribution needs a repeatable internal track before public store listing.",
            "Runbook exists for uploading internal builds (even if first upload is later).",
        ),
        details="""## Steps
- [ ] Confirm bundle / application ids for store consoles
- [ ] Write TestFlight internal steps
- [ ] Write Play internal testing steps
- [ ] Link from docs/sdlc/06-deployment.md
""",
        as_a="mobile release owner",
        want="documented internal mobile tracks",
        so_that="testers can install without public store review",
        acceptance=ac(
            "TestFlight steps documented",
            "Play internal steps documented",
            "Ids match Firebase/app configs",
        ),
        status="todo",
        priority="medium",
    ),
]

# --- Phase 7 ---
CARDS += [
    card(
        id="sdlc-anchor-7-maintenance",
        phase="sdlc-7-maintenance",
        title="7 · Set up maintenance and operations",
        description=goal(
            "Monitor performance, fix post-launch issues, apply patches, and plan feature updates for GudGuide.",
            "Launch is not the end of the lifecycle — especially for moderated community + AI advice.",
            "Ops checklist in `docs/operations.md` + maintenance cards — see `docs/sdlc/07-maintenance.md`.",
        ),
        details="""## Steps
- [x] Define monitoring / health checks (doc)
- [x] Document incident / support contact path
- [x] Note patch cadence
- [x] Capture ISO/IAA backlog as todo
- [x] Link docs/sdlc/07-maintenance.md
""",
        as_a="maintainer",
        want="a clear ops and patch plan",
        so_that="production issues have an owned path",
        acceptance=ac(
            "Ops doc exists",
            "Support path card exists",
            "Monitoring card exists",
            "ISO/IAA backlog card exists as todo",
        ),
        status="done",
        priority="medium",
        developer_note=note(
            "Operations docs + maintenance child cards published; monitoring enablement remains todo.",
            "Gives post-launch structure.",
            "Enable Crashlytics/App Check when owner approves.",
        ),
    ),
    card(
        id="gudgide-ops-monitoring",
        phase="sdlc-7-maintenance",
        title="Ops · monitoring (Crashlytics / App Check)",
        description=goal(
            "Enable and operate monitoring: Crashlytics, App Check when approved, plus Firebase console health.",
            "Without crash/abuse signals, production incidents stay invisible.",
            "Monitoring enablement tracked; console health path documented.",
        ),
        details="""## Steps
- [x] Document Firebase console monitoring path
- [ ] Enable Crashlytics
- [ ] Enable App Check
- [ ] Define alert owner
""",
        as_a="ops engineer",
        want="crash and abuse signals for gudgide",
        so_that="we can respond to production failures",
        acceptance=ac(
            "Console path documented",
            "Crashlytics enabled or explicitly deferred",
            "App Check enabled or explicitly deferred",
        ),
        status="todo",
        priority="high",
    ),
    card(
        id="gudgide-ops-support-path",
        phase="sdlc-7-maintenance",
        title="Ops · support / flagged review path",
        description=goal(
            "Document and operate the support path: feedback inbox, moderation flags, HITL escalations.",
            "Community trust depends on a real CS review loop.",
            "Support path documented and wired to admin surfaces.",
        ),
        details="""## Steps
- [x] Feedback → admin inbox path
- [x] Moderation flags → CS list / 2-strike ban
- [x] HITL escalations → staff review
- [x] Document in docs/operations.md
""",
        as_a="CS lead",
        want="a clear flagged-user and HITL review path",
        so_that="reports do not die in Firestore unread",
        acceptance=ac(
            "Feedback path documented",
            "Flag review path documented",
            "HITL path documented",
        ),
        status="done",
        developer_note=note(
            "Support/flagged/HITL path documented and reflected in admin MVP surfaces.",
            "Ops can act on community signals.",
            "Staffing SLAs still to be set by owner.",
        ),
    ),
    card(
        id="gudgide-ops-patch-cadence",
        phase="sdlc-7-maintenance",
        title="Ops · patch cadence",
        description=goal(
            "Define weekly dependency review, rules review before PII production, and Functions redeploy after RAG corpus updates.",
            "Unpatched Flutter/Firebase deps and stale RAG corpora are operational risk.",
            "Cadence written in docs/operations.md and this card.",
        ),
        details="""## Cadence
| When | Action |
| --- | --- |
| Weekly | `flutter pub outdated` |
| Pre-PII prod | Rules + ICO/DPIA gate review |
| Corpus change | Redeploy RAG Functions |

## Steps
- [x] Write cadence doc
- [ ] First weekly review logged
""",
        as_a="maintainer",
        want="a predictable patch rhythm",
        so_that="security and corpus freshness do not rely on memory",
        acceptance=ac(
            "Cadence table published",
            "Owner of weekly review named or deferred",
        ),
        status="done",
        priority="medium",
        developer_note=note(
            "Patch cadence documented in operations + sdlc maintenance docs.",
            "Creates a repeatable ops habit.",
            "Log the first weekly review on this card when run.",
        ),
    ),
    card(
        id="gudgide-backlog-iso-iaa",
        phase="sdlc-7-maintenance",
        title="Backlog · ISO / IAA / SIC (revenue-gated)",
        description=goal(
            "Keep ISO certification, IAA partnerships, and planned SIC filings visible as revenue-gated backlog — not MVP blockers.",
            "These programmes matter for trust but must not stall the corridor MVP.",
            "Backlog card lists ISO 27001/42001, IAA contracts, SIC 85609/78109/78300, and related Won’t items.",
        ),
        details="""## Backlog
- [ ] ISO 27001 / 42001 certification programme
- [ ] IAA-regulated adviser partnership contracts
- [ ] University recruitment referral agreements
- [ ] Companies House SIC adds: 85609, 78109, 78300
- [ ] Live Meet & Greet venues (from SRS Won’t)
- [ ] Remittance/cargo/investments (from SRS Won’t)

## Constraints
- Do not start as MVP work without owner revenue gate unlock
""",
        as_a="company director",
        want="revenue-gated compliance partnerships tracked",
        so_that="they unlock when funding/revenue allows",
        acceptance=ac(
            "ISO/IAA/SIC items listed",
            "Marked revenue-gated / non-MVP",
            "Linked from requirements Won’t card",
        ),
        status="todo",
        priority="low",
        operational_phase="BLUEPRINT",
    ),
]


def upsert_phases() -> None:
    PHASES_PATH.parent.mkdir(parents=True, exist_ok=True)
    PHASES_PATH.write_text(json.dumps(PHASES, indent=2) + "\n", encoding="utf-8")
    print(f"Wrote {len(PHASES)} phases → {PHASES_PATH}")


def upsert_tasks() -> None:
    data = json.loads(TASKS_PATH.read_text(encoding="utf-8"))
    by_id = {t["id"]: t for t in data.get("tasks", [])}
    created = updated = 0
    for new in CARDS:
        old = by_id.get(new["id"])
        if old:
            preserve = {
                k: old[k]
                for k in (
                    "createdAt",
                    "createdByUid",
                    "assignedUserId",
                    "lastAssignedByUid",
                    "updatedBy",
                )
                if k in old
            }
            merged = {**old, **new, **preserve, "updatedAt": NOW}
            # Keep richer existing developer notes if new is generic and old exists? Prefer new comprehensive notes.
            by_id[new["id"]] = merged
            updated += 1
        else:
            by_id[new["id"]] = new
            created += 1

    # Also attach projectPhaseId to known related historical cards when missing
    links = {
        "task-1794514231307": "sdlc-1-planning",
        "task-1794514173280": "sdlc-1-planning",
        "task-1794514337184": "sdlc-4-implementation",
        "task-1794514343128": "sdlc-4-implementation",
        "task-1794514358264": "sdlc-3-design",
        "task-1794514940571": "sdlc-4-implementation",
    }
    linked = 0
    for tid, phase in links.items():
        if tid in by_id and not by_id[tid].get("projectPhaseId"):
            by_id[tid]["projectPhaseId"] = phase
            by_id[tid]["updatedAt"] = NOW
            linked += 1

    # Stable ordering: existing non-sdlc order preserved roughly by sorting sdlc-related after
    data["tasks"] = list(by_id.values())
    # Mark project not local-only if field present — leave as-is; sync handles cloud
    TASKS_PATH.write_text(json.dumps(data, indent=2) + "\n", encoding="utf-8")
    print(
        f"Tasks upserted: created={created} updated={updated} linked_phase={linked} total={len(data['tasks'])}"
    )


def main() -> None:
    upsert_phases()
    upsert_tasks()


if __name__ == "__main__":
    main()
