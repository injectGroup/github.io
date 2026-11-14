# Shell section cards (Profile · Journey · Discover)

**Status:** required UX contract for primary tab shells  
**Widget:** [`lib/widgets/app_section_card.dart`](../../lib/widgets/app_section_card.dart) (`AppSectionCard`)  
**Yuzu:** task `task-1794664802469` (section Journey & Discover like Profile)

## Goal

Primary tabs should read as **titled foreground cards on the page background** — not one flat stream of text, buttons, and one-off panels. Profile established the pattern; Journey and Discover must keep matching it.

## Required chrome (do not invent parallel recipes)

| Token | Value |
| --- | --- |
| Fill | `ColorScheme.surfaceContainerLowest` |
| Shape | 16px corner radius |
| Border | `outlineVariant` at ~50% opacity |
| Title | `titleMedium` above section body |
| Outer gap | 16px below each card |
| ListTile ink | Use `Material` (not `DecoratedBox` over ListTiles) |

Nested rows (Journey stages, Discover listings) may use a **lighter nested** fill (`surfaceContainerHighest` ~35% + 12px radius) **inside** an `AppSectionCard`. They must not replace the outer section card.

## Screen map

| Screen | Page title (outside cards) | Sections (inside `AppSectionCard`) |
| --- | --- | --- |
| Profile | Profile | Progress · country details · App |
| Journey | Journey (+ pathway) | Overview · Actions · Stages · Badges (when present) |
| Discover | Discover title | About this directory · Listings · Meet & Greet · Categories |

## Anti-regression (agents & humans)

1. **Reuse `AppSectionCard`** for new titled blocks on these tabs. Do not copy private `_FooSection` Material recipes.
2. **Do not** put Journey/Discover body content back into a flat unsectioned `ListView` of bare `Text` / `Wrap` / ad-hoc `Container` panels.
3. **Do not** restyle Profile sections with a different radius/fill while leaving Journey/Discover on the old look — one shared widget owns chrome.
4. Cursor rule: [`.cursor/rules/gudgide-shell-section-cards.mdc`](../../.cursor/rules/gudgide-shell-section-cards.mdc)
5. Widget regression: `test/app_section_card_test.dart`

## Out of scope

Chat composer, sheets, onboarding steps, and admin surfaces may use other layouts unless they are explicitly promoted into this shell contract later.
