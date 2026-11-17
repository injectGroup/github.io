# iOS Liquid Glass brand icon

## Files

| File | Role |
| --- | --- |
| `layer_foreground.png` | Transparent white handshake (1024²) |
| `layer_foreground.svg` | Potrace vector (Icon Composer source) |
| `layer_foreground_black.svg` | Black mark reference for Clear Light previews |
| `previews/appicon_*_preview.png` | Design previews (Default / Dark / Clear / Tinted) |
| `ios/Runner/AppIcon.icon` | Active Liquid Glass launcher bundle |

## Appearances

`AppIcon.icon/icon.json` uses **fill-specializations** (not a plain `fill` key):

- Document: black plate (default) + near-black dark plate
- Handshake layer: white mark for default / dark / tinted (system recolors Clear)

Clear Light/Dark are **system-derived** — no separate Clear appearance in JSON. One alpha glyph + specializations is the Apple model (not separate 3D black/white launcher files).

## In-app chrome

Native Liquid Glass for tabs / sheet headers is wired via `ios_liquid_glass` in Flutter (`LiquidGlassTabScaffold`, `LiquidGlassIconButton`). That is separate from this Home Screen `.icon`.

## Edit / reopen

1. Open `ios/Runner/AppIcon.icon` in **Icon Composer**.
2. Keep `ASSETCATALOG_COMPILER_APPICON_NAME = AppIcon`.
3. Legacy PNGs: `Assets.xcassets/AppIconLegacy.appiconset`.

## Verify Home Screen

1. Delete app → reinstall on **iOS 26+** simulator/device.
2. Customise wallpaper → Default / Dark / Clear / Tinted.
3. Full restart after Impeller (`FLTEnableImpeller`) changes — hot reload is not enough for native glass.
