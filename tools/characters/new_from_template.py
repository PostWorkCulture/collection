"""Start a new character from the generic template: collection/characters/<id>/ with its own copy of the template's
body, rig and clips, and a json whose "_look" block is ready to fill in (see collection/characters/template/README.md).

    python tools/characters/new_from_template.py <id> [template id]

It plays straight away as the grey template (godot --path collection -- --character=<id>); nothing in the game's
cast changes. Refuses to overwrite a folder that already exists.
"""
import json
import shutil
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
CHARS = ROOT / "collection" / "characters"


def main():
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    cid = sys.argv[1].lower()
    tid = sys.argv[2] if len(sys.argv) > 2 else "template"
    if not cid.replace("_", "").isalnum():
        sys.exit(f"{cid}: use letters, digits and _ only (it's the folder and file name)")
    src, out = CHARS / tid, CHARS / cid
    if out.exists():
        sys.exit(f"{out} already exists")
    meta = json.loads((src / f"{tid}.json").read_text())
    look = meta.get("_look", {})
    if not look.get("regions"):
        sys.exit(f"{tid} has no _look regions: make it with tools/characters/make_template.py")
    out.mkdir()
    shutil.copyfile(src / f"{tid}.glb", out / f"{cid}.glb")   # Godot extracts its texture as <id>_colour.jpg
    look.update({"template": tid, "colours": {}, "texture": "", "attach": []})
    meta["_look"] = look                                     # "regions" stays the template's own map
    (out / f"{cid}.json").write_text(json.dumps(meta, indent=1))
    print(f"made {out}: fill in _look in {cid}.json, bake it (python tools/characters/bake_look.py {cid}), "
          f"then run godot --path collection -- --character={cid}")


if __name__ == "__main__":
    main()
