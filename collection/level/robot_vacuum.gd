extends Node3D
## A robot vacuum (Pete, 8 Dec: "make maps feel alive", the rest of the review): it potters round the Mansion's ground
## floor, humming, at a slow crawl. It bumps into furniture, walls, stair steps and people's feet, backs off and turns
## away, and never drives off an edge (the pool, a step down). A look only: it isn't solid, can't be shot, and bots
## don't see it. How: two short rays a tenth of a second (its bumper and the floor just ahead), nothing else.

const Sfx := preload("res://audio/sfx.gd")
const Materials := preload("res://level/materials.gd")

const SPEED := 0.32          # m/s
const R := 0.21              # its radius
const FEEL := 0.1            # how far past its edge the bumper feels
const TURN_SPEED := 1.9      # rad/s
const START := Vector3(-3.0, 0.0, 6.0)   # the grand hall
const MASK := 1 | 2 | 4      # the house, and people standing or down (fighter.gd LAYER_*)

var bumps := 0               # (the checks)
var cliffs := 0
var travelled := 0.0
var _yaw := 0.0
var _st := 0                 # 0 driving, 1 backing off, 2 turning
var _st_t := 0.0
var _turn := 0.0
var _check_t := 0.0
var _floor := 0.0
var _last := Vector3.ZERO
var _still_t := 0.0
var _brush: Node3D
var _led: StandardMaterial3D
var _rng := RandomNumberGenerator.new()

func build() -> void:
	name = "RobotVacuum"
	_rng.seed = 11
	_make_look()
	position = START
	_floor = START.y
	_last = START
	_yaw = 1.2
	rotation.y = _yaw
	var hum := Sfx.looping(self, "vacuum_hum", -19.0, 8.0)
	if hum:
		hum.position.y = 0.06
		hum.play()

func _fwd() -> Vector3:
	return Vector3(sin(_yaw), 0.0, cos(_yaw))

func _physics_process(dt: float) -> void:
	if not is_inside_tree():
		return
	if _brush:
		_brush.rotation.y -= dt * 14.0
	match _st:
		0:
			_check_t -= dt
			if _check_t <= 0.0:
				_check_t = 0.1
				var why := _blocked()
				if why != "":
					if why == "bump":
						bumps += 1
						Sfx.play(self, "vacuum_bump", global_position + Vector3.UP * 0.06, -12.0, 1.0, 9.0, 0.08)
					else:
						cliffs += 1
					_st = 1
					_st_t = 0.3
					var side := 1.0 if _rng.randf() < 0.5 else -1.0
					_turn = side * _rng.randf_range(1.4, 2.9)
					return
			position += _fwd() * SPEED * dt
			travelled += SPEED * dt
			_follow_floor()
		1:   # back off a little
			_st_t -= dt
			position -= _fwd() * SPEED * 0.6 * dt
			_follow_floor()
			if _st_t <= 0.0:
				_st = 2
		2:   # turn away
			var step := signf(_turn) * minf(absf(_turn), TURN_SPEED * dt)
			_yaw += step
			_turn -= step
			rotation.y = _yaw
			if absf(_turn) < 0.001:
				_st = 0
				_check_t = 0.0
	# stuck somewhere (wedged in a corner): a fresh direction
	_still_t += dt
	if _still_t > 6.0:
		if position.distance_to(_last) < 0.15 and _st == 0:
			_st = 2
			_turn = _rng.randf_range(2.0, 3.6)
		_last = position
		_still_t = 0.0
	_led.emission_energy_multiplier = 1.4 + Materials.glow_lift(_led.emission) + 0.8 * sin(Time.get_ticks_msec() / 1000.0 * 2.4)

## "bump" (something in the way), "edge" (no floor just ahead, or a step), or "" (clear)
func _blocked() -> String:
	var space := get_world_3d().direct_space_state
	var p := global_position + Vector3.UP * 0.05
	for a in [0.0, 0.6, -0.6]:
		var d := Vector3(sin(_yaw + a), 0.0, cos(_yaw + a))
		var q := PhysicsRayQueryParameters3D.create(p, p + d * (R + FEEL), MASK)
		if not space.intersect_ray(q).is_empty():
			return "bump"
	var ahead := global_position + _fwd() * (R + 0.06)
	var q2 := PhysicsRayQueryParameters3D.create(ahead + Vector3.UP * 0.25, ahead + Vector3.DOWN * 0.3, 1)
	var hit := space.intersect_ray(q2)
	if hit.is_empty() or absf(float(hit.position.y) - _floor) > 0.035:
		return "edge"
	return ""

## sits on the floor under it (rugs included)
func _follow_floor() -> void:
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 0.2, global_position + Vector3.DOWN * 0.3, 1)
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		position = START   # (never: off the floor somehow; start again)
		_floor = START.y
		return
	_floor = float(hit.position.y)
	position.y = _floor

## a round charcoal robot, a grey bumper band round it, a sensor turret at the back, a glowing green button, a side
## brush spinning under its front corner (0.42 m across, 9 cm high: forward is +z)
func _make_look() -> void:
	var shell := StandardMaterial3D.new()
	shell.albedo_color = Color("#2d3138")
	shell.roughness = 0.25
	shell.metallic_specular = 0.7
	var top := StandardMaterial3D.new()
	top.albedo_color = Color("#16181c")
	top.roughness = 0.12
	top.metallic_specular = 0.9
	var bumper := StandardMaterial3D.new()
	bumper.albedo_color = Color("#9aa1ab")
	bumper.roughness = 0.45
	_led = StandardMaterial3D.new()
	_led.albedo_color = Color("#6dffa6")
	_led.emission_enabled = true
	_led.emission = Color("#3dff88")
	_led.emission_energy_multiplier = 1.6 + Materials.glow_lift(_led.emission)   # (G1: glows as before over the 1.8 threshold)
	var bristle := StandardMaterial3D.new()
	bristle.albedo_color = Color("#3a6fd8")
	bristle.roughness = 0.8
	_part(_cyl(R, R * 0.97, 0.07, 40), shell, Vector3(0, 0.043, 0))
	_part(_cyl(R * 0.9, R * 0.9, 0.006, 40), top, Vector3(0, 0.081, 0))
	_part(_cyl(R + 0.006, R + 0.006, 0.042, 40), bumper, Vector3(0, 0.036, 0))
	_part(_cyl(0.048, 0.05, 0.03, 24), top, Vector3(0, 0.098, -0.09))           # the sensor turret
	_part(_cyl(0.05, 0.05, 0.004, 24), shell, Vector3(0, 0.114, -0.09))
	_part(_cyl(0.026, 0.026, 0.006, 20), _led, Vector3(0, 0.085, 0.07))         # the button
	_brush = Node3D.new()
	_brush.position = Vector3(0.15, 0.008, 0.15)
	add_child(_brush)
	for k in 3:
		var b := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.006, 0.004, 0.085)
		b.mesh = bm
		b.material_override = bristle
		b.rotation.y = k * TAU / 3.0
		b.position = Vector3(sin(k * TAU / 3.0), 0, cos(k * TAU / 3.0)) * 0.04
		b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_brush.add_child(b)

func _cyl(r_top: float, r_bot: float, h: float, seg: int) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = r_top
	c.bottom_radius = r_bot
	c.height = h
	c.radial_segments = seg
	c.rings = 1
	return c

func _part(mesh: Mesh, mat: Material, at: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = at
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(mi)
	return mi
