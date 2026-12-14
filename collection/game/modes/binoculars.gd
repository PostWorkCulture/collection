extends Node3D
## Hide & Seek: binoculars (Pete, 12 Dec: "give all seekers binoculars"; 13 Dec: "Give Binoculars to both hiders and
## seekers"). hide_mode.gd gives everyone a pair as the match starts and takes them back at its end. They hang on the
## chest; held up, both hands bring them to the eyes. A seeker's right click with them up tags the hider it sees
## (hide_mode.gd tag_look).
## They are a weapon of their own (Pete, 14 Dec: "Binoculars in hide and seek should be a separate weapon you can flick
## to and use"): fighter.gd's slot "binos", taken with 2 (no guns in this mode), the wheel or RB, or Q (the d-pad's
## left) to flick to them and back. In that slot they're in both hands in front of the chest; otherwise they hang.
## - You: with them in hand, hold aim (right click) to look through them: the view closes to two round lenses and
##   zooms 4x, and the wheel or the d-pad up and down zooms 2x to 6x a notch at a time, as the snipers do. Over the
##   shoulder the view goes to the eyes while they're up. Nothing to swing or throw with them in hand.
## - Bots: a seeker with nobody in sight stops now and then, takes them and looks round (bot_brain.gd "glass"); held
##   up, it sees SIGHT_K times further, in a narrow cone ahead.

const Sfx := preload("res://audio/sfx.gd")

const ZOOM_MIN := 2
const ZOOM_MAX := 6
const ZOOM_START := 4
const UP_T := 0.22         # seconds to bring them up (or down)
const SIGHT_K := 1.7       # a bot sees this much further with them up
const CONE := 0.93         # in this cone ahead (cos of about 21 degrees)
const SIZE := 1.6        # the model's scale (made at real size; the characters are cartoony)

var f: Node                # the fighter
var want := false          # held up (a bot's brain; yours is aim held with them in hand)
var hold_k := 0.0          # 0 hanging on the chest, 1 in both hands (their slot)
var up_k := 0.0            # 0 down, 1 at the eyes
var zoom := ZOOM_START
var zoom_shown := float(ZOOM_START)
var looks := 0             # (the checks) times they came up
var _model: Node3D
var _was_up := false

static var _mesh: ArrayMesh

func setup(fighter: Node) -> void:
	f = fighter
	name = "Binoculars"
	_model = MeshInstance3D.new()
	(_model as MeshInstance3D).mesh = mesh()
	(_model as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	(_model as MeshInstance3D).gi_mode = GeometryInstance3D.GI_MODE_DYNAMIC
	_model.top_level = true
	_model.scale = Vector3.ONE * SIZE
	add_child(_model)

## up enough to look through
func up() -> bool:
	return up_k > 0.6

## they can come up: alive, on your feet or flat, not on a ladder or a zip or stunned
func can_use() -> bool:
	return f != null and f.alive and not f.downed and not f.on_ladder and not f.zip_ride and f.daze_t <= 0.0

## the view's magnification while they're up (fighter.gd _update_view), 0 when they're down
func view_x() -> float:
	return zoom_shown if up() else 0.0

## one notch in (+1) or out (-1)
func step(d: int) -> void:
	var was := zoom
	zoom = clampi(zoom + d, ZOOM_MIN, ZOOM_MAX)
	if zoom != was:
		Sfx.play_ui(f, "ui_move", -4.0, 0.9 + 0.06 * zoom)

func _process(dt: float) -> void:
	if f == null or not is_instance_valid(f):
		return
	if f.is_player and not f.autopilot:   # (aim held, or on with Aim toggle; read here, as in_aim is only good in the tick)
		want = (f._aim_on if Settings.aim_toggle else Input.is_action_pressed("aim")) \
			and (Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or f.force_input)
	var held: bool = f.slot == "binos" and can_use()
	hold_k = move_toward(hold_k, 1.0 if held else 0.0, dt / UP_T)
	var go := want and held and hold_k > 0.5
	up_k = move_toward(up_k, 1.0 if go else 0.0, dt / UP_T)
	zoom_shown = lerpf(zoom_shown, float(zoom), minf(1.0, dt * 16.0)) if up() else float(zoom)
	if up() != _was_up:
		_was_up = up()
		if _was_up:
			looks += 1
			if f.is_player:
				Sfx.play_ui(f, "crouch", -14.0, 1.4)
	_place()

## hanging on the chest, held ready in both hands in front of it, at the eyes, or part way
func _place() -> void:
	var m: Node3D = f.model
	if m == null:
		_model.visible = false
		return
	var ab: Basis = f.global_transform.basis.orthonormalized() * Basis(Vector3.UP, float(m.body_yaw))
	var fw := ab.z
	var chest: Vector3 = m.bone_world("Spine2") + fw * 0.17 + Vector3.DOWN * 0.1
	# hanging: the eyepieces up and the lenses down, tipped out a little from the chest
	var hang := Transform3D(Basis.looking_at(Vector3.DOWN * 0.9 - fw * 0.35, fw), chest)
	# ready: out in front of the chest at arm's length, pointing ahead and down, where the aim turns
	var aim: Vector3 = f.aim_forward()
	var flat := Vector3(aim.x, 0.0, aim.z).normalized() if Vector2(aim.x, aim.z).length() > 0.01 else fw
	var low := Transform3D(Basis.looking_at((flat + Vector3.DOWN * 0.55).normalized(), Vector3.UP),
		m.bone_world("Spine2") + flat * 0.36 + Vector3.DOWN * 0.02)
	var head: Array = m.head_ball()
	var eyes: Vector3 = (head[0] as Vector3) + Vector3.DOWN * float(head[1]) * 0.1 + aim * (float(head[1]) + 0.07)
	var held := Transform3D(Basis.looking_at(aim, Vector3.UP), eyes)
	var kh := hold_k * hold_k * (3.0 - 2.0 * hold_k)
	var k := up_k * up_k * (3.0 - 2.0 * up_k)
	_model.global_transform = hang.interpolate_with(low, kh).interpolate_with(held, k)
	_model.scale = Vector3.ONE * SIZE
	# yours at your eyes: the lenses are drawn on the screen instead (hud.gd), and in first person your body isn't there
	# (the first-person pair is the one in your view's hands: weapon_model.gd "binos")
	_model.visible = f.alive and not (f.is_player and (k > 0.5 or f.first_person()))

## both hands on them while they're in hand (fighter.gd _hold_in_hand): [right palm, left palm, weight], the palms on the
## outsides of the barrels (looking_at keeps +x to the right of the way they point)
func hands() -> Array:
	var t := _model.global_transform.orthonormalized()
	var side := t.basis.x * 0.068 * SIZE
	var at := t.origin + t.basis.z * 0.005 * SIZE - t.basis.y * 0.012 * SIZE
	return [at + side, at - side, clampf(hold_k * 1.6, 0.0, 1.0)]

## a bot with them up sees further, in a narrow cone (bot_brain.gd)
func sees_far(eye: Vector3, at: Vector3, near: float) -> bool:
	if not up():
		return false
	var d := at - eye
	return d.length() <= near * SIGHT_K and d.normalized().dot(f.aim_forward()) >= CONE

## the pair, at real size: two barrels with red bands, round lenses, rubber eyecups, a bridge with a focus wheel
## (one mesh, four finishes; made once)
static func mesh() -> ArrayMesh:
	if _mesh != null:
		return _mesh
	var rubber := StandardMaterial3D.new()
	rubber.albedo_color = Color(0.16, 0.17, 0.19)
	rubber.roughness = 0.75
	rubber.rim_enabled = true
	rubber.rim = 0.4
	var band := StandardMaterial3D.new()
	band.albedo_color = Color(0.84, 0.11, 0.09)
	band.roughness = 0.45
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color(0.72, 0.73, 0.76)
	metal.metallic = 0.85
	metal.roughness = 0.3
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.25, 0.5, 0.75)
	glass.metallic = 0.6
	glass.roughness = 0.08
	glass.emission_enabled = true
	glass.emission = Color(0.2, 0.45, 0.8)
	glass.emission_energy_multiplier = 0.35
	var eye_glass := StandardMaterial3D.new()   # (the eyepieces dark, so the pair in your hands doesn't read as looking back at you)
	eye_glass.albedo_color = Color(0.05, 0.07, 0.1)
	eye_glass.metallic = 0.5
	eye_glass.roughness = 0.1
	var parts := {rubber: [], band: [], metal: [], glass: [], eye_glass: []}
	var along := Basis(Vector3.RIGHT, PI * 0.5)   # a cylinder's axis (Y) laid along -Z, the way they look
	var across := Basis(Vector3.FORWARD, PI * 0.5)
	for sx in [-1.0, 1.0]:
		var x: float = sx * 0.036
		parts[rubber].append([_cyl(0.029, 0.031, 0.1), Transform3D(along, Vector3(x, 0, -0.005))])          # barrel
		parts[rubber].append([_cyl(0.034, 0.032, 0.028), Transform3D(along, Vector3(x, 0, -0.068))])        # objective
		parts[band].append([_cyl(0.0325, 0.0325, 0.012), Transform3D(along, Vector3(x, 0, -0.032))])        # red band
		parts[metal].append([_cyl(0.035, 0.035, 0.004), Transform3D(along, Vector3(x, 0, -0.083))])         # front rim
		parts[glass].append([_cyl(0.029, 0.029, 0.004), Transform3D(along, Vector3(x, 0, -0.082))])         # lens
		parts[rubber].append([_cyl(0.021, 0.023, 0.026), Transform3D(along, Vector3(x * 0.95, 0, 0.056))])  # eyecup
		parts[eye_glass].append([_cyl(0.013, 0.013, 0.003), Transform3D(along, Vector3(x * 0.95, 0, 0.069))])   # eyepiece
	parts[metal].append([_cyl(0.011, 0.011, 0.046), Transform3D(across, Vector3(0, 0.008, 0.02))])         # bridge
	parts[band].append([_cyl(0.015, 0.015, 0.016), Transform3D(across, Vector3(0, 0.014, 0.02))])          # focus wheel
	parts[metal].append([_cyl(0.009, 0.009, 0.05), Transform3D(across, Vector3(0, 0.004, -0.045))])        # front hinge
	_mesh = ArrayMesh.new()
	for mat in parts:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for p in parts[mat]:
			st.append_from(p[0], 0, p[1])
		_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, st.commit_to_arrays())
		_mesh.surface_set_material(_mesh.get_surface_count() - 1, mat)
	return _mesh

static func _cyl(top: float, bottom: float, h: float) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = h
	c.radial_segments = 20
	c.rings = 1
	return c
