"""Bake a template character's colours into its own texture, so the game needn't recolour it as it loads.

    python tools/characters/bake_look.py [id ...]      (no ids: every character whose json has _look colours)

Paints the json's `_look` colours over their slots exactly as `collection/characters/character_look.gd` would (the
slot's colour times the texel's shade from the template's regions map; other texels keep the texture) and writes
`collection/characters/<id>/<id>_look.jpg` (quality 95, full colour detail, a third of a lossless picture's size),
with an .import that keeps it uncompressed in the game, with mipmaps, as the recolour made it. The json gets
`_look.baked`: the texture and the colours and swapped texture it was baked from. The game wears the baked texture
while those still match; change a colour and it recolours at load again (about 0.6 s a character, with a warning)
until this is run again. Run it after any change to a template character's colours or swapped texture, and after
`draw_face.py` (which reads the colours, not the bake).
"""
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
GAME = ROOT / "collection"
CHARS = GAME / "characters"
SLOTS = ["keep", "skin", "hair", "top", "bottom", "shoes", "accent", "trim"]

IMPORT = """[remap]

importer="texture"
type="CompressedTexture2D"
path="res://.godot/imported/{name}-baked.ctex"
metadata={{
"vram_texture": false
}}

[deps]

source_file="res://characters/{cid}/{name}"

[params]

compress/mode=0
compress/high_quality=false
compress/lossy_quality=0.7
compress/uastc_level=0
compress/rdo_quality_loss=0.0
compress/hdr_compression=1
compress/normal_map=0
compress/channel_pack=0
mipmaps/generate=true
mipmaps/limit=-1
roughness/mode=0
roughness/src_normal=""
process/channel_remap/red=0
process/channel_remap/green=1
process/channel_remap/blue=2
process/channel_remap/alpha=3
process/fix_alpha_border=true
process/premult_alpha=false
process/normal_map_invert_y=false
process/hdr_as_srgb=false
process/hdr_clamp_exposure=false
process/size_limit=0
detect_3d/compress_to=0
"""


def res_path(p: str) -> Path:
    return GAME / p.removeprefix("res://")


def colour(v) -> np.ndarray:
    """ "#rrggbb" or [r, g, b] in 0..1, as character_look.gd's parse_colour reads them (no colour names here) """
    if isinstance(v, list):
        return np.array([float(c) for c in v[:3]]) * 255.0
    s = str(v).lstrip("#")
    if len(s) != 6:
        sys.exit(f"colour {v!r}: use #rrggbb or [r, g, b] for a baked character")
    return np.array([int(s[i:i + 2], 16) for i in (0, 2, 4)], dtype=float)


def bake(cid: str) -> bool:
    jpath = CHARS / cid / f"{cid}.json"
    meta = json.loads(jpath.read_text())
    look = meta.get("_look", {})
    cols = look.get("colours", {})
    if not cols:
        return False
    swap = look.get("texture", "")
    base_path = res_path(swap) if swap else CHARS / cid / f"{cid}_colour.jpg"
    base = np.asarray(Image.open(base_path).convert("RGB")).copy()
    reg = Image.open(res_path(look["regions"])).convert("RGB")
    if reg.size != (base.shape[1], base.shape[0]):
        reg = reg.resize((base.shape[1], base.shape[0]), Image.NEAREST)
    reg = np.asarray(reg)
    slot = reg[..., 0] >> 5
    shade = reg[..., 1].astype(float) / 127.5
    for name, v in cols.items():
        s = SLOTS.index(name) if name in SLOTS else 0
        if s <= 0:
            sys.exit(f"{cid}: colour slot {name!r} isn't one of {SLOTS[1:]}")
        m = slot == s
        base[m] = np.clip(np.floor(colour(v)[None, :] * shade[m][:, None] + 0.5), 0, 255).astype(np.uint8)
    name = f"{cid}_look.jpg"
    out = CHARS / cid / name
    Image.fromarray(base).save(out, quality=95, subsampling=0, optimize=True)
    imp = out.with_name(name + ".import")
    if not imp.exists():   # Godot adds its uid and the imported file's own name on the next import
        imp.write_text(IMPORT.format(name=name, cid=cid), newline="\n")
    look["baked"] = {"texture": f"res://characters/{cid}/{name}", "colours": cols, "from": swap}
    meta["_look"] = look
    jpath.write_text(json.dumps(meta, indent=1), newline="\n")
    print(f"{cid}: {out.relative_to(ROOT)} ({out.stat().st_size // 1024} KB)")
    return True


def main():
    ids = [a.lower() for a in sys.argv[1:]]
    if not ids:
        ids = sorted(p.name for p in CHARS.iterdir() if (p / f"{p.name}.json").exists())
    n = sum(bake(cid) for cid in ids)
    print(f"baked {n}")


if __name__ == "__main__":
    main()
