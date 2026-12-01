"""Writes the GLBs from export.js's output (raw.json) into collection/weapons/guns/ and prints a summary."""
import base64, json, os, sys

raw = json.load(open(sys.argv[1]))
out = sys.argv[2] if len(sys.argv) > 2 else os.path.join(os.path.dirname(__file__), '..', '..', 'collection', 'weapons', 'guns')
os.makedirs(out, exist_ok=True)
for gid, d in raw.items():
    open(os.path.join(out, gid + '.glb'), 'wb').write(base64.b64decode(d['glb']))
    print(f"{gid:9s} materials {d.get('nmats')} textures {d.get('ntex')}")
    print(f"{gid:9s} {d['bytes'] / 1024:6.0f} KB  {d['tris']:6d} tris  {d['meshes']:3d} meshes  accent mats {d['accent']}  size {d['size']}  "
          f"muzzle {d['marks']['Muzzle']}  sight {d['marks']['Sight']}  fore {d['marks']['Fore']}  colour {d.get('want')} -> {d.get('accs')}")
