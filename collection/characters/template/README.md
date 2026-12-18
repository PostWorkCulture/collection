# The generic template character (1 Dec 2026)

A grey, fully rigged character to make new characters from. Dev-only: it isn't in the cast of ten, character select
or the bots (DESIGN.md §5). It is Glitch's finished game file (he passes the character review) with the colours
turned to greys, so it has everything the cast has: the 27-bone skeleton with arm twist bones, all 75 clips with
their ground speeds, blinking, hand and foot IK, ragdoll, x-ray marking and first-person shadow.

| File | What it is |
|---|---|
| `template.glb` | body, rig and clips (made by `tools/characters/make_template.py`; don't edit) |
| `template.json` | clip list, eyes, and the `_look` block |
| `template_regions.png` | which colour slot each texel of the texture is, and its shading (read by the game) |
| `template_guide.png` | painting guide for a texture swap: one colour per slot, the UV islands outlined |
| `template_colour.jpg` | the grey texture, extracted from the .glb by Godot |

## Play it straight away

```
godot --path collection -- --character=template
```

Straight into a match as the template, past the start screen. Nothing is saved; the seven bots are still the cast.
Any character folder works the same way (`--character=<id>`).

## Make a new character

```
python tools/characters/new_from_template.py <id>
```

That makes `collection/characters/<id>/` (its own copy of the body and clips, and `<id>.json`). Fill in `_look` in
the json and run it with `--character=<id>`. No re-rigging, no Blender:

```json
"_look": {
  "regions": "res://characters/template/template_regions.png",
  "colours": {"skin": "#c08a68", "hair": "#3a2a20", "top": "#8a1e24", "bottom": "#2a3448",
              "shoes": "#e8e4da", "accent": "#ffc83a", "trim": "#f0f0f0"},
  "texture": "",
  "attach": [
    {"bone": "Head", "scene": "res://props/<room>/<prop>.glb", "pos": [0, 0.32, 0], "rot": [0, 0, 0], "scale": 1.0},
    {"bone": "Spine2", "mesh": "box", "size": [0.36, 0.42, 0.16], "colour": "#4a4a3a", "pos": [0, -0.05, -0.27]}
  ]
}
```

- **colours**: any of the seven slots (`skin`, `hair`, `top`, `bottom`, `shoes`, `accent`, `trim`) as `"#rrggbb"`,
  a colour name, or `[r, g, b]` from 0 to 1. Each slot keeps its own folds and shading. Slots left out stay as the
  texture has them. Eyes and mouth are never recoloured. Bake them into the character's own texture with
  `python tools/characters/bake_look.py <id>` after any change (and after `draw_face.py`): the game wears that.
  Until then it recolours at load, about half a second, with a warning.
- **texture**: a colour texture painted on the template's layout (start from `template_colour.jpg`, use
  `template_guide.png` to see which island is which part). Used as it is; colours, if given, paint over their slots.
- **attach**: things on bones. `bone` is any bone in the skeleton (Head, Neck, Spine, Spine1, Spine2, Hips,
  LeftHand, RightHand, LeftForeArm, LeftUpLeg, LeftFoot...). `pos` is game metres from the bone, along the body as
  it stands (x to the character's left, y up, z forward); the Head bone is at the chin, so a hat sits about 0.3 m
  up. `rot` is degrees in the same frame, `scale` a multiplier. Use `scene` for a model (a Tripo prop from
  `collection/props/`, any .glb or .tscn) or `mesh` (box, sphere, cylinder, capsule; `size` in metres, `colour`,
  `roughness`, `metallic`) as a stand-in. Attachments follow the animation and ragdoll, show through walls when
  marked, and are shadow-only in first person.

A character from the template is the template's shape (Glitch's: the hair, the jacket, the trainers). A different
body shape needs a new model rigged the cast's way (`tools/characters/README.md`), or another template.

## The other two templates (18 Dec)

Two more bodies, made the same way from other cast members (`python tools/characters/make_template.py puffa
template_puffa`, then `northwest template_northwest`, then `draw_face.py` on each), so new characters needn't all be
Glitch's shape. Start one from them with `python tools/characters/new_from_template.py <id> template_puffa` (or
`template_northwest`). The seven slots mean something a little different on each:

| Slot | `template` (Glitch) | `template_puffa` (Puffa) | `template_northwest` (North West) |
|---|---|---|---|
| skin | face, neck, hands | face, neck, hands | face, neck, hands |
| hair | the spiky hair | the short bowl cut | the long twin tails |
| top | the jacket | the puffer jacket | the hoodie (and the hair ties) |
| bottom | the shorts | the joggers | the baggy jeans |
| shoes | the trainers | the trainers' coloured panels | the chunky boots |
| accent | the socks' stripes, the jacket's bits | the hoodie under the puffer, the headphones | the smiley on the hoodie |
| trim | small dark bits | white and cream: soles, laces, zip, drawstrings | white: laces, soles |

Frost and Blaze are made from `template_puffa`, Mint and Nova from `template_northwest`, Hex and Mocha from `template`
(18 Dec). Raven can't be a template: her hair and coat are the same black and the rig carries her long hair on the
spine, so nothing tells them apart.

## Checks

```
godot --path collection res://characters/template_check.tscn [-- --id=<id> --from=template]
```

Same skeleton, clips and clip list as the source, every clip the game asks for, blinking, colours landing on their
slots, texture swap, attachments placed, marked and shadowed. Writes `shots/template_check.txt`; exits 1 on a
failure. Run it windowed (headless has no texture pixels, so it skips the colour checks). For how it looks and moves:
`res://characters/character_review.tscn -- --ids=<id>` and `tools/characters/motion_audit.py`.

## Rebuilding it

`python tools/characters/make_template.py [source id] [out id]` (defaults `glitch template`). Re-run it after Glitch's
rig or clean-up changes, so the template keeps the fixes; characters made from it keep their own copy of the body until
re-made with `new_from_template.py` (their json's `_look` can be copied across).
