extends SubViewport
## Your character's face for the HUD's health pill (AAA phase 6, HUD "Broadcast" with "Collectible" health, Pete 1 Dec):
## a small picture of your own character model, head and shoulders, lit like the character select studio. It's
## rendered in its own little world for a moment while the model settles into its idle, then frozen, so it costs
## nothing during the match. hud.gd shows it in a round frame.

const Studio := preload("res://ui/studio.gd")
const CharacterModel := preload("res://characters/character_model.gd")
const PX := 128
const FRAMES := 24     # how long it renders before it freezes

var ok := false        # false: there's no model for this character (the HUD shows their initial instead)
var _studio: Node3D
var _stand: Node3D
var _model: Node3D
var _cam: Camera3D
var _n := 0

func build(cid: String) -> void:
	size = Vector2i(PX, PX)
	own_world_3d = true
	transparent_bg = true
	msaa_3d = Viewport.MSAA_4X
	render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_studio = Studio.new()
	add_child(_studio)
	var sm: Array = _studio._character(cid, Vector3.ZERO)
	if sm.is_empty():
		render_target_update_mode = SubViewport.UPDATE_DISABLED
		return
	ok = true
	_stand = sm[0]
	_model = sm[1]
	_stand.yaw = 0.35   # a three-quarter view (yaw 0 faces +z, the camera)
	_model.body_yaw = 0.35
	var key: SpotLight3D = _studio._spot(Color(1.0, 0.95, 0.88), 14.0, 30.0, false)
	var rim: SpotLight3D = _studio._spot(Color(0.82, 0.88, 1.0), 8.0, 30.0, false)
	_studio._aim(key, Vector3(1.3, 2.9, 2.2), Vector3(0, 1.6, 0))
	_studio._aim(rim, Vector3(-1.0, 2.6, -1.8), Vector3(0, 1.7, 0))
	_cam = Camera3D.new()
	_cam.fov = 30.0
	_cam.near = 0.05
	_cam.far = 10.0
	_cam.cull_mask = Studio.LAYER
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.65, 0.67, 0.74)
	env.ambient_light_energy = 0.35
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	_cam.environment = env
	_studio.add_child(_cam)
	_cam.current = true

func _process(dt: float) -> void:
	if not ok or _n > FRAMES:
		return
	_n += 1
	(_model as CharacterModel).tick(maxf(dt, 1.0 / 60.0), _stand)
	# frame the head: from the front, a little above, the head and a bit of the shoulders
	var hb: Array = (_model as CharacterModel).head_ball()
	var c: Vector3 = hb[0]
	var r: float = hb[1]
	_cam.global_position = c + Vector3(0.0, r * 0.25, r * 5.2)
	_cam.look_at(c - Vector3(0.0, r * 0.35, 0.0), Vector3.UP)
	if _n > FRAMES:
		render_target_update_mode = SubViewport.UPDATE_DISABLED   # keep the last picture
		_studio.process_mode = Node.PROCESS_MODE_DISABLED
