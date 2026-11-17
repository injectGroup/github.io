# Gudgide icon system (dual pack)

## Packs

| Pack | Use | Format | Tint |
| --- | --- | --- | --- |
| **Brand** | Journey phases, Discover orbs/categories, AI, badge, streak, marketing | PNG (`png/1x|2x|3x|master`) + flat SVG helpers in `brand/svg/` | Do not tint (pre-colored 3D clay) |
| **UI 3D** | Bottom nav + key chrome (send/search/settings) | PNG `ui3d/png/` matching brand clay style | Do not tint |
| **UI SVG** | Remaining chrome fallback | SVG `ui/outline/` + `ui/filled/`; PNG exports `ui/png/{24,48,72}` | Tint via `ColorFilter` / `AppIcon.color` |

Style source of truth: 3D matte clay (suitcase / plane / house / star) and Discover colored orbs — not flat stroke glyphs.

## Grid (UI)

- ViewBox: `0 0 24 24`
- Live padding: 2px inset (content roughly 2…22)
- Stroke: ~2px, round caps/joins
- Colour: `#000000` only (developers tint in code)

## Naming

- UI: `gg_<name>.svg` in `outline/` or `filled/`
- Brand: `gg_<domain>_<name>.png` / `.svg`

## Flutter

Use `AppIcon(GudgideIcon.xxx)` from `lib/widgets/app_icon.dart`.

```dart
AppIcon(GudgideIcon.navChat, filled: selected, color: scheme.onSurface);
AppIcon.brand(GudgideBrandIcon.phasePrepare, size: 48);
```

## Graphic design

- Brand masters: `brand/png/master/` (512) and `*@1024.png`
- UI raster: `ui/png/24|48|72`
- Flat brand vectors: `brand/svg/`

## iOS Liquid Glass launcher icon

Home-screen launcher only — **not** in-app Flutter chrome (nav, tab bar, chat). Verify on an iOS 26+ Home Screen after delete+reinstall; use wallpaper **Customise → Clear/Tinted** to see glass clearly. Layer sources and reopen notes: [`assets/brand/liquid-glass/README.md`](../brand/liquid-glass/README.md). Active bundle: `ios/Runner/AppIcon.icon`.
