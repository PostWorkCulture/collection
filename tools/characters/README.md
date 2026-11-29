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

Checking: `anim_frames.py <anim.blend> <out dir> <clip>:<view>:<frames> ...` renders frames of clips (views front,
side, three_q, back); `pose_test.py` renders the rest pose. In the game, `autotest.json` with `"character": true`
plays every action on the lawn and saves side, front and gameplay shots to `shots/char_*.png`.
