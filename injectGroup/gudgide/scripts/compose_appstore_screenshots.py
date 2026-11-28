#!/usr/bin/env python3
"""Compose App Store marketing screenshots in cream / script-headline promo style.

Uses the exact launch diaspora bot-pile art for slide 1 and user captures from
`appstore_screenshots/` for the remaining slides. Copy is generalized for any
destination country (AI + community diaspora travel, living & thriving abroad).
"""

from __future__ import annotations

from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parents[1]
SHOTS = ROOT / "appstore_screenshots"
ASSETS = ROOT / "assets"
LAUNCH_ART = ASSETS / "launch" / "diaspora_bot_pile.jpg"
ICONS = ASSETS / "icons"

# App Store Connect pixel sizes
IPHONE_69 = (1320, 2868)
DUO_OUTER = (1398, 2034)
DUO_INNER = (2007, 2853)

CREAM = (247, 240, 231)
CREAM_DEEP = (236, 226, 212)
CHARCOAL = (28, 26, 22)
CORAL = (224, 84, 52)
TEAL = (32, 148, 140)
WHITE = (255, 255, 255)
GOLD = (180, 131, 7)


def font(size: int, *, bold: bool = False, script: bool = False) -> ImageFont.FreeTypeFont:
    if script:
        candidates = [
            "/System/Library/Fonts/Supplemental/Brush Script.ttf",
            "/System/Library/Fonts/Supplemental/SnellRoundhand.ttc",
            "/System/Library/Fonts/Supplemental/SignPainter.ttc",
            "/System/Library/Fonts/Supplemental/Bradley Hand Bold.ttf",
        ]
    elif bold:
        candidates = [
            "/System/Library/Fonts/Supplemental/Arial Black.ttf",
            "/System/Library/Fonts/Supplemental/Arial Bold.ttf",
            "/System/Library/Fonts/Supplemental/Helvetica.ttc",
        ]
    else:
        candidates = [
            "/System/Library/Fonts/Supplemental/Arial.ttf",
            "/System/Library/Fonts/Supplemental/Helvetica.ttc",
        ]
    for path in candidates:
        try:
            return ImageFont.truetype(path, size=size)
        except OSError:
            continue
    return ImageFont.load_default()


def cover(img: Image.Image, size: tuple[int, int]) -> Image.Image:
    tw, th = size
    w, h = img.size
    scale = max(tw / w, th / h)
    nw, nh = int(w * scale), int(h * scale)
    resized = img.resize((nw, nh), Image.Resampling.LANCZOS)
    left = (nw - tw) // 2
    top = (nh - th) // 2
    return resized.crop((left, top, left + tw, top + th))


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


def load_rgba(path: Path) -> Image.Image:
    return Image.open(path).convert("RGBA")


def crop_device_chrome(img: Image.Image) -> Image.Image:
    """Strip near-black simulator/device bezels from captures."""
    rgb = img.convert("RGB")
    w, h = rgb.size
    px = rgb.load()

    def is_dark(x: int, y: int) -> bool:
        r, g, b = px[x, y]
        return r < 42 and g < 42 and b < 42

    top = 0
    while top < h - 1 and all(is_dark(x, top) for x in range(0, w, max(1, w // 40))):
        top += 1
    bottom = h - 1
    while bottom > top and all(is_dark(x, bottom) for x in range(0, w, max(1, w // 40))):
        bottom -= 1
    left = 0
    while left < w - 1 and all(is_dark(left, y) for y in range(top, bottom + 1, max(1, h // 40))):
        left += 1
    right = w - 1
    while right > left and all(is_dark(right, y) for y in range(top, bottom + 1, max(1, h // 40))):
        right -= 1

    # Keep a tiny inset so rounded screen corners stay clean.
    pad = 2
    box = (
        max(0, left + pad),
        max(0, top + pad),
        min(w, right - pad + 1),
        min(h, bottom - pad + 1),
    )
    if box[2] - box[0] < w * 0.5 or box[3] - box[1] < h * 0.5:
        return img.convert("RGBA")
    return img.crop(box).convert("RGBA")


def phone_frame(inner: Image.Image, bezel: int = 26) -> Image.Image:
    iw, ih = inner.size
    outer = (iw + bezel * 2, ih + bezel * 2 + 36)
    canvas = Image.new("RGBA", outer, (0, 0, 0, 0))
    body = rounded_rect(outer, 78, (22, 20, 18, 255))
    canvas.alpha_composite(body, (0, 0))
    screen = rounded_rect((iw, ih), 52, (255, 255, 255, 255))
    canvas.alpha_composite(screen, (bezel, bezel + 18))
    # Round-clip the UI into the screen.
    mask = Image.new("L", (iw, ih), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, iw - 1, ih - 1), radius=52, fill=255)
    ui = Image.new("RGBA", (iw, ih), (0, 0, 0, 0))
    ui.paste(inner, (0, 0))
    ui.putalpha(mask)
    canvas.alpha_composite(ui, (bezel, bezel + 18))
    island = rounded_rect((190, 44), 22, (8, 8, 8, 255))
    canvas.alpha_composite(island, ((outer[0] - 190) // 2, bezel + 30))
    return canvas


def drop_shadow(
    canvas: Image.Image,
    framed: Image.Image,
    xy: tuple[int, int],
    *,
    blur: int = 28,
    alpha: int = 90,
    offset: tuple[int, int] = (10, 26),
) -> Image.Image:
    sh = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    blob = Image.new("RGBA", framed.size, (0, 0, 0, alpha))
    sh.alpha_composite(blob, (xy[0] + offset[0], xy[1] + offset[1]))
    sh = sh.filter(ImageFilter.GaussianBlur(blur))
    out = Image.alpha_composite(canvas, sh)
    out.alpha_composite(framed, xy)
    return out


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
    plain_size: int,
    script_size: int,
    align: str = "left",
) -> int:
    """parts: list of (kind, text) where kind is 'plain' | 'script' | 'break'."""
    plain = font(plain_size, bold=True)
    script = font(script_size, script=True)
    x0, y = origin
    line_h = int(plain_size * 1.12)
    # Group into visual lines split by 'break'
    lines: list[list[tuple[str, str]]] = [[]]
    for kind, text in parts:
        if kind == "break":
            lines.append([])
            continue
        lines[-1].append((kind, text))

    for line in lines:
        if not line:
            y += int(line_h * 0.35)
            continue
        widths = []
        for kind, text in line:
            fnt = script if kind == "script" else plain
            widths.append(draw.textlength(text, font=fnt))
        total = sum(widths) + 10 * max(0, len(line) - 1)
        x = x0 if align == "left" else x0 + (max_width - total) // 2
        baseline = y
        for (kind, text), tw in zip(line, widths):
            fnt = script if kind == "script" else plain
            fill = CORAL if kind == "script" else CHARCOAL
            # Script sits slightly lower for optical balance.
            oy = 8 if kind == "script" else 0
            draw.text((int(x), baseline + oy), text, font=fnt, fill=fill)
            x += tw + 10
        y += line_h + (18 if any(k == "script" for k, _ in line) else 8)
    return y


def badge(text: str, *, fill: tuple[int, int, int] = TEAL) -> Image.Image:
    fnt = font(28, bold=True)
    # Measure
    tmp = Image.new("RGBA", (10, 10), (0, 0, 0, 0))
    tw = ImageDraw.Draw(tmp).textlength(text, font=fnt)
    w, h = int(tw + 48), 56
    pill = rounded_rect((w, h), 28, (*fill, 235))
    ImageDraw.Draw(pill).text((24, 12), text, font=fnt, fill=WHITE)
    return pill


def floating_icon(path: Path, size: int = 150) -> Image.Image:
    icon = load_rgba(path)
    icon.thumbnail((size, size), Image.Resampling.LANCZOS)
    plate = rounded_rect((size + 36, size + 36), 40, (255, 255, 255, 245))
    # Soft plate shadow baked in
    plate.alpha_composite(
        icon,
        ((plate.width - icon.width) // 2, (plate.height - icon.height) // 2),
    )
    return plate


def cream_canvas(size: tuple[int, int]) -> Image.Image:
    w, h = size
    base = Image.new("RGBA", size, (*CREAM, 255))
    # Subtle vertical wash so flat cream isn't dead.
    wash = Image.new("RGBA", size, (0, 0, 0, 0))
    draw = ImageDraw.Draw(wash)
    for y in range(h):
        t = y / max(1, h - 1)
        a = int(28 * (0.35 + 0.65 * abs(t - 0.45)))
        draw.line([(0, y), (w, y)], fill=(*CREAM_DEEP, a))
    # Soft corner vignette
    vig = Image.new("RGBA", size, (0, 0, 0, 0))
    vd = ImageDraw.Draw(vig)
    for i in range(70):
        a = int(18 * (i / 70))
        vd.rectangle((i, i, w - 1 - i, h - 1 - i), outline=(0, 0, 0, a))
    return Image.alpha_composite(Image.alpha_composite(base, wash), vig)


def place_brand(canvas: Image.Image, draw: ImageDraw.ImageDraw) -> None:
    logo = load_rgba(ASSETS / "brand" / "gudgide_logo_black.png")
    logo.thumbnail((64, 64), Image.Resampling.LANCZOS)
    canvas.alpha_composite(logo, (64, 56))
    draw.text((140, 70), "gudgide", font=font(34, bold=True), fill=CHARCOAL)


def compose_launch(size: tuple[int, int], out: Path) -> None:
    w, h = size
    canvas = cream_canvas(size)
    draw = ImageDraw.Draw(canvas)
    place_brand(canvas, draw)

    # Headline — keywords front and center, global.
    y = draw_headline(
        draw,
        [
            ("script", "AI"),
            ("plain", "+ community"),
            ("break", ""),
            ("plain", "for diaspora"),
            ("break", ""),
            ("script", "living"),
            ("plain", "&"),
            ("script", "thriving"),
            ("break", ""),
            ("plain", "abroad"),
        ],
        origin=(72, 150),
        max_width=w - 144,
        plain_size=78 if w >= 1300 else 58,
        script_size=92 if w >= 1300 else 68,
    )
    draw_wrapped(
        draw,
        "Travel, settle, and thrive anywhere — with guidance and people who get it.",
        (72, y + 8),
        max_width=w - 160,
        fnt=font(34),
        fill=(90, 78, 64),
        line_gap=42,
    )

    # Exact launch art inside a phone frame (same asset as AiLaunchScreen).
    art = load_rgba(LAUNCH_ART)
    framed = phone_frame(cover(art.convert("RGB"), (980, 1680)).convert("RGBA"))
    framed.thumbnail((int(w * 0.78), int(h * 0.62)), Image.Resampling.LANCZOS)
    fx = (w - framed.width) // 2
    fy = h - framed.height - 70
    canvas = drop_shadow(canvas, framed, (fx, fy), blur=32, alpha=100)

    # Floating chips — travel / AI / community (no country flags).
    chips = [
        (ICONS / "brand/png/master/gg_phase_travel@1024.png", (70, int(h * 0.42)), 140),
        (ICONS / "brand/png/master/gg_ai_sparkle@1024.png", (w - 230, int(h * 0.38)), 150),
        (ICONS / "brand/png/master/gg_phase_thrive@1024.png", (w - 210, int(h * 0.58)), 130),
        (ICONS / "ui3d/png/master/gg_nav_chat@1024.png", (60, int(h * 0.62)), 128),
    ]
    for path, (cx, cy), sz in chips:
        if not path.exists():
            continue
        chip = floating_icon(path, sz)
        canvas = drop_shadow(
            canvas,
            chip,
            (cx, cy),
            blur=16,
            alpha=70,
            offset=(4, 10),
        )

    # Trait badges
    b1 = badge("AI companion", fill=TEAL)
    b2 = badge("Global diaspora", fill=GOLD)
    canvas.alpha_composite(b1, (80, int(h * 0.34)))
    canvas.alpha_composite(b2, (80 + b1.width + 16, int(h * 0.34)))

    out.parent.mkdir(parents=True, exist_ok=True)
    canvas.convert("RGB").save(out, "PNG", optimize=True)
    print("wrote", out)


def compose_feature(
    *,
    size: tuple[int, int],
    shot_path: Path,
    headline_parts: list[tuple[str, str]],
    sub: str,
    badges: list[str],
    chip_paths: list[Path],
    out: Path,
    headline_top: bool = True,
) -> None:
    w, h = size
    canvas = cream_canvas(size)
    draw = ImageDraw.Draw(canvas)
    place_brand(canvas, draw)

    plain_size = 72 if w >= 1300 else 54
    script_size = 86 if w >= 1300 else 64

    if headline_top:
        y = draw_headline(
            draw,
            headline_parts,
            origin=(72, 140),
            max_width=w - 144,
            plain_size=plain_size,
            script_size=script_size,
        )
        draw_wrapped(
            draw,
            sub,
            (72, y + 4),
            max_width=w - 160,
            fnt=font(32),
            fill=(90, 78, 64),
            line_gap=40,
        )
        bx = 72
        by = y + 110
        for label in badges:
            pill = badge(label)
            canvas.alpha_composite(pill, (bx, by))
            bx += pill.width + 14

    ui = crop_device_chrome(Image.open(shot_path))
    # Portrait phone screen content
    inner = cover(ui.convert("RGB"), (980, 1680)).convert("RGBA")
    framed = phone_frame(inner)
    max_phone_h = int(h * (0.58 if headline_top else 0.62))
    framed.thumbnail((int(w * 0.82), max_phone_h), Image.Resampling.LANCZOS)
    fx = (w - framed.width) // 2
    if headline_top:
        fy = h - framed.height - 56
    else:
        fy = int(h * 0.12)
    canvas = drop_shadow(canvas, framed, (fx, fy))

    # Floating feature chips around the phone.
    positions = [
        (max(24, fx - 90), fy + int(framed.height * 0.18)),
        (min(w - 190, fx + framed.width - 40), fy + int(framed.height * 0.28)),
        (max(24, fx - 70), fy + int(framed.height * 0.55)),
        (min(w - 180, fx + framed.width - 30), fy + int(framed.height * 0.62)),
    ]
    for path, pos in zip(chip_paths, positions):
        if not path.exists():
            continue
        chip = floating_icon(path, 118)
        canvas = drop_shadow(canvas, chip, pos, blur=14, alpha=65, offset=(3, 8))

    if not headline_top:
        y = draw_headline(
            draw,
            headline_parts,
            origin=(72, h - 320),
            max_width=w - 144,
            plain_size=plain_size,
            script_size=script_size,
        )
        draw_wrapped(
            draw,
            sub,
            (72, y + 4),
            max_width=w - 160,
            fnt=font(32),
            fill=(90, 78, 64),
            line_gap=40,
        )

    out.parent.mkdir(parents=True, exist_ok=True)
    canvas.convert("RGB").save(out, "PNG", optimize=True)
    print("wrote", out)


def slides() -> list[dict]:
    return [
        {
            "id": "01_launch",
            "kind": "launch",
        },
        {
            "id": "02_chat",
            "shot": SHOTS / "chat.png",
            "headline": [
                ("plain", "Ask your"),
                ("script", "community"),
                ("break", ""),
                ("plain", "— get"),
                ("script", "AI"),
                ("plain", "answers"),
            ],
            "sub": "Diaspora rooms plus a guide that stays with you, wherever you move.",
            "badges": ["Community chat", "AI guidance"],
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
                ("script", "Travel"),
                ("plain", ","),
                ("script", "settle"),
                ("plain", "&"),
                ("break", ""),
                ("script", "thrive"),
                ("plain", "abroad"),
            ],
            "sub": "Clear stages for living abroad — prepare, arrive, build, grow.",
            "badges": ["Journey stages", "Anywhere"],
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
                ("script", "need"),
                ("plain", "nearby"),
            ],
            "sub": "Services, community, travel support — wherever you land.",
            "badges": ["Discover", "Local & global"],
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
                ("script", "living"),
                ("plain", "abroad"),
            ],
            "sub": "Keep visas, IDs, and proofs ready for every next step.",
            "badges": ["Workspace", "Secure docs"],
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
                ("script", "track"),
                ("break", ""),
                ("plain", "while you"),
                ("script", "travel"),
            ],
            "sub": "Deadlines, reminders, and momentum for life abroad.",
            "badges": ["Calendar", "Momentum"],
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
                ("script", "thriving"),
            ],
            "sub": "Milestones, trust, and community impact — one progress card.",
            "badges": ["Progress", "Reputation"],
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
                ("script", "Diaspora"),
                ("plain", "ready —"),
                ("break", ""),
                ("plain", "papers that"),
                ("script", "travel"),
            ],
            "sub": "Capture what matters once; reuse it across every destination.",
            "badges": ["Passports & IDs", "AI assist"],
            "chips": [
                ICONS / "brand/png/master/gg_phase_prepare@1024.png",
                ICONS / "brand/png/master/gg_ai_sparkle@1024.png",
            ],
            "headline_top": False,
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
                badges=slide["badges"],
                chip_paths=slide["chips"],
                out=out,
                headline_top=slide.get("headline_top", True),
            )


if __name__ == "__main__":
    render_all()
