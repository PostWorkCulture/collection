extends "res://ui/studio.gd"
## Character review (a dev tool, not part of the game): each character alone in the menu's dark studio, filmed and
## measured, to check faces, features and how smoothly they move (Pete, 30 Nov: "simple, smooth movements with no
## glitches, all their features intact").
##
##   godot --path collection --fixed-fps 60 --resolution 900x900 res://characters/character_review.tscn --
##       --out=<folder> [--ids=wednesday,kitty] [--set=stills,motion] [--glow=0.35,2.5]
##
## --set=faces: only the first stills, the body from each side and the face close up. --glow=strength,threshold: the
## studio's glow for this run ("0" is off), to see what the glow does to a face.
##
## stills: <id>_<shot>.png: the body from the front, side, back and three-quarters, the face close up (level, from
##         each side, eyes shut), each menu pose, the head turned and tipped, a walk, a run, a crouch and a crawl.
## motion: <id>_motion.csv: where the head, hands, feet, hips and chest are every frame (metres, in the character's
##         own space) through standing, walking, running, stopping, turning, strafing, crouching, a jump, a landing,
##         the celebrations and every menu pose (twice round each loop). tools/characters/motion_audit.py reads it
##         and lists every jerk.
## The character stands on the spot (a treadmill): its speed is set, it isn't moved.

const CAST := ["wednesday", "lilpink", "northwest", "johnnyrotten", "emobunny", "glitch", "kitty", "puffa", "raven", "toxic",
	"riptide", "jinx", "cosmo", "rust", "frost", "blaze", "mint", "nova", "hex", "mocha"]
const TRACK := ["Hips", "Spine2", "Head", "LeftHand", "RightHand", "LeftFoot", "RightFoot"]
const ACCEL := 55.0   # the fighter's ground acceleration (m/s^2)

class ReviewStand extends Stand:
	var weapon := "fists"
	var floor := true
	func is_on_floor() -> bool:
		return floor
	func current_weapon() -> String:
		return weapon

var out_dir := "user://character_review"
var near := 1.0
var glow := PackedFloat64Array()
var faces_only := false          # --set=faces: only the body and face stills, none of the poses or movement
var stand: ReviewStand
var model: CharacterModel
var _want_v := Vector3.ZERO      # the speed she's told to go at (reached at ACCEL)
var _vy := 0.0
var _label := ""
var _t := 0.0
var _csv: FileAccess
var _hold_body := true           # standing: the body keeps facing the front (the head and chest turn to the aim)

func _ready() -> void:
	var ids: Array = CAST.duplicate()
	var sets := ["stills", "motion"]
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.trim_prefix("--out=")
		elif a.begins_with("--ids="):
			ids = Array(a.trim_prefix("--ids=").split(","))
		elif a.begins_with("--set="):
			sets = Array(a.trim_prefix("--set=").split(","))
		elif a.begins_with("--near="):   # the body and movement cameras this much nearer (0.55: the body fills the picture)
			near = float(a.trim_prefix("--near="))
		elif a == "--lod0":   # always the full mesh, to tell a fault in the model from one in its lower-detail copies
			get_viewport().mesh_lod_threshold = 0.0
		elif a.begins_with("--glow="):   # the glow's strength and threshold ("0.35,2.5" is the studio's; "0" turns it off)
			glow = a.trim_prefix("--glow=").split_floats(",")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir) if out_dir.begins_with("user://") else out_dir)
	_room(0.0, -6.5, 2.6)
	if glow.size() > 0:
		cam.environment.glow_enabled = glow[0] > 0.0
		cam.environment.glow_intensity = glow[0]
		if glow.size() > 1:
			cam.environment.glow_hdr_threshold = glow[1]
	print("REVIEW glow: on %s, strength %.2f, threshold %.2f, blend %d, levels %s" % [cam.environment.glow_enabled, cam.environment.glow_intensity,
		cam.environment.glow_hdr_threshold, cam.environment.glow_blend_mode, [cam.environment.get("glow_levels/1"), cam.environment.get("glow_levels/2"),
		cam.environment.get("glow_levels/3"), cam.environment.get("glow_levels/4"), cam.environment.get("glow_levels/5"), cam.environment.get("glow_levels/6"), cam.environment.get("glow_levels/7")]])
	# the menu's light: a warm key from above and in front, a cool rim from behind, a pool on the floor
	_aim(_spot(Color(1.0, 0.95, 0.88), 20.0, 22.0, true), Vector3(1.6, 4.4, 3.6), Vector3(0, 1.1, 0))
	_aim(_spot(Color(0.82, 0.88, 1.0), 9.0, 18.0, false), Vector3(-0.9, 4.0, -2.6), Vector3(0, 1.5, 0))
	_aim(_spot(Color(1.0, 0.93, 0.82), 12.0, 26.0, false), Vector3(0, 6.0, 0.2), Vector3.ZERO)
	_aim(_spot(Color(1.0, 0.8, 0.52), 14.0, 44.0, false), Vector3(0.4, 0.2, -2.4), Vector3(0.4, 3.2, -6.5))
	cam.current = true
	for cid in ids:
		if not CharacterModel.exists(String(cid)):
			print("REVIEW %s: no such character" % cid)
			continue
		stand = ReviewStand.new()
		add_child(stand)
		model = CharacterModel.new()
		stand.add_child(model)
		model.setup(String(cid))
		model.skel.skeleton_updated.connect(_grab)
		for v in model.find_children("*", "VisualInstance3D", true, false):
			(v as VisualInstance3D).layers = LAYER
		faces_only = "faces" in sets and not "stills" in sets
		if "stills" in sets or faces_only:
			await _stills(String(cid))
		if "motion" in sets:
			await _motion(String(cid))
		stand.queue_free()
		stand = null
		model = null
		await _frames(2)
	print("REVIEW done")
	get_tree().quit()

func _process(dt: float) -> void:
	if model == null or stand == null:
		return
	var hv := Vector3(stand.velocity.x, 0, stand.velocity.z).move_toward(Vector3(_want_v.x, 0, _want_v.z), ACCEL * dt)
	if not stand.floor:   # a jump on the spot: up at 12 m/s under gravity 36, landing when it's falling as fast
		_vy -= 36.0 * dt
		if _vy < -12.0:
			stand.floor = true
			_vy = 0.0
	stand.velocity = Vector3(hv.x, _vy, hv.z)
	if _hold_body and hv.length() < 1.0:
		model.body_yaw = lerp_angle(model.body_yaw, 0.0, minf(1.0, dt * 4.0))
	if _csv:   # the pose drawn last frame (the skeleton updates after this)
		_row()
	model.tick(dt, stand)
	_t += dt

func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _secs(s: float) -> void:
	await _frames(maxi(1, roundi(s * 60.0)))

## back to standing, facing the front, eyes open
func _reset() -> void:
	model.stop_emote()
	stand.yaw = 0.0
	stand.pitch = 0.0
	stand.ads = false
	stand.crouching = false
	stand.downed = false
	stand.weapon = "fists"
	_want_v = Vector3.ZERO
	_hold_body = true
	model._combat = 0.0

func _shot(cid: String, shot: String, from: Vector3, to: Vector3) -> void:
	model._blink_t = maxf(model._blink_t, 1.0)   # no blink in the middle of a picture
	_aim(cam, from, to)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out_dir.path_join("%s_%s.png" % [cid, shot]))

## the middle of the face (between the eyes, or the head's middle), in the studio's space
func _face() -> Vector3:
	var eyes: Array[Vector3] = model.eye_points()
	if eyes.size() >= 2:
		return to_local((eyes[0] + eyes[1]) * 0.5)
	var hb: Array = model.head_ball()
	return to_local(hb[0] as Vector3)

## the pose as it's drawn: read while the skeleton updates, after the modifiers (the feet, the chest and head turn, the
## hands, the hair); read at any other time, a bone gives the clip's pose without them
var _pos := {}                   # bone -> where it is, in the stand's space (metres)
var _head_fwd := Vector3.BACK    # which way the face points, in the stand's space
func _grab() -> void:
	if model == null or stand == null:
		return
	var sk := model.skel
	var to_stand := stand.global_transform.affine_inverse() * sk.global_transform
	for b in TRACK:
		var i := sk.find_bone(b)
		if i >= 0:
			_pos[b] = to_stand * sk.get_bone_global_pose(i).origin
	var g := sk.get_bone_global_pose(model.head).basis.orthonormalized()
	_head_fwd = (to_stand.basis.orthonormalized() * (g * (sk.get_bone_global_rest(model.head).basis.orthonormalized().inverse() * Vector3(0, 0, 1)))).normalized()

func _head_pitch() -> float:
	return rad_to_deg(asin(clampf(_head_fwd.y, -1.0, 1.0)))

func _body(cid: String, shot: String) -> void:
	await _shot(cid, shot, Vector3(0, 1.08, 0) + Vector3(0, 0.22, 5.6) * near, Vector3(0, 1.08, 0))

func _close(cid: String, shot: String, turn := 0.0) -> void:
	var f := _face()
	await _shot(cid, shot, f + Vector3(sin(turn), 0.0, cos(turn)) * 1.45 + Vector3(0, -0.02, 0), f + Vector3(0, -0.06, 0))

func _stills(cid: String) -> void:
	_reset()
	await _secs(1.2)
	print("REVIEW %s standing: head pitch %.1f deg" % [cid, _head_pitch()])
	await _body(cid, "01_front")
	await _shot(cid, "02_side", Vector3(5.6, 1.3, 0), Vector3(0, 1.08, 0))
	await _shot(cid, "03_back", Vector3(0, 1.3, -5.6), Vector3(0, 1.08, 0))
	await _shot(cid, "04_three_q", Vector3(3.6, 1.5, 4.3), Vector3(0, 1.08, 0))
	await _close(cid, "05_face")
	await _close(cid, "06_face_left", 0.6)
	await _close(cid, "07_face_right", -0.6)
	model._blink_t = -0.07   # shut on the next frame
	await _frames(1)
	var f := _face()
	_aim(cam, f + Vector3(0, -0.02, 1.45), f + Vector3(0, -0.06, 0))
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out_dir.path_join("%s_08_face_blink.png" % cid))
	await _secs(0.4)
	if faces_only:
		return
	# the head turned and tipped (the chest and neck follow the aim)
	for look in [["09_look_left", 0.42, 0.0], ["10_look_right", -0.42, 0.0], ["11_look_up", 0.0, 0.7], ["12_look_down", 0.0, -0.7]]:
		stand.yaw = float(look[1])
		stand.pitch = float(look[2])
		await _secs(0.8)
		await _close(cid, String(look[0]))
	_reset()
	# the menu's poses and the pick celebrations, part way through
	var n := 13
	for pose in ["pose_happy_idle", "pose_bored", "pose_hand_hip", "cel_flex", "cel_arms_back", "cel_cheer", "cel_victory"]:
		model.emote(pose)
		await _secs(1.3)
		print("REVIEW %s %s: head pitch %.1f deg" % [cid, pose, _head_pitch()])
		await _body(cid, "%02d_%s" % [n, pose])
		await _close(cid, "%02d_%s_face" % [n, pose])
		n += 1
	_reset()
	await _secs(0.5)
	# moving: a walk, a run, a guard, a crouch, a crawl (three frames of each from three-quarters, one from the side)
	for mv in [["walk", Vector3(0, 0, 2.0)], ["run", Vector3(0, 0, 8.5)], ["guard", Vector3.ZERO], ["strafe", Vector3(-6.0, 0, 0)],
			["back", Vector3(0, 0, -6.0)], ["crouch", Vector3(0, 0, 2.5)], ["crawl", Vector3(0, 0, 1.2)], ["smg_run", Vector3(0, 0, 8.5)]]:
		_reset()
		var kind := String(mv[0])
		_want_v = mv[1]
		_hold_body = false
		stand.ads = kind in ["guard", "strafe", "back"]
		stand.crouching = kind == "crouch"
		stand.downed = kind == "crawl"
		stand.weapon = "mp5" if kind == "smg_run" else "fists"
		await _secs(1.1)
		for i in 3:
			await _shot(cid, "%02d_%s_%d" % [n, kind, i], Vector3(0, 1.0, 0) + Vector3(3.6, 0.5, 4.3) * near, Vector3(0, 1.0, 0))
			await _frames(7)
		await _shot(cid, "%02d_%s_side" % [n, kind], Vector3(0, 1.0, 0) + Vector3(5.6, 0.3, 0) * near, Vector3(0, 1.0, 0))
		await _shot(cid, "%02d_%s_rear" % [n, kind], Vector3(0, 1.0, 0) + Vector3(-3.0, 0.6, -4.6) * near, Vector3(0, 1.0, 0))
		n += 1
	_reset()
	await _secs(0.6)

## ---- the motion log
func _row() -> void:
	var cells := PackedStringArray(["%.4f" % _t, _label])
	for b in TRACK:
		var p: Vector3 = _pos.get(b, Vector3.ZERO)
		cells.append_array(["%.4f" % p.x, "%.4f" % p.y, "%.4f" % p.z])
	cells.append_array(["%.4f" % _head_fwd.x, "%.4f" % _head_fwd.y, "%.4f" % _head_fwd.z])
	_csv.store_line(",".join(cells))

func _seg(label: String, secs: float) -> void:
	_label = label
	await _secs(secs)

func _motion(cid: String) -> void:
	_reset()
	await _secs(1.0)
	_t = 0.0
	_csv = FileAccess.open(out_dir.path_join("%s_motion.csv" % cid), FileAccess.WRITE)
	var head := PackedStringArray(["t", "label"])
	for b in TRACK:
		head.append_array([b + "_x", b + "_y", b + "_z"])
	head.append_array(["headfwd_x", "headfwd_y", "headfwd_z"])
	_csv.store_line(",".join(head))
	await _seg("idle", 3.0)
	_hold_body = false
	_want_v = Vector3(0, 0, 2.0)
	await _seg("walk", 2.5)
	_want_v = Vector3(0, 0, 8.5)
	await _seg("run", 2.5)
	_want_v = Vector3.ZERO
	await _seg("stop", 1.5)
	_want_v = Vector3(0, 0, 8.5)
	await _seg("run_again", 1.2)
	_want_v = Vector3(8.5, 0, 0)   # a sharp turn at speed
	await _seg("turn_90", 1.5)
	_want_v = Vector3.ZERO
	await _seg("stop_2", 1.5)
	stand.yaw = 0.42               # look to the side, then back, standing
	await _seg("look_left", 1.0)
	stand.yaw = -0.42
	await _seg("look_right", 1.0)
	stand.yaw = 0.0
	stand.pitch = 0.6
	await _seg("look_up", 1.0)
	stand.pitch = -0.6
	await _seg("look_down", 1.0)
	stand.pitch = 0.0
	await _seg("look_ahead", 1.0)
	stand.ads = true               # squared up with fists: guard, side-steps, backpedal
	await _seg("guard", 1.5)
	_want_v = Vector3(-6.0, 0, 0)
	await _seg("strafe_right", 1.5)
	_want_v = Vector3(6.0, 0, 0)
	await _seg("strafe_left", 1.5)
	_want_v = Vector3(0, 0, -6.0)
	await _seg("backpedal", 1.5)
	_want_v = Vector3.ZERO
	await _seg("guard_stop", 1.2)
	stand.ads = false
	await _seg("guard_down", 1.5)
	stand.crouching = true
	await _seg("crouch", 1.5)
	_want_v = Vector3(0, 0, 2.5)
	await _seg("crouch_walk", 2.0)
	_want_v = Vector3.ZERO
	stand.crouching = false
	await _seg("stand_up", 1.5)
	stand.floor = false            # a standing jump, then a running one
	_vy = 12.0
	await _seg("jump", 1.6)
	_want_v = Vector3(0, 0, 8.5)
	await _seg("run_3", 1.2)
	stand.floor = false
	_vy = 12.0
	await _seg("jump_run", 1.6)
	_want_v = Vector3.ZERO
	await _seg("stop_3", 1.5)
	stand.weapon = "mp5"           # with a gun: the rifle set
	await _seg("gun_idle", 1.5)
	_want_v = Vector3(0, 0, 8.5)
	await _seg("gun_run", 2.0)
	_want_v = Vector3(-7.0, 0, 0)
	await _seg("gun_strafe", 1.5)
	_want_v = Vector3.ZERO
	await _seg("gun_stop", 1.5)
	stand.weapon = "fists"
	await _seg("gun_away", 1.5)
	stand.downed = true
	await _seg("down", 1.5)
	_want_v = Vector3(0, 0, 1.2)
	await _seg("crawl", 2.5)
	_want_v = Vector3.ZERO
	stand.downed = false
	await _seg("get_up", 2.0)
	_hold_body = true
	# the menu: each resting pose twice round its loop, then stepping out and each pick celebration into its pose
	for pose in ["pose_happy_idle", "pose_bored", "pose_hand_hip"]:
		model.emote(pose)
		await _seg(pose, model._len(pose) * 2.0 + 0.5)
		model.stop_emote()
		await _seg(pose + "_end", 1.0)
	for cel in ["cel_flex", "cel_arms_back", "cel_cheer", "cel_victory"]:
		model.emote(cel, "pose_hand_hip")
		await _seg(cel, model._len(cel) + 2.0)
		model.stop_emote()
		await _seg(cel + "_end", 1.0)
	for dance in ["dance_raise_roof", "cel_victory_idle_vegas"]:
		model.emote(dance)
		await _seg(dance, model._len(dance) * 2.0 + 0.5)
		model.stop_emote()
		await _seg(dance + "_end", 1.0)
	await _seg("idle_long", 12.0)   # the standing clip round its loop, blinks and all
	_csv = null
	_label = ""
	_reset()
