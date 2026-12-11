# Gun export

Makes `collection/weapons/guns/<id>.glb` (the MP5, Uzi, Vector, P90, UMP, Sting, Crossbow, SPAS-12
`shotgun`, Rocket Launcher `rocket`, and since 10 Dec the AKM `akm` and M4 `m4`, 1v1's `ar` and `gar`; since 11 Dec the HDR `sniper`,
and 1v1's other five snipers by their own ids: the Kar98 `scout`, `reaper`, Titan .50 `titan`, `vanguard` and `phantom`) from the detailed gun models in imok 1v1 at `collection-v1` (76738cc): its
`heroModel`, the one 1v1 draws in first person and in the characters' hands. 1v1 has since dropped the Uzi, P90 and
Sting, so this commit is the source for all ten. To make only some, cut `IDS` in `export.js` down to them first.

1. Get `index.html` at 76738cc into an empty folder (`git -C <1v1> show 76738cc:index.html > ref/index.html`) and
   `three@0.158.0`'s `build/three.min.js` (`npm pack three@0.158.0`).
2. Patch it: replace the `})();` on line 14138 with
   `window.__X={get M(){return M},buildMap,S,MAPS,THREE,heroModel,B,GUNS};})();` and save as `index_patched.html`.
3. Run the page headless with `../mansion_export/probe.py` (needs `pip install playwright` and Chrome):
   ```
   $env:ROOT="<folder>\ref"; $env:PATCH="<folder>\index_patched.html"; $env:THREE="<three>\build\three.min.js"
   $env:CHROME="C:\Program Files\Google\Chrome\Application\chrome.exe"; $env:OUT="<folder>\raw.json"
   python ..\mansion_export\probe.py (Get-Content -Raw export.js)
   python unpack.py <folder>\raw.json
   ```
4. Godot imports them with textures embedded, no LODs or shadow meshes (see any `guns/*.glb.import`).

What `export.js` does to each gun:
- turns it to face -Z, scales it to real size (0.48 m per 1v1 unit: MP5 0.59 m, crossbow 0.97 m; the pistol 0.33,
  0.23 m) and puts the right hand's grip at `fighter.gd`'s `GUN_GRIP` (`PISTOL_GRIP` for the pistol)
- adds `Muzzle`, `Sight` (the rear sight on the sight line, for aiming in first person) and `Fore` (the left hand)
- names the gun's own colour `accent` (matched on hue; the black Vector, silver P90 and steel pistols take the material
  that covers most of the gun), which a skin replaces in `weapon_model.gd`
- leaves out the first-person-only muzzle heat glows, sprites and the crossbow's fired-state bolt, keeps one pistol of
  the pair, and shares identical textures and materials so the game can merge the parts into a few draw calls
