# Valley export

Makes `collection/level/valley/valley.glb` (the Valley's look) and `valley_layout.json` (its colliders, zips, ladder,
spawns, shop and the ground's height grid) from 1v1's own Valley, the same way `tools/mansion_export/` makes the Mansion.
`collection/level/valley.gd` scales both by 1.3.

1. A checkout of `PostWorkCulture/1v1` (main) and `three@0.158.0` (`npm i three@0.158.0`).
2. Copy its `index.html` to `index_patched.html` here (gitignored) and make these edits:
   - the `})();` that closes the game script (line 13309 at 7343ead) becomes `window.__X={get M(){return M},buildMap,S,MAPS,THREE};})();`
   - Pete's hut change (1 Dec): `const HUTS=[...]` becomes three huts 10 × 8 m:
     `[[18,-40,'s',10,8,'#6b3a22','#c99660','#5a3a22'],[42,-38,'w',10,8,'#55703f','#7a5236','#3a2618'],[51.5,-25,'w',10,8,'#9a5434','#9aa684','#4f5a40']]`;
     in `hut()` the door goes in the opposite wall too: `holes=(k===front||k==={n:'s',s:'n',e:'w',w:'e'}[front])?...`;
     and their ground pads grow: `for(const [x,z] of HUTS)pad(x,z,6.6,1.6)`.
3. `pip install playwright`, Chrome installed.
4. `ROOT=<1v1 checkout> THREE=<three>/build/three.min.js CHROME=<chrome.exe> OUT=raw.json python probe.py export.js`
   (the script is passed as a file: Windows shells mangle quotes in arguments)
5. Split it: the `glb` field (base64) becomes `valley.glb`; the rest, without `glb`, `size`, `removed`, `inst` and `inv`,
   becomes `valley_layout.json`.

`export.js` builds the Valley, waits for the trees to load, drops sprites, lines, lights and instanced meshes (grass,
flowers, pebbles), names the ground mesh `valley_ground` and the flat-shaded rock meshes `rock_<n>` (the game gives them
colliders from their faces) and marks shader-material meshes `_shader` (1v1's water: the game draws its own).
`probe.py` is mansion_export's with the Chrome path from `CHROME` and the server started with this Python.
