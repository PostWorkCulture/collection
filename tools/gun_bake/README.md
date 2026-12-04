# Gun bake

Makes `collection/weapons/guns/<id>.glb` from a raw Tripo gun model: the AUG (`aug`), the Pistol (`pistol`) and the
Revolver (`revolver`), Pete's models (4 Dec). The 1v1 guns come from `tools/gun_export/` instead.

The raw exports live in `art_source/tripo/guns/` (gitignored, on the PC only): `Aug.glb` (2 million triangles in 7
parts, no colour or unwrap), `Colorful Pistol.glb` (1.2 million, a 4096 px colour texture) and `Yellow Black Pistol.glb`
(47 thousand, colour, roughness + metal and normal textures).

```
$blender = "$env:LOCALAPPDATA\BlenderPortable\blender-4.2.3-windows-x64\blender.exe"
& $blender -b --factory-startup --python tools\gun_bake\bake_gun.py -- aug "art_source\tripo\guns\Aug.glb" "collection\weapons\guns\aug.glb"
```

Add a fourth path to only paint the detailed model and render it from both sides (`<path>_right.png`, `_left.png`),
to settle a paint job before the bake; add a fifth (with `""` as the fourth) for a picture of the finished gun with
its markers as white balls. About 90 s a gun on the RTX 5060.

What `bake_gun.py` does, from `guns.json`:
- turns the gun to face the game's -Z (`turn`, degrees about up; a raw model lies along X), scales it to `length`
  metres and puts the right hand's grip (`grip`, a point on the raw model's middle plane: x along it, z up) at
  `fighter.gd`'s `GUN_GRIP`, or `PISTOL_GRIP` when `grip_kind` is `pistol`
- adds `Muzzle`, `Sight` (what sits on the centre of the screen when aimed in first person) and `Fore` (the left hand)
  from the same kind of points
- `paint`, for a model with no colour: one entry per Tripo part in name order, each a colour, roughness and metal,
  with an `edge` colour on raised edges and thin fins, creases darkened, and `proud` (the body) painting whatever
  stands further out from the middle than those two distances, in raw units, in the edge colour (the dragon's head)
- cuts a copy down to `tris` triangles, unwraps it afresh and bakes colour, normal and roughness + metal from the
  detailed model onto it at `tex` pixels
- `drop_parts`: Tripo parts left off the game's gun (the AUG's scope and its mount: it wears the SMGs' reflex
  sight, which `weapons/optic.gd` stands on the receiver at `sight`)
- names the faces from `accent_parts` `accent`, which a weapon skin replaces in `weapon_model.gd`; the rest is `gun`

Godot imports them like the other guns (copy a `guns/*.glb.import`: textures embedded, no LODs or shadow meshes).
