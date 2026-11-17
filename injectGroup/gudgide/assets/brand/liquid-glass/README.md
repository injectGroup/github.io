# iOS Liquid Glass brand icon

## Intent

- **Glass** = system / Clear / Tinted plate (`GlassPlate.svg` + system fills)
- **Mark** = clay 3D handshake (`gg_launcher_handshake_clay_3d.png`) — matte cream/peach, transparent background

## Files

| File | Role |
| --- | --- |
| `gg_launcher_handshake_clay_3d.png` | Clay 3D handshake master (transparent) |
| `gg_launcher_handshake_clay_3d@1024.png` | Same @1024 |
| `layer_foreground.png` / `.svg` | Legacy flat outline sources |
| `previews/appicon_*_preview.png` | Design previews |
| `ios/Runner/AppIcon.icon` | `GlassPlate.svg` + `Handshake.png` (clay) |

## Appearances

Document fills: `system-light` / `system-dark`. Handshake layer uses `fill: none` so clay colors are preserved (not recolored black/white).

## Verify

Delete app → reinstall on iOS 26+. Hot reload does not refresh the launcher icon.
