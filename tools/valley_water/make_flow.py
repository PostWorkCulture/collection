"""The Valley's water map: which way and how fast the water runs at each spot of the ground's grid.

    python tools/valley_water/make_flow.py            (from the repo's root; needs numpy)
    python tools/valley_water/make_flow.py check.png  (also a picture of the map, needs Pillow)

Reads collection/level/valley/valley_layout.json (the ground's height grid, from tools/valley_export) and writes
collection/level/valley/valley_flow.bin for level/valley_water.gd: "VFLW", the grid's width and depth (two uint16),
then zlib-packed float32s, four a cell: the flow's x and z (m/s), the water's depth (m, below zero on land) and the
way from the waterfall (m, along the water). Run it again if the ground or the Fort's place changes.

How: the water runs away from the foot of the waterfall, along the shortest way through the water (so down the river,
through the lake round the Fort, out east and round the sea). It runs fast where the water is narrow and slowly where
it is wide, and slower along the banks than in the middle.
"""
import heapq
import json
import struct
import sys
import zlib
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parents[2]
LAYOUT = ROOT / "collection/level/valley/valley_layout.json"
OUT = ROOT / "collection/level/valley/valley_flow.bin"

S = 1.3                      # valley.gd S
WATER_Y = -0.494             # valley.gd WATER_Y
SOURCE = (-30.0, -47.5)      # the waterfall's foot, in 1v1's units (valley_features.gd POOL is the pool's middle)
FORT = (-0.4, 2.2, 15.4, 15.8)   # the Fort and the rock it stands on (valley_fort.gd X0..X1, Z0..Z1 and a margin), metres
FAST = 1.5                   # m/s in the middle of the river
SLOW = 0.22                  # m/s out on the lake and the sea
NARROW = 3.0                 # metres from the bank to the middle: this or less runs at FAST
WIDE = 9.0                   # this or more runs at SLOW


def blur(a, passes):
    for _ in range(passes):
        p = np.pad(a, 1, mode="edge")
        a = (p[1:-1, 1:-1] * 4 + p[:-2, 1:-1] + p[2:, 1:-1] + p[1:-1, :-2] + p[1:-1, 2:]) / 8.0
    return a


def spread(a, known):
    """fills the cells that aren't known from their known neighbours, outwards, until none are left"""
    a = np.where(known, a, 0.0)
    k = known.copy()
    while not k.all():
        pa = np.pad(a, 1)
        pk = np.pad(k, 1).astype(np.float64)
        tot = np.zeros_like(a)
        cnt = np.zeros_like(a)
        for dj in (-1, 0, 1):
            for di in (-1, 0, 1):
                tot += pa[1 + dj:1 + dj + a.shape[0], 1 + di:1 + di + a.shape[1]]
                cnt += pk[1 + dj:1 + dj + a.shape[0], 1 + di:1 + di + a.shape[1]]
        new = (~k) & (cnt > 0)
        a[new] = tot[new] / cnt[new]
        k |= new
    return a


def main():
    g = json.loads(LAYOUT.read_text())["grid"]
    nx, nz, step = int(g["nx"]), int(g["nz"]), float(g["step"])
    cell = step * S
    x0, z0 = float(g["x0"]) * S, float(g["z0"]) * S
    h = np.array(g["h"], dtype=np.float64).reshape(nz, nx) * S
    depth = WATER_Y - h
    xs = x0 + np.arange(nx) * cell
    zs = z0 + np.arange(nz) * cell
    gx, gz = np.meshgrid(xs, zs)
    rock = (gx > FORT[0]) & (gx < FORT[2]) & (gz > FORT[1]) & (gz < FORT[3])
    water = (depth > 0.0) & ~rock

    # the way from the waterfall, along the water (16 directions a step, so it isn't all 45 degree turns)
    si = int(round((SOURCE[0] * S - x0) / cell))
    sj = int(round((SOURCE[1] * S - z0) / cell))
    assert water[sj, si], "the waterfall's foot isn't in the water"
    steps = []
    for dj in (-2, -1, 0, 1, 2):
        for di in (-2, -1, 0, 1, 2):
            if (di or dj) and not (abs(di) == 2 and abs(dj) == 2) and not (di == 0 and abs(dj) == 2) and not (dj == 0 and abs(di) == 2):
                steps.append((di, dj, float(np.hypot(di, dj)) * cell))
    way = np.full((nz, nx), np.inf)

    def run_from(j0, i0, d0):
        way[j0, i0] = d0
        heap = [(d0, j0, i0)]
        while heap:
            d, j, i = heapq.heappop(heap)
            if d > way[j, i]:
                continue
            for di, dj, c in steps:
                a, b = j + dj, i + di
                if a < 0 or b < 0 or a >= nz or b >= nx or not water[a, b]:
                    continue
                if abs(di) == 2:                   # a long step mustn't cut a corner of the bank
                    if not (water[j, i + di // 2] and water[a, i + di // 2]):
                        continue
                elif abs(dj) == 2:
                    if not (water[j + dj // 2, i] and water[j + dj // 2, b]):
                        continue
                elif di and dj and not (water[j, b] and water[a, i]):
                    continue
                if d + c < way[a, b]:
                    way[a, b] = d + c
                    heapq.heappush(heap, (d + c, a, b))

    run_from(sj, si, 0.0)
    # the sea round the map isn't joined to the river on the grid (the river's last metres are off it): it carries on
    # from the river's end, both ways round
    left = water & ~np.isfinite(way)
    if left.any():
        ej, ei = np.unravel_index(np.argmax(np.where(np.isfinite(way), way, -1.0)), way.shape)
        lj, li = np.nonzero(left)
        k = int(np.argmin((lj - ej) ** 2 + (li - ei) ** 2))
        run_from(int(lj[k]), int(li[k]), float(way[ej, ei]) + float(np.hypot(lj[k] - ej, li[k] - ei)) * cell)
    reached = np.isfinite(way)
    way = spread(way, reached)          # (and over the banks, so the edges read cleanly)
    way = blur(way, 6)

    # how far from the bank, and how wide the water is hereabouts
    bank = np.where(water, 1e9, 0.0)
    for _ in range(64):
        p = np.pad(bank, 1, mode="edge")   # (the map's edge is open sea, not a bank)
        near = np.minimum.reduce([p[1:-1, :-2], p[1:-1, 2:], p[:-2, 1:-1], p[2:, 1:-1]]) + cell
        diag = np.minimum.reduce([p[:-2, :-2], p[:-2, 2:], p[2:, :-2], p[2:, 2:]]) + cell * 1.4142
        new = np.minimum(bank, np.minimum(near, diag))
        if np.array_equal(new, bank):
            break
        bank = new
    wide = bank.copy()
    r = int(round(7.0 / cell))
    for _ in range(r):                  # the widest spot within 7 m
        p = np.pad(wide, 1, mode="edge")
        wide = np.maximum.reduce([p[1:-1, 1:-1], p[1:-1, :-2], p[1:-1, 2:], p[:-2, 1:-1], p[2:, 1:-1]])
    wide = blur(spread(wide, water), 10)

    def smooth(e0, e1, v):
        t = np.clip((v - e0) / (e1 - e0), 0.0, 1.0)
        return t * t * (3.0 - 2.0 * t)

    speed = FAST + (SLOW - FAST) * smooth(NARROW, WIDE, wide)
    speed = speed * (0.45 + 0.55 * smooth(0.0, 2.2, blur(spread(bank, water), 2)))

    dz, dx = np.gradient(way, cell)
    n = np.hypot(dx, dz)
    ok = n > 0.2                        # (where two ways round meet there's no telling: it comes from next door)
    ux = spread(np.where(ok, dx / np.maximum(n, 1e-6), 0.0), ok)
    uz = spread(np.where(ok, dz / np.maximum(n, 1e-6), 0.0), ok)
    ux, uz = blur(ux, 3), blur(uz, 3)
    n = np.maximum(np.hypot(ux, uz), 1e-6)
    fx = ux / n * speed
    fz = uz / n * speed

    out = np.stack([fx, fz, np.clip(depth, -1.0, 4.0), way], axis=-1).astype("<f4")
    raw = out.tobytes()
    OUT.write_bytes(b"VFLW" + struct.pack("<HHI", nx, nz, len(raw)) + zlib.compress(raw, 9))
    print("wrote %s: %d x %d cells, %d KB; water cells %d, longest way %.0f m, speeds %.2f to %.2f m/s"
          % (OUT.name, nx, nz, OUT.stat().st_size // 1024, int(water.sum()), float(way[reached].max()),
             float(np.hypot(fx, fz)[water].min()), float(np.hypot(fx, fz)[water].max())))

    if len(sys.argv) > 1:               # a picture: the flow's direction as colour, its speed as brightness, crests as lines
        from PIL import Image
        k = 3
        img = np.zeros((nz, nx, 3))
        ang = np.arctan2(fz, fx)
        sp = np.hypot(fx, fz) / FAST
        img[..., 0] = (0.5 + 0.5 * np.cos(ang)) * (0.3 + 0.7 * sp)
        img[..., 1] = (0.5 + 0.5 * np.cos(ang - 2.094)) * (0.3 + 0.7 * sp)
        img[..., 2] = (0.5 + 0.5 * np.cos(ang + 2.094)) * (0.3 + 0.7 * sp)
        img[np.sin(way * 6.2832 / 3.6) > 0.9] = 1.0
        img[~(depth > 0.0)] = (0.25, 0.4, 0.2)
        img[rock & (depth > 0.0)] = (0.4, 0.4, 0.4)
        im = Image.fromarray((np.clip(img, 0, 1) * 255).astype(np.uint8)).resize((nx * k, nz * k), Image.NEAREST)
        im.save(sys.argv[1])
        print("picture:", sys.argv[1])


if __name__ == "__main__":
    main()
