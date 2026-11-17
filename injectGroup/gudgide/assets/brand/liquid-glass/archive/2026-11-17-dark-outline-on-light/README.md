# iOS Liquid Glass brand icon

## Intent

- **Glass** = full-bleed translucent plate (`GlassPlate.svg`) + `system-light` / `system-dark` fills. SpringBoard applies the squircle mask. **Never** use a circle for the plate.
- **Mark** = **maximum-weight thick outline** handshake (brand logo geometry — hollow interiors, not a solid filled clay blob). B&W with light/dark invert via `Handshake.png` / `HandshakeDark.png`.

## Files

| File | Role |
| --- | --- |
| `layer_foreground.png` / `.svg` | Brand thick-outline handshake source |
| `gg_launcher_handshake_outline_bw_3d.png` (+ `@1024`) | Dark outline mark (light appearance) |
| `gg_launcher_handshake_outline_bw_3d_inverted.png` | Light outline mark (dark / tinted) |
| `gg_launcher_handshake_clay_3d.png` | Legacy filled clay (do not use for AppIcon) |
| `previews/appicon_*_preview.png` | Design previews |
| `ios/Runner/AppIcon.icon` | `GlassPlate.svg` + outline `Handshake.png` / `HandshakeDark.png` |

## Appearances

| Appearance | Plate | Mark asset |
| --- | --- | --- |
| Default / light | `system-light` + high translucency | Dark thick outline |
| Dark | `system-dark` | Light thick outline |
| Tinted | System tint | Light thick outline |
| Clear Light/Dark | System-derived | Same specialization map |

## Verify

1. Delete the app from the Home Screen (stale icons stick after hot reload).
2. Reinstall on **iOS 26+**.
3. Confirm the mark is a **thick outline** (glass shows through the hollow arms/hands), not a solid fill.
4. Wallpaper → Customise → Default / Dark / Clear / Tinted for invert.
