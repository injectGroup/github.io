# Full iOS Liquid Glass conversion

## Locked decisions

- **In-app glass:** native `ios_liquid_glass` (1A) — real `UIGlassEffect` / system tab bar on iOS 26+; frosted Flutter fallback elsewhere
- **Scope:** whole-app chrome (nav, headers, sheets, key cards/actions) — not glass on every list row
- **Git:** work on `full-ios-flutter-app-conversion`; rollback tip `backup/pre-full-liquid-glass-20261117-124735` (and `main`)

## Rollback

```bash
git checkout main
# or: git checkout backup/pre-full-liquid-glass-20261117-124735
```

## Phase 0 — Safety (done)

- [x] Backup branch `backup/pre-full-liquid-glass-20261117-124735`
- [x] Feature branch `full-ios-flutter-app-conversion` (checked out)

## Phase 1 — Home Screen logo appearances (black / white / glass)

Goal: handshake stays readable and “3D” (system glass) across Default / Dark / Clear / Tinted.

- Keep **one** alpha handshake SVG in `AppIcon.icon`
- Drive color with layer `fill-specializations` (do **not** set both plain `fill` and `fill-specializations` on the same object)
  - Default / light: white mark on black plate
  - Dark: white (or light) mark on dark plate
  - Tinted: white mark (system tints plate); layer-level tinted fill only
- Clear Light/Dark are **system-derived** — no separate Clear JSON appearance
- Export preview PNGs via `ictool` (Default, Dark, ClearLight, ClearDark, Tinted*) into `assets/brand/liquid-glass/previews/`
- Reinstall on iPhone 17 Pro Max (26) simulator; Customise wallpaper to verify

## Phase 2 — Package + host wiring

- Add `ios_liquid_glass: ^0.10.0` to `pubspec.yaml`
- `Info.plist`: `io.flutter.embedded_views_preview` + `FLTEnableImpeller`
- Register `LiquidGlassNavigatorObserver` on the root `MaterialApp` / navigator
- Wrap app with `LiquidGlassThemeScope` (fallback tint tokens aligned to Gudgide theme)

## Phase 3 — Shell / bottom menu (highest visibility)

- Replace Material `NavigationBar` in `lib/app_shell.dart` with `LiquidGlassTabScaffold` (or `.shell` if IndexedStack must stay)
- Map destinations to SF Symbols where native tabs need them; keep Gudgide monochrome SVGs for Flutter fallback / liquid tier (`LiquidGlassNavItem.custom`)
- Prefer **native** tier on iOS 26+; liquid droplet optional later
- Update coach-tour targets that assume Material `NavigationBar`
- Respect native glass rules: no parent `Opacity` / clips on glass; use `LiquidGlassVisibility` to hide

## Phase 4 — Whole-app chrome (prioritized)

Apply glass only to **chrome**, not content density:

| Surface | Approach |
| --- | --- |
| App bars / floating header actions | `LiquidGlassIconButton` / `LiquidGlassActionGroup` + `LiquidGlassScrollEdgeEffect` |
| Sheets / modal chrome | Glass handle/header strip; content stays solid |
| Primary FABs / key CTAs | `LiquidGlassButton` sparingly |
| Section cards that are interactive chrome | `LiquidGlassContainer` where it aids hierarchy |
| Dense lists, chat bubbles, forms | **No** native glass (performance + Apple guidance) |

Android / web / pre–iOS 26: package frosted fallback only.

## Phase 5 — Verify + close-out

- `flutter run` on iOS 26 simulator (full restart after Impeller)
- Smoke: tab switch, push/pop hides native bar, theme light/dark, coach tour
- Yuzu task + mark done; commit on feature branch only (local-only prefs — no push unless asked)

## Constraints

- Bundle id / team unchanged
- Do not glass-wrap every widget
- Custom native-tab icons need pre-rasterized PNG bytes if not using SF Symbols
- Simulator exaggerates native glass; judge on device when possible
