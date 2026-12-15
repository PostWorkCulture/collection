"""Draws the game's icon, collection/icon.png (256 px): FTY in the title's pink, gold and cyan (Barlow Condensed, the
title's font) over its three bars, on a dark rounded tile. The Windows build's .exe wears it (export_presets.cfg
application/icon) and the game's window does (main.gd). A stand-in till Pete picks one (15 Dec 2026).

    python tools/icon/make_icon.py            writes collection/icon.png and docs/screenshots/polish_tier1/icon.png (every size)
Needs Pillow."""
import os
from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
GAME = os.path.join(HERE, "..", "..", "collection")
FONT = os.path.join(GAME, "ui", "fonts", "barlow_condensed_semibold.ttf")
PINK, SUN, CYAN = (255, 63, 164), (255, 210, 63), (46, 230, 240)   # ui/mode_marks.gd
S = 4            # drawn 4 times the size, then shrunk: smooth edges


def icon(px=256):
    n = px * S
    im = Image.new("RGBA", (n, n), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    # the tile: near-black blue, a lighter band across the top third, a thin pale rim
    d.rounded_rectangle((0, 0, n - 1, n - 1), radius=int(n * 0.2), fill=(13, 15, 26, 255))
    glow = Image.new("RGBA", (n, n), (0, 0, 0, 0))
    g = ImageDraw.Draw(glow)
    for i in range(int(n * 0.55)):
        a = int(46 * (1 - i / (n * 0.55)) ** 2)
        g.line((0, i, n, i), fill=(120, 140, 255, a))
    mask = Image.new("L", (n, n), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, n - 1, n - 1), radius=int(n * 0.2), fill=255)
    im.paste(Image.alpha_composite(im, glow), (0, 0), mask)
    d = ImageDraw.Draw(im)
    d.rounded_rectangle((S, S, n - 1 - S, n - 1 - S), radius=int(n * 0.2) - S, outline=(255, 255, 255, 38), width=max(2, int(n * 0.008)))
    # the letters, one colour each, set tight and centred
    font = ImageFont.truetype(FONT, int(n * 0.62))
    letters = [("F", PINK), ("T", SUN), ("Y", CYAN)]
    gap = int(n * 0.012)
    boxes = [d.textbbox((0, 0), ch, font=font) for ch, _ in letters]
    widths = [b[2] - b[0] for b in boxes]
    total = sum(widths) + gap * 2
    top = min(b[1] for b in boxes)
    height = max(b[3] for b in boxes) - top
    bar_h = int(n * 0.05)
    bar_gap = int(n * 0.075)
    y = (n - (height + bar_gap + bar_h)) // 2 - top
    x = (n - total) // 2
    for (ch, col), b, w in zip(letters, boxes, widths):
        d.text((x - b[0] + int(n * 0.012), y + int(n * 0.014)), ch, font=font, fill=(0, 0, 0, 150))   # a hard little shadow
        d.text((x - b[0], y), ch, font=font, fill=col + (255,))
        by = y + top + height + bar_gap
        d.rounded_rectangle((x + int(w * 0.06), by, x + w - int(w * 0.06), by + bar_h), radius=bar_h // 2, fill=col + (255,))
        x += w + gap
    return im.resize((px, px), Image.LANCZOS)


if __name__ == "__main__":
    big = icon(256)
    big.save(os.path.join(GAME, "icon.png"))
    sheet = Image.new("RGBA", (256 + 20 + 128 + 20 + 64 + 20 + 48 + 20 + 32 + 20 + 16 + 40, 296), (58, 62, 74, 255))
    x = 20
    for s in (256, 128, 64, 48, 32, 16):
        sheet.paste(big.resize((s, s), Image.LANCZOS), (x, 20), big.resize((s, s), Image.LANCZOS))
        x += s + 20
    sheet.convert("RGB").save(os.path.join(HERE, "..", "..", "docs", "screenshots", "polish_tier1", "icon.png"))
    print("icon.png 256 px; the preview sheet")