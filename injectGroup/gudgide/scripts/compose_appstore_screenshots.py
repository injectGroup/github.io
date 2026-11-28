#!/usr/bin/env python3
"""Compose App Store marketing screenshots from user iPhone-framed captures.

Places the framed PNGs from `appstore_screenshots/` as-is (no second device
chrome). Uses gudgide brand faces (Outfit + Inter) with orange accent words.
Caption-to-device spacing is kept tight.
"""

from __future__ import annotations

from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parents[1]
SHOTS = ROOT / "appstore_screenshots"
ASSETS = ROOT / "assets"
FONTS = ASSETS / "fonts" / "marketing"
LAUNCH_ART = ASSETS / "launch" / "diaspora_bot_pile.jpg"

IPHONE_69 = (1320, 2868)
DUO_OUTER = (1398, 2034)
DUO_INNER = (2007, 2853)

# GudGideColors.cream / primaryText + orange accent for keyword emphasis
CREAM = (247, 240, 231)  # #F7F0E7
CREAM_DEEP = (236, 226, 212)
CHARCOAL = (0, 0, 0)
ORANGE = (224, 84, 52)
MUTED = (90, 78, 64)


def font_outfit(size: int, *, bold: bool = True) -> ImageFont.FreeTypeFont:
    path = FONTS / ("Outfit-Bold.ttf" if bold else "Outfit-SemiBold.ttf")
    try:
        return ImageFont.truetype(str(path), size=size)
    except OSError:
        return ImageFont.truetype(
            "/System/Library/Fonts/Supplemental/Arial Bold.ttf", size=size
        )


def font_inter(size: int) -> ImageFont.FreeTypeFont:
    path = FONTS / "Inter-Regular.ttf"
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


def fit_width(img: Image.Image, max_w: int, max_h: int) -> Image.Image:
    """Scale framed capture to fit; never crop the user's device chrome."""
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


def drop_shadow(
    canvas: Image.Image,
    device: Image.Image,
    xy: tuple[int, int],
) -> Image.Image:
    sh = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    blob = Image.new("RGBA", device.size, (0, 0, 0, 70))
    sh.alpha_composite(blob, (xy[0] + 8, xy[1] + 18))
    sh = sh.filter(ImageFilter.GaussianBlur(22))
    out = Image.alpha_composite(canvas, sh)
    out.alpha_composite(device, xy)
    return out


def place_brand(canvas: Image.Image, draw: ImageDraw.ImageDraw) -> None:
    logo = Image.open(ASSETS / "brand" / "gudgide_logo_black.png").convert("RGBA")
    logo.thumbnail((56, 56), Image.Resampling.LANCZOS)
    canvas.alpha_composite(logo, (56, 48))
    draw.text((124, 58), "gudgide", font=font_outfit(30, bold=True), fill=CHARCOAL)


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
    """parts: ('plain'|'orange'|'break', text). Brand Outfit; orange for accents."""
    plain = font_outfit(size, bold=True)
    accent = font_outfit(size, bold=True)
    x0, y = origin
    line_h = int(size * 1.15)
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
        total = sum(widths) + 8 * max(0, len(line) - 1)
        # Soft wrap: if a single line is too wide, still left-align from origin.
        x = x0 if total <= max_width else x0
        for (kind, text), tw in zip(line, widths):
            fill = ORANGE if kind == "orange" else CHARCOAL
            fnt = accent if kind == "orange" else plain
            draw.text((int(x), y), text, font=fnt, fill=fill)
            x += tw + 8
        y += line_h
    return y


def place_framed_device(
    canvas: Image.Image,
    shot: Image.Image,
    *,
    top_y: int,
    side_pad: int = 48,
    bottom_pad: int = 36,
) -> Image.Image:
    """Place the user's iPhone-framed capture as-is under the caption."""
    w, h = canvas.size
    max_w = w - side_pad * 2
    max_h = h - top_y - bottom_pad
    device = fit_width(shot, max_w, max_h)
    fx = (w - device.width) // 2
    fy = top_y
    return drop_shadow(canvas, device, (fx, fy))


def compose_launch(size: tuple[int, int], out: Path) -> None:
    w, h = size
    canvas = cream_canvas(size)
    draw = ImageDraw.Draw(canvas)
    place_brand(canvas, draw)

    title_size = 68 if w >= 1300 else 50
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
        origin=(64, 118),
        max_width=w - 128,
        size=title_size,
    )
    y = draw_wrapped(
        draw,
        "Travel, settle, and thrive anywhere — with guidance and people who get it.",
        (64, y + 2),
        max_width=w - 140,
        fnt=font_inter(28 if w >= 1300 else 22),
        fill=MUTED,
        line_gap=34,
    )

    # Launch art as a rounded card (not second phone chrome over UI shots).
    art = cover(Image.open(LAUNCH_ART).convert("RGB"), (980, 1400)).convert("RGBA")
    mask = Image.new("L", art.size, 0)
    ImageDraw.Draw(mask).rounded_rectangle(
        (0, 0, art.width - 1, art.height - 1), radius=48, fill=255
    )
    art.putalpha(mask)
    gap = 14
    max_w = w - 96
    max_h = h - (y + gap) - 40
    art.thumbnail((max_w, max_h), Image.Resampling.LANCZOS)
    fx = (w - art.width) // 2
    fy = y + gap
    canvas = drop_shadow(canvas, art, (fx, fy))

    out.parent.mkdir(parents=True, exist_ok=True)
    canvas.convert("RGB").save(out, "PNG", optimize=True)
    print("wrote", out)


def compose_feature(
    *,
    size: tuple[int, int],
    shot_path: Path,
    headline_parts: list[tuple[str, str]],
    sub: str,
    out: Path,
    headline_top: bool = True,
) -> None:
    w, h = size
    canvas = cream_canvas(size)
    draw = ImageDraw.Draw(canvas)
    place_brand(canvas, draw)
    shot = Image.open(shot_path).convert("RGBA")
    title_size = 60 if w >= 1300 else 46
    sub_size = 26 if w >= 1300 else 22
    caption_device_gap = 12

    if headline_top:
        y = draw_headline(
            draw,
            headline_parts,
            origin=(64, 108),
            max_width=w - 128,
            size=title_size,
        )
        y = draw_wrapped(
            draw,
            sub,
            (64, y + 2),
            max_width=w - 140,
            fnt=font_inter(sub_size),
            fill=MUTED,
            line_gap=32,
        )
        canvas = place_framed_device(canvas, shot, top_y=y + caption_device_gap)
    else:
        # Device first, caption tucked close underneath.
        top_y = 100
        device = fit_width(shot, w - 96, int(h * 0.66))
        fx = (w - device.width) // 2
        canvas = drop_shadow(canvas, device, (fx, top_y))
        caption_y = top_y + device.height + caption_device_gap
        y = draw_headline(
            draw,
            headline_parts,
            origin=(64, caption_y),
            max_width=w - 128,
            size=title_size,
        )
        draw_wrapped(
            draw,
            sub,
            (64, y + 2),
            max_width=w - 140,
            fnt=font_inter(sub_size),
            fill=MUTED,
            line_gap=32,
        )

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
            "headline_top": True,
        },
        {
            "id": "08_passport",
            "shot": SHOTS / "documents-passport.png",
            "headline": [
                ("orange", "Diaspora"),
                ("plain", "ready —"),
                ("break", ""),
                ("plain", "papers that"),
                ("orange", "travel"),
            ],
            "sub": "Capture what matters once; reuse it across every destination.",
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
                out=out,
                headline_top=slide.get("headline_top", True),
            )


if __name__ == "__main__":
    render_all()
