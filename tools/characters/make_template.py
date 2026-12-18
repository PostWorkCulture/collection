"""Make the generic grey character (collection/characters/template/) from a cast member's finished game files.

    python tools/characters/make_template.py [source id] [out id]      (defaults: glitch template)

The template is the source character's game file as it is (the same body, 27-bone skeleton, 75 clips and every
clean-up from clean_character.py), with its colour texture turned to neutral greys, plus what the game needs to
recolour it without touching the rig:

- <out>.glb                the source .glb with only the colour image replaced (named "colour", so Godot extracts it
                           as <out>_colour.jpg)
- <out>.json               the source's clip list and eyes, plus a "_look" block (see characters/README.md)
- <out>_regions.png        per texel of the colour texture: red = colour slot x 32 (0 keep, 1 skin, 2 hair, 3 top,
                           4 bottom, 5 shoes, 6 accent, 7 trim), green = shading x 127.5 (how much lighter or darker
                           than the slot's middle that texel is), blue = body part x 40 (0 none, 1 head, 2 top,
                           3 hands, 4 legs, 5 feet)
- <out>_guide.png          a painting guide for a texture swap: each slot in its own colour, the UV islands' edges
                           in white, so a new texture can be painted on the same layout

Slots come from each texel's colour (skin tones, light, dark, a saturated accent) and the body part the mesh puts
there (each triangle goes to the bone that carries most of it), so light on the head is hair and light elsewhere is
trim. That rule is Glitch's; a cast member whose colours fall otherwise has its own (SOURCE_SLOTS: Puffa and North
West, 18 Dec, for template_puffa and template_northwest). Raven can't be one: her hair and her coat are the same
black and the rig carries her long hair on the spine, so nothing tells them apart. Dark marks on the face (eyes,
mouth, brows) are slot 0 and never recoloured; their soft edges are skin, as dark as they were, so a mark's outline
takes the skin's colour and not the jacket's (13 Dec: the specks of teal, pink and white round the template
characters' eyes and mouths).

Needs Python 3 with numpy and Pillow. Re-run it after re-rigging or cleaning the source character, then run
draw_face.py on the template (it measures the face as the greys show it).
"""
import io
import json
import struct
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
CHARS = ROOT / "collection" / "characters"

SLOTS = ["keep", "skin", "hair", "top", "bottom", "shoes", "accent", "trim"]
# the template's own greys (sRGB 0..1): a plain mannequin that still shows which part is which
GREYS = {"skin": 0.72, "hair": 0.52, "top": 0.26, "bottom": 0.20, "shoes": 0.58, "accent": 0.40, "trim": 0.80}
PARTS = ["none", "head", "top", "hands", "legs", "feet"]
GUIDE = {0: (0, 0, 0), 1: (230, 190, 150), 2: (250, 250, 120), 3: (60, 110, 220), 4: (40, 160, 90),
         5: (160, 80, 40), 6: (240, 90, 30), 7: (200, 200, 230)}
SHADE_KEEP = 0.8        # how much of each texel's own light and dark survives a recolour (1 = all of it)


def read_glb(path):
    b = path.read_bytes()
    jl = struct.unpack("<I", b[12:16])[0]
    j = json.loads(b[20:20 + jl])
    o = 20 + jl
    bl = struct.unpack("<I", b[o:o + 4])[0]
    return j, bytearray(b[o + 8:o + 8 + bl])


def write_glb(path, j, bin_):
    js = json.dumps(j, separators=(",", ":")).encode()
    js += b" " * (-len(js) % 4)
    bin_ = bytes(bin_) + b"\0" * (-len(bin_) % 4)
    total = 12 + 8 + len(js) + 8 + len(bin_)
    out = struct.pack("<III", 0x46546C67, 2, total)
    out += struct.pack("<II", len(js), 0x4E4F534A) + js
    out += struct.pack("<II", len(bin_), 0x004E4942) + bin_
    path.write_bytes(out)


CT = {5120: np.int8, 5121: np.uint8, 5122: np.int16, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}
NC = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}


def accessor(j, bin_, i):
    a = j["accessors"][i]
    bv = j["bufferViews"][a["bufferView"]]
    dt = np.dtype(CT[a["componentType"]])
    n = NC[a["type"]]
    off = bv.get("byteOffset", 0) + a.get("byteOffset", 0)
    stride = bv.get("byteStride", dt.itemsize * n)
    raw = np.frombuffer(bytes(bin_), dtype=np.uint8, count=stride * (a["count"] - 1) + dt.itemsize * n, offset=off)
    rows = np.lib.stride_tricks.as_strided(raw, shape=(a["count"], dt.itemsize * n), strides=(stride, 1))
    return np.ascontiguousarray(rows).view(dt).reshape(a["count"], n)


def replace_view(j, bin_, view, data):
    """Swap one bufferView's bytes, moving every later view along (kept 4-byte aligned)."""
    views = j["bufferViews"]
    order = sorted(range(len(views)), key=lambda k: views[k].get("byteOffset", 0))
    out = bytearray()
    for k in order:
        v = views[k]
        chunk = data if k == view else bin_[v.get("byteOffset", 0):v.get("byteOffset", 0) + v["byteLength"]]
        out += b"\0" * (-len(out) % 4)
        v["byteOffset"] = len(out)
        v["byteLength"] = len(chunk)
        out += chunk
    j["buffers"][0]["byteLength"] = len(out)
    return out


def part_of(name, y, hips_y):
    if name in ("Head", "Hair", "Neck"):
        return 1
    if name.endswith("Hand"):
        return 3
    if name.endswith("Foot") or name.endswith("ToeBase"):
        return 5
    if name.endswith("UpLeg") or name.endswith("Leg"):
        return 4
    if name == "Hips":
        return 2 if y > hips_y + 0.08 else 4
    return 2


def raster_parts(j, bin_, size):
    prim = j["meshes"][0]["primitives"][0]
    pos = accessor(j, bin_, prim["attributes"]["POSITION"])
    uv = accessor(j, bin_, prim["attributes"]["TEXCOORD_0"])
    jo = accessor(j, bin_, prim["attributes"]["JOINTS_0"]).astype(int)
    we = accessor(j, bin_, prim["attributes"]["WEIGHTS_0"])
    idx = accessor(j, bin_, prim["indices"]).reshape(-1, 3).astype(int)
    skin = j["skins"][0]
    names = [j["nodes"][n]["name"] for n in skin["joints"]]
    ibm = accessor(j, bin_, skin["inverseBindMatrices"]).reshape(-1, 4, 4)
    hips_y = float(np.linalg.inv(ibm[names.index("Hips")].T)[1, 3])
    part = np.zeros((size, size), np.uint8)
    W, H = size, size
    for tri in idx:
        acc = {}
        for v in tri:
            for c in range(4):
                acc[jo[v, c]] = acc.get(jo[v, c], 0.0) + we[v, c]
        bone = names[max(acc, key=acc.get)]
        p = part_of(bone, float(pos[tri, 1].mean()), hips_y)
        t = uv[tri] * [W, H]
        if (t.max(0) - t.min(0)).max() > 0.1 * W:   # a cap the rig added, its UVs strung across the texture (North
            continue                                 # West's 31 joins): it painted most of the map as one part
        x0, y0 = np.floor(t.min(0)).astype(int)
        x1, y1 = np.ceil(t.max(0)).astype(int)
        x0, y0 = max(x0 - 1, 0), max(y0 - 1, 0)
        x1, y1 = min(x1 + 1, W - 1), min(y1 + 1, H - 1)
        if x1 < x0 or y1 < y0:
            continue
        xs, ys = np.meshgrid(np.arange(x0, x1 + 1) + 0.5, np.arange(y0, y1 + 1) + 0.5)
        (ax, ay), (bx, by), (cx, cy) = t
        d = (by - cy) * (ax - cx) + (cx - bx) * (ay - cy)
        if abs(d) < 1e-9:
            continue
        l1 = ((by - cy) * (xs - cx) + (cx - bx) * (ys - cy)) / d
        l2 = ((cy - ay) * (xs - cx) + (ax - cx) * (ys - cy)) / d
        l3 = 1 - l1 - l2
        e = -0.6 / max(abs(d), 1.0) ** 0.5   # a little over the edge, so seams have no gaps
        inside = (l1 >= e) & (l2 >= e) & (l3 >= e)
        sub = part[y0:y1 + 1, x0:x1 + 1]
        sub[inside] = p
    return part, uv, idx


def grow(part, steps):
    """Fill texels no triangle covers from their neighbours (texture filtering reads a little past each island)."""
    p = part.copy()
    for _ in range(steps):
        empty = p == 0
        if not empty.any():
            break
        for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
            sh = np.roll(np.roll(p, dy, 0), dx, 1)
            fill = empty & (sh != 0)
            p[fill] = sh[fill]
            empty = p == 0
    return p


def box_blur(a, r):
    k = 2 * r + 1
    c = np.cumsum(np.cumsum(np.pad(a, r + 1, mode="edge"), 0), 1)
    return (c[k:, k:] - c[:-k, k:] - c[k:, :-k] + c[:-k, :-k])[: a.shape[0], : a.shape[1]] / (k * k)


def puffa_slots(slot, part, hue, sat, val, skin, light):
    """Puffa (18 Dec): his clothes don't follow Glitch's colours. top = the puffer jacket, wherever it hangs (its hem
    is on the hips and thighs); accent = the black hoodie under it and the headphones round his neck; hair = the grey
    bowl cut (dark, where Glitch's is light); bottom = the joggers; shoes = the trainers' yellow; trim = everything
    white or cream that isn't skin (the trainers' soles and laces, the zip, the drawstrings). Skin only on the head
    and hands: the trainers' cream reads as skin by colour."""
    yellow = (hue > 35) & (hue < 75) & (sat > 0.45) & (val > 0.35)
    cream = skin & (part != 1) & (part != 3)
    slot[cream] = 7
    slot[light & (part == 5)] = 7
    slot[(part == 1) & ~skin & ~yellow & ~light] = 2
    slot[(part == 2) & ~yellow & ~light & ~cream & (val < 0.5)] = 6
    slot[yellow & ((part == 2) | (part == 4) | (part == 1))] = 3
    slot[yellow & (part == 5)] = 5
    return skin & ~cream


def northwest_slots(slot, part, hue, sat, val, skin, light):
    """North West (18 Dec): hair = the blue twin tails, wherever they hang; top = the black hoodie, also where its hem
    is on the hips; accent = the hoodie's glowing smiley (cyan); bottom = the denim; shoes = the black boots; trim =
    white and pale grey (laces, soles). Skin only on the head and hands."""
    blue = (hue > 200) & (hue < 245) & (sat > 0.55) & (val > 0.3)
    cyan = (hue > 165) & (hue <= 200) & (sat > 0.4) & (val > 0.45)
    denim = (hue > 190) & (hue < 250) & (sat > 0.10) & (sat <= 0.55) & (val > 0.3) & (val < 0.9) & (part != 1)
    skin = skin & ((part == 1) | (part == 3))
    slot[(part == 4) & (val < 0.3)] = 3
    slot[denim] = 4
    slot[light & (part == 5)] = 7
    slot[cyan] = 6
    slot[blue] = 2
    return skin


SOURCE_SLOTS = {"puffa": puffa_slots, "northwest": northwest_slots}   # the rest: Glitch's rule below


def classify(rgb, part, src="glitch"):
    f = rgb.astype(np.float32) / 255.0
    mx, mn = f.max(2), f.min(2)
    val = mx
    sat = np.where(mx > 1e-4, (mx - mn) / np.maximum(mx, 1e-4), 0)
    r, g, b = f[..., 0], f[..., 1], f[..., 2]
    hue = np.degrees(np.arctan2(np.sqrt(3) * (g - b), 2 * r - g - b)) % 360
    warm = (hue < 55) | (hue > 340)
    skin = warm & (sat > 0.10) & (sat < 0.55) & (val > 0.62)
    accent = (sat >= 0.45) & (val > 0.25) & ~skin
    light = (val > 0.62) & (sat < 0.18)
    slot = np.full(part.shape, 3, np.uint8)                       # dark or mid: clothes, by part below
    slot[part == 4] = 4
    slot[part == 5] = 5
    slot[light & (part != 1) & (part != 5)] = 7
    slot[light & (part == 5)] = 5
    slot[light & (part == 1)] = 2
    slot[part == 3] = 1                                           # hands are bare
    if src in SOURCE_SLOTS:
        skin = SOURCE_SLOTS[src](slot, part, hue, sat, val, skin, light)
        slot[part == 3] = 1
        slot[skin] = 1
    else:
        slot[skin] = 1
        slot[accent] = 6
    # face marks: dark texels on the head that sit inside skin
    near_skin = box_blur((skin & (part == 1)).astype(np.float32), 7)
    dark = val < 0.45
    slot[dark & (part == 1) & (near_skin > 0.45)] = 0
    slot[part == 0] = 3
    return slot, f


FACE_DARK = 0.10        # a face mark's texel darker than this stays black (slot 0); lighter, it is the mark's soft edge
FACE_EDGE = 3           # ... and so is anything of another slot within this many texels of the mark


def face_edges(slot, part, lum, shade):
    """the soft edges of the face's dark marks become skin, shaded as dark as they were. Without it they landed in
    whatever slot their grey matched (the top's, mostly) or stayed as kept greys: specks of the jacket's colour round
    the eyes and mouth, and a pale outline on dark skin."""
    skin = (slot == 1) & (part == 1)
    if skin.sum() < 16:
        return 0
    ref = float(np.median(lum[skin]))
    near_skin = box_blur(skin.astype(np.float32), 7)
    by_mark = box_blur(((slot == 0) & (part == 1)).astype(np.float32), FACE_EDGE) > 0   # (not the jaw's underside or the hairline)
    edge = (part == 1) & by_mark & (near_skin > 0.3) & ((slot >= 3) | ((slot == 0) & (lum > FACE_DARK)))
    slot[edge] = 1
    shade[edge] = np.clip(lum[edge] / max(ref, 0.02), 0.15, 2.0)
    return int(edge.sum())


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    opts = dict(a[2:].split("=", 1) for a in sys.argv[1:] if a.startswith("--") and "=" in a)
    src = args[0] if args else "glitch"
    out_id = args[1] if len(args) > 1 else "template"
    sdir, odir = CHARS / src, CHARS / out_id
    odir.mkdir(exist_ok=True)
    # --glb=<file> / --json=<file>: the source's files from elsewhere (git show HEAD:... while its folder is mid-change)
    j, bin_ = read_glb(Path(opts.get("glb", sdir / f"{src}.glb")))
    mat = j["materials"][0]
    ti = mat["pbrMetallicRoughness"]["baseColorTexture"]["index"]
    img_i = j["textures"][ti]["source"]
    view = j["images"][img_i]["bufferView"]
    v = j["bufferViews"][view]
    rgb = np.array(Image.open(io.BytesIO(bytes(bin_[v.get("byteOffset", 0):v.get("byteOffset", 0) + v["byteLength"]]))).convert("RGB"))
    size = rgb.shape[0]
    part, uv, idx = raster_parts(j, bin_, size)
    covered = part != 0
    part = grow(part, 24)
    slot, f = classify(rgb, part, src)

    lum = f @ np.array([0.2126, 0.7152, 0.0722], np.float32)
    shade = np.ones_like(lum)
    for s in range(1, len(SLOTS)):
        m = slot == s
        if m.sum() < 16:
            continue
        ref = float(np.median(lum[m]))
        ratio = lum[m] / max(ref, 0.02)
        shade[m] = np.clip(1.0 + (ratio - 1.0) * SHADE_KEEP, 0.15, 2.0)
    n_edge = face_edges(slot, part, lum, shade)

    reg = np.zeros((size, size, 3), np.uint8)
    reg[..., 0] = slot * 32
    reg[..., 1] = np.clip(shade * 127.5 + 0.5, 0, 255).astype(np.uint8)
    reg[..., 2] = part * 40
    Image.fromarray(reg).save(odir / f"{out_id}_regions.png", optimize=True)
    if opts.get("only") == "regions":   # --only=regions: just the colour map again, the model and its texture left alone
        print(f"{out_id}: regions only, from {src}; {n_edge} texels are the face marks' soft edges")
        return

    grey = np.repeat(lum[..., None], 3, 2)                       # slot 0 (face marks) keeps its own light, in grey
    for s, name in enumerate(SLOTS):
        if s == 0:
            continue
        m = slot == s
        grey[m] = np.clip(GREYS[name] * shade[m], 0, 1)[:, None]
    grey_img = Image.fromarray((grey * 255 + 0.5).astype(np.uint8))

    buf = io.BytesIO()
    grey_img.save(buf, "JPEG", quality=92)
    j["images"][img_i]["name"] = "colour"
    j["images"][img_i]["mimeType"] = "image/jpeg"
    bin_ = replace_view(j, bin_, view, buf.getvalue())
    mat["name"] = out_id
    j.setdefault("asset", {})["extras"] = {"made_by": "tools/characters/make_template.py", "from": src}
    write_glb(odir / f"{out_id}.glb", j, bin_)

    guide = np.zeros((size, size, 3), np.uint8)
    for s, c in GUIDE.items():
        guide[slot == s] = c
    guide[~covered] = (guide[~covered] * 0.35).astype(np.uint8)
    gi = Image.fromarray(guide)
    dr = ImageDraw.Draw(gi)
    for tri in idx:
        p = [(float(uv[k, 0] * size), float(uv[k, 1] * size)) for k in tri]
        dr.line(p + [p[0]], fill=(255, 255, 255), width=1)
    gi = Image.blend(Image.fromarray(guide), gi, 0.35)
    gi.save(odir / f"{out_id}_guide.png", optimize=True)

    meta = json.loads(Path(opts.get("json", sdir / f"{src}.json")).read_text())
    meta["_look"] = {
        "from": src,
        "regions": f"res://characters/{out_id}/{out_id}_regions.png",
        "colours": {},
        "texture": "",
        "attach": [],
    }
    (odir / f"{out_id}.json").write_text(json.dumps(meta, indent=1))
    counts = {SLOTS[s]: int((slot == s).sum()) for s in range(len(SLOTS))}
    print(f"{out_id}: from {src}, {size}x{size}, texels per slot {counts}")


if __name__ == "__main__":
    main()
