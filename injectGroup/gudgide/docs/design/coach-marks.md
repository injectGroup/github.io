# Coach marks — shell spotlight tour

Post-onboarding discovery overlay for the five main tabs (Chat · Discover · Journey · Workspace · Profile). Admin is excluded.

## Voice

Tour titles, bodies, and chrome labels come from [`lib/core/gudgide_voice.dart`](../../lib/core/gudgide_voice.dart) (`GudgideTourVoice` + `GudgideVoiceChrome`). Tone: friendly host, simple English, light emoji in titles when helpful — not robotic product copy.

Each home-tab step also carries a short **key features** list (Chat · Discover · Journey · Workspace · Profile). The coach card renders those as gold-dot bullets under the body so members see what matters inside that menu — not only a vague one-liner.

**Viewport:** `resolveCoachCardPlacement` keeps the card inside safe insets (flip above the hole when needed, clamp top/left, `maxHeight` so Next cannot paint under the home indicator). Body/features scroll inside the card when height is capped.

## Behaviour

- **Auto-start once** when the shell opens and `users/{uid}.shellTourComplete` is false.
- **Skip / Got it** sets `shellTourComplete` and persists via `AuthService.persistProfile`.
- **Replay:** Help & Support → Getting started → **Take a tour** (`force: true`).

## Visual

- Scrim with rounded hole-punch + gold accent ring (`GudGideColors.goldBright`).
- Coach card: `surfaceContainerHigh`, 16px corners, progress dots, Back / Skip / Next|Got it.
- Respect `MediaQuery.disableAnimationsOf` (no pulse / instant card move).

## Code

| Path | Role |
| --- | --- |
| `lib/core/gudgide_voice.dart` | Tone principles + tour copy + chrome labels |
| `lib/features/coach_marks/` | Controller, steps, spotlight, tooltip, overlay |
| `lib/app_shell.dart` | Host, nav bar key, auto-start |
| `CoachTourTargets.chatComposer` / `profileHelp` | In-tab anchors |

Tour chrome is **out of scope** for the shell section-card contract; targets on Profile / Journey / Discover still follow [`shell-section-cards.md`](shell-section-cards.md).
