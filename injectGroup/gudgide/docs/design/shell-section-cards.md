# Shell section cards (Profile · Journey · Discover · Workspace)

**Status:** required UX contract for primary tab shells  
**Widgets:** [`lib/widgets/app_section_card.dart`](../../lib/widgets/app_section_card.dart) (`AppSectionCard`, `AppSectionIntro`)  
**Yuzu:** task `task-1794664802469` (section Journey & Discover like Profile); `task-1794668183839` (actionable-only cards); Workspace epic `task-1794712199708`

## Goal

Primary tabs should read as **titled foreground cards for actionable sections on the page background** — not one flat stream of buttons and panels, and not boxing every block of explanatory copy.

## Card vs background

| Kind | Widget | Use when |
| --- | --- | --- |
| Actionable section | `AppSectionCard` | User can tap, toggle, or otherwise act (listings, stages, actions, waitlist, profile controls) |
| Context / overview | `AppSectionIntro` | Explanatory title + body that should sit on the scaffold background (no fill/border). **Default:** show on first open of that page, then stay hidden (SharedPreferences). Use `hideAfterFirstOpen: false` only for live status copy that must remain (e.g. Journey Overview stage/target). |

## Required card chrome (do not invent parallel recipes)

| Token | Value |
| --- | --- |
| Fill | `ColorScheme.surfaceContainerLowest` |
| Shape | 16px corner radius |
| Border | `outlineVariant` at ~50% opacity |
| Title | `GudGideChromeText.sectionTitle` (muted vs content) above section body |
| Intro copy | `GudGideChromeText` via `AppSectionIntro` DefaultTextStyle — nearly blends with scaffold |
| Outer gap | 16px below each card |
| ListTile ink | Use `Material` (not `DecoratedBox` over ListTiles) |

**Discover Listings exception:** the Listings / Settlement Essentials section title sits on the scaffold background. Each listing row is **full-bleed** (edge-to-edge, zero corner radius, same light fill as Journey stage rows — no outer `AppSectionCard`). Near Me vs Essentials uses a top `SegmentedButton` (not chips). Near Me categories are a **bottom icon+label submenu** (horizontally scrollable) matching Admin’s section bar — no Categories card, no section title, no Chip wrap for categories. Location + radius live in `AppSectionCard`. Meet & Greet stays in `AppSectionCard` when enabled.

**Journey Stages exception:** the Stages section title sits on the scaffold background (same title style as card headers). Each stage row is **full-bleed** (edge-to-edge, no outer `AppSectionCard`) with a stacked expand header (Expand/Collapse top-left, stage title below) so narrow widths do not squeeze the title. Actions and Badges stay in `AppSectionCard`.

**Workspace Goals exception:** Goals intro + “Your goals” title sit on the scaffold background. Each goal is its own **`AppSectionCard`** (title + type/amount/status meta only). **New goal** stays pinned at the bottom. Tapping a goal opens a near-full-height tall sheet with clear on-surface strategy, assumptions, contingencies, and check-ins — **not** an ExpansionTile or faded chrome dropdown body.

**Workspace Notes exception:** Notes intro + Scratchpad title sit on the scaffold background. Each note row is **full-bleed** (Documents checklist language — no outer Scratchpad `AppSectionCard`). Paste · Save stay pinned at the bottom. Tapping a note opens a near-full-height tall sheet for designed view/edit and interactive checklists.

## Screen map

| Screen | Page title (outside cards) | Background intro (`AppSectionIntro`) | Actionable sections (`AppSectionCard`) |
| --- | --- | --- | --- |
| Profile | Profile hero (curved header · avatar · stats · journey carousel · shortcuts on scaffold) | — | Progress · country details · App |
| Journey | Journey (+ pathway · corridor) | Overview (active stage · optional target); **Stages** title + full-bleed stage rows (exception) | Actions · Badges (when present) |
| Discover | Discover title | About Near Me / Essentials; **Listings** or **Settlement Essentials** title + full-bleed rows; top Near Me \| Essentials segment; bottom category submenu (Near Me only) | Your location + radius; Meet & Greet (when company listings enabled) |
| Workspace | Bottom bar Calendar · Goals · Notes · Documents (Calendar default); calendar chrome on scaffold | Documents privacy intro; Goals Path A planning intro; Notes intro | Rescue (when falling behind); **Goals exception:** “Your goals” title on scaffold + **one `AppSectionCard` per goal** + sticky New goal; tap opens tall detail sheet (clear on-surface plan notes — no ExpansionTile); **Notes exception:** Scratchpad title on scaffold + **full-bleed note rows** + sticky Paste/Save (no outer Scratchpad card); tap opens tall sheet; Documents: focus band + KPI tiles + primary actions on scaffold, segment bar, full-bleed checklist rows — `AppSectionCard` only for consistency-check results / help; **Travel passport strip** (UK / Nigeria passport-shaped thumbs) on scaffold above Travel checklist — see [`digital-passports.md`](./digital-passports.md) |
| Admin | Sticky “Admin” + role badge + bottom `NavigationBar` + module chips | Per-tab intro (Dashboard / Safety / …) | Modular panels via `AdminModuleShell` + `AppSectionCard`; **Home** is the full-console stats dashboard (focus band · queue pills · bento KPIs · per-section breakdowns for Dashboard · Safety · Knowledge · Partners · Insights · Team) + **Customers** module (role-scoped CRM); Alerts open as a pushed screen from the bell (Profile pattern); deletions live in the Deletions module (orange = normal priority, red = complaint); **Knowledge** modules Overview · Training · Guide · Reviews · Topics · Library (`docs/design/staff-knowledge-hub.md`) |
| Settings | AppBar “Settings” (pushed from Profile) | One-time Settings intro | Guide · Appearance · Notifications · AI companion · Staff access (when visible) · Sign-in and security · Account |

## Anti-regression (agents & humans)

1. **Reuse `AppSectionCard`** for new *actionable* titled blocks on these tabs **and Settings**. Do not copy private `_FooSection` Material recipes.
2. **Reuse `AppSectionIntro`** for non-actionable overview/about copy. Do not wrap that copy in `AppSectionCard`.
3. **Do not** put Journey/Discover actionable body content back into a flat unsectioned `ListView` of bare `Text` / `Wrap` / ad-hoc `Container` panels.
4. **Do not** restyle Profile sections with a different radius/fill while leaving Journey/Discover on the old look — one shared widget owns card chrome.
5. Cursor rule: [`.cursor/rules/gudgide-shell-section-cards.mdc`](../../.cursor/rules/gudgide-shell-section-cards.mdc)
6. Widget regression: `test/app_section_card_test.dart`

## Out of scope

Chat composer, sheets, and onboarding steps may use other layouts. **Admin is in scope** for section cards inside its tabbed console (see screen map above).
