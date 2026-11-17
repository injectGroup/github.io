# iOS Liquid Glass brand icon

## Intent

- **Glass** = full-bleed translucent plate (`GlassPlate.svg`) + `system-light` / `system-dark` fills. SpringBoard applies the squircle mask (same idea as iOS folders). **Never** use a circle for the plate — that draws the inset disc on the Home Screen.
- **Mark** = black-and-white 3D handshake (`Handshake.png` / `HandshakeDark.png`) via `image-name-specializations` so the mark inverts for dark and tinted appearances.

## Files

| File | Role |
| --- | --- |
| `gg_launcher_handshake_clay_3d.png` | Original clay color master (reference only) |
| `gg_launcher_handshake_bw_3d.png` (+ `@1024`) | Dark charcoal shaded 3D master (light appearance) |
| `gg_launcher_handshake_bw_3d_inverted.png` | Light shaded 3D master (dark / tinted) |
| `gg_launcher_handshake_bw_template.png` | White + alpha template (optional fill experiments) |
| `previews/appicon_*_preview.png` | Design previews |
| `ios/Runner/AppIcon.icon` | `GlassPlate.svg` + `Handshake.png` + `HandshakeDark.png` |

## Appearances

| Appearance | Plate | Mark asset |
| --- | --- | --- |
| Default / light | `system-light` + high translucency | `Handshake.png` (dark B&W 3D) |
| Dark | `system-dark` | `HandshakeDark.png` (light B&W 3D) |
| Tinted | System tint on glass plate | `HandshakeDark.png` |
| Clear Light/Dark | System-derived | Same specialization map |

Handshake uses `fill: none` so the shaded grayscale is preserved (not flattened by a solid fill).

## Verify

1. Delete the app from the Home Screen (stale icons stick after hot reload).
2. Reinstall on **iOS 26+**.
3. Compare next to a system folder: frosted glass across the whole squircle — **no inner circle**.
4. Wallpaper → Customise → Default / Dark / Clear / Tinted and confirm the mark flips dark ↔ light.
