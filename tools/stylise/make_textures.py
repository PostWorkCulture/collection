"""Clean, drawn-style copies of the Mansion's brick and lawn textures (Pete, 4 Dec: both maps should feel like one game;
the look is fun and cartoony, made to a premium standard). The web export's surface pass made them as photo-like
noise: fine speckle over every brick, grain over the lawn, and a noisy bump map. These keep exactly the same layout
(12 courses of 4 bricks per tile, staggered; the lawn's 4 mowing stripes per tile), so they drop in without moving
anything, but are drawn like the Valley's textures: flat colour per brick with a soft tint, a rounded bevel, clean
mortar; broad soft mottles on the lawn instead of grain.

Writes collection/level/style/: brick.png, brick_n.png (its normal map), grass.png.
Run from the repo root: python tools/stylise/make_textures.py
"""
import os
import numpy as np
from PIL import Image, ImageFilter

OUT = os.path.join("collection", "level", "style")
rng = np.random.default_rng(4122026)


def smooth_noise(n, cells, octaves=3):
    """tileable value noise in 0..1, n x n, starting from `cells` cells across"""
    acc = np.zeros((n, n))
    amp, total = 1.0, 0.0
    for o in range(octaves):
        c = cells * (2 ** o)
        g = rng.random((c, c))
        g = np.concatenate([g, g[:1]], 0)
        g = np.concatenate([g, g[:, :1]], 1)   # wrap, so the result tiles
        img = Image.fromarray((g * 255).astype(np.uint8)).resize((n + n // c, n + n // c), Image.BICUBIC)
        a = np.asarray(img, dtype=float)[:n, :n] / 255.0
        acc += a * amp
        total += amp
        amp *= 0.5
    return acc / total


def brick(n=768):
    rows, cols = 12, 4                # (as the export's: 12 courses of 4 bricks per tile)
    mortar = 0.13                     # of a course's height
    rh = n / rows
    cw = n / cols
    y, x = np.mgrid[0:n, 0:n].astype(float)
    row = (y // rh).astype(int)
    shift = np.where(row % 2 == 1, cw * 0.5, 0.0)
    xs = (x + shift) % n
    col = (xs // cw).astype(int)
    fy = (y % rh) / rh                # 0..1 within the course
    fx = (xs % cw) / cw               # 0..1 within the brick
    m_y = mortar
    m_x = mortar * rh / cw
    # distance into the brick from its nearest edge, in course heights
    dy = np.minimum(fy - m_y * 0.5, 1 - m_y * 0.5 - fy)
    dx = np.minimum(fx - m_x * 0.5, 1 - m_x * 0.5 - fx) * cw / rh
    d = np.minimum(dx, dy)
    inside = d > 0
    bevel = np.clip(d / 0.16, 0.0, 1.0)            # a rounded edge 0.16 of a course wide
    height = np.where(inside, np.sqrt(bevel), 0.0)
    # per-brick tint: three tones of the palette's brick, a little either way
    ids = row * 101 + col * 7
    tones = np.array([[0.647, 0.306, 0.212], [0.600, 0.282, 0.200], [0.690, 0.345, 0.235], [0.620, 0.320, 0.230]])
    pick = (np.sin(ids * 12.9898) * 43758.5453) % 1.0
    base = tones[(pick * len(tones)).astype(int) % len(tones)]
    soft = smooth_noise(n, 8)[..., None] * 0.08 - 0.04  # gentle wash, not speckle
    col_rgb = base * (1.0 + soft)
    col_rgb *= (0.9 + 0.1 * height)[..., None]      # the bevel catches a little less colour at the very edge
    mortar_rgb = np.array([0.80, 0.76, 0.69])
    out = np.where(inside[..., None], col_rgb, mortar_rgb)
    # normal map from the height (mortar recessed, bevels rounding into it)
    h = Image.fromarray((height * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(1.2))
    hh = np.asarray(h, dtype=float) / 255.0
    gx = (np.roll(hh, -1, 1) - np.roll(hh, 1, 1)) * 2.5
    gy = (np.roll(hh, -1, 0) - np.roll(hh, 1, 0)) * 2.5
    nz = np.ones_like(gx)
    nrm = np.stack([-gx, gy, nz], -1)   # OpenGL-style (green up), which Godot expects
    nrm /= np.linalg.norm(nrm, axis=-1, keepdims=True)
    return out, nrm * 0.5 + 0.5


def grass(n=1024, src=None):
    """the lawn's four mowing stripes (light and dark bands, as the export's), with broad soft mottles"""
    y, x = np.mgrid[0:n, 0:n].astype(float)
    band = ((y / (n / 4)).astype(int) % 2)
    light = np.array([0.40, 0.70, 0.26])
    dark = np.array([0.31, 0.58, 0.21])
    # soften the stripe edges a touch
    edge = np.abs(((y / (n / 4)) % 1.0) - 0.5)
    blend = np.clip((0.5 - edge) / 0.02, 0, 1)
    base = np.where(band[..., None] == 1, light, dark)
    mott = smooth_noise(n, 6, 4)
    mott2 = smooth_noise(n, 24, 2)
    shade = 1.0 + (mott - 0.5) * 0.16 + (mott2 - 0.5) * 0.06
    out = base * shade[..., None]
    # a faint warm-yellow patchiness, like the Valley meadow
    warm = np.clip((smooth_noise(n, 5, 3) - 0.62) * 3.0, 0, 1)[..., None]
    out = out * (1 - warm * 0.18) + np.array([0.55, 0.66, 0.26]) * warm * 0.18
    return out


def detail(c, lo=0.78):
    """a 0..1 pattern as a light grey detail map (tinted by the material's palette colour in the game)"""
    return np.repeat((lo + (1.0 - lo) * np.clip(c, 0, 1))[..., None], 3, -1)


def kit_wood(n=512):
    """planks for the shared kit: 10 boards per tile (one tile is 2 m, so 20 cm boards), soft grain, rounded joints"""
    y, x = np.mgrid[0:n, 0:n].astype(float)
    boards = 10
    bw = n / boards
    b = (x // bw).astype(int)
    fx = (x % bw) / bw
    # boards end at a staggered joint
    off = ((np.sin(b * 7.31) * 43758.5) % 1.0) * n
    fy = ((y + off) % (n / 2)) / (n / 2)
    edge = np.minimum(np.minimum(fx, 1 - fx) * bw, np.minimum(fy, 1 - fy) * (n / 2))
    joint = np.clip(edge / 2.5, 0, 1)
    tone = 0.74 + 0.26 * ((np.sin(b * 12.9898 + np.floor((y + off) / (n / 2)) * 5.1 + 3.0) * 43758.5453) % 1.0)
    grain = smooth_noise(n, 4, 2)
    streak = 0.5 + 0.5 * np.sin((x / bw) * 9.0 + grain * 9.0)
    v = tone * (0.9 + 0.1 * streak) * (0.55 + 0.45 * joint)
    return detail(v, 0.62)


def kit_stone(n=512):
    """flagstones for the shared kit: a 4 x 4 grid of slightly uneven slabs per 2 m tile, clean joints, a soft wash"""
    y, x = np.mgrid[0:n, 0:n].astype(float)
    cells = 4
    cw = n / cells
    row = (y // cw).astype(int)
    xs = (x + np.where(row % 2 == 1, cw * 0.5, 0.0)) % n
    col = (xs // cw).astype(int)
    fx = (xs % cw) / cw
    fy = (y % cw) / cw
    edge = np.minimum(np.minimum(fx, 1 - fx), np.minimum(fy, 1 - fy)) * cw
    joint = np.clip((edge - 2.0) / 4.0, 0, 1)
    tone = 0.88 + 0.12 * ((np.sin((row * 31 + col * 7) * 12.9898) * 43758.5453) % 1.0)
    wash = smooth_noise(n, 6, 3)
    v = tone * (0.93 + 0.07 * wash) * (0.6 + 0.4 * joint)
    return detail(v, 0.6)


def kit_gravel(n=512):
    """a drawn gravel for paths: soft rounded pebbles (cells), not grain"""
    g = 16                            # an even spread: one pebble per cell of a 16 x 16 grid, nudged
    gy, gx = np.mgrid[0:g, 0:g].astype(float)
    pts = np.stack([(gx + 0.5 + rng.uniform(-0.32, 0.32, gx.shape)) * n / g,
                    (gy + 0.5 + rng.uniform(-0.32, 0.32, gy.shape)) * n / g], -1).reshape(-1, 2)
    y, x = np.mgrid[0:n, 0:n].astype(float)
    d1 = np.full((n, n), 1e9)
    d2 = np.full((n, n), 1e9)
    ids = np.zeros((n, n), int)
    for i, (px, py) in enumerate(pts):
        dx = np.abs(x - px)
        dx = np.minimum(dx, n - dx)
        dy = np.abs(y - py)
        dy = np.minimum(dy, n - dy)
        d = np.sqrt(dx * dx + dy * dy)
        closer = d < d1
        d2 = np.where(closer, d1, np.minimum(d2, d))
        ids = np.where(closer, i, ids)
        d1 = np.where(closer, d, d1)
    gap = np.clip((d2 - d1) / 3.0, 0, 1)
    tone = 0.82 + 0.18 * ((np.sin(ids * 12.9898) * 43758.5453) % 1.0)
    dome = 1.0 - np.clip(d1 / (n / g), 0, 1) * 0.3
    return detail(tone * dome * (0.55 + 0.45 * gap), 0.55)


def save(a, name):
    Image.fromarray((np.clip(a, 0, 1) * 255 + 0.5).astype(np.uint8)).save(os.path.join(OUT, name))
    print("wrote", os.path.join(OUT, name))


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    b, bn = brick()
    save(b, "brick.png")
    save(bn, "brick_n.png")
    save(grass(), "grass.png")
    save(kit_wood(), "kit_wood.png")
    save(kit_stone(), "kit_stone.png")
    save(kit_gravel(), "kit_gravel.png")
