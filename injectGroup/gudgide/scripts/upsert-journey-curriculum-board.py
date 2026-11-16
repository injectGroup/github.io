#!/usr/bin/env python3
"""Upsert Journey Stage Curriculum Kanban cards into .yuzuup/tasks.json (FI-free language)."""

from __future__ import annotations

import json
from datetime import datetime, timezone
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
PROJECT_ID = "bQ5EEWiEtTxsf1QiguEw"
TASKS_PATH = ROOT / ".yuzuup" / "tasks.json"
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


STAGES = [
    {
        "n": 1,
        "title": "First steps to travelling and living abroad",
        "tasks": [
            "Credential / eligibility audit (pathway-specific)",
            "Route clarity briefing (learn)",
            "Track choice after diagnostic (e.g. sponsorship vs exam-first)",
        ],
    },
    {
        "n": 2,
        "title": "Capital, funding and credentialing",
        "tasks": [
            "Relocation budget / proof-of-funds plan",
            "Funding track selection (self-funded vs capital sponsorship)",
            "Credential / English / regulatory pin stubs",
        ],
    },
    {
        "n": 3,
        "title": "Application, visa and pre-departure",
        "tasks": [
            "Application / CoS / CAS dossier stubs",
            "Advisor checkpoint: pre-visa audit (HITL)",
            "Flight, TB, 90-day landing cash plan stubs",
        ],
    },
    {
        "n": 4,
        "title": "First 90 days",
        "tasks": [
            "Digital status and ID setup",
            "Primary healthcare registration",
            "Financial rails (bank + tax ID)",
            "Scam-free housing / lease review",
            "Advisor checkpoint: lease or job contract review",
        ],
    },
    {
        "n": 5,
        "title": "Career acceleration and income growth",
        "tasks": [
            "Local CV and LinkedIn localisation",
            "License conversion / onboarding stubs",
            "Credit score engine stubs",
            "Workplace rights and tax code audit",
            "Advisor checkpoint: tax structuring (placeholder)",
        ],
    },
    {
        "n": 6,
        "title": "Cross-border life and family",
        "coming_soon": True,
        "tasks": [
            "Smart remittances education (Coming soon — no live product)",
            "Family sponsorship threshold calculator stub",
            "ILR / citizenship absence tracker stub",
        ],
    },
    {
        "n": 7,
        "title": "Diaspora wealth and trade",
        "coming_soon": True,
        "tasks": [
            "Host-country wealth building education (Coming soon)",
            "Safe home-country investing education (Coming soon)",
            "Import / export awareness (Coming soon — no marketplace)",
        ],
    },
]

PATHWAYS = [
    "workers",
    "students",
    "asylum",
    "family",
    "innovator",
    "ancestryYms",
    "temporaryReligious",
    "visitors",
    "other",
]


def base_task(
    *,
    task_id: str,
    title: str,
    description: str,
    details: str,
    phase: str,
    priority: str = "high",
    status: str = "todo",
    user_want: str,
    user_so: str,
    acceptance: str,
) -> dict:
    return {
        "id": task_id,
        "projectId": PROJECT_ID,
        "epicId": None,
        "projectPhaseId": phase,
        "title": title,
        "description": description,
        "details": details,
        "userStoryAsA": "gudgide corridor user",
        "userStoryIWant": user_want,
        "userStorySoThat": user_so,
        "acceptanceCriteria": acceptance,
        "operationalPhase": "CONSTRUCT" if phase.startswith("sdlc-4") else "BLUEPRINT",
        "priority": priority,
        "status": status,
        "createdAt": NOW,
        "updatedAt": NOW,
        "metadata": {
            "workspacePath": str(ROOT),
            "sdlcPhaseId": phase,
            "taskName": title,
            "source": "journey-curriculum-scaffold",
            "taskId": task_id,
        },
        "suppressTaskAssignedEmail": True,
        "suppressTaskCreatedEmail": True,
    }


def build_cards() -> list[dict]:
    cards: list[dict] = []

    cards.append(
        base_task(
            task_id="gudgide-design-journey-curriculum",
            title="Design · Journey stage curriculum HLD",
            description=goal(
                "Publish the Journey stage curriculum HLD: 7 stages, pathway task matrices, tracks, relocation vault, advisor checkpoints.",
                "The MVP checklist cannot scale to deliverable-driven progression without a shared schema and IA.",
                "docs/design/journey-curriculum.md exists; architecture.md journeys row matches Firestore shape.",
            ),
            details="""## Steps
- [ ] Document 7 Journey stages and pathway-specific Stages 1–3
- [ ] Define tracks, vault, advisor checkpoints
- [ ] Mark Stages 6–7 Coming soon (no remittance/invest product)
- [ ] Align Firestore `journeys/{uid}` + `tasks` subcollection

## Files
| Area | Change |
| --- | --- |
| `docs/design/journey-curriculum.md` | Curriculum source of truth |
| `docs/architecture.md` | journeys collection update |

## Constraints
- No external program branding in docs
- Stages 6–7 inventory only; no live remittance/invest
""",
            phase="sdlc-3-design",
            user_want="a clear Journey curriculum design",
            user_so="implementation stays consistent across pathways",
            acceptance=ac(
                "journey-curriculum.md published with FI-free language",
                "architecture journeys fields updated",
                "Stages 6–7 explicitly Coming soon / Won’t product",
            ),
        )
    )

    for s in STAGES:
        coming = s.get("coming_soon", False)
        task_lines = "\n".join(f"- [ ] {t}" for t in s["tasks"])
        pathway_note = (
            "Pathway-specific variants for Stages 1–3; shared settlement for 4–5."
            if s["n"] <= 5
            else "Deferred product; board inventory + Coming soon UI only."
        )
        cards.append(
            base_task(
                task_id=f"gudgide-design-journey-stage-{s['n']}",
                title=f"Design · Journey stage {s['n']} · {s['title']}",
                description=goal(
                    f"Specify Journey stage {s['n']} ({s['title']}) purpose, pathway variants, tracks, and tasks.",
                    "Each stage needs a design card so the board mirrors the full curriculum.",
                    f"Stage {s['n']} design card lists all tasks; "
                    + ("Coming soon constraints documented." if coming else "ready for implementation."),
                ),
                details=f"""## Purpose
{s['title']}

## Pathway coverage
{pathway_note}

Pathways: {', '.join(PATHWAYS)}

## Tasks
{task_lines}

## Constraints
{'- UI Coming soon; no remittance/invest shipping' if coming else '- Stub content OK for scaffold'}
""",
                phase="sdlc-3-design",
                priority="low" if coming else "medium",
                user_want=f"Journey stage {s['n']} designed",
                user_so="builders know tasks and tracks before coding",
                acceptance=ac(
                    f"Stage {s['n']} tasks listed",
                    "Pathway/track notes present",
                    "Coming soon / product Won’t noted when applicable",
                ),
            )
        )

    impl_verticals = [
        (
            "gudgide-journey-curriculum-model",
            "Journey · Firestore model + JourneyService",
            "Persist journeys/{uid} + tasks subcollection; seed on onboarding/restore; retire in-memory journeyStep.",
            """## Steps
- [ ] journeys/{uid} fields + stageStatus map
- [ ] journeys/{uid}/tasks/{taskId}
- [ ] firestore.rules for tasks
- [ ] JourneyService seed/load/advance
- [ ] Hook AuthService restore + onboarding complete

## Files
| Area | Change |
| --- | --- |
| `lib/services/journey_service.dart` | CRUD + seed |
| `lib/core/session_state.dart` | Drop checkbox advance |
| `firestore.rules` | tasks subcollection |
""",
            "high",
        ),
        (
            "gudgide-journey-catalog-seed",
            "Journey · pathway×stage×task catalog stubs",
            "Author static curriculum catalog covering all MigrationPathway values and stages 1–7 (6–7 coming_soon).",
            """## Steps
- [ ] Dart catalog: stages, tasks, tracks per pathway
- [ ] Seed journey tasks from catalog
- [ ] Stages 6–7 marked coming_soon

## Files
| Area | Change |
| --- | --- |
| `lib/features/journey/journey_catalog.dart` | Full stub catalog |
""",
            "high",
        ),
        (
            "gudgide-journey-ui-stages",
            "Journey · stage accordion UI + task workspace",
            "Rebuild JourneyScreen with stage cards, status pills, task sheet, and Relocation dossier download.",
            """## Steps
- [ ] Header: pathway, corridor, target, Download Relocation Dossier
- [ ] Expandable stage cards; active expanded by default
- [ ] Task workspace sheet (learn / submit / AI verify)
- [ ] Stages 6–7 Coming soon (no submit)

## Files
| Area | Change |
| --- | --- |
| `lib/features/journey/journey_screen.dart` | UI rebuild |
| `lib/features/journey/task_workspace_sheet.dart` | Task sheet |
""",
            "high",
        ),
        (
            "gudgide-journey-vault",
            "Journey · Relocation vault Storage uploads",
            "Upload task attachments to journeys/{uid}/vault and index URLs on task docs.",
            """## Steps
- [ ] Vault upload path (reuse identity upload patterns)
- [ ] Attach URL on task submit
- [ ] Dossier Markdown export from verified tasks

## Constraints
- Markdown export first; PDF optional later
""",
            "medium",
        ),
        (
            "gudgide-journey-ai-audit",
            "Journey · auditJourneyTask AI verify",
            "Callable that audits task submissions and writes aiAuditFeedback; freeze+HITL for personalised immigration advice.",
            """## Steps
- [ ] functions auditJourneyTask
- [ ] Client submit → audit → update task status
- [ ] Compliance freeze aligns with ragChat

## Files
| Area | Change |
| --- | --- |
| `functions/index.js` | auditJourneyTask |
| `lib/services/journey_service.dart` | client call |
""",
            "high",
        ),
        (
            "gudgide-journey-advisor-checkpoints",
            "Journey · advisor checkpoints (HITL)",
            "Move paid advisor gates to Stage 3 pre-visa, Stage 4 lease/contract, Stage 5 tax placeholder.",
            """## Steps
- [ ] advisor_checkpoint task kind opens Plan / escalateHitl
- [ ] Remove end-of-list-only advisor CTA as sole gate

## Constraints
- Reuse PlanScreen payments; no new remittance product
""",
            "medium",
        ),
        (
            "gudgide-journey-chat-badges",
            "Journey · stage-complete badges + optional chat",
            "On stage complete, award journey badge and optionally post a milestone win to community chat.",
            """## Steps
- [ ] Badge on journeys/{uid}.badges
- [ ] Optional community ChatLine / Firestore message
- [ ] Respect identity gate for community post
""",
            "medium",
        ),
    ]

    for tid, title, outcome, details, pri in impl_verticals:
        cards.append(
            base_task(
                task_id=tid,
                title=title,
                description=goal(
                    outcome,
                    "Journey must become a durable, deliverable-driven curriculum engine.",
                    f"Card `{tid}` implemented and syncable on the board.",
                ),
                details=details,
                phase="sdlc-4-implementation",
                priority=pri,
                user_want="a stage-based Journey that saves my progress",
                user_so="I advance by completing real tasks, not checkbox taps",
                acceptance=ac(
                    "Steps complete or explicitly deferred",
                    "No related analyze errors for touched code",
                    "FI-free language in UI and code comments",
                ),
            )
        )

    for s in STAGES:
        coming = s.get("coming_soon", False)
        task_lines = "\n".join(f"- [ ] {t}" for t in s["tasks"])
        cards.append(
            base_task(
                task_id=f"gudgide-journey-stage-{s['n']}",
                title=f"Journey · stage {s['n']} · {s['title']}",
                description=goal(
                    f"Implement Journey stage {s['n']} ({s['title']}) catalog tasks and UI behaviour.",
                    "Per-stage cards keep the full curriculum auditable on Yuzu.",
                    "Stage tasks appear in catalog and Journey UI; "
                    + (
                        "Coming soon lock in app."
                        if coming
                        else "learn/submit/verify stubs work."
                    ),
                ),
                details=f"""## Steps
{task_lines}

## Pathway variants
Stages 1–3: customize by MigrationPathway. Stages 4–5: shared. Stages 6–7: Coming soon.

## Constraints
{'- UI Coming soon; no remittance/invest shipping' if coming else '- Stub titles and why-copy sufficient for scaffold'}
""",
                phase="sdlc-4-implementation",
                priority="low" if coming else "medium",
                status="todo",
                user_want=f"to complete Journey stage {s['n']}",
                user_so="my relocation progress is structured and verifiable",
                acceptance=ac(
                    f"Stage {s['n']} tasks present in catalog",
                    "Status pills reflect locked/active/completed/coming_soon",
                    "Coming soon stages reject submit in UI" if coming else "Tasks open workspace sheet",
                ),
            )
        )

    return cards


def main() -> None:
    data = json.loads(TASKS_PATH.read_text())
    by_id = {t["id"]: t for t in data.get("tasks", [])}
    for card in build_cards():
        existing = by_id.get(card["id"])
        if existing:
            for key in (
                "title",
                "description",
                "details",
                "userStoryAsA",
                "userStoryIWant",
                "userStorySoThat",
                "acceptanceCriteria",
                "projectPhaseId",
                "priority",
                "operationalPhase",
                "metadata",
            ):
                existing[key] = card[key]
            if existing.get("status") not in ("done", "in-progress"):
                existing["status"] = card["status"]
            existing["updatedAt"] = NOW
        else:
            data.setdefault("tasks", []).append(card)
            by_id[card["id"]] = card
    data["lastSync"] = NOW
    TASKS_PATH.write_text(json.dumps(data, indent=2) + "\n")
    print(f"Upserted {len(build_cards())} journey curriculum cards → {TASKS_PATH}")


if __name__ == "__main__":
    main()
