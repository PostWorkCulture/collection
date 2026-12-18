# Characters: rig a 1v1 model and move Mixamo clips onto it

Needs Python 3 with `bpy` (Blender as a module, 5.x) and `numpy`.

1. **Rig** — `rig_wednesday.py <1v1 model .glb> <out_rig.glb> <out_rig.blend>` builds a 24-bone Mixamo-named
   skeleton in the T-pose (the arms turned out about each 1v1 shoulder pivot) and the body. The 1v1 parts are one
   Tripo mesh cut along jagged lines, so the body is the parts as authored (arms hanging) welded back into one skin
   along the cuts that really join (trunk to arms, head and legs; long tails only to the head), with caps where a
   fused join is left apart. Weights are measured with the arms out; round the shoulders Blender's bone heat decides
   what is arm and blends it into the chest, and the weights are smoothed over the surface across each cut. It also
   writes `<out_rig>_bind.json`: the body is bound with its arms hanging, not in the T-pose, so no cut is ever
   opened. (Blender's own preview of the .blend is wrong at the arms for that reason; check the game file.) A model
   whose cuts don't close (Wednesday: separate shells overlapping at the shoulders, waist and neck) is bound the same
   way; its shells are tied together for the weights wherever they lie within 8 cm, and a closed core fills the open
   trunk.
2. **Clips** — download from Mixamo (FBX Binary, Without Skin, 30 fps, no keyframe reduction, In Place for
   locomotion) one at a time into `mixamo/`, and note each in `mixamo/mixamo.json`. The FBX files stay on Pete's PC
   (Mixamo's terms allow them in games, not re-sharing the library); they aren't committed.
3. **Retarget** — `retarget.py <rig.blend> <out.glb> <clip.fbx>=<name>[:flags] ...` copies each clip onto the rig
   (flags: `inplace`, `novert`, `loop`, `grip` for two-handed holds, `turn` for a clip that faces backwards). It also writes `<out>.json` with each clip's
   frames, loop flag and the speed it travels, which the game uses to keep the feet on the ground.
4. **Bind** — `reskin.py <mesh.glb> <bind.json> <anims.glb> <out.glb>` (plain Python, numpy) keeps the skeleton,
   clips and material of anims.glb, takes the body and weights from mesh.glb and binds the arm bones where the body
   has its arms (the inverse bind matrices); the skeleton's rest stays the T-pose the clips are made on. To re-skin a
   character without the Mixamo files, rig it again and run `reskin.py <id>_rig.glb <id>_rig_bind.json
   collection/characters/<id>/<id>.glb <out>.glb`: the clips already in the game file carry over (the rig must give
   the same skeleton, which reskin.py checks).
5. **All of it** — `sh build_character.sh wednesday <1v1 chars dir> <out dir>` rigs, retargets every clip and binds
   in one go; copy `<out>/wednesday.glb` and `wednesday.json` into `collection/characters/wednesday/`.

The 1v1 file names differ for four: North West `neonrave`, Johnny Rotten `spike`, Emo Bunny `bun`, Puffa `puffer`.
On Windows run the Blender steps as `blender.exe -b --factory-startup --python <script> -- <args>`.

6. **Eyes** — `find_eyes.py <rig.blend> <collection/characters/<id>/<id>.json> [x,z x,z]` finds the eyes on the
   face (for blinking) and writes them into the game json as `_eyes`; give the centres by hand when a fringe hides
   them (Raven: `-0.067,2.586 0.064,2.586`). The rig also gets a `Hair` bone and, where the trousers have chains,
   `LeftChain` / `RightChain` (bouncing hair and chains in the game).

7. **Clean-up** — `clean_character.py <1v1 model .glb> <collection/characters/<id>/<id>.glb>` (plain Python, numpy;
   Pillow to read the texture) cleans the game file itself, after the bind. Run on a file it has already cleaned, it
   changes nothing more.
   - The whole head is one rigid piece on the Head bone (the 1v1 head part from the chin up, plus any face skin the
     1v1 cut left in the torso part: Kitty's and Puffa's mouth and chin), so a face can't bend. Where the rig put
     the Head bone at eye height (the 1v1 torso part reaching high: Emo Bunny, Kitty, Puffa, Raven) the Neck and
     Head bones move down so the head turns at the chin; the clips only turn those bones, so they play as before.
   - A mouth that is sculpted into the 1v1 mesh as well as drawn (a raised lip, a fold across the smile) lights as
     torn: the face from under the eyes to the chin is pressed onto the smooth sheet fitted through its skin (the
     `MOUTH_FLAT` list: Emo Bunny, Glitch, Puffa, Toxic).
   - A fringe hanging over an eye the 1v1 portrait shows is shortened until the eye is clear (the `FRINGE` list:
     Wednesday's and Lil Pink's).
   - Trouser chains (and what the rig took for chain by its grey colour: Kitty's knee rips) take the weights of the
     trouser under them; the `LeftChain` / `RightChain` bones stay in the skeleton but nothing rides on them.
   - Long hair in the 1v1 torso part that lies over the arms is taken off the arm bones (the `HAIR_OFF_ARMS` list:
     Kitty).
   - A Hips bone well under the top of the legs (the rig puts it at the bottom of the 1v1 torso part: Raven's coat,
     North West's hoodie) moves up to it, with the clips' keys for where the hips are.
   - Hair that hangs on the hair bones rides the head and those bones only (the rig left North West's tails partly
     on the neck, and one lock wholly on it).
   - A collar or headphones round the neck ride the chest, not the head (the `COLLAR_ON_CHEST` list: Puffa). The
     rolled top of his stand-up collar, which the 1v1 cut put in the head part, rides the chest too, and the jacket
     next to it gives up its share of the shoulder and arm (it pulled into spikes when he aimed).
   - Copies of one vertex (split along a texture seam or where two 1v1 parts meet) get the same weights, so the
     surface can't crack or pull a spike there; hair wins, otherwise the average. The legs' inner faces are left.
   - Each upper arm and forearm gets a twist bone at its top (`LeftArmUntwist`, `LeftForeArmUntwist`, and the
     right ones), sharing the segment's skin along its length; the game's `characters/arm_twist.gd` turns it back by
     the segment's roll, so a roll of the arm is spread down the sleeve and doesn't all land at the shoulder or elbow.
   - Every vertex takes the 1v1 model's own normal (the rig's trip through Blender left wrong normals along the
     texture seams, which lit every seam as a crease: mottled shoes, faceted hair).
   - A shoe is one piece on the Foot: everything in front of the shin up to the top of the toe box, blending into
     the shin above; the sole doesn't bend at the toe (the rig had the uppers on the shin).
   - The Hand bone moves into the middle of the wrist (the rig put shoulder, elbow and wrist on one upright line,
     but the 1v1 arms hang about 30 degrees out, so it sat beside the cuff), and the hand's skin blends over the
     wrist by height. Weapons and the hand IK follow the bone.
   - Locks of hair that the 1v1 cut put in the arm parts hang with the body (the `HAIR_ON_ARMS` list: Raven).
   - Hip, knee and ankle move onto the leg's middle line where the rig put them at its front face (Kitty, Glitch,
     Toxic, Wednesday, Lil Pink: 0.14-0.20), and the knee's bend is shared over a longer stretch of the leg.
   - Nothing above the elbow follows the forearm (bone heat, solved with the arms hanging, gave sleeve hems and
     armpits up to eight tenths of it).
   - The head's turn against the chest is spread below the 1v1 cut where one row of triangles took all of it (Lil
     Pink's neck), and a collar the cut left in the head part blends into the chest (Johnny Rotten's vest).
   - Looping clips start at their first key (retarget.py keys from frame 1, which left a frame's hold at every
     loop), and loops whose last pose isn't their first are eased to join.

8. **The mouth and eyes** — `draw_face.py <collection/characters/<id>/<id>.glb> [<check picture .png> [dry]]` (plain
   Python, numpy, Pillow), after the clean-up. The mouths in the 1024 textures are about four texels thick, jagged
   close up, and the eyes are soft lumpy blobs, some cut by a seam, so the game draws them itself
   (`characters/blink.gdshader`): the mouth a curve with round ends, each eye a rounded oval, sharp at any distance,
   over patches of the face's own skin colour that cover the old ones. The script finds the drawn mouth (the biggest
   dark mark under the eyes with skin all round it) and fits the curve; finds each eye's mark where `find_eyes.py`
   put it and measures its middle, size and roundness (both eyes share the size; one a fringe or a seam hides is the
   other mirrored); and writes what the shader needs. Into the .glb: a second UV set that says where each vertex of
   the face's front is on the face (x across, y up from the mouth's middle, in the model's units; every other vertex
   is sent 8 units up, and by the eyes anything standing further out than they do, a fringe, is not the face), with
   the face round the mouth pressed onto its smooth sheet as `MOUTH_FLAT` does. Into the json: `_mouth` (the curve,
   its ends and thickness, its colour, how far the patch reaches, a skin texel and how the skin's shade runs across
   the patch relative to it) and `drawn` in `_eyes` (the same for the eyes). The check picture shows the face from in
   front as the texture has it and as it will be drawn; `dry` writes only that. Read the lines it prints: an eye
   "measured" with a low number, or a skin fit far off, wants its check picture looked at. Run it once on a clean
   file (a second run measures again but leaves the face's shape alone). The template's characters are measured as
   the game recolours them, so run it on each (`new_from_template.py` copies the template's, which is right until
   the skin colour changes much; run it again then).
   `make_template.py <source> <out> --only=regions` rewrites just a template's colour map (the soft edges of the
   face's dark marks are skin there, not the jacket's slot).
   `bake_look.py [id ...]` paints a template character's `_look` colours onto its texture ahead, the sum the game
   would do at load, into `<id>_look.jpg`, and stamps the json's `_look.baked` with what it used; the game wears it
   while the colours still match (no ids: every character with colours). Run it last, after any colour change.

Checking in the game: `godot --path collection --fixed-fps 60 --resolution 900x900 res://characters/character_review.tscn
-- --out=<folder>` puts each character alone in the menu's studio and writes stills (body, face close-ups, every
menu pose, the head turned and tipped, walk, run, guard, crouch, crawl; `--near=0.55` moves the body cameras in
until the body fills the picture, `--ids=a,b` and `--set=stills` or `motion` narrow the run; don't pipe its output
through `Select-Object -First`, which stalls it) and `<id>_motion.csv`, where the head,
hands, feet, hips and chest are every frame through every kind of movement. `motion_audit.py <folder>` lists every
frame where a part's speed jumps (a pop, a loop that doesn't join, a blend that snaps). A review round gives each
character's stills and its section of the audit to one reviewer with `review_checklist.md`: the same nine points every
round, so the bar doesn't move.

Checking: `anim_frames.py <anim.blend> <out dir> <clip>:<view>:<frames> ...` renders frames of clips (views front,
side, three_q, back); `pose_test.py` renders the rest pose. In the game, `autotest.json` with `"character": true`
plays every action on the lawn and saves side, front and gameplay shots to `shots/char_*.png`.

8. **Emo Bunny's hood** — `hood_detail.py <collection/characters/emobunny/emobunny.glb>` (plain Python, numpy and
   Pillow; run from this folder, after the clean-up) paints the bunny emblem on the back of her hood and the bands
   near her ear tips into the file's own texture (Pete, 2 Dec). It marks the file, so a second run changes nothing.
   Then re-import (`godot --headless --path collection --import`), which writes `emobunny_colour.jpg` again.
   `--stats` prints what it measures; `--colour=r,g,b` (0-255) replaces the accent taken from her ears' insides.
