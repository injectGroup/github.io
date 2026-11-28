#!/usr/bin/env python3
"""Compose App Store marketing screenshots from user iPhone-framed captures.

Places framed PNGs from `appstore_screenshots/` as-is with alpha preserved
(soft device shadows stay transparent on cream). Uses gudgide Outfit + Inter,
orange keyword accents, floating brand chips/badges, and ASC-safe type scale.
"""

from __future__ import annotations

from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parents[1]
SHOTS = ROOT / "appstore_screenshots"
ASSETS = ROOT / "assets"
FONTS = ASSETS / "fonts" / "marketing"
LAUNCH_ART = ASSETS / "launch" / "diaspora_bot_pile.jpg"
ICONS = ASSETS / "icons"

IPHONE_69 = (1320, 2868)
DUO_OUTER = (1398, 2034)
DUO_INNER = (2007, 2853)

CREAM = (247, 240, 231)  # GudGideColors.cream
CREAM_DEEP = (236, 226, 212)
CHARCOAL = (0, 0, 0)
ORANGE = (224, 84, 52)
MUTED = (90, 78, 64)
TEAL = (32, 148, 140)
GOLD = (180, 131, 7)  # GudGideColors.goldBright
WHITE = (255, 255, 255)


def font_outfit(size: int, *, bold: bool = True) -> ImageFont.FreeTypeFont:
    path = FONTS / ("Outfit-Bold.ttf" if bold else "Outfit-SemiBold.ttf")
    try:
        return ImageFont.truetype(str(path), size=size)
    except OSError:
        return ImageFont.truetype(
            "/System/Library/Fonts/Supplemental/Arial Bold.ttf", size=size
        )


def font_inter(size: int, *, medium: bool = False) -> ImageFont.FreeTypeFont:
    path = FONTS / ("Inter-Medium.ttf" if medium else "Inter-Regular.ttf")
    try:
        return ImageFont.truetype(str(path), size=size)
    except OSError:
        return ImageFont.truetype(
            "/System/Library/Fonts/Supplemental/Arial.ttf", size=size
        )


def cover(img: Image.Image, size: tuple[int, int]) -> Image.Image:
    tw, th = size
    w, h = img.size
    scale = max(tw / w, th / h)
    nw, nh = int(w * scale), int(h * scale)
    resized = img.resize((nw, nh), Image.Resampling.LANCZOS)
    left = (nw - tw) // 2
    top = (nh - th) // 2
    return resized.crop((left, top, left + tw, top + th))


def fit_contain(img: Image.Image, max_w: int, max_h: int) -> Image.Image:
    """Scale framed capture; keep RGBA so soft shadows stay transparent."""
    copy = img.convert("RGBA")
    copy.thumbnail((max_w, max_h), Image.Resampling.LANCZOS)
    return copy


def cream_canvas(size: tuple[int, int]) -> Image.Image:
    w, h = size
    base = Image.new("RGBA", size, (*CREAM, 255))
    wash = Image.new("RGBA", size, (0, 0, 0, 0))
    draw = ImageDraw.Draw(wash)
    for y in range(h):
        t = y / max(1, h - 1)
        a = int(22 * (0.3 + 0.7 * abs(t - 0.4)))
        draw.line([(0, y), (w, y)], fill=(*CREAM_DEEP, a))
    return Image.alpha_composite(base, wash)


def rounded_rect(
    size: tuple[int, int],
    radius: int,
    fill: tuple[int, int, int, int],
) -> Image.Image:
    w, h = size
    mask = Image.new("L", (w, h), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, w - 1, h - 1), radius=radius, fill=255)
    layer = Image.new("RGBA", (w, h), fill)
    layer.putalpha(mask)
    return layer


def alpha_shaped_shadow(
    canvas: Image.Image,
    device: Image.Image,
    xy: tuple[int, int],
    *,
    blur: int = 28,
    opacity: float = 0.28,
    offset: tuple[int, int] = (0, 14),
) -> Image.Image:
    """Soft shadow shaped by the device alpha — never a solid rectangle box."""
    _r, _g, _b, a = device.split()
    shadow_a = a.point(lambda p: int(p * opacity))
    shadow = Image.merge(
        "RGBA",
        (
            Image.new("L", device.size, 0),
            Image.new("L", device.size, 0),
            Image.new("L", device.size, 0),
            shadow_a,
        ),
    )
    shadow = shadow.filter(ImageFilter.GaussianBlur(blur))
    layer = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    layer.alpha_composite(shadow, (xy[0] + offset[0], xy[1] + offset[1]))
    out = Image.alpha_composite(canvas, layer)
    # Place the framed capture with its own baked soft-shadow alpha intact.
    out.alpha_composite(device, xy)
    return out


def place_brand(canvas: Image.Image, draw: ImageDraw.ImageDraw) -> None:
    logo = Image.open(ASSETS / "brand" / "gudgide_logo_black.png").convert("RGBA")
    logo.thumbnail((56, 56), Image.Resampling.LANCZOS)
    canvas.alpha_composite(logo, (56, 48))
    draw.text((124, 58), "gudgide", font=font_outfit(32, bold=True), fill=CHARCOAL)


def badge(text: str, *, fill: tuple[int, int, int] = TEAL) -> Image.Image:
    fnt = font_outfit(26, bold=True)
    tmp = Image.new("RGBA", (8, 8), (0, 0, 0, 0))
    tw = int(ImageDraw.Draw(tmp).textlength(text, font=fnt))
    w, h = tw + 44, 52
    pill = rounded_rect((w, h), 26, (*fill, 235))
    ImageDraw.Draw(pill).text((22, 11), text, font=fnt, fill=WHITE)
    return pill


def floating_icon(path: Path, size: int = 128) -> Image.Image:
    icon = Image.open(path).convert("RGBA")
    icon.thumbnail((size, size), Image.Resampling.LANCZOS)
    plate = rounded_rect((size + 36, size + 36), 40, (255, 255, 255, 245))
    plate.alpha_composite(
        icon,
        ((plate.width - icon.width) // 2, (plate.height - icon.height) // 2),
    )
    return plate


def place_chip(
    canvas: Image.Image,
    path: Path,
    xy: tuple[int, int],
    size: int = 118,
) -> Image.Image:
    if not path.exists():
        return canvas
    chip = floating_icon(path, size)
    return alpha_shaped_shadow(
        canvas,
        chip,
        xy,
        blur=14,
        opacity=0.35,
        offset=(3, 8),
    )


def draw_wrapped(
    draw: ImageDraw.ImageDraw,
    text: str,
    xy: tuple[int, int],
    *,
    max_width: int,
    fnt: ImageFont.ImageFont,
    fill: tuple[int, int, int],
    line_gap: int,
) -> int:
    words = text.split()
    lines: list[str] = []
    cur = ""
    for word in words:
        trial = f"{cur} {word}".strip()
        if draw.textlength(trial, font=fnt) <= max_width:
            cur = trial
        else:
            if cur:
                lines.append(cur)
            cur = word
    if cur:
        lines.append(cur)
    x, y = xy
    for line in lines:
        draw.text((x, y), line, font=fnt, fill=fill)
        y += line_gap
    return y


def draw_headline(
    draw: ImageDraw.ImageDraw,
    parts: list[tuple[str, str]],
    *,
    origin: tuple[int, int],
    max_width: int,
    size: int,
) -> int:
    plain = font_outfit(size, bold=True)
    accent = font_outfit(size, bold=True)
    x0, y = origin
    line_h = int(size * 1.14)
    lines: list[list[tuple[str, str]]] = [[]]
    for kind, text in parts:
        if kind == "break":
            lines.append([])
            continue
        lines[-1].append((kind, text))

    for line in lines:
        if not line:
            y += int(line_h * 0.2)
            continue
        widths = [
            draw.textlength(text, font=accent if kind == "orange" else plain)
            for kind, text in line
        ]
        x = x0
        for (kind, text), tw in zip(line, widths):
            fill = ORANGE if kind == "orange" else CHARCOAL
            fnt = accent if kind == "orange" else plain
            draw.text((int(x), y), text, font=fnt, fill=fill)
            x += tw + 10
        y += line_h
    return y


def place_framed_device(
    canvas: Image.Image,
    shot: Image.Image,
    *,
    top_y: int,
    bottom_y: int | None = None,
    side_pad: int = 64,
    valign: str = "top",
) -> tuple[Image.Image, tuple[int, int, int, int]]:
    """Place framed capture with alpha preserved (soft transparent shadow)."""
    w, h = canvas.size
    if bottom_y is None:
        bottom_y = h - 40
    max_w = w - side_pad * 2
    max_h = max(200, bottom_y - top_y)
    device = fit_contain(shot, max_w, max_h)
    fx = (w - device.width) // 2
    band = bottom_y - top_y
    if valign == "center":
        fy = top_y + max(0, (band - device.height) // 2)
    else:
        # Top-align under caption so ASC doesn't show a large empty mid-band.
        fy = top_y
    canvas = alpha_shaped_shadow(canvas, device, (fx, fy))
    return canvas, (fx, fy, device.width, device.height)


def compose_launch(size: tuple[int, int], out: Path) -> None:
    w, h = size
    canvas = cream_canvas(size)
    draw = ImageDraw.Draw(canvas)
    place_brand(canvas, draw)

    title_size = 82 if w >= 1300 else 58
    y = draw_headline(
        draw,
        [
            ("orange", "AI"),
            ("plain", "+ community"),
            ("break", ""),
            ("plain", "for diaspora"),
            ("break", ""),
            ("orange", "living"),
            ("plain", "&"),
            ("orange", "thriving"),
            ("break", ""),
            ("plain", "abroad"),
        ],
        origin=(64, 140),
        max_width=w - 128,
        size=title_size,
    )
    y = draw_wrapped(
        draw,
        "Travel, settle, and thrive anywhere — with guidance and people who get it.",
        (64, y + 10),
        max_width=w - 140,
        fnt=font_inter(34 if w >= 1300 else 26),
        fill=MUTED,
        line_gap=42,
    )

    bx = 64
    for label, fill in (("AI companion", TEAL), ("Global diaspora", GOLD)):
        pill = badge(label, fill=fill)
        canvas.alpha_composite(pill, (bx, y + 18))
        bx += pill.width + 14
    caption_bottom = y + 18 + 52

    art = cover(Image.open(LAUNCH_ART).convert("RGB"), (980, 1400)).convert("RGBA")
    mask = Image.new("L", art.size, 0)
    ImageDraw.Draw(mask).rounded_rectangle(
        (0, 0, art.width - 1, art.height - 1), radius=48, fill=255
    )
    art.putalpha(mask)
    canvas, (fx, fy, dw, dh) = place_framed_device(
        canvas,
        art,
        top_y=caption_bottom + 48,
        side_pad=80,
    )

    chips = [
        (ICONS / "brand/png/master/gg_phase_travel@1024.png", (54, fy + int(dh * 0.12)), 132),
        (ICONS / "brand/png/master/gg_ai_sparkle@1024.png", (w - 210, fy + int(dh * 0.18)), 140),
        (ICONS / "ui3d/png/master/gg_nav_chat@1024.png", (48, fy + int(dh * 0.55)), 120),
        (ICONS / "brand/png/master/gg_phase_thrive@1024.png", (w - 200, fy + int(dh * 0.58)), 124),
    ]
    for path, pos, sz in chips:
        canvas = place_chip(canvas, path, pos, sz)

    out.parent.mkdir(parents=True, exist_ok=True)
    canvas.convert("RGB").save(out, "PNG", optimize=True)
    print("wrote", out)


def compose_feature(
    *,
    size: tuple[int, int],
    shot_path: Path,
    headline_parts: list[tuple[str, str]],
    sub: str,
    badges: list[tuple[str, tuple[int, int, int]]],
    chips: list[Path],
    out: Path,
    headline_top: bool = True,
) -> None:
    w, h = size
    canvas = cream_canvas(size)
    draw = ImageDraw.Draw(canvas)
    place_brand(canvas, draw)
    shot = Image.open(shot_path).convert("RGBA")

    title_size = 76 if w >= 1300 else 54
    sub_size = 32 if w >= 1300 else 24

    if headline_top:
        y = draw_headline(
            draw,
            headline_parts,
            origin=(64, 128),
            max_width=w - 128,
            size=title_size,
        )
        y = draw_wrapped(
            draw,
            sub,
            (64, y + 8),
            max_width=w - 140,
            fnt=font_inter(sub_size),
            fill=MUTED,
            line_gap=40,
        )
        bx = 64
        for label, fill in badges:
            pill = badge(label, fill=fill)
            canvas.alpha_composite(pill, (bx, y + 16))
            bx += pill.width + 12
        caption_bottom = y + 16 + (52 if badges else 0)
        # Larger type + modest ASC-safe gap. Top-align device under caption.
        canvas, (fx, fy, dw, dh) = place_framed_device(
            canvas,
            shot,
            top_y=caption_bottom + 28,
            side_pad=56,
            valign="top",
        )
    else:
        canvas, (fx, fy, dw, dh) = place_framed_device(
            canvas,
            shot,
            top_y=120,
            bottom_y=int(h * 0.66),
            side_pad=64,
            valign="top",
        )
        caption_y = fy + dh + 36
        y = draw_headline(
            draw,
            headline_parts,
            origin=(64, caption_y),
            max_width=w - 128,
            size=title_size,
        )
        y = draw_wrapped(
            draw,
            sub,
            (64, y + 8),
            max_width=w - 140,
            fnt=font_inter(sub_size),
            fill=MUTED,
            line_gap=40,
        )
        bx = 64
        for label, fill in badges:
            pill = badge(label, fill=fill)
            canvas.alpha_composite(pill, (bx, y + 14))
            bx += pill.width + 12

    # Floating brand chips around the framed device (former design).
    positions = [
        (max(24, fx - 70), fy + int(dh * 0.16)),
        (min(w - 180, fx + dw - 36), fy + int(dh * 0.26)),
        (max(24, fx - 56), fy + int(dh * 0.52)),
        (min(w - 170, fx + dw - 28), fy + int(dh * 0.58)),
    ]
    for path, pos in zip(chips, positions):
        canvas = place_chip(canvas, path, pos, 118)

    out.parent.mkdir(parents=True, exist_ok=True)
    canvas.convert("RGB").save(out, "PNG", optimize=True)
    print("wrote", out)


def slides() -> list[dict]:
    return [
        {"id": "01_launch", "kind": "launch"},
        {
            "id": "02_chat",
            "shot": SHOTS / "chat.png",
            "headline": [
                ("plain", "Ask your"),
                ("orange", "community"),
                ("break", ""),
                ("plain", "— get"),
                ("orange", "AI"),
                ("plain", "answers"),
            ],
            "sub": "Diaspora rooms plus a guide that stays with you, wherever you move.",
            "badges": [("Community chat", TEAL), ("AI guidance", TEAL)],
            "chips": [
                ICONS / "ui3d/png/master/gg_nav_chat@1024.png",
                ICONS / "brand/png/master/gg_ai_sparkle@1024.png",
                ICONS / "ui3d/png/master/gg_send@1024.png",
            ],
            "headline_top": True,
        },
        {
            "id": "03_journey",
            "shot": SHOTS / "journey.png",
            "headline": [
                ("orange", "Travel"),
                ("plain", ","),
                ("orange", "settle"),
                ("plain", "&"),
                ("break", ""),
                ("orange", "thrive"),
                ("plain", "abroad"),
            ],
            "sub": "Clear stages for living abroad — prepare, arrive, build, grow.",
            "badges": [("Journey stages", TEAL), ("Anywhere", GOLD)],
            "chips": [
                ICONS / "ui3d/png/master/gg_nav_journey@1024.png",
                ICONS / "brand/png/master/gg_phase_travel@1024.png",
                ICONS / "brand/png/master/gg_phase_settle@1024.png",
                ICONS / "brand/png/master/gg_phase_thrive@1024.png",
            ],
            "headline_top": True,
        },
        {
            "id": "04_discover",
            "shot": SHOTS / "discover.png",
            "headline": [
                ("plain", "Find what you"),
                ("break", ""),
                ("orange", "need"),
                ("plain", "nearby"),
            ],
            "sub": "Services, community, travel support — wherever you land.",
            "badges": [("Discover", TEAL), ("Local & global", GOLD)],
            "chips": [
                ICONS / "ui3d/png/master/gg_nav_discover@1024.png",
                ICONS / "brand/png/master/gg_discover_services@1024.png",
                ICONS / "brand/png/master/gg_discover_travel@1024.png",
            ],
            "headline_top": True,
        },
        {
            "id": "05_documents",
            "shot": SHOTS / "documents.png",
            "headline": [
                ("plain", "Documents for"),
                ("break", ""),
                ("orange", "living"),
                ("plain", "abroad"),
            ],
            "sub": "Keep visas, IDs, and proofs ready for every next step.",
            "badges": [("Workspace", TEAL), ("Secure docs", GOLD)],
            "chips": [
                ICONS / "ui3d/png/master/gg_nav_workspace@1024.png",
                ICONS / "brand/png/master/gg_phase_prepare@1024.png",
            ],
            "headline_top": False,
        },
        {
            "id": "06_calendar",
            "shot": SHOTS / "calendar.png",
            "headline": [
                ("plain", "Stay on"),
                ("orange", "track"),
                ("break", ""),
                ("plain", "while you"),
                ("orange", "travel"),
            ],
            "sub": "Deadlines, reminders, and momentum for life abroad.",
            "badges": [("Calendar", TEAL), ("Momentum", GOLD)],
            "chips": [
                ICONS / "ui3d/png/master/gg_nav_workspace@1024.png",
                ICONS / "brand/png/master/gg_streak_fire@1024.png",
            ],
            "headline_top": True,
        },
        {
            "id": "07_progress",
            "shot": SHOTS / "progress-card.png",
            "headline": [
                ("plain", "See yourself"),
                ("break", ""),
                ("orange", "thriving"),
            ],
            "sub": "Milestones, trust, and community impact — one progress card.",
            "badges": [("Progress", TEAL), ("Reputation", GOLD)],
            "chips": [
                ICONS / "brand/png/master/gg_badge_medal@1024.png",
                ICONS / "ui3d/png/master/gg_nav_profile@1024.png",
                ICONS / "brand/png/master/gg_streak_fire@1024.png",
            ],
            "headline_top": True,
        },
        {
            "id": "08_passport",
            "shot": SHOTS / "documents-passport.png",
            "headline": [
                ("orange", "Upload"),
                ("plain", "and view"),
                ("break", ""),
                ("orange", "virtual"),
                ("plain", "documents"),
            ],
            "sub": "Upload and view virtual rendered versions of your documents.",
            "badges": [("Passports & IDs", TEAL), ("AI assist", GOLD)],
            "chips": [
                ICONS / "brand/png/master/gg_phase_prepare@1024.png",
                ICONS / "brand/png/master/gg_ai_sparkle@1024.png",
                ICONS / "ui3d/png/master/gg_nav_workspace@1024.png",
            ],
            "headline_top": True,
        },
    ]


def render_all() -> None:
    sizes = {
        "iphone_69": IPHONE_69,
        "iphone_duo_outer": DUO_OUTER,
        "iphone_duo_inner": DUO_INNER,
    }
    for folder, size in sizes.items():
        out_dir = SHOTS / folder
        for slide in slides():
            out = out_dir / f"{slide['id']}.png"
            if slide.get("kind") == "launch":
                compose_launch(size, out)
                continue
            compose_feature(
                size=size,
                shot_path=slide["shot"],
                headline_parts=slide["headline"],
                sub=slide["sub"],
                badges=slide.get("badges", []),
                chips=slide.get("chips", []),
                out=out,
                headline_top=slide.get("headline_top", True),
            )


if __name__ == "__main__":
    render_all()
