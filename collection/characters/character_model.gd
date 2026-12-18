extends Node3D
## A rigged character with motion-captured movement (AAA phase 1). The model is the 1v1 character joined into one
## body and rigged (tools/characters/rig_wednesday.py); its clips are Mixamo motion capture moved onto that rig
## (tools/characters/retarget.py, list in tools/characters/build_character.sh). The fighter calls tick() every frame.
##
## How it moves:
## - free running (fists or bat, not fighting): she turns and runs the way she's going, like a person would, and only
##   her head and chest turn back towards the aim (up to 25 degrees); three gaits by speed, stand, walk and run, with
##   one eased cross-fade between them (30 Nov)
## - fighting with fists or the bat (just attacked, or aiming): she faces the aim; the legs use the rifle set's runs
##   in every direction (30 Nov; forward the legs turn up to 40 degrees towards where she's going); and backing away
##   with the bat, within 60 degrees of straight back, she does the same, backpedalling (Pete, 18 Dec, the review's C11)
## - every change of clip eases in and out, and the legs' speed follows the body's with a little lag, so starts,
##   stops and turns don't snap (30 Nov; Pete: "simple, smooth movements with no glitches")
## - with a gun: she faces the aim and runs with the rifle 8-way set (forward, back, sideways, diagonals); the gun is
##   raised to the shoulder when aiming or firing; a pistol is held out in the right hand, the left steadying it
## - every clip plays at the speed that keeps the feet with the ground
## - crouched, in the air (take-off, falling, a soft landing; a heavy landing after a long drop), on ladders, downed
##   (crawling) and dead (a fall to the ground that stays until the respawn)
## - over the top: a boxing guard while fists are up, jab / cross / hook, a two-handed bat swing, a flinch when hit;
##   the head steadies towards the aim

const SpineTwist := preload("res://characters/spine_twist.gd")
const Glance := preload("res://characters/glance.gd")
const HandIK := preload("res://characters/hand_ik.gd")
const FootIK := preload("res://characters/foot_ik.gd")
const Ragdoll := preload("res://characters/ragdoll.gd")
const Sway := preload("res://characters/sway.gd")
const ArmTwist := preload("res://characters/arm_twist.gd")
const Look := preload("res://characters/character_look.gd")
const Weapons := preload("res://weapons/weapons.gd")

const GAME_HEIGHT := 2.2          # the model is scaled so the top of the head is here (the fighter's capsule is 2.25)
const FREE_TWIST := deg_to_rad(25.0)
const FIGHT_TURN := deg_to_rad(40.0)
const COMBAT_HOLD := 1.4          # seconds after an attack that she keeps facing the aim
const STANCE_FISTS := 0.5         # radians the body turns back to the left in the boxing stance
const AIR_TURN := deg_to_rad(-20.0)
const ARMS := ["LeftShoulder", "LeftArm", "LeftForeArm", "LeftHand", "RightShoulder", "RightArm", "RightForeArm", "RightHand"]
const UPPER := ["Spine1", "Spine2", "Neck", "Head", "LeftShoulder", "LeftArm", "LeftForeArm", "LeftHand",
		"RightShoulder", "RightArm", "RightForeArm", "RightHand"]
const LOOPS := ["idle", "walk", "run", "sprint", "run_back", "strafe_left", "strafe_right", "strafe_walk_left",
		"strafe_walk_right", "crouch_idle", "crouch_fwd", "crouch_back", "crouch_left", "crouch_right", "fall",
		"ladder_climb", "downed_crawl", "smg_idle", "pistol_idle", "box_guard", "smg_aim", "u_run_fwd", "r_idle",
		"r_sprint_fwd", "r_sprint_back", "r_sprint_left", "r_sprint_right", "r_sprint_fwd_left", "r_sprint_fwd_right",
		"crouch_idle2", "crouch_walk2", "walk2", "crouch_sneak", "crawl2", "fight_idle", "dance_kick_step", "dance_raise_roof",
		"dance_running_man", "dance_arm_wave", "dance_shimmy", "dance_tut", "dance_step", "dance_twist", "dance_salsa",
		"dance_side_to_side", "cel_victory_idle_vegas", "cel_victory_idle_aj", "pose_hand_hip", "pose_happy_idle", "pose_bored"]
const PALM := 0.07
const LADDER_RISE := 0.66         # metres a second the ladder climb clip goes up at its own speed
const LADDER_GAP := 0.34          # how far her body hangs out from the rungs on a ladder (hands and feet on them)
## celebrations (once), dances and poses (looping); Mixamo clips, see tools/characters/build_character.sh
const CELEBRATIONS := ["cel_victory", "cel_cheer", "cel_flex", "cel_arms_back"]
const DANCES := ["dance_kick_step", "dance_raise_roof", "dance_running_man", "dance_arm_wave", "dance_shimmy", "dance_tut",
		"dance_step", "dance_twist", "dance_salsa", "dance_side_to_side", "cel_victory_idle_vegas", "cel_victory_idle_aj"]
const POSES := ["pose_hand_hip", "pose_happy_idle", "pose_bored", "pose_bboy"]
## (Pete, 18 Dec, the review's C13: everyone stepped out at character select the same way, and the podium's second and
## third always posed the same) each character's own: [the pose they step out in at character select and stand in on
## the podium's lower steps (a loop), the celebration when they win, the dance after it]. No hand-on-hip pose (it tears
## the sleeves: 30 Nov review), no overhead cheer for a win (raised right up, the sleeves pinch: 30 Nov) and no b-boy
## freeze (it doesn't loop)
const SIGNATURE := {
	"wednesday": ["pose_bored", "cel_arms_back", "dance_tut"],
	"emobunny": ["pose_bored", "cel_arms_back", "dance_side_to_side"],
	"puffa": ["pose_bored", "cel_flex", "dance_side_to_side"],
	"kitty": ["pose_happy_idle", "cel_victory", "dance_shimmy"],
	"lilpink": ["pose_happy_idle", "cel_arms_back", "dance_salsa"],
	"jinx": ["pose_happy_idle", "cel_victory", "dance_raise_roof"],
	"riptide": ["pose_happy_idle", "cel_flex", "dance_twist"],
	"cosmo": ["cel_victory_idle_vegas", "cel_victory", "dance_running_man"],
	"raven": ["cel_victory_idle_vegas", "cel_arms_back", "dance_twist"],
	"toxic": ["cel_victory_idle_vegas", "cel_arms_back", "dance_kick_step"],
	"johnnyrotten": ["cel_victory_idle_aj", "cel_flex", "dance_kick_step"],
	"northwest": ["cel_victory_idle_aj", "cel_victory", "dance_step"],
	"rust": ["cel_victory_idle_aj", "cel_flex", "dance_running_man"],
	"glitch": ["dance_tut", "cel_flex", "dance_arm_wave"],
	"frost": ["pose_bored", "cel_arms_back", "dance_step"],
	"blaze": ["cel_victory_idle_aj", "cel_flex", "dance_kick_step"],
	"mint": ["pose_happy_idle", "cel_victory", "dance_side_to_side"],
	"nova": ["cel_victory_idle_vegas", "cel_victory", "dance_arm_wave"],
	"hex": ["cel_victory_idle_vegas", "cel_arms_back", "dance_shimmy"],
	"mocha": ["pose_happy_idle", "cel_flex", "dance_running_man"],
}
## a character's own pose, celebration and dance (SIGNATURE), or the old ones for one not listed
static func signature(cid: String) -> Dictionary:
	var s: Array = SIGNATURE.get(cid, ["pose_happy_idle", "cel_victory", "dance_raise_roof"])
	return {"pose": s[0], "cel": s[1], "dance": s[2]}
## (Pete, 18 Dec, the review's G1) how pale each character's clothes are: the share of their texture (with its look's
## colours) brighter than 0.6, measured in the game on 18 Dec. The body's soft rim (0.5) keeps dark clothes' shape
## against dark backgrounds, but on pale ones it lit a white halo round the edges (Puffa's yellow jacket): a share of
## 0.15 or less keeps 0.5, 0.5 or more gets 0.2, eased between. A character not listed keeps 0.5: measure a new one
## (the share of its albedo texture's texels over 0.6 luminance) and add it.
const PALE := {
	"wednesday": 0.02, "emobunny": 0.52, "puffa": 0.60, "kitty": 0.09, "lilpink": 0.15, "jinx": 0.05, "riptide": 0.28,
	"cosmo": 0.62, "raven": 0.03, "toxic": 0.02, "johnnyrotten": 0.05, "northwest": 0.05, "rust": 0.19, "glitch": 0.06,
	"frost": 0.71, "blaze": 0.23, "mint": 0.65, "nova": 0.51, "hex": 0.13, "mocha": 0.34,
}
static func rim_for(cid: String) -> float:
	return lerpf(0.5, 0.2, smoothstep(0.15, 0.5, float(PALE.get(cid, 0.0))))
const EMOTES := CELEBRATIONS + DANCES + POSES                # game metres from the wrist to the middle of the palm, along the hand

var id := ""
var scene: Node3D
var skel: Skeleton3D
var player: AnimationPlayer
var tree: AnimationTree
var twist: Node                    # SpineTwist modifier
var glance = Glance.new()          # where the head glances when she isn't aiming (characters/glance.gd)
var hik: Node                      # HandIK modifier (after the twist): the fighter sets its targets each frame
var feet: Node                     # FootIK modifier (before the twist): feet on stairs and slopes
var sway: Node                     # Sway modifier: springy hair and chains
var arm_twist: Node                # ArmTwist modifier: the arms' roll spread down the sleeves
var rag: Node = null               # Ragdoll modifier (characters/ragdoll.gd), made the first time she dies
var _push := Vector3.ZERO          # the shove of the killing hit, for the ragdoll
var _carry := Vector3.ZERO         # how fast she was moving when she died (the ragdoll keeps it)
var meta := {}
var look_override := {}            # set before setup(): used in place of the json's "_look" (template_check.gd)
var k := 1.0                       # model units -> game metres
var meshes: Array[MeshInstance3D] = []
var hand_r := -1
var hand_l := -1
var head := -1
var hand_fwd := Vector3.FORWARD    # in the right hand's bone space: the way a held thing points (forward in the T-pose)
var hand_up := Vector3.UP
var _fist := [Vector3.FORWARD, Vector3.FORWARD]   # per hand: the way a gripped bat leaves the fist (forward in the T-pose)
var _along := [Vector3.UP, Vector3.UP]   # per hand (right, left), in its bone space: wrist to fingers in the T-pose
var body_yaw := 0.0
const BACK_IN := 60.0    # degrees either side of straight back where backing with the bat faces the aim (C11) ...
const BACK_OUT := 70.0   # ... and where it lets go
var _backing := false
var _hang := Vector3.ZERO   # the look's own offset from the body (on a ladder, lying down), before the step ease
var _lift := 0.0       # lifted this much so that lying down, no part of her is under the floor
var sunk := 0.0        # (18 Dec, C10) the dead body drawn this far down, sinking away before the respawn (fighter.gd)
# each part as a ball round a bone, in the model's own units (measured from her mesh): [bone, towards bone, along, radius]
const LIE_BALLS := [["Head", "Neck", -0.42, 0.45], ["Spine2", "", 0.0, 0.28], ["Spine1", "", 0.0, 0.3], ["Hips", "", 0.0, 0.26],
	["LeftHand", "", 0.0, 0.17], ["RightHand", "", 0.0, 0.17], ["LeftForeArm", "", 0.0, 0.2], ["RightForeArm", "", 0.0, 0.2],
	["LeftLeg", "", 0.0, 0.22], ["RightLeg", "", 0.0, 0.22], ["LeftFoot", "", 0.0, 0.12], ["RightFoot", "", 0.0, 0.12]]
const PRONE_LIFT := 0.08         # the most she's lifted lying flat (Hide & Seek)
var _climbing := false   # on a ladder's rungs: square to it, chest and head straight

var _state := ""
var _kind := ""
var _air_t := 0.0
var _fall_t := 0.0
var _jumping := 0.0
var _was_ground := true
var _combat := 0.0                 # > 0: facing the aim after an attack
var _fire_t := 0.0                 # > 0: gun raised after a shot
var _atk_n := 0
var _mats: Array[StandardMaterial3D] = []
var _rings := {}
var _jump_t := 0.0
var _dead_t := 0.0
var _hit_t := -1.0                 # time since the last flinch (< 0: none)
## (Pete, 18 Dec, the review's G3) a hit's quick flash on the body: a warm white over it, gone in FLASH_LEN; half as
## strong with Settings → Reduce flashing. The body's materials carry a black emission from the start for it (no
## new shader to build at the first hit)
const FLASH_COL := Color(1.0, 0.86, 0.8)
const FLASH_LEN := 0.13
var _flash := 0.0
var _flash_k := 0.0
var flashes := 0   # (the checks)
var _hit_big := false
var _hit_dir := Vector2.ZERO      # where the hit came from in her own frame (x her left, y her front); zero: not known
var _hit_n := 0                   # light flinches take turns between three clips
var _hit_air := false             # the flinch came in the air, or knocked her up into it (rocked back further)
var _hit_fly := 0.0               # how long a heavy hit's flinch has been held while she flies
var _emote := ""                   # playing a celebration, dance or pose ("" = none)
var emote_k := 0.0                 # 0 to 1 over EMOTE_LET_GO as an emote starts, back as it ends: the hands let go of the weapon
const EMOTE_LET_GO := 0.2
var _emote_t := 0.0
var _emote_next := ""              # after a one-off celebration ends, this plays (a dance)
var _stance := 0.0
var _lid_mat: ShaderMaterial = null # the blink and the mouth, drawn over the face (characters/blink.gdshader)
var _mouth_on := false              # the mouth is drawn by it, so it stays on (the json's "_mouth")
var _eyes_rest: Array[Vector3] = [] # the eyes in the rest pose (skeleton space)
var _blink_t := 3.0
var _prev_hv := Vector2.ZERO
var _lean := 0.0                   # radians forward (into a start), back into a stop
var _bank := 0.0                   # radians towards her left (into a turn)

static func path_for(cid: String) -> String:
	return "res://characters/%s/%s.glb" % [cid, cid]

static func exists(cid: String) -> bool:
	return cid != "" and ResourceLoader.exists(path_for(cid))

func setup(cid: String) -> void:
	id = cid
	scene = (load(path_for(cid)) as PackedScene).instantiate()
	add_child(scene)
	skel = scene.find_children("*", "Skeleton3D")[0]
	player = scene.find_children("*", "AnimationPlayer")[0]
	var mf := FileAccess.open("res://characters/%s/%s.json" % [cid, cid], FileAccess.READ)
	if mf:
		meta = JSON.parse_string(mf.get_as_text())
	var top := 0.0
	for m in scene.find_children("*", "MeshInstance3D"):
		var mi := m as MeshInstance3D
		meshes.append(mi)
		mi.gi_mode = GeometryInstance3D.GI_MODE_DYNAMIC   # lit by the bounce light, never baked into it (a moving body
		                                                  # left as "static" makes SDFGI re-voxelise around it every frame)
		top = maxf(top, mi.get_aabb().end.y)
	k = GAME_HEIGHT / maxf(top, 0.1)
	scene.scale = Vector3.ONE * k
	hand_r = skel.find_bone("RightHand")
	hand_l = skel.find_bone("LeftHand")
	head = skel.find_bone("Head")
	if hand_r >= 0:
		var rb := skel.get_bone_global_rest(hand_r).basis.orthonormalized()
		hand_fwd = rb.inverse() * Vector3(0, 0, 1)
		hand_up = rb.inverse() * Vector3(0, 1, 0)
	for i in 2:
		var hb := hand_r if i == 0 else hand_l
		if hb >= 0 and skel.get_bone_parent(hb) >= 0:
			var hr := skel.get_bone_global_rest(hb)
			var er := skel.get_bone_global_rest(skel.get_bone_parent(hb))
			_along[i] = (hr.basis.orthonormalized().inverse() * (hr.origin - er.origin)).normalized()
			_fist[i] = hr.basis.orthonormalized().inverse() * Vector3(0, 0, 1)
	for a in player.get_animation_list():
		var an := player.get_animation(a)
		an.loop_mode = Animation.LOOP_LINEAR if a in LOOPS else Animation.LOOP_NONE
	# own copies of the materials (so marking one character doesn't mark them all), with a soft rim so the dark
	# clothes keep their shape against dark backgrounds (softer on pale clothes: PALE)
	var rim := rim_for(cid)
	for mi in meshes:
		for s in mi.mesh.get_surface_count():
			var mat := mi.get_active_material(s)
			if mat is StandardMaterial3D:
				var c := (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
				c.rim_enabled = true
				c.rim = rim
				c.rim_tint = 0.6
				c.roughness = 0.62
				c.cull_mode = BaseMaterial3D.CULL_DISABLED   # the 1v1 models are drawn two-sided: thin cloth (Puffa's jacket) shows no holes
				c.emission_enabled = true   # (18 Dec, G3) black till a hit flashes it
				c.emission = Color.BLACK
				mi.set_surface_override_material(s, c)
				_mats.append(c)
	if not look_override.is_empty():
		meta["_look"] = look_override
	Look.apply(self)   # the json's "_look": colours, a swapped texture, things on the bones (the template, 1 Dec)
	set_ink(true)
	_build_tree()
	_setup_lids()
	feet = FootIK.new()   # first after the animation: the legs onto the ground, then the chest and the hands
	skel.add_child(feet)
	twist = SpineTwist.new()
	skel.add_child(twist)
	hik = HandIK.new()
	hik.fist_axes = _fist.duplicate()
	hik.along_axes = _along.duplicate()
	skel.add_child(hik)
	_setup_swing()
	arm_twist = ArmTwist.new()   # after the hands have placed the arms: their roll spread down the sleeves
	skel.add_child(arm_twist)
	sway = Sway.new()   # after the hands: hair and chains swing with how the body is thrown about
	skel.add_child(sway)

func _speed(clip: String) -> float:
	return float(meta.get(clip, {}).get("speed", 0.0)) * k

func _len(clip: String) -> float:
	return float(meta.get(clip, {}).get("frames", 30)) / 30.0

## Smooth joins (Pete, 30 Nov: "simple, smooth movements with no glitches"). Every cross-fade between clips eases in
## and out along this curve instead of starting and stopping dead, and the big changes of pose (into and out of a
## menu pose, going down, getting up) take STATE_FADE seconds instead of a snap of 0.16 s.
static var _ease: Curve
static func ease_curve() -> Curve:
	if _ease == null:
		_ease = Curve.new()
		_ease.add_point(Vector2(0, 0), 0.0, 0.0)
		_ease.add_point(Vector2(1, 1), 0.0, 0.0)
	return _ease

const STATE_FADE := {"ground": 0.22, "jump": 0.12, "fall": 0.25, "ladder": 0.25, "downed": 0.4, "dead": 0.16, "emote": 0.4, "prone": 0.45}
const POSE_FADE := 0.4            # leaving a menu pose, or getting up from the ground
const ANIM_FOLLOW := 12.0         # how fast the legs' speed follows the body's (1/s): starts, stops and turns ease
const GAIT_FADE := 0.28           # stand, walk and run cross-fade over this (and a new change waits for the last to end)
const WALK_UNDER := 0.25          # m/s: slower than this is standing
const RUN_OVER := 3.4             # m/s: faster than this is running (back to a walk under RUN_BACK)
const RUN_BACK := 2.6
const YAW_ACC := 260.0            # rad/s^2: how fast a free turn of the body picks up and loses speed
var _yaw_w := 0.0                 # how fast the body is turning (rad/s)
const RING_KNEE := 0.4            # how far either side of the clips' own speed the legs ease onto it (a share of that speed)
const CROUCH_BACK := 0.55         # rad: sneaking, the back is straightened by this much (the clip folds her nearly double)
const HEAD_TURN_CROUCH := 0.3     # rad: the most the head and neck are lifted against the chest, crouched
const HEAD_TURN_CRAWL := 0.5      # ... and crawling
var _crouch_k := 0.0              # 0..1: sneaking (eased)
var _gait := "stand"
var _gait_t := 9.0                # seconds since the gait last changed
var _gait_wait := 0.0             # how long a walk has been wanted (a start or a stop passes through walking speed)

var _state_node: AnimationNodeTransition
var _av := Vector2.ZERO           # the speed the legs are animated at: the body's own, eased

func _anim(clip: String, from := -1.0, to := -1.0) -> AnimationNodeAnimation:
	var a := AnimationNodeAnimation.new()
	a.animation = clip
	if from >= 0.0:
		a.use_custom_timeline = true
		a.start_offset = from
		a.timeline_length = maxf(0.05, (to if to > 0.0 else _len(clip)) - from)
		a.stretch_time_scale = false
	return a

func _filter(node: AnimationNode, bones: Array) -> void:
	node.filter_enabled = true
	for b in bones:
		node.set_filter_path(NodePath("Armature/Skeleton3D:" + b), true)

func _space2(points: Dictionary, centre: String) -> AnimationNodeBlendSpace2D:
	var bs := AnimationNodeBlendSpace2D.new()
	bs.min_space = Vector2(-12, -12)
	bs.max_space = Vector2(12, 12)
	bs.sync = true
	bs.add_blend_point(_anim(centre), Vector2.ZERO, -1, centre)
	for c in points:
		bs.add_blend_point(_anim(c), (points[c] as Vector2).normalized() * _speed(c), -1, c)
	return bs

func _space1(points: Array) -> AnimationNodeBlendSpace1D:
	var bs := AnimationNodeBlendSpace1D.new()
	bs.min_space = 0.0
	bs.max_space = 12.0
	bs.sync = true
	for c in points:
		bs.add_blend_point(_anim(c), 0.0 if c.contains("idle") else _speed(c), -1, c)
	return bs

func _build_tree() -> void:
	var bt := AnimationNodeBlendTree.new()
	# the five ways of getting about on the ground
	# free (30 Nov, simplified): three gaits, stand, walk and run, one clip each, with one eased cross-fade between
	# them (GAIT_FADE). It was a blend by speed across idle, walk, quick walk, run and sprint: those clips have
	# different stride lengths and don't keep step, so a start or a stop (0.15 s) swept through all of them and threw
	# the arms and legs about. Each gait's clip is played at the speed that keeps the feet with the ground.
	var gait := AnimationNodeTransition.new()
	gait.xfade_time = GAIT_FADE
	gait.xfade_curve = ease_curve()
	for n in ["stand", "walk", "run"]:
		gait.add_input(n)
	bt.add_node("free", gait)
	bt.add_node("free_stand", _anim("idle"))
	bt.add_node("free_walk", _anim("walk2"))
	bt.add_node("walk_ts", AnimationNodeTimeScale.new())
	bt.connect_node("walk_ts", 0, "free_walk")
	bt.add_node("free_run", _anim("sprint"))
	bt.add_node("run_ts", AnimationNodeTimeScale.new())
	bt.connect_node("run_ts", 0, "free_run")
	bt.connect_node("free", 0, "free_stand")
	bt.connect_node("free", 1, "walk_ts")
	bt.connect_node("free", 2, "run_ts")
	# fighting with fists or the bat (30 Nov, simplified): the rifle set's legs in every direction (one matched set of
	# runs that keep step with each other; Pete, 27 Nov: the fight clips were made at 3.4-3.6 m/s, so at 8.5 m/s the
	# feet slid) round the boxing stance. Forward was walk, run and sprint by speed, which didn't keep step either.
	bt.add_node("fight", _space2({"r_sprint_fwd": Vector2(0, 1), "r_sprint_back": Vector2(0, -1), "r_sprint_left": Vector2(-1, 0),
			"r_sprint_right": Vector2(1, 0), "r_sprint_fwd_left": Vector2(-1, 1), "r_sprint_fwd_right": Vector2(1, 1)}, "box_guard"))
	_rings["fight"] = _speed("r_sprint_fwd")
	bt.add_node("gun", _space2({"r_sprint_fwd": Vector2(0, 1), "r_sprint_back": Vector2(0, -1), "r_sprint_left": Vector2(-1, 0),
			"r_sprint_right": Vector2(1, 0), "r_sprint_fwd_left": Vector2(-1, 1), "r_sprint_fwd_right": Vector2(1, 1)}, "r_idle"))
	_rings["gun"] = _speed("r_sprint_fwd")
	bt.add_node("crouch", _space1(["crouch_idle", "crouch_sneak"]))
	_rings["crouch"] = _speed("crouch_sneak")
	bt.add_node("crouch_fight", _space2({"crouch_fwd": Vector2(0, 1), "crouch_back": Vector2(0, -1), "crouch_right": Vector2(1, 0),
			"crouch_left": Vector2(-1, 0)}, "crouch_idle"))
	_rings["crouch_fight"] = {"f": _speed("crouch_fwd"), "b": _speed("crouch_back"), "r": _speed("crouch_right"), "l": _speed("crouch_left")}
	var kind := AnimationNodeTransition.new()
	kind.xfade_time = 0.25
	kind.xfade_curve = ease_curve()
	var kinds := ["free", "fight", "gun", "crouch", "crouch_fight"]
	for n in kinds:
		kind.add_input(n)
	bt.add_node("kind", kind)
	for i in kinds.size():
		bt.connect_node("kind", i, kinds[i])
	bt.add_node("ground_ts", AnimationNodeTimeScale.new())
	bt.connect_node("ground_ts", 0, "kind")
	# jump (from the push-off), falling, ladders, downed, dead
	# a running jump from the push-off; at the top it eases into a balanced airborne pose (arms out, legs split)
	# that it holds until the landing; falling off a ledge uses the same pose
	bt.add_node("jump_anim", _anim("jump_run", 0.33, 0.62))
	bt.add_node("jump", AnimationNodeTimeScale.new())
	bt.connect_node("jump", 0, "jump_anim")
	var air := _anim("jump_run", 0.42, 0.5)   # in the air: one knee up, the other leg reaching down; drifts slowly
	air.loop_mode = Animation.LOOP_PINGPONG
	bt.add_node("fall_legs", air)
	bt.add_node("fall_top", _anim("run", 0.47, 0.5))   # the top half from a running stride: chest square, arms bent low
	var ft := AnimationNodeBlend2.new()
	_filter(ft, UPPER + ["Spine"])
	bt.add_node("fall_anim", ft)
	bt.connect_node("fall_anim", 0, "fall_legs")
	bt.connect_node("fall_anim", 1, "fall_top")
	bt.add_node("fall", AnimationNodeTimeScale.new())
	bt.connect_node("fall", 0, "fall_anim")
	bt.add_node("ladder", _anim("ladder_climb"))
	bt.add_node("ladder_ts", AnimationNodeTimeScale.new())
	bt.connect_node("ladder_ts", 0, "ladder")
	bt.add_node("crawl", _anim("downed_crawl"))   # hands and knees: 0.54 m/s of travel, so 1.2 m/s plays it at 2.2x (crawl2 needed 3.9x)
	bt.add_node("crawl_ts", AnimationNodeTimeScale.new())
	bt.connect_node("crawl_ts", 0, "crawl")
	# lying flat on her front (Hide & Seek, 10 Dec): the army crawl, 0.33 m/s of travel, so 0.8 m/s plays it at 2.4x;
	# held still, she stays flat where the crawl stopped
	bt.add_node("prone", _anim("crawl2"))
	bt.add_node("prone_ts", AnimationNodeTimeScale.new())
	bt.connect_node("prone_ts", 0, "prone")
	# death: the jolt of the hit, then the collapse (the clip's long stagger between the two is cut out)
	var dk := AnimationNodeTransition.new()
	dk.xfade_time = 0.3
	dk.xfade_curve = ease_curve()
	dk.add_input("knees")
	dk.add_input("down")
	bt.add_node("death_kind", dk)
	bt.add_node("death_a", _anim("death", 0.15, 0.5))   # the hit: head and chest jolt
	bt.add_node("death_b", _anim("death", 1.5))         # the knees go, she folds forward and lies face down
	bt.connect_node("death_kind", 0, "death_a")
	bt.connect_node("death_kind", 1, "death_b")
	bt.add_node("death", AnimationNodeTimeScale.new())
	bt.connect_node("death", 0, "death_kind")
	var st := AnimationNodeTransition.new()
	st.xfade_time = 0.22
	st.xfade_curve = ease_curve()
	_state_node = st
	var states := ["ground", "jump", "fall", "ladder", "downed", "dead", "emote", "prone"]
	for n in states:
		st.add_input(n)
	bt.add_node("state", st)
	bt.connect_node("state", 0, "ground_ts")
	bt.connect_node("state", 1, "jump")
	bt.connect_node("state", 2, "fall")
	bt.connect_node("state", 3, "ladder_ts")
	bt.connect_node("state", 4, "crawl_ts")
	bt.connect_node("state", 5, "death")
	# celebrations, dances and poses: the whole body, one at a time
	var ek := AnimationNodeTransition.new()
	ek.xfade_time = 0.4
	ek.xfade_curve = ease_curve()
	for e in EMOTES:
		ek.add_input(e)
	bt.add_node("emote_kind", ek)
	for i in EMOTES.size():
		bt.add_node("em_" + EMOTES[i], _anim(EMOTES[i]))
		bt.connect_node("emote_kind", i, "em_" + EMOTES[i])
	bt.connect_node("state", 6, "emote_kind")
	bt.connect_node("state", 7, "prone_ts")
	# landings: a soft knee bend after a hop, the heavy landing after a long drop
	var land := AnimationNodeOneShot.new()
	land.fadein_time = 0.25   # (0.05 s threw the head half a metre forward in three frames; 0.14 s still a metre in nine)
	land.fadeout_time = 0.35
	land.fadein_curve = ease_curve()
	land.fadeout_curve = ease_curve()
	bt.add_node("land", land)
	var lk := AnimationNodeTransition.new()
	lk.xfade_time = 0.0
	lk.add_input("soft")
	lk.add_input("hard")
	bt.add_node("land_kind", lk)
	bt.add_node("land_soft", _anim("jump2", 1.17, 1.8))
	bt.add_node("land_hard", _anim("land", 0.18, 0.95))
	bt.connect_node("land_kind", 0, "land_soft")
	bt.connect_node("land_kind", 1, "land_hard")
	bt.connect_node("land", 0, "state")
	bt.connect_node("land", 1, "land_kind")
	# arms: boxing guard with fists up, the gun at the shoulder when aiming, a pistol held out
	var arms_k := AnimationNodeTransition.new()
	arms_k.xfade_time = 0.2
	arms_k.xfade_curve = ease_curve()
	for n in ["guard", "aim", "pistol", "relax"]:
		arms_k.add_input(n)
	bt.add_node("arms_kind", arms_k)
	bt.add_node("guard", _anim("box_guard"))
	bt.add_node("aim", _anim("smg_aim"))
	bt.add_node("pistol", _anim("pistol_idle"))
	bt.connect_node("arms_kind", 0, "guard")
	bt.connect_node("arms_kind", 1, "aim")
	bt.connect_node("arms_kind", 2, "pistol")
	bt.add_node("relax", _anim("idle"))   # mixed into the walk and the sneak: arms nearer the body, less bent
	bt.connect_node("arms_kind", 3, "relax")
	var arms := AnimationNodeBlend2.new()
	_filter(arms, ARMS + ["Spine2", "Neck"])
	bt.add_node("arms", arms)
	bt.connect_node("arms", 0, "land")
	bt.connect_node("arms", 1, "arms_kind")
	# attacks: from the guard / wind-up straight into the strike; one set for the top half while moving, one for the
	# whole body when standing (steps and hip turn); a node's output can only feed one input, so each has its own
	for suf in ["", "_full"]:
		var ak := AnimationNodeTransition.new()
		ak.xfade_time = 0.0
		for n in ["jab", "cross", "hook", "bat"]:
			ak.add_input(n)
		bt.add_node("atk_kind" + suf, ak)
		bt.add_node("jab" + suf, _anim("box_jab", 0.32, 1.25))
		bt.add_node("cross" + suf, _anim("box_cross", 0.36, 1.35))
		bt.add_node("hook" + suf, _anim("box_hook", 0.3, 1.2))
		bt.add_node("bat" + suf, _anim("bat_swing2", SWING_T0, SWING_T1))   # from the load through the follow-through, both hands on
		bt.connect_node("atk_kind" + suf, 0, "jab" + suf)
		bt.connect_node("atk_kind" + suf, 1, "cross" + suf)
		bt.connect_node("atk_kind" + suf, 2, "hook" + suf)
		bt.connect_node("atk_kind" + suf, 3, "bat" + suf)
		bt.add_node("atk_ts" + suf, AnimationNodeTimeScale.new())
		bt.connect_node("atk_ts" + suf, 0, "atk_kind" + suf)
	var atk := AnimationNodeOneShot.new()           # upper body only (moving)
	atk.fadein_time = 0.04
	atk.fadeout_time = 0.25
	atk.fadeout_curve = ease_curve()
	_filter(atk, UPPER + ["Spine"])
	bt.add_node("attack", atk)
	bt.connect_node("attack", 0, "arms")
	bt.connect_node("attack", 1, "atk_ts")
	var atk_full := AnimationNodeOneShot.new()      # the whole body (standing)
	atk_full.fadein_time = 0.04
	atk_full.fadeout_time = 0.25
	atk_full.fadeout_curve = ease_curve()
	bt.add_node("attack_full", atk_full)
	bt.connect_node("attack_full", 0, "attack")
	bt.connect_node("attack_full", 1, "atk_ts_full")
	# hit flinch over the top
	var hk := AnimationNodeTransition.new()
	hk.xfade_time = 0.0
	hk.add_input("light")
	hk.add_input("medium")
	hk.add_input("jolt")
	hk.add_input("duck")
	bt.add_node("hit_kind", hk)
	bt.add_node("hit_light", _anim("hit_medium", 0.05, 0.5))   # the body-and-head jolt of the medium hit, at less strength
	bt.add_node("hit_medium", _anim("hit_medium", 0.05, 0.9))
	# (15 Dec, "more hit reactions") two more for the light hits to take turns with: the light-hit and the plain hit clips
	bt.add_node("hit_jolt", _anim("hit_light", 0.03, 0.5))
	bt.add_node("hit_duck", _anim("hit", 0.02, 0.45))
	bt.connect_node("hit_kind", 0, "hit_light")
	bt.connect_node("hit_kind", 1, "hit_medium")
	bt.connect_node("hit_kind", 2, "hit_jolt")
	bt.connect_node("hit_kind", 3, "hit_duck")
	bt.add_node("hit_ts", AnimationNodeTimeScale.new())
	bt.connect_node("hit_ts", 0, "hit_kind")
	bt.add_node("hit_seek", AnimationNodeTimeSeek.new())
	bt.connect_node("hit_seek", 0, "hit_ts")
	var hit := AnimationNodeBlend2.new()   # mixed in by an envelope from tick(): a quick jolt, then back
	_filter(hit, ["Spine", "Spine1", "Spine2", "Neck", "Head"])   # the body and head jolt; the arms stay
	bt.add_node("hit", hit)
	bt.connect_node("hit", 0, "attack_full")
	bt.connect_node("hit", 1, "hit_seek")
	bt.connect_node("output", 0, "hit")
	tree = AnimationTree.new()
	tree.tree_root = bt
	scene.add_child(tree)
	tree.anim_player = tree.get_path_to(player)
	tree.root_node = tree.get_path_to(scene)
	tree.active = true
	tree.set("parameters/free/transition_request", "stand")   # (a transition plays nothing until it's asked for something)
	tree.set("parameters/hit_ts/scale", 1.5)
	tree.set("parameters/fall_anim/blend_amount", 0.75)
	tree.set("parameters/fall/scale", 0.4)
	tree.set("parameters/death/scale", 1.45)

## clip speed on a 2D blend's outer ring in this local direction (an ellipse through the four ring speeds)
func _ring_speed(ring, d: Vector2) -> float:
	if ring is float:
		return ring
	if d.length() < 0.001:
		return 1.0
	d = d.normalized()
	var fx: float = ring.r if d.x > 0.0 else ring.l
	var fy: float = ring.f if d.y > 0.0 else ring.b
	return 1.0 / sqrt((d.x * d.x) / maxf(0.01, fx * fx) + (d.y * d.y) / maxf(0.01, fy * fy))

func _go(s: String) -> void:
	if s != _state:
		# how long the change of pose takes: quick into a jump, unhurried into and out of a pose or the ground
		var fade: float = STATE_FADE.get(s, 0.22)
		if _state in ["emote", "downed", "prone"] and s == "ground":
			fade = POSE_FADE
		_state_node.xfade_time = fade
		_state = s
		tree.set("parameters/state/transition_request", s)

func _set_kind(s: String) -> void:
	if s != _kind:
		_kind = s
		tree.set("parameters/kind/transition_request", s)

## once a frame from the fighter
func tick(dt: float, f) -> void:
	if not tree:
		return
	if _flash > 0.0:   # a hit's flash fading (hurt)
		_flash = maxf(0.0, _flash - dt / FLASH_LEN)
		var e := FLASH_COL * (_flash * _flash * _flash_k)
		for m in _mats:
			m.emission = e
	hik.weights = [0.0, 0.0]   # the fighter's weapon hold switches it on after this
	hik.pulls = [0.0, 0.0]
	hik.nudges = [Vector3.ZERO, Vector3.ZERO]
	hik.grips = [Vector3.ZERO, Vector3.ZERO]
	if _swing_e >= 0.0:
		_swing_e += dt
		if _swing_e > SWING_LEN:
			_swing_e = -1.0
	var yaw: float = f.yaw
	var v: Vector3 = f.velocity
	var hv := Vector2(v.x, v.z)
	var speed := hv.length()
	# the legs are animated at the body's speed eased (30 Nov): the body starts and stops in 0.15 s, and blending from
	# a run to standing that fast threw the arms and legs through half a stride in a few frames
	_av = _av.lerp(hv, 1.0 - exp(-dt * (ANIM_FOLLOW * 0.5 if f.crouching else ANIM_FOLLOW)))   # (the sneak leans a long way in: slower)
	if _av.distance_to(hv) < 0.02:
		_av = hv
	var aspeed := _av.length()
	var ground: bool = f.is_on_floor()
	var w: String = f.current_weapon()
	var gun := w != "fists" and w != "bat" and w != "binos"   # (Hide & Seek's binoculars in hand: fighter.gd holds them)
	_combat = maxf(0.0, _combat - dt)
	_fire_t = maxf(0.0, _fire_t - dt)
	var aiming: bool = f.ads or _fire_t > 0.0
	var fighting := gun or _combat > 0.0 or aiming
	# (Pete, 18 Dec, the review's C11) backing away with the bat she keeps facing the aim and backpedals, within 60° of
	# straight back (out at 70°: no flicking round at the edge); she turned and ran at the camera
	if w == "bat" and speed > 1.0 and not f.crouching and f.alive and not f.downed:
		var back_a := absf(wrapf(atan2(v.x, v.z) - yaw, -PI, PI))
		_backing = back_a > deg_to_rad(180.0 - (BACK_IN if not _backing else BACK_OUT))
	else:
		_backing = false
	fighting = fighting or _backing
	var flat: bool = f.get("lying") == true   # (Hide & Seek: lying flat; posed like a downed body)
	var alive: bool = f.alive and not f.downed and not flat
	# which way the body faces
	var target := yaw
	if alive and not fighting:
		if speed > 1.0:
			target = atan2(v.x, v.z)
		else:
			target = body_yaw if absf(wrapf(yaw - body_yaw, -PI, PI)) < FREE_TWIST else yaw
	elif alive and not gun and speed > 0.6:   # fighting with fists or the bat: the legs lean towards the run
		var rel := wrapf(atan2(v.x, v.z) - yaw, -PI, PI)
		# forward and its diagonals turn the legs up to 40 degrees; straight sideways is a real side-step (no turn)
		var side_k := clampf((deg_to_rad(80.0) - absf(rel)) / deg_to_rad(35.0), 0.0, 1.0)
		if absf(rel) < PI * 0.62:
			target = yaw + clampf(rel, -FIGHT_TURN, FIGHT_TURN) * side_k
	var climbing: bool = alive and f.on_ladder and not ground and f.ladder_n != Vector3.ZERO
	_climbing = climbing
	if climbing:   # on a ladder she faces the wall, whatever the camera does
		target = atan2(-f.ladder_n.x, -f.ladder_n.z)
	if fighting or climbing or not alive:   # on the aim (or the ladder): straight there
		body_yaw = lerp_angle(body_yaw, target, minf(1.0, dt * 14.0))
		_yaw_w = 0.0
	else:
		# free: she turns to where she's going (more gently back to the aim when she stops: stopping from a run to the
		# side swung her round 90 degrees at 13 degrees a frame), and the turn picks up speed instead of starting flat out
		var want_w := wrapf(target - body_yaw, -PI, PI) * (9.0 if speed > 1.0 else 6.0)
		_yaw_w = move_toward(_yaw_w, want_w, YAW_ACC * dt)
		body_yaw = wrapf(body_yaw + _yaw_w * dt, -PI, PI)
	if f.downed or flat:
		body_yaw = yaw
	# and hangs just off the rungs: the body is drawn in (or out) to the ladder, wherever the capsule is in the zone
	var hang := Vector3.ZERO
	if climbing:
		var d: float = (f.global_position as Vector3).dot(f.ladder_n) - float(f.ladder_rungs)
		hang = f.ladder_n * clampf(LADDER_GAP - d, -0.7, 0.7)
	# lying down (dead or downed) she never sinks into the floor: the clips were made on a slimmer body, and her big
	# head and chunky clothes would go through it, so the whole model is lifted until every part clears the floor
	var limp: bool = rag != null and rag.on
	var want_lift: float = _floor_clear(f) if (not alive or f.downed) else 0.0
	if flat:   # (the belly crawl is made lying on the floor: the downed body's big clearance floated her off it)
		want_lift = minf(want_lift, PRONE_LIFT)
	_lift = 0.0 if limp else move_toward(_lift, want_lift, dt * (3.0 if not alive or f.downed else 6.0))
	hang.y += _lift
	_hang = _hang.lerp(hang, minf(1.0, dt * 10.0))
	position = _hang + Vector3(0, (float(f._step_dy) if "_step_dy" in f else 0.0) - sunk, 0)   # (and eases up or down a step with the view, not in one frame)
	if rag:   # (limp, the bones are placed in the world: the ragdoll draws them down)
		rag.sink = sunk
	# a fighter stands bladed (lead shoulder to the target): the boxing clips turn the hips about 40 degrees to the
	# right, so standing in the fight stance the whole body is turned back partway to the left
	# (the rifle runs used for fighting side-steps and the backpedal keep the chest square, so no turn there)
	var st := 0.0
	if alive and _kind == "fight" and speed < 1.2 and w == "fists":
		st = STANCE_FISTS
	elif alive and _state in ["jump", "fall"]:
		st = AIR_TURN   # the jump clip's hips are turned about 20 degrees left: square her up to where she's going
	_stance = move_toward(_stance, st, dt * 3.0)
	rotation = Vector3(0, body_yaw + _stance, 0)
	var fwd := Vector2(sin(body_yaw), cos(body_yaw))
	var rgt := Vector2(-cos(body_yaw), sin(body_yaw))
	var local := Vector2(_av.dot(rgt), _av.dot(fwd))
	# state
	if _emote != "" and (not f.alive or f.downed or flat or hv.length() > 0.8 or not ground):
		stop_emote()   # moving, falling or getting hurt ends it
	if _emote != "":
		_go("emote")
		_emote_t += dt
		if _emote_next != "" and _emote_t >= _len(_emote) - 0.3:
			_play_emote(_emote_next)
			_emote_next = ""
	elif not f.alive:
		if _state != "dead":
			_dead_t = 0.0
			tree.set("parameters/death_kind/transition_request", "knees")
			tree.set("parameters/death/scale", 1.4)
		_go("dead")
		_dead_t += dt
		# the jolt of the hit, then limp (Pete, 27 Nov: a ragdoll shoved by the killing hit, as in 1v1)
		if _dead_t > 0.1 and _dead_t - dt <= 0.1:
			_go_limp()
	elif f.downed:
		_go("downed")
		tree.set("parameters/crawl_ts/scale", clampf(aspeed / maxf(0.1, _speed("downed_crawl")), 0.0, 3.0) if aspeed > 0.05 else 0.0)
	elif flat:
		_go("prone")
		tree.set("parameters/prone_ts/scale", clampf(aspeed / maxf(0.1, _speed("crawl2")), 0.0, 3.0) if aspeed > 0.05 else 0.0)
	elif f.on_ladder and not ground:
		_go("ladder")
		# the climb covers 0.66 m a second: play it at the speed she's going up or down (paused when she hangs still)
		tree.set("parameters/ladder_ts/scale", clampf(absf(v.y) / LADDER_RISE, 0.0, 5.0))
	elif ground or _air_t < 0.12:
		if _state in ["fall", "jump"] and ground:
			if _fall_t > 0.3 or _air_t > 0.25:
				tree.set("parameters/land_kind/transition_request", "hard" if _fall_t > 0.9 else "soft")
				tree.set("parameters/land/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
		_go("ground")
		var crouch: bool = f.crouching
		var kind := "free"
		if crouch:
			kind = "crouch_fight" if fighting else "crouch"
		elif gun:
			kind = "gun"
		elif fighting:
			kind = "fight"
		_set_kind(kind)
		var ts := 1.0
		if kind == "free":
			# which gait: by the body's own speed. A start or a stop passes through walking speed in a few frames, so
			# a walk has to be wanted for a moment before it's taken (longer coming down from a run).
			var want := "walk"
			if speed < WALK_UNDER:
				want = "stand"
			elif speed > RUN_OVER or (_gait == "run" and speed > RUN_BACK):
				want = "run"
			if want == "walk" and _gait != "walk":
				_gait_wait += dt
				if _gait_wait < (0.15 if _gait == "run" else 0.08):
					want = _gait
			else:
				_gait_wait = 0.0
			_gait_t += dt
			if want != _gait and _gait_t >= GAIT_FADE:   # one cross-fade at a time: cutting one short would jump
				_gait = want
				_gait_t = 0.0
				tree.set("parameters/free/transition_request", want)
			tree.set("parameters/walk_ts/scale", clampf(aspeed / maxf(0.1, _speed("walk2")), 0.6, 1.7))
			# (18 Dec, the review's C1) up to 1.8× the clip's speed: capped at 1.5 (about 9.5 m/s), a bat or fists run
			# (11.2 m/s) slid the feet
			tree.set("parameters/run_ts/scale", clampf(aspeed / maxf(0.1, _speed("sprint")), 0.7, 1.8))
		elif kind == "crouch":
			var top: float = _rings[kind]
			var pos := minf(aspeed, top)
			if aspeed > top:
				ts = aspeed / top
			tree.set("parameters/%s/blend_position" % kind, pos)
		else:
			var rs := _ring_speed(_rings[kind], local)
			var p2 := local
			# onto the ring with a soft knee: straight to 0.6 of the clips' own speed, eased to all of it by 1.4. Clamped
			# hard, the blend from standing to the run (the head 40-55 cm forward) stopped dead in one frame as the
			# legs' speed passed the ring: the head's jump at every start with a gun (30 Nov)
			var x := local.length() / maxf(rs, 0.01)
			if x > 1.0 - RING_KNEE:
				var u := minf((x - (1.0 - RING_KNEE)) / (2.0 * RING_KNEE), 1.0)
				var ring := rs * ((1.0 - RING_KNEE) + 2.0 * RING_KNEE * u - RING_KNEE * u * u)
				p2 = local.normalized() * ring
				ts = local.length() / ring
			tree.set("parameters/%s/blend_position" % kind, p2)
		tree.set("parameters/ground_ts/scale", clampf(ts, 0.8, 2.3 if crouch else 1.7))
	else:
		if v.y > 2.0 and _was_ground:
			_jumping = 0.29   # the push-off, then the air loop
			_jump_t = 0.0
		_jumping = maxf(0.0, _jumping - dt)
		if _jumping > 0.0:
			_go("jump")
		else:
			_go("fall")
	if ground:
		_jumping = 0.0
	_air_t = 0.0 if ground else _air_t + dt
	_fall_t = 0.0 if ground else (_fall_t + dt if v.y < 0.0 else _fall_t)
	_was_ground = ground
	# feet on stairs and slopes (FootIK): on the ground, alive, not on a ladder
	var feet_on := alive and ground and not climbing and _state in ["ground", "emote"]
	feet.weight = move_toward(float(feet.weight), 1.0 if feet_on else 0.0, dt * 6.0)
	# standing still the feet are planted and step round as the body turns over them (FootIK; 27 Nov review)
	feet.plant = feet_on and _state == "ground" and speed < 0.4 and aspeed < 0.4   # (once the legs have come to rest too)
	# the standing bat swing's clip lifts both feet about 10 cm off the ground the whole way through (a hop; Pete,
	# 29 Nov: "loose-limbed lunatics"): while it plays, the body is lowered until the lower foot is back on the ground
	feet.hop = 1.0 if _swing_e >= 0.0 and _swing_full else move_toward(float(feet.hop), 0.0, dt * 6.0)
	feet.floor_y = (f.global_position as Vector3).y
	if feet.exclude.is_empty():
		feet.exclude.append(f.get_rid())
		# the invisible ramps over the stairs (smooth walking): the feet look through them to the steps themselves
		for r in get_tree().get_nodes_in_group("stair_ramp"):
			feet.exclude.append((r as CollisionObject3D).get_rid())
	# a lean into starts and stops and into the turn (Pete, 27 Nov; 1v1 does the same): from the change in speed
	var acc := (hv - _prev_hv) / maxf(dt, 0.001)
	_prev_hv = hv
	var acc_f := acc.dot(fwd)
	var acc_l := -acc.dot(rgt)   # + = towards her left
	var on := alive and ground and _state == "ground" and not climbing
	# (30 Nov: about half what it was and slower to come and go; with the legs now easing into a run, the old lean
	# read as a nod at every start and stop)
	_lean = lerpf(_lean, clampf(acc_f * 0.002, -0.08, 0.09) if on else 0.0, minf(1.0, dt * 4.0))
	_bank = lerpf(_bank, clampf(acc_l * 0.002, -0.07, 0.07) if on else 0.0, minf(1.0, dt * 4.0))
	# arms over the top
	var arms_on := 0.0
	# (18 Dec, the review's B9) an emote's own arms: none over the top (the pistol's held them out on the aim through
	# every dance), and the fighter lets go of the weapon as emote_k comes up (fighter.gd _hold_in_hand)
	emote_k = move_toward(emote_k, 1.0 if _emote != "" else 0.0, dt / EMOTE_LET_GO)
	if alive and not (f.on_ladder and not ground) and _emote == "":
		if w == "fists" and fighting:
			tree.set("parameters/arms_kind/transition_request", "guard")
			arms_on = 1.0
		elif w in Weapons.PISTOL_IDS:
			tree.set("parameters/arms_kind/transition_request", "pistol")
			arms_on = 1.0
		elif gun and aiming:
			tree.set("parameters/arms_kind/transition_request", "aim")
			arms_on = 1.0
		elif w == "fists" and f.crouching:   # sneaking: forearms up at the waist, elbows bent
			tree.set("parameters/arms_kind/transition_request", "guard")
			arms_on = 0.4
		elif w == "bat" and _kind == "fight" and aspeed > 1.5:   # the rifle legs' arms hold a gun: the bat arms hang
			tree.set("parameters/arms_kind/transition_request", "relax")   # from standing instead
			arms_on = clampf((aspeed - 1.5) / 2.0, 0.0, 1.0)
		elif w == "fists" and _kind == "free" and aspeed > 0.3:   # walking: half the arms from standing, so they
			tree.set("parameters/arms_kind/transition_request", "relax")   # swing closer to the body
			arms_on = 0.45 * clampf((5.0 - aspeed) / 2.5, 0.0, 1.0) * clampf((aspeed - 0.3) / 0.5, 0.0, 1.0)
	var a0 := float(tree.get("parameters/arms/blend_amount"))
	var a1 := lerpf(a0, arms_on, 1.0 - exp(-dt * 9.0))   # eased in and out (it ran at a fixed rate and stopped dead)
	if absf(a1 - arms_on) < 0.003:
		a1 = arms_on
	tree.set("parameters/arms/blend_amount", a1)
	var drop := 0.0
	if w == "fists" and fighting:
		drop = 0.36      # fists at the chin, not over the eyes
	elif w in Weapons.PISTOL_IDS:
		drop = 0.2       # pistols just under the eye line
	twist.arm_drop = drop * a1
	# walking and crouching: the arms swing close to the body (the clips' arm swing is for a narrower body)
	var arm_k := clampf(aspeed / 1.5, 0.0, 1.0) * clampf((6.0 - aspeed) / 3.0, 0.3, 1.0) * (1.0 - a1)   # most at a walk
	twist.arm_in = 0.25 * arm_k if alive and _kind in ["free", "crouch", "crouch_fight"] and _state == "ground" else 0.0
	if alive and f.crouching and w == "fists" and not fighting:
		twist.arm_in = 0.2
	if w == "fists" and fighting:
		twist.arm_in = -0.12 * a1   # guard: fists apart at the cheeks, not pressed together
		if not bool(tree.get("parameters/attack/active")) and not bool(tree.get("parameters/attack_full/active")):
			var ahead := Vector3(sin(yaw), 0.0, cos(yaw)) * 0.09   # and held a hand's width out in front of the face
			hik.nudges = [ahead, ahead]
			hik.weights = [a1, a1]
	# a flinch: up in 0.05 s, back by 0.4 s (0.6 s for a heavy hit)
	var amt := 0.0
	if _hit_t >= 0.0:
		_hit_t += dt
		if _hit_big and _state in ["jump", "fall"] and _hit_fly < 1.2:   # (18 Dec, C6) a heavy hit's knock up into the
			_hit_fly += dt                                               # air: held thrown back while she flies, then
			_hit_air = true                                              # eased off as for any flinch
			_hit_t = minf(_hit_t, 0.06)
		var span := 0.6 if _hit_big else 0.4
		amt = smoothstep(0.0, 0.06, _hit_t) * (1.0 - smoothstep(0.06, span, _hit_t)) * (1.0 if _hit_big else 0.75)   # eased both ways
		if _hit_t > span:
			_hit_t = -1.0
	tree.set("parameters/hit/blend_amount", amt if alive else 0.0)
	# the face (FACES): down or dead sad, a long drop shocked, firing or swinging cross, an emote happy
	if not f.alive or f.downed:
		_face_base = "sad"
	elif _emote != "":
		_face_base = "happy"
	elif _state == "fall" and f.velocity.y < -12.0:
		_face_base = "shock"
	elif float(f.daze_t) > 0.0:   # (18 Dec, the review's C9: these three kept the smile) stunned
		_face_base = "shock"
	elif _fire_t > 0.7 or _swing_e >= 0.0:
		_face_base = "cross"
	elif _threatened(f, dt):   # a gun aimed at her: she scowls back
		_face_base = "cross"
	elif float(f.hp) < float(f.hp_max) * 0.3:   # low on health
		_face_base = "hurt"
	else:
		_face_base = ""
	_blink(dt, not f.alive)
	# spine and head: free running looks back towards the aim; fighting keeps the chest on the aim
	var to_aim := wrapf(yaw - body_yaw, -PI, PI)
	twist.yaw = clampf(to_aim, -FREE_TWIST, FREE_TWIST) if alive and not _climbing else 0.0
	if alive and _swing_e >= 0.0 and not _swing_full:   # a swing on the run: the chest turns as the standing swing's hips do
		twist.yaw += _swing_turn()
	_crouch_k = move_toward(_crouch_k, 1.0 if alive and f.crouching and not fighting and _state == "ground" else 0.0, dt * 3.0)
	# the flinch rocks the chest away from where the hit came from (15 Dec): back from one in front, forward from one
	# behind, over to the far side from one at the side, and the struck shoulder goes back. Not known: back, as before
	var rock := _hit_dir.y if _hit_dir != Vector2.ZERO else 1.0
	twist.pitch = clampf(f.pitch, -0.9, 0.9) * (0.7 if alive and fighting else 0.25 if alive else 0.0) + 0.35 * amt * rock * (1.5 if _hit_air else 1.0) \
			+ (CROUCH_BACK * _crouch_k)   # (crouched, the back is held straighter)
	twist.yaw += 0.3 * amt * _hit_dir.x * _hit_dir.y
	twist.pitch -= _lean
	_kick = maxf(0.0, _kick - dt / KICK_BACK)
	if alive:   # (a shot's kick: fired())
		twist.pitch += (0.03 + _kick_rise * 0.35) * _kick * _kick
	# running, the chest is steadied against the clip's own rocking (spine_twist.gd), not while she swings or is hit
	var steady_run: bool = alive and _state == "ground" and _kind in ["gun", "fight", "free"] and aspeed > 3.0 and amt <= 0.0 \
			and not bool(tree.get("parameters/attack/active")) and not bool(tree.get("parameters/attack_full/active"))
	twist.calm = move_toward(float(twist.calm), 1.0 if steady_run else 0.0, dt * 4.0)
	twist.bank = _bank - 0.32 * amt * _hit_dir.x
	if _climbing:
		twist.pitch = 0.0
	twist.steady = (1.0 if fighting else 0.9) if alive else (0.8 if (f.downed or flat) and f.alive else 0.0)
	# the head is only turned so far against the chest (30 Nov): held level over a chest leaning 50-80 degrees (the
	# sneak, the crawl), collars, long hair and coats between them stretched into slabs and sheets. Crawling she looks
	# at the floor ahead, crouched a little down.
	twist.head_up = 0.25 if alive and fighting and not gun else 0.0   # eyes on the target over the guard
	twist.head_max = HEAD_TURN_CRAWL if f.downed or flat else (HEAD_TURN_CROUCH if f.crouching else (0.8 if fighting else 0.6))
	# a glance at whoever's about (Pete, 6 Dec): not while aiming, firing or just after a punch or swing, nor on a ladder,
	# crawling or in the air (the chest's own turn is taken off, so the head ends up on them)
	var free_look: bool = alive and not aiming and _combat <= 0.0 and not _climbing and not f.crouching \
			and _state == "ground" and amt <= 0.0
	glance.update(dt, f, body_yaw, float(twist.yaw), free_look)
	twist.look_yaw = glance.yaw
	twist.look_up = glance.up
	twist.look_w = glance.w

## (frame rate, 15 Dec) a body the picture's camera can't show isn't animated: its animation tree stops (and with it
## the bones' turns and IK, which run only when the tree moves the skeleton), and its fighter skips tick() and the
## weapon hold, till it's back in view (fighter.gd _in_view, which is wider than the picture). Swings and flinches
## asked for meanwhile aren't kept: they'd play, late, as it came back.
var seen := true
func set_seen(on: bool) -> void:
	if on == seen:
		return
	seen = on
	if tree:
		tree.active = on
	if on:   # back in view: facing where it faces now and running at the speed it runs now, not easing there from
		var f := get_parent() as CharacterBody3D   # wherever it was when it left
		if f:
			var hv := Vector2(f.velocity.x, f.velocity.z)
			var w: String = f.current_weapon()
			var free: bool = (w == "fists" or w == "bat") and _combat <= 0.0 and hv.length() > 1.0
			body_yaw = atan2(hv.x, hv.y) if free else float(f.yaw)
			_yaw_w = 0.0
			_av = hv
			_prev_hv = hv
			_fire_t = 0.0
			_hit_t = -1.0

func attack(weapon: String, _left: bool) -> void:
	if not tree or not seen:
		return
	_combat = COMBAT_HOLD
	var kind := "bat"
	if weapon != "bat":
		_atk_n += 1
		kind = ["jab", "cross", "jab", "hook"][_atk_n % 4]
	for suf in ["", "_full"]:
		tree.set("parameters/atk_kind%s/transition_request" % suf, kind)
		tree.set("parameters/atk_ts%s/scale" % suf, SWING_SCALE if kind == "bat" else 1.6)
	var p := get_parent() as CharacterBody3D
	# punches are thrown by the top half (spine, shoulders, arms) over the boxing stance's legs; a standing bat
	# swing is the whole body (the stride and the hip turn); on the move only the top half swings
	var still := kind == "bat" and Vector2(p.velocity.x, p.velocity.z).length() < 1.5
	tree.set("parameters/%s/request" % ("attack_full" if still else "attack"), AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
	if kind == "bat":
		_swing_e = 0.0
		_swing_full = still

## ---- the bat swing (30 Nov): the clip bat_swing2 from SWING_T0 to SWING_T1 at SWING_SCALE. The clip loads with the
## hands at the right shoulder (to about 1.0 s), swings through (contact about 1.2 s) and follows through over the
## left shoulder (to about 1.85 s), then goes back to standing. It used to be played from 1.02 s (already into the
## downswing) to 1.75 s, which cut the follow-through short.
const SWING_T0 := 0.9
const SWING_T1 := 1.85
const SWING_SCALE := 2.2
const SWING_TURN_MID := deg_to_rad(-45.0)   # the clip's hips go from 111 degrees right at the load to 41 left: the swing
const SWING_TURN_K := 0.5                   # on the run turns the chest half that, about the middle (-33 to +43 degrees)
const SWING_LEN := (SWING_T1 - SWING_T0) / SWING_SCALE
const SWING_FADE_IN := 0.1      # the hold lets go of the bat by this far into the swing
const SWING_FADE_OUT := 0.2     # and takes it back as the clip fades out (the one-shots fade out over 0.18-0.2 s)
var _swing_e := -1.0            # seconds into a bat swing (< 0: none)
var _swing_full := false        # the standing swing (whole body), not the one on the run (top half)
var _swing_yaw: Array[float] = []   # the swing clip's hip turn (radians, + = to her left) from its first frame, 30 a second

## how much the bat is held by the fighter's carry or ready stance rather than by the swing clip (1 = all the hold)
func bat_hold() -> float:
	if _swing_e < 0.0:
		return 1.0
	if _swing_e < SWING_LEN - SWING_FADE_OUT:   # held on until the clip has faded in (it starts a frame after the request)
		return 1.0 - smoothstep(SWING_FADE_IN * 0.4, SWING_FADE_IN, _swing_e)
	return smoothstep(SWING_LEN - SWING_FADE_OUT, SWING_LEN, _swing_e)

## the turn the standing swing gets from its hips, for the swing on the run (only the top half plays there)
func _swing_turn() -> float:
	if _swing_yaw.is_empty():
		return 0.0
	var x := clampf(_swing_e * SWING_SCALE * 30.0, 0.0, _swing_yaw.size() - 1.001)
	var i := int(x)
	return (lerpf(_swing_yaw[i], _swing_yaw[i + 1], x - i) - SWING_TURN_MID) * SWING_TURN_K * (1.0 - bat_hold())

func _setup_swing() -> void:
	var an := player.get_animation("bat_swing2") if player.has_animation("bat_swing2") else null
	var hips := skel.find_bone("Hips")
	if not an or hips < 0:
		return
	var tr := -1
	for t in an.get_track_count():
		if an.track_get_type(t) == Animation.TYPE_ROTATION_3D and String(an.track_get_path(t)).ends_with(":Hips"):
			tr = t
	if tr < 0:
		return
	var pr := skel.get_bone_parent(hips)
	var pb := skel.get_bone_global_rest(pr).basis.orthonormalized() if pr >= 0 else Basis()
	# a line through the hips that points forward in the rest pose: how far the clip turns it from there
	var ref := skel.get_bone_global_rest(hips).basis.orthonormalized().inverse() * Vector3.BACK
	var n := int(ceil((SWING_T1 - SWING_T0) * 30.0)) + 1
	for j in n:
		var q := an.rotation_track_interpolate(tr, minf(SWING_T0 + j / 30.0, SWING_T1))
		var v := pb * Basis(q) * ref
		_swing_yaw.append(atan2(v.x, v.z))
## a shot: the gun up for a while, and (18 Dec, the review's C2: no recoil was seen but your own first-person gun's)
## the kick, the chest rocked back and the gun tipped up in the hands (fighter.gd _hold_now), by the gun's own rise
## (weapons.gd RECOIL), gone in KICK_BACK
const KICK_BACK := 0.15
var _kick := 0.0
var _kick_rise := 0.05
func fired(rise := 0.05) -> void:
	_fire_t = 1.2
	_kick = 1.0
	_kick_rise = rise

## how far the held gun is tipped up by the last shot's kick, radians
func kick_tip() -> float:
	return _kick * _kick * minf(_kick_rise * 0.5, 0.12)

## a flinch: a light one for most hits, a bigger one for a heavy hit (bat, headshot)
func hurt(big := false, from := Vector3.ZERO) -> void:
	face("hurt", 0.75 if big else 0.45)
	if seen:
		_flash = 1.0
		_flash_k = (0.9 if big else 0.7) * (0.5 if Settings.reduce_flash else 1.0)
		flashes += 1
	_hit_dir = Vector2.ZERO
	if from != Vector3.ZERO:   # which way the hit came from, in her own frame (x her left, y her front)
		var d := Vector2(from.x, from.z).rotated(body_yaw)
		_hit_dir = Vector2(d.x, d.y).normalized() if d.length() > 0.01 else Vector2.ZERO
	# (18 Dec, the review's C6) in the air too: only the spine, neck and head take the flinch (its filter, _build), so
	# the jump's legs carry on; a blast's knock up into the air threw her back with no reaction at all. In the air the
	# chest is rocked half as far again, thrown back
	if tree and seen and _state in ["ground", "jump", "fall"]:
		_hit_air = _state != "ground"
		_hit_fly = 0.0
		_hit_n += 1
		tree.set("parameters/hit_kind/transition_request", "medium" if big else ["light", "jolt", "duck"][_hit_n % 3])
		tree.set("parameters/hit_seek/seek_request", 0.0)
		_hit_t = 0.0
		_hit_big = big

## play a celebration, dance or pose (one of EMOTES); a one-off celebration can be followed by a looping dance
func emote(ename: String, then := "") -> void:
	if not tree or not ename in EMOTES:
		return
	_play_emote(ename)
	_emote_next = then if then in EMOTES else ""

func _play_emote(ename: String) -> void:
	_emote = ename
	_emote_t = 0.0
	tree.set("parameters/emote_kind/transition_request", ename)
	_state = ""   # so _go("emote") restarts the state's transition
	_go("emote")

func stop_emote() -> void:
	_emote = ""
	_emote_next = ""

func is_emoting() -> bool:
	return _emote != ""

## blinking (Pete, 27 Nov; 1v1 blinks; reworked after the 27 Nov review): every few seconds a lid comes down over
## each eye and goes back up, drawn on the face itself by characters/blink.gdshader as the body's overlay (a dead
## body's eyes stay shut; the overlay is on all the time, since it draws the mouth and eyes too: _setup_mouth).
## The eyes were found on each face by tools/characters/find_eyes.py; the lid is drawn on the face's own surface, so
## it is lit like the face and the hair stays in front of it (on a drawn eye over the eye's patch; without one, in
## the texture's own coordinates, "uv_eyes").
const BlinkShader := preload("res://characters/blink.gdshader")
func _setup_lids() -> void:
	var ed: Dictionary = meta.get("_eyes", {})
	var ue: Array = ed.get("uv_eyes", [])
	var md: Dictionary = meta.get("_mouth", {})
	if (ue.is_empty() and md.is_empty()) or meshes.is_empty() or _mats.is_empty():
		return
	var sm := ShaderMaterial.new()
	sm.shader = BlinkShader
	sm.set_shader_parameter("albedo_tex", _mats[0].albedo_texture)
	sm.set_shader_parameter("roughness_v", _mats[0].roughness)
	sm.set_shader_parameter("metallic_v", _mats[0].metallic)
	sm.set_shader_parameter("rim_v", _mats[0].rim)
	sm.set_shader_parameter("rim_tint_v", _mats[0].rim_tint)
	var drawn := _setup_mouth(sm, md, ed.get("drawn", {}))
	if ue.is_empty():
		_lid_mat = sm
		return
	sm.set_shader_parameter("skin_uv", Vector2(float(ed.uv[0]), float(ed.uv[1])))
	var cs := PackedVector2Array()
	var rs := PackedVector2Array()
	var us := PackedVector2Array()
	for e in ue.slice(0, 2):
		cs.append(Vector2(float(e.c[0]), float(e.c[1])))
		rs.append(Vector2(float(e.r[0]), float(e.r[1])))
		us.append(Vector2(float(e.u[0]), float(e.u[1])))
	while cs.size() < 2:
		cs.append(Vector2(-9, -9))
		rs.append(Vector2(1, 0))
		us.append(Vector2(0, 1))
	sm.set_shader_parameter("eye_count", 0 if drawn else mini(ue.size(), 2))
	sm.set_shader_parameter("eye_c", cs)
	sm.set_shader_parameter("eye_r", rs)
	sm.set_shader_parameter("eye_u", us)
	_lid_mat = sm
	for e in ed.get("eyes", []):
		_eyes_rest.append(Vector3(float(e.pos[0]), float(e.pos[1]), float(e.pos[2])))
	_blink_t = randf_range(1.0, 4.0)

## the mouth and eyes (Pete, 13 Dec: "Some of the characters mouths have rough edges, check those and any other
## flaws that could be smoothed out"): drawn by the same overlay, a clean curve and two rounded ovals over patches of
## the face's own skin, in place of the texture's four-texel mouth and blurred eyes. The shapes, their colours and
## where each vertex is on the face (the mesh's second UV set) come from tools/characters/draw_face.py. true if
## the eyes are drawn (then the lids are theirs, not the texture's).
func _setup_mouth(sm: ShaderMaterial, md: Dictionary, dd: Dictionary) -> bool:
	var am := meshes[0].mesh as ArrayMesh
	if md.is_empty() or am == null or (am.surface_get_format(0) & Mesh.ARRAY_FORMAT_TEX_UV2) == 0:
		return false
	var sk: Array = md.skin
	var shade := PackedVector3Array()
	for i in 6:
		shade.append(Vector3(float(sk[0][i]), float(sk[1][i]), float(sk[2][i])))
	sm.set_shader_parameter("mouth_curve", Vector3(float(md.curve[0]), float(md.curve[1]), float(md.curve[2])))
	_mouth_z = float(md.curve[2])
	sm.set_shader_parameter("mouth_x", Vector2(float(md.x[0]), float(md.x[1])))
	sm.set_shader_parameter("mouth_half", float(md.half))
	sm.set_shader_parameter("mouth_patch", Vector2(float(md.patch[0]), float(md.patch[1])))
	sm.set_shader_parameter("mouth_dark", Vector3(float(md.dark[0]), float(md.dark[1]), float(md.dark[2])))
	sm.set_shader_parameter("mouth_ref", Vector2(float(md.ref[0]), float(md.ref[1])))
	sm.set_shader_parameter("mouth_skin", shade)
	sm.set_shader_parameter("mouth_on", true)
	_mouth_on = true
	meshes[0].material_overlay = sm
	var dc: Array = dd.get("c", [])
	if dc.is_empty():
		return false
	var cs := PackedVector2Array()
	var sh := PackedVector3Array()
	for e in mini(dc.size(), 2):
		cs.append(Vector2(float(dc[e][0]), float(dc[e][1])))
		var es: Array = dd.skin[e]
		for i in 6:
			sh.append(Vector3(float(es[0][i]), float(es[1][i]), float(es[2][i])))
	var n_eyes := cs.size()
	while cs.size() < 2:
		cs.append(Vector2(-9, -9))
	while sh.size() < 12:
		sh.append(Vector3.ONE)
	sm.set_shader_parameter("drawn_eyes", n_eyes)
	sm.set_shader_parameter("drawn_c", cs)
	sm.set_shader_parameter("drawn_ab", Vector2(float(dd.ab[0]), float(dd.ab[1])))
	sm.set_shader_parameter("drawn_n", float(dd.n))
	sm.set_shader_parameter("drawn_patch", Vector2(float(dd.patch[0]), float(dd.patch[1])))
	sm.set_shader_parameter("drawn_dark", Vector3(float(dd.dark[0]), float(dd.dark[1]), float(dd.dark[2])))
	sm.set_shader_parameter("drawn_skin", sh)
	return true

## where the eyes are now (world), for close-up shots
func eye_points() -> Array[Vector3]:
	var out: Array[Vector3] = []
	if head < 0:
		return out
	var hp := skel.global_transform * skel.get_bone_global_pose(head) * skel.get_bone_global_rest(head).affine_inverse()
	for e in _eyes_rest:
		out.append(hp * e)
	return out

## ---- expressions (15 Dec, the review's tier 2: "facial expressions"). The face is drawn by blink.gdshader, so a
## look is a few numbers for it: the mouth's bend (as the curve's own number: about 8 is these characters' smile, 0
## flat, under 0 a frown; narrow and well under 0 with the mouth open makes an O), how far it opens and how wide it is, the eyes' size, the
## upper lid's slant (+ cross, - sad) and how far that lid is held down. A look comes on in about a tenth of a
## second and goes as fast. face() asks for one for a while (a hit, a win); between those the body's own state
## picks (tick): down or dead sad, a long fall shocked, firing or swinging cross, an emote happy.
const FACES := {
	"hurt": {"curve": -7.0, "open": 0.03, "wide": 0.75, "big": 1.0, "tilt": 0.7, "lid": 0.52},
	"happy": {},   # their own face: the usual smile (16 Dec, Pete: the wide open grin was "weird and too big")
	"shock": {"curve": -20.0, "open": 0.06, "wide": 0.42, "big": 1.22, "tilt": 0.0, "lid": 0.0},
	"cross": {"curve": -3.0, "open": 0.0, "wide": 0.9, "big": 1.0, "tilt": 0.75, "lid": 0.4},
	"sad": {"curve": -9.0, "open": 0.0, "wide": 0.85, "big": 1.0, "tilt": -0.7, "lid": 0.42},
}
const FACE_RATE := 11.0           # a look is all there in about 0.1 s
var _face := ""                   # the look asked for (face()), while _face_t lasts
var _face_t := 0.0
var _face_base := ""              # the look the body's state gives (tick)
var _face_now := {"curve": 0.0, "open": 0.0, "wide": 1.0, "big": 1.0, "tilt": 0.0, "lid": 0.0}
var _face_k := 0.0                # 0: her own face .. 1: all the look
var _face_sent := -1.0
var _mouth_z := 8.0               # her own mouth's bend

## (18 Dec, the review's C9) someone close enough to see has a gun up on her (aimed, or just fired) and its aim passes
## within 0.9 m of her body. No wall check: it's only her face. Looked at five times a second
var _threat_t := 0.0
var _threat := false
func _threatened(f: Node, dt: float) -> bool:
	_threat_t -= dt
	if _threat_t > 0.0:
		return _threat
	_threat_t = 0.2
	_threat = false
	var g: Node = f.get("game")
	if g == null:
		return false
	var body: Vector3 = f.global_position + Vector3.UP * 1.0
	for o in g.fighters:
		if o == f or not o.alive or o.downed or String(o.slot) != "gun" or String(o.gun_id) == "":
			continue
		if not (o.ads or (o.model != null and float(o.model.get("_fire_t")) > 0.0)) or not o.can_hurt(f):
			continue
		var to: Vector3 = body - (o.eye_pos() as Vector3)
		var d := to.length()
		if d > 40.0 or d < 0.5:
			continue
		var dir: Vector3 = o.aim_forward()
		var along := to.dot(dir)
		if along > 0.0 and (to - dir * along).length() < 0.9:
			_threat = true
			break
	return _threat

## wear a look (one of FACES) for `secs`; a new one replaces the last
func face(look: String, secs: float) -> void:
	if FACES.has(look):
		_face = look
		_face_t = secs

## the look worn now ("" her own face), for the checks
func face_worn() -> String:
	return _face if _face_t > 0.0 else _face_base

func _face_tick(dt: float) -> float:
	_face_t = maxf(0.0, _face_t - dt)
	var want := face_worn()
	if want == "happy":
		want = ""
	var k := 1.0 - exp(-FACE_RATE * dt)
	if want != "":
		var to: Dictionary = FACES[want]
		for key: String in _face_now:
			_face_now[key] = lerpf(float(_face_now[key]), float(to[key]), k) if _face_k > 0.02 else float(to[key])
	_face_k = lerpf(_face_k, 1.0 if want != "" else 0.0, k)
	if _face_k < 0.004:
		_face_k = 0.0
	var w := _face_k
	if absf(w - _face_sent) > 0.002 or (w > 0.0 and want != ""):
		_face_sent = w
		_lid_mat.set_shader_parameter("mouth_bend", (float(_face_now.curve) - _mouth_z) * w)
		_lid_mat.set_shader_parameter("mouth_open", float(_face_now.open) * w)
		_lid_mat.set_shader_parameter("mouth_wide", lerpf(1.0, float(_face_now.wide), w))
		_lid_mat.set_shader_parameter("eye_big", lerpf(1.0, float(_face_now.big), w))
		_lid_mat.set_shader_parameter("lid_tilt", float(_face_now.tilt) * w)
	return float(_face_now.lid) * w

func _blink(dt: float, dead: bool) -> void:
	if _lid_mat == null:
		return
	var held := _face_tick(dt)   # (a look can hold the lid part down)
	var shut := 0.0
	if dead:
		shut = 1.0
	else:
		_blink_t -= dt
		if _blink_t <= 0.0:
			var t := -_blink_t   # 0.06 s down, 0.04 s shut, 0.08 s up
			shut = clampf(t / 0.06, 0.0, 1.0) if t < 0.06 else (1.0 if t < 0.1 else clampf(1.0 - (t - 0.1) / 0.08, 0.0, 1.0))
			if t > 0.18:
				_blink_t = randf_range(1.8, 5.5) if randf() > 0.15 else 0.25   # now and then a double blink
	shut = maxf(shut, held)
	var on := shut > 0.01 or _mouth_on
	var mi: MeshInstance3D = meshes[0]
	if on != (mi.material_overlay != null):
		mi.material_overlay = _lid_mat if on else null
	if on:
		_lid_mat.set_shader_parameter("shut", shut)

## the body goes limp and is shoved the way the killing hit was going
func _go_limp() -> void:
	if rag == null:
		rag = Ragdoll.new()
		rag.name = "Ragdoll"
		skel.add_child(rag)
		skel.move_child(rag, skel.get_child_count() - 1)   # after the feet, the twist and the hands
		skel.move_child(arm_twist, skel.get_child_count() - 1)   # (the sleeves follow the limp arms too)
		skel.move_child(sway, skel.get_child_count() - 1)  # and the hair after the limp body, so it hangs from where the head fell
	rag.start(_push + Vector3.UP * 0.3, _carry, Vector3(sin(body_yaw), 0.0, cos(body_yaw)))

## the killing hit: which way (world) and how hard (m/s it shoves the body)
func set_push(dir: Vector3, speed: float, carry := Vector3.ZERO) -> void:
	var h := Vector3(dir.x, 0.0, dir.z)
	_push = (h.normalized() * speed) if h.length() > 0.01 else Vector3.ZERO
	_carry = carry   # the speed she was moving at: the body keeps it as it falls

func restart() -> void:
	if rag:
		rag.stop()
		rag.sink = 0.0
	sunk = 0.0
	_push = Vector3.ZERO
	_carry = Vector3.ZERO
	stop_emote()
	_state = ""
	_kind = ""
	_air_t = 0.0
	_fall_t = 0.0
	_combat = 0.0
	_swing_e = -1.0
	_jumping = 0.0
	_hit_t = -1.0
	_av = Vector2.ZERO
	_yaw_w = 0.0
	_crouch_k = 0.0
	_gait = "stand"
	_gait_t = 9.0
	_gait_wait = 0.0
	if tree:
		tree.set("parameters/free/transition_request", "stand")
	var p := get_parent()
	body_yaw = float(p.yaw) if p else 0.0

## a bone's position in the world
## how far she has to be lifted for every part (LIE_BALLS) to clear the floor she's lying on
func _floor_clear(f: Node) -> float:
	var ks: float = skel.global_transform.basis.get_scale().y
	var floor_y: float = (f.global_position as Vector3).y
	var need := 0.0
	for ball in LIE_BALLS:
		var at := bone_world(ball[0])
		if String(ball[1]) != "":   # the head: its middle is out past the bone, away from the neck
			var from := bone_world(ball[1])
			at += (from - at).normalized() * float(ball[2]) * ks
		need = maxf(need, float(ball[3]) * ks - (at.y - _lift - floor_y))
	return clampf(need, 0.0, 0.6)

func bone_world(bname: String) -> Vector3:
	var b := skel.find_bone(bname)
	if b < 0:
		return global_position
	return skel.global_transform * skel.get_bone_global_pose(b).origin

## the right (or left) hand in the world
func hand_transform(right := true) -> Transform3D:
	var b := hand_r if right else hand_l
	if b < 0:
		return global_transform
	return skel.global_transform * skel.get_bone_global_pose(b)

## the middle of a palm in the world (the wrist plus a little along the hand)
func palm(right := true) -> Vector3:
	return hand_transform(right).origin + hand_dir(right) * PALM

## which way the hand points (wrist to fingers) in the world
func hand_dir(right := true) -> Vector3:
	return (hand_transform(right).basis.orthonormalized() * (_along[0 if right else 1] as Vector3)).normalized()

## which way a gripped handle leaves this fist, in the world (thumb side, along the knuckles)
func fist_dir(right := true) -> Vector3:
	return (hand_transform(right).basis.orthonormalized() * (_fist[0 if right else 1] as Vector3)).normalized()

## which way something gripped in the right hand points out of the fist (the bat), the hand's up, and the wrist
func grip_axes() -> Array:
	var h := hand_transform(true)
	var b := h.basis.orthonormalized()
	return [(b * hand_fwd).normalized(), (b * hand_up).normalized(), h.origin]

## her head as a ball in the world: [centre, radius] (the head bone sits at the bottom of the head; the top of the
## head is GAME_HEIGHT in the rest pose). Things held (the bat) are kept out of it.
var _head_r := -1.0
func head_ball() -> Array:
	var neck := skel.find_bone("Neck")
	if head < 0 or neck < 0:
		return [global_position + Vector3.UP * GAME_HEIGHT * 0.85, 0.25]
	if _head_r < 0.0:
		# the meshes' top (scaled to GAME_HEIGHT) and the bones are in the same space
		_head_r = clampf((GAME_HEIGHT - skel.get_bone_global_rest(head).origin.y * k) * 0.5, 0.12, 0.5)
	var hp := bone_world("Head")
	var up := (hp - bone_world("Neck")).normalized()
	return [hp + up * _head_r, _head_r]

func head_position() -> Vector3:
	if head < 0:
		return global_position + Vector3.UP * GAME_HEIGHT * 0.85
	return (skel.global_transform * skel.get_bone_global_pose(head)).origin

## the ink line round the body and whatever it wears (Pete, 15 Dec: "Characters only"; ink.gdshader): one material for
## everyone, drawn after each of the body's own. Godot's X-ray (set_marked) puts its pass in front of it and takes it
## out again, leaving this one where it was. Guns and the bat in the hand have none.
static var _ink: ShaderMaterial
func set_ink(on: bool) -> void:
	if _ink == null:
		_ink = ShaderMaterial.new()
		_ink.shader = preload("res://characters/ink.gdshader")
	for m in _mats:
		var last: Material = m   # (the end of the chain, past the X-ray's pass)
		while last.next_pass != null and last.next_pass != _ink:
			last = last.next_pass
		last.next_pass = _ink if on else null

## is the ink there, on every part? (the checks)
func has_ink() -> bool:
	for m in _mats:
		var p: Material = m.next_pass
		while p != null and p != _ink:
			p = p.next_pass
		if p == null:
			return false
	return not _mats.is_empty()

func set_marked(on: bool) -> void:
	for m in _mats:
		m.stencil_mode = BaseMaterial3D.STENCIL_MODE_XRAY if on else BaseMaterial3D.STENCIL_MODE_DISABLED
		m.stencil_color = preload("res://ui/ui_style.gd").col("marked")   # red, or the colour-blind palette's

## first person: only your shadow shows
func set_shadow_only(on: bool) -> void:
	for mi in meshes:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if on else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
