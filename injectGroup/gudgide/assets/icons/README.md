# Gudgide icon system (dual pack + icon font)

## Packs

| Pack | Use | Format | Tint |
| --- | --- | --- | --- |
| **Icon font** | Admin chips/tabs and other `IconData` slots (Material replacements) | `assets/fonts/GudgideIcons.ttf` → [`GudgideIcons`](../../lib/core/icons/gudgide_icon_data.dart) | Yes — `Icon(…, color:)` / `IconTheme` |
| **Brand** | Journey phases, Discover orbs/categories, AI, badge, streak, marketing | PNG (`png/1x\|2x\|3x\|master`) + flat SVG helpers in `brand/svg/` | Do not tint (pre-colored 3D clay) |
| **UI 3D** | Main shell bottom menubar + chat send (`gg_send` on liquid glass) | PNG `ui3d/png/` matching brand clay style | Do not tint |
| **UI SVG** | Remaining chrome via `AppIcon` fallback | SVG `ui/outline/` + `ui/filled/`; PNG exports `ui/png/{24,48,72}` | Tint via `ColorFilter` / `AppIcon.color` |

Style source of truth for brand/nav: 3D matte clay (suitcase / plane / house / star) and Discover colored orbs. Chrome `IconData` glyphs match the outline SVG grid (Material-like strokes).

**Badges of honour (Niche A — relocation toolkit):** shelf medal clay lives under `brand/png` as `gg_badge_*` (passport, certificate, calendar_90, family, sapling, wealth_growth, housing_key, exam) plus phase/macro icons reused where unique. Governing doc: [`docs/design/badges-of-honour.md`](../../docs/design/badges-of-honour.md).

Places of worship (`gg_church`, `gg_temple`, `gg_mosque`) ship in every pack: UI outline/filled SVG + PNG exports, icon font, brand flat SVG, and clay 3D under `brand/png` + `ui3d/png`. Discover Faith submenu uses the tintable mosque glyph (`GudgideIcon.mosque`).

## Grid (UI)

- ViewBox: `0 0 24 24`
- Live padding: 2px inset (content roughly 2…22)
- Stroke: ~2px, round caps/joins
- Colour: `#000000` only (developers tint in code)

## Naming

- UI: `gg_<name>.svg` in `outline/` or `filled/`
- Brand: `gg_<domain>_<name>.png` / `.svg`
- Font: `gg_search.svg` → `GudgideIcons.search`

## Flutter

### Chrome icons (tintable like Material)

Prefer **SVG via `AppIcon`** for in-app chrome (reliable tint; works with hot reload):

```dart
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/widgets/app_icon.dart';

AppIcon(GudgideIcon.search, color: scheme.primary, forceSvg: true);
AppIcon(GudgideIcon.flag, size: 16, forceSvg: true);
```

Optional **icon font** (`GudgideIcons` / `IconData`) for true `Icon(...)` slots. After adding/changing the font in `pubspec.yaml`, do a **full restart** (hot reload will not load new font assets — missing glyphs show as □/X).

```dart
Icon(GudgideIcons.search, color: scheme.primary);
```

Regenerate the font after editing outline SVGs:

```bash
cd scripts/icon-font && npm install && npm run generate
```

### Asset widgets (clay / brand)

```dart
AppIcon(GudgideIcon.navChat, filled: selected, color: scheme.onSurface);
AppBrandIcon(GudgideBrandIcon.phasePrepare, size: 48);
```

**Do not** replace the main shell menubar clay `AppIcon`s with the icon font.
Chat composers use [`ChatSendButton`](../../lib/widgets/chat_send_button.dart) (liquid glass + clay `gg_send`) — the only non-menubar clay chrome exception. Other send actions (partner request, dossier invite) stay tintable SVG/`forceSvg`.

## Graphic design

- Brand masters: `brand/png/master/` (512) and `*@1024.png`
- UI raster: `ui/png/24|48|72`
- Flat brand vectors: `brand/svg/`

## iOS Liquid Glass

- **Launcher:** [`assets/brand/liquid-glass/README.md`](../brand/liquid-glass/README.md) + `ios/Runner/AppIcon.icon` (black plate + pure **white thick outline** handshake; prior dark-on-light archived under `liquid-glass/archive/`)
- **In-app:** glass is **background only** (`LiquidGlassMaterial` behind Material nav / sheet header). Gudgide clay `AppIcon`s and brand colors stay. `AppSectionCard` stays Material.
