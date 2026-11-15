#!/usr/bin/env python3
"""Compose App Store screenshots for iPhone 6.9\" and iPhone Duo from brand 3D assets."""

from __future__ import annotations

import json
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parents[1]
ASSETS = ROOT / "assets"
OUT = ROOT / "asc_media"
COPY = json.loads((OUT / "listing_copy.json").read_text())

# Apple screenshot pixel sizes (portrait / landscape Duo).
IPHONE_69 = (1320, 2868)
# iPhone Duo product-page screenshots commonly accept wide dual-pane frames.
IPHONE_DUO = (3200, 2400)

BG_DIR = Path(
    "/Users/researcher/.cursor/projects/"
    "Users-researcher-developement-github-injectGroup-gudgide/assets"
)

CREAM = (247, 240, 231)
CHARCOAL = (30, 27, 22)
GOLD = (180, 131, 7)
WHITE = (255, 255, 255)


def font(size: int, bold: bool = False) -> ImageFont.FreeTypeFont:
    candidates = [
        "/System/Library/Fonts/Supplemental/Arial Bold.ttf" if bold else "/System/Library/Fonts/Supplemental/Arial.ttf",
        "/System/Library/Fonts/Supplemental/Helvetica.ttc",
        "/Library/Fonts/Arial.ttf",
        "/System/Library/Fonts/SFNS.ttf",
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
    draw = ImageDraw.Draw(mask)
    draw.rounded_rectangle((0, 0, w - 1, h - 1), radius=radius, fill=255)
    layer = Image.new("RGBA", (w, h), fill)
    layer.putalpha(mask)
    return layer


def load_rgba(path: Path) -> Image.Image:
    return Image.open(path).convert("RGBA")


def phone_frame(inner: Image.Image, bezel: int = 28) -> Image.Image:
    """Wrap content in a simple dark phone chrome."""
    iw, ih = inner.size
    outer = (iw + bezel * 2, ih + bezel * 2 + 40)
    canvas = Image.new("RGBA", outer, (0, 0, 0, 0))
    body = rounded_rect(outer, 70, (20, 18, 15, 255))
    canvas.alpha_composite(body, (0, 0))
    screen = rounded_rect((iw, ih), 48, (255, 255, 255, 255))
    canvas.alpha_composite(screen, (bezel, bezel + 20))
    canvas.alpha_composite(inner, (bezel, bezel + 20))
    # Dynamic Island hint
    island = rounded_rect((180, 42), 21, (10, 10, 10, 255))
    canvas.alpha_composite(island, ((outer[0] - 180) // 2, bezel + 34))
    return canvas


def make_ui_card(
    width: int,
    height: int,
    title: str,
    body: str,
    icon: Image.Image | None,
) -> Image.Image:
    card = rounded_rect((width, height), 36, (255, 255, 255, 242))
    draw = ImageDraw.Draw(card)
    if icon is not None:
        ic = icon.copy()
        ic.thumbnail((160, 160), Image.Resampling.LANCZOS)
        card.alpha_composite(ic, (48, 48))
        text_x = 48 + ic.width + 28
    else:
        text_x = 48
    draw.text((text_x, 58), title, font=font(42, bold=True), fill=CHARCOAL)
    # wrap body
    words = body.split()
    lines: list[str] = []
    cur = ""
    max_w = width - text_x - 48
    for word in words:
        trial = f"{cur} {word}".strip()
        if draw.textlength(trial, font=font(28)) <= max_w:
            cur = trial
        else:
            if cur:
                lines.append(cur)
            cur = word
    if cur:
        lines.append(cur)
    y = 120
    for line in lines[:5]:
        draw.text((text_x, y), line, font=font(28), fill=(80, 70, 55))
        y += 38
    return card


def compose_iphone(
    bg_path: Path,
    icon_path: Path,
    headline: str,
    sub: str,
    out_path: Path,
    accent_icon: Path | None = None,
) -> None:
    w, h = IPHONE_69
    bg = cover(Image.open(bg_path).convert("RGB"), (w, h)).convert("RGBA")
    # Soft vignette
    vignette = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    vdraw = ImageDraw.Draw(vignette)
    for i in range(80):
        alpha = int(90 * (i / 80))
        vdraw.rectangle((i, i, w - 1 - i, h - 1 - i), outline=(0, 0, 0, alpha))
    bg = Image.alpha_composite(bg, vignette)

    # Headline
    overlay = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    draw = ImageDraw.Draw(overlay)
    # Dark gradient band behind text
    band = Image.new("RGBA", (w, 720), (20, 17, 12, 0))
    for y in range(720):
        a = int(200 * (1 - y / 720))
        ImageDraw.Draw(band).line([(0, y), (w, y)], fill=(18, 15, 12, a))
    overlay.alpha_composite(band, (0, 0))

    y = 120
    for line in headline.split("\n"):
        draw.text((72, y), line, font=font(78, bold=True), fill=CREAM)
        y += 92
    draw.text((72, y + 12), sub, font=font(36), fill=(230, 210, 170))

    # Brand mark small
    logo = load_rgba(ASSETS / "brand" / "gudgide_logo_white.png")
    logo.thumbnail((96, 96), Image.Resampling.LANCZOS)
    overlay.alpha_composite(logo, (w - 96 - 64, 80))
    draw.text((w - 96 - 64 - 140, 108), "gudgide", font=font(34, bold=True), fill=CREAM)

    bg = Image.alpha_composite(bg, overlay)

    # Phone mock with feature card inside
    icon = load_rgba(icon_path)
    inner_w, inner_h = 980, 1680
    inner = Image.new("RGBA", (inner_w, inner_h), (*CREAM, 255))
    # top bar
    ImageDraw.Draw(inner).rounded_rectangle(
        (40, 80, inner_w - 40, 200),
        radius=28,
        fill=(255, 255, 255, 255),
    )
    hero_icon = icon.copy()
    hero_icon.thumbnail((420, 420), Image.Resampling.LANCZOS)
    # soft shadow under icon
    shadow = Image.new("RGBA", (inner_w, inner_h), (0, 0, 0, 0))
    s = Image.new("RGBA", hero_icon.size, (0, 0, 0, 60))
    shadow.alpha_composite(s, ((inner_w - hero_icon.width) // 2 + 8, 280 + 8))
    shadow = shadow.filter(ImageFilter.GaussianBlur(18))
    inner = Image.alpha_composite(inner, shadow)
    inner.alpha_composite(
        hero_icon,
        ((inner_w - hero_icon.width) // 2, 280),
    )

    card = make_ui_card(
        inner_w - 80,
        280,
        "Next clear step",
        "AI + community + advisors — zero guesswork for life.",
        load_rgba(accent_icon) if accent_icon else None,
    )
    inner.alpha_composite(card, (40, inner_h - 360))

    # Mini row of 3D icons
    row_y = 780
    chips = []
    if accent_icon:
        chips.append(accent_icon)
    chips.append(icon_path)
    x = 80
    for p in chips[:3]:
        chip_icon = load_rgba(p)
        chip_icon.thumbnail((120, 120), Image.Resampling.LANCZOS)
        chip_bg = rounded_rect((160, 160), 36, (255, 255, 255, 255))
        chip_bg.alpha_composite(
            chip_icon,
            ((160 - chip_icon.width) // 2, (160 - chip_icon.height) // 2),
        )
        inner.alpha_composite(chip_bg, (x, row_y))
        x += 190

    framed = phone_frame(inner)
    framed.thumbnail((1080, 2100), Image.Resampling.LANCZOS)
    fx = (w - framed.width) // 2
    fy = h - framed.height - 80
    # drop shadow
    sh = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    blob = Image.new("RGBA", framed.size, (0, 0, 0, 90))
    sh.alpha_composite(blob, (fx + 12, fy + 28))
    sh = sh.filter(ImageFilter.GaussianBlur(28))
    bg = Image.alpha_composite(bg, sh)
    bg.alpha_composite(framed, (fx, fy))

    out_path.parent.mkdir(parents=True, exist_ok=True)
    bg.convert("RGB").save(out_path, "PNG", optimize=True)
    print("wrote", out_path)


def compose_duo(
    bg_path: Path,
    left_icon: Path,
    right_icon: Path,
    headline: str,
    sub: str,
    out_path: Path,
) -> None:
    w, h = IPHONE_DUO
    bg = cover(Image.open(bg_path).convert("RGB"), (w, h)).convert("RGBA")
    overlay = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    draw = ImageDraw.Draw(overlay)
    band = Image.new("RGBA", (w, 420), (0, 0, 0, 0))
    for y in range(420):
        a = int(180 * (1 - y / 420))
        ImageDraw.Draw(band).line([(0, y), (w, y)], fill=(18, 15, 12, a))
    overlay.alpha_composite(band, (0, 0))
    y = 90
    for line in headline.split("\n"):
        draw.text((80, y), line, font=font(72, bold=True), fill=CREAM)
        y += 86
    draw.text((80, y + 8), sub, font=font(34), fill=(230, 210, 170))
    logo = load_rgba(ASSETS / "brand" / "gudgide_logo_white.png")
    logo.thumbnail((80, 80), Image.Resampling.LANCZOS)
    overlay.alpha_composite(logo, (w - 200, 90))
    draw.text((w - 200 + 90, 108), "gudgide", font=font(28, bold=True), fill=CREAM)
    bg = Image.alpha_composite(bg, overlay)

    def pane(icon_path: Path, title: str, body: str) -> Image.Image:
        pw, ph = 1180, 1600
        pane_img = Image.new("RGBA", (pw, ph), (*CREAM, 255))
        ic = load_rgba(icon_path)
        ic.thumbnail((360, 360), Image.Resampling.LANCZOS)
        pane_img.alpha_composite(ic, ((pw - ic.width) // 2, 220))
        card = make_ui_card(pw - 80, 260, title, body, None)
        pane_img.alpha_composite(card, (40, ph - 340))
        return phone_frame(pane_img, bezel=22)

    left = pane(left_icon, "Chat & advisors", "Ask, learn, escalate with care.")
    right = pane(right_icon, "Journey & Discover", "Milestones and trusted places.")
    left.thumbnail((1280, 1760), Image.Resampling.LANCZOS)
    right.thumbnail((1280, 1760), Image.Resampling.LANCZOS)
    gap = 40
    total = left.width + right.width + gap
    x0 = (w - total) // 2
    y0 = h - left.height - 60
    for framed, xx in ((left, x0), (right, x0 + left.width + gap)):
        sh = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        blob = Image.new("RGBA", framed.size, (0, 0, 0, 80))
        sh.alpha_composite(blob, (xx + 10, y0 + 20))
        sh = sh.filter(ImageFilter.GaussianBlur(24))
        bg = Image.alpha_composite(bg, sh)
        bg.alpha_composite(framed, (xx, y0))

    out_path.parent.mkdir(parents=True, exist_ok=True)
    bg.convert("RGB").save(out_path, "PNG", optimize=True)
    print("wrote", out_path)


def main() -> None:
    slides = [
        (
            "01_hero",
            BG_DIR / "asc-bg-hero.jpg",
            ASSETS / "icons/brand/png/master/gg_phase_travel@1024.png",
            ASSETS / "icons/brand/png/master/gg_ai_sparkle@1024.png",
        ),
        (
            "02_chat",
            BG_DIR / "asc-bg-chat.jpg",
            ASSETS / "icons/ui3d/png/master/gg_nav_chat@1024.png",
            ASSETS / "icons/ui3d/png/master/gg_send@1024.png",
        ),
        (
            "03_journey",
            BG_DIR / "asc-bg-journey.jpg",
            ASSETS / "icons/ui3d/png/master/gg_nav_journey@1024.png",
            ASSETS / "icons/brand/png/master/gg_phase_settle@1024.png",
        ),
        (
            "04_discover",
            BG_DIR / "asc-bg-discover.jpg",
            ASSETS / "icons/ui3d/png/master/gg_nav_discover@1024.png",
            ASSETS / "icons/brand/png/master/gg_discover_services@1024.png",
        ),
        (
            "05_workspace",
            BG_DIR / "asc-bg-journey.jpg",
            ASSETS / "icons/ui3d/png/master/gg_nav_workspace@1024.png",
            ASSETS / "icons/brand/png/master/gg_badge_medal@1024.png",
        ),
    ]
    captions = {c["id"]: c for c in COPY["screenshotCaptions"]}
    iphone_dir = OUT / "iphone_69"
    duo_dir = OUT / "iphone_duo"
    for sid, bg, icon, accent in slides:
        cap = captions[sid]
        compose_iphone(
            bg,
            icon,
            cap["headline"],
            cap["sub"],
            iphone_dir / f"{sid}.png",
            accent_icon=accent,
        )
    # Duo set: pair features across two panes
    duo_pairs = [
        ("01_hero", slides[0], slides[1]),
        ("02_chat", slides[1], slides[2]),
        ("03_journey", slides[2], slides[3]),
        ("04_discover", slides[3], slides[4]),
        ("05_workspace", slides[4], slides[0]),
    ]
    for sid, left, right in duo_pairs:
        cap = captions[sid]
        compose_duo(
            BG_DIR / "asc-bg-duo.jpg",
            left[2],
            right[2],
            cap["headline"],
            cap["sub"],
            duo_dir / f"{sid}.png",
        )


if __name__ == "__main__":
    main()
