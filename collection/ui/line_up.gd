extends Node3D
## Character select's 3D line-up (AAA phase 6; Pete, 25 Nov: character select with a 3D line-up). All ten of the cast
## stand in a row in a dark studio of their own. The one you're on steps forward into the light and strikes a pose,
## and the camera glides along the row to them. The studio is far under the house and on its own render layer, seen
## only by its own camera and lit only by its own lights, so nothing of the Mansion (or its sun) shows in it.
## main.gd builds it while the game loads (when the start screen will show), shows it from the menu's character
## select and frees it on Play.

const CharacterModel := preload("res://characters/character_model.gd")
const LAYER := 1 << 19             # render layer 20: only the line-up's camera and lights see it
const AT := Vector3(0, -300, 0)    # where the studio is
const GAP := 1.8                   # metres between characters
const STEP := 0.6                  # how far the chosen one steps forward
const SHIFT := 0.62                # the camera sits this far left of the chosen one, so they stand right of the text
const IDLE_POSES := ["", "pose_happy_idle", "pose_bored", "pose_hand_hip"]   # the rest of the row, each its own way
const PICK_CELS := ["cel_flex", "cel_arms_back", "cel_cheer"]
const PICK_POSES := ["pose_hand_hip", "pose_happy_idle"]

## what a character model reads from its fighter each frame, for one standing in the line-up
class Stand extends Node3D:
	var yaw := 0.0
	var pitch := 0.0
	var velocity := Vector3.ZERO
	var ads := false
	var alive := true
	var downed := false
	var crouching := false
	var on_ladder := false
	var ladder_n := Vector3.ZERO
	var ladder_rungs := 0.0
	func is_on_floor() -> bool:
		return true
	func current_weapon() -> String:
		return "fists"
	func get_rid() -> RID:
		return RID()

var cam: Camera3D
var running := false
var ids: PackedStringArray = []
var sel := 0
var _stands: Array = []
var _models: Array = []
var _idle: Array = []      # each one's pose while they aren't chosen
var _cam_x := 0.0
var _pick_t := -1.0        # seconds since the chosen one arrived at the front (their pose starts a moment after)
var _key: SpotLight3D
var _rim: SpotLight3D
var _wash: SpotLight3D
var _pool: SpotLight3D

func build(cast: Array) -> void:
	position = AT
	_stage()
	for i in cast.size():
		var cid := String(cast[i][0]).to_lower().replace(" ", "")
		if not CharacterModel.exists(cid):
			continue
		ids.append(cid)
		var s := Stand.new()
		s.position = Vector3(float(ids.size() - 1) * GAP, 0, 0)
		add_child(s)
		var m := CharacterModel.new()
		s.add_child(m)
		m.setup(cid)
		for v in m.find_children("*", "VisualInstance3D", true, false):
			(v as VisualInstance3D).layers = LAYER
		_stands.append(s)
		_models.append(m)
		_idle.append(IDLE_POSES.pick_random())
	stop()

func _stage() -> void:
	var mid := 4.5 * GAP
	var floor_mat := StandardMaterial3D.new()
	floor_mat.albedo_color = Color(0.07, 0.07, 0.074)
	floor_mat.roughness = 0.3
	_mesh(_plane(Vector2(80, 40)), floor_mat, Vector3(mid, 0, 0), Vector3.ZERO)
	var wall_mat := StandardMaterial3D.new()
	wall_mat.albedo_color = Color(0.11, 0.105, 0.1)
	wall_mat.roughness = 0.92
	_mesh(_plane(Vector2(80, 16)), wall_mat, Vector3(mid, 8, -6.5), Vector3(PI * 0.5, 0, 0))
	# the light: a warm key from above and in front, a cool rim from behind, a soft pool on the floor and a warm wash on
	# the wall behind (all following the chosen one); a little fill over the whole row so the others read in the dark
	# (energies are high because the light falls off with the square of the distance)
	_key = _spot(Color(1.0, 0.95, 0.88), 20.0, 22.0, true)
	_rim = _spot(Color(0.82, 0.88, 1.0), 9.0, 18.0, false)
	_pool = _spot(Color(1.0, 0.93, 0.82), 12.0, 26.0, false)
	_wash = _spot(Color(1.0, 0.8, 0.52), 14.0, 44.0, false)
	var fill := OmniLight3D.new()
	fill.light_color = Color(0.78, 0.82, 0.9)
	fill.light_energy = 1.8
	fill.omni_range = 26.0
	fill.omni_attenuation = 0.6
	fill.light_cull_mask = LAYER
	fill.layers = LAYER   # (the camera only draws lights on its layer too)
	fill.position = Vector3(mid, 5.0, 6.0)
	add_child(fill)
	cam = Camera3D.new()
	cam.fov = 36.0
	cam.near = 0.1
	cam.far = 60.0
	cam.cull_mask = LAYER
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.008, 0.008, 0.01)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.6, 0.63, 0.7)
	env.ambient_light_energy = 0.14
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.ssr_enabled = true   # the glossy floor reflects them
	env.ssr_max_steps = 48
	env.ssao_enabled = true
	env.ssao_intensity = 1.4
	env.glow_enabled = true
	env.glow_intensity = 0.35
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 1.5
	env.fog_enabled = true
	env.fog_light_color = Color(0.008, 0.008, 0.01)
	env.fog_density = 0.03
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.06
	env.adjustment_brightness = clampf(float(Settings.brightness) / 100.0, 0.5, 1.5)
	cam.environment = env
	var attr := CameraAttributesPractical.new()
	attr.dof_blur_far_enabled = true
	attr.dof_blur_far_distance = 8.0
	attr.dof_blur_far_transition = 5.0
	attr.dof_blur_amount = 0.05
	cam.attributes = attr
	add_child(cam)

func _plane(size: Vector2) -> PlaneMesh:
	var p := PlaneMesh.new()
	p.size = size
	return p

func _mesh(mesh: Mesh, mat: Material, at: Vector3, rot: Vector3) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.layers = LAYER
	mi.position = at
	mi.rotation = rot
	add_child(mi)

func _spot(col: Color, energy: float, angle: float, shadow: bool) -> SpotLight3D:
	var l := SpotLight3D.new()
	l.light_color = col
	l.light_energy = energy
	l.spot_angle = angle
	l.spot_angle_attenuation = 1.6
	l.spot_range = 14.0
	l.spot_attenuation = 0.8
	l.shadow_enabled = shadow
	l.shadow_blur = 1.5
	l.light_cull_mask = LAYER
	l.layers = LAYER
	l.light_specular = 0.6
	add_child(l)
	return l

## open on character i (the start screen's character select)
func show_at(i: int) -> void:
	process_mode = Node.PROCESS_MODE_INHERIT
	visible = true
	running = true
	sel = clampi(i, 0, ids.size() - 1)
	_cam_x = sel * GAP
	for j in _stands.size():
		(_stands[j] as Stand).position.z = STEP if j == sel else 0.0
		if j != sel:
			_rest(j)
	(_models[sel] as CharacterModel).stop_emote()
	_pick_t = -1.0   # their pose starts on the first frame
	_place(0.0)
	cam.current = true

## the chosen one: the old one steps back into the row, the new one steps out
func pick(i: int) -> void:
	if i == sel or ids.is_empty():
		return
	_rest(sel)
	sel = clampi(i, 0, ids.size() - 1)
	var m: CharacterModel = _models[sel]
	m.stop_emote()
	_pick_t = -1.0

func _rest(j: int) -> void:
	var m: CharacterModel = _models[j]
	m.stop_emote()
	if _idle[j] != "":
		m.emote(_idle[j])

func stop() -> void:
	running = false
	visible = false
	if cam:
		cam.current = false
	process_mode = Node.PROCESS_MODE_DISABLED   # its animation trees stop too

func _process(dt: float) -> void:
	if running:
		_place(dt)

func _place(dt: float) -> void:
	var x := float(sel) * GAP
	_cam_x = lerpf(_cam_x, x, 1.0 - exp(-dt * 4.5)) if dt > 0.0 else x
	cam.position = Vector3(_cam_x - SHIFT, 1.42, 5.4)
	cam.look_at(to_global(Vector3(_cam_x - SHIFT, 1.12, 0.0)), Vector3.UP)
	var lx := _cam_x
	_key.position = Vector3(lx + 1.6, 4.4, 3.6)
	_key.look_at(to_global(Vector3(lx, 1.1, STEP)), Vector3.UP)
	_rim.position = Vector3(lx - 0.9, 4.0, -2.6)
	_rim.look_at(to_global(Vector3(lx, 1.5, STEP)), Vector3.UP)
	_pool.position = Vector3(lx, 6.0, STEP + 0.2)
	_pool.look_at(to_global(Vector3(lx, 0.0, STEP)), Vector3.FORWARD)
	_wash.position = Vector3(lx + 0.4, 0.2, -2.4)
	_wash.look_at(to_global(Vector3(lx + 0.4, 3.2, -6.5)), Vector3.UP)
	for j in _stands.size():
		var s: Stand = _stands[j]
		var m: CharacterModel = _models[j]
		var want := STEP if j == sel else 0.0
		var z := move_toward(s.position.z, want, dt * 1.3)
		# stepping out they walk; stepping back they ease back without turning round
		s.velocity = Vector3(0, 0, (z - s.position.z) / dt) if dt > 0.0 and z > s.position.z else Vector3.ZERO
		s.position.z = z
		# each turns a little towards the camera
		var to_cam := cam.position - s.position
		s.yaw = atan2(to_cam.x, to_cam.z) * (0.55 if j == sel else 0.35)
		if s.velocity == Vector3.ZERO:
			m.body_yaw = lerp_angle(m.body_yaw, s.yaw, minf(1.0, dt * 4.0))
		if dt > 0.0:
			m.tick(dt, s)
	if dt > 0.0 and _pick_t < 0.0 and absf((_stands[sel] as Stand).position.z - STEP) < 0.01:
		_pick_t = 0.0
		(_models[sel] as CharacterModel).emote(PICK_CELS.pick_random(), PICK_POSES.pick_random())
