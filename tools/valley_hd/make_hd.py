"""Bakes a sharper copy of the Valley's rock drawing (Pete, 4 Dec: the Valley keeps its cartoon look).

1v1's rock drawing (valley_17, 512 px: cracks, specks and soft blotches) is stretched over cliffs 50 m tall, so up
close its cracks went soft and its specks blocky. This scales it up 4x with the same drawing, seamlessly (it's tiled
3 x 3 first so the edges wrap), and sharpens the lines again. Output: collection/level/valley/hd/<name>_hd.png,
which level/valley.gd swaps in for the original.

Run from the repo root:  python tools/valley_hd/make_hd.py
"""
from pathlib import Path

from PIL import Image, ImageFilter

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / "collection" / "level" / "valley"
OUT = SRC / "hd"

# name: (scale, blur radius in output px, unsharp radius, unsharp percent)
JOBS = {
    "valley_17": (4, 1.2, 2.0, 120),
}
# (the pedestals' stone, valley_5, was tried too: its specks are drawn as squares several texels wide, and neither a
# light nor a heavy rounding read better than the original, so it's left as it is)


def bake(name: str, scale: int, blur: float, sharp_r: float, sharp_p: int) -> Path:
    src = Image.open(SRC / f"{name}.png").convert("RGB")
    w, h = src.size
    tiled = Image.new("RGB", (w * 3, h * 3))
    for i in range(3):
        for j in range(3):
            tiled.paste(src, (i * w, j * h))
    big = tiled.resize((w * 3 * scale, h * 3 * scale), Image.Resampling.BICUBIC)
    big = big.filter(ImageFilter.GaussianBlur(blur))
    big = big.filter(ImageFilter.UnsharpMask(radius=sharp_r, percent=sharp_p, threshold=2))
    out = big.crop((w * scale, h * scale, 2 * w * scale, 2 * h * scale))
    OUT.mkdir(exist_ok=True)
    path = OUT / f"{name}_hd.png"
    out.save(path, optimize=True)
    return path


if __name__ == "__main__":
    for n, (s, b, r, p) in JOBS.items():
        p_out = bake(n, s, b, r, p)
        print(f"{p_out.relative_to(ROOT)}: {Image.open(p_out).size}, {p_out.stat().st_size // 1024} KB")
