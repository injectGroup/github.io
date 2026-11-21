# Help manual + AI in-app deep links

## Goal

Members get a proper product tutorial in **Help & Support**, and the AI guide can explain a surface then open it with a tappable chip.

## Source of truth

| Layer | Path |
| --- | --- |
| Flutter catalog | `lib/core/app_nav_catalog.dart` |
| Functions mirror | `functions/lib/siteGuide.js` (`getAppGuide`, `normalizeAppActions`) |
| Shell navigation | `lib/core/app_nav_scope.dart` (`AppNavController`) |
| Help UI | `lib/features/help/help_support_screen.dart` → **How gudgide works** |
| AI chips | `lib/widgets/app_action_chips.dart` |

Catalog ids are stable (`chat.home`, `profile.identity`, …). Keep Dart and JS copies aligned when you add a section.

## AI contract

`ragChat` JSON may include:

```json
"appActions": [{ "target": "profile.identity", "label": "Identity documents" }]
```

- Max five actions; unknown targets stripped server-side.
- Separate from `citations[]` (external GOV.UK / allowlisted URLs).
- Prompt: call `get_app_guide`, then emit `appActions` for how-to questions.
- Copy: simple British English (`personalised`, `adviser`).

## Navigation behaviour

1. Pop routes above the shell (`popUntil` first).
2. Switch bottom-nav tab when `tabIndex` is set.
3. Push or present secondary surfaces (`settings`, `plan`, `notes`, `playerCard`, legal, dossier, tour).

Admin is excluded from the member catalog.

Staff Admin navigation uses a separate catalog (`lib/core/admin_nav_catalog.dart` + `functions/lib/adminSiteGuide.js`) on `ragChat` surface **`staff_ops`** only — see `docs/design/staff-knowledge-hub.md`.

## Rights & legal deep links (compliance)

| Id | Opens |
| --- | --- |
| `help.legal_terms` | Terms |
| `help.legal_protection` | Customer Protection |
| `help.legal_privacy` | Privacy Policy |
| `help.legal_community_rules` | Community Rules |
| `help.rights` | Your data & rights hub |
| `help.rights.request` | Rights request form |
| `settings.account` | Account / delete |
| `settings.ai_consent` | AI guide toggle |
| `admin.dashboard.deletions` | Deletion queue + erase-now |
| `admin.safety.rights` | Rights case queue |

Keep Dart (`app_nav_catalog.dart` / `admin_nav_catalog.dart`) and Functions (`siteGuide.js` / `adminSiteGuide.js`) aligned.

## Related

- Coach-marks spotlight tour: Help → **Take a tour** (`task-1794736646399`).
- Shell section cards: `docs/design/shell-section-cards.md`.
- Staff Knowledge Hub: `docs/design/staff-knowledge-hub.md`.
- Compliance perimeter: `docs/design/compliance-perimeter.md`.
