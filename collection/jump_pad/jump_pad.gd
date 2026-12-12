extends Node3D
## A small round jump pad (Pete, 4 Dec: "In terms of the jump up use a small pastel yellow round jump pad", in the
## Valley barn where its loft ladder was; made to be placed on any map). Step on it and it throws you up in a short
## arc that sets you down on `land` (global; set it before adding the pad), or with no landing straight up `rise`
## metres. A cream rim round a soft pastel yellow cushion with a lighter middle; it squashes and glows when it fires.
##   var p := JumpPad.new()
##   p.land = loft_spot
##   parent.add_child(p)
##   p.global_position = foot
## Fighters are found by their bodies (an area on fighter.gd's LAYER_BODY), so the pad needs nothing from the match.

const Sfx := preload("res://audio/sfx.gd")

const GRAV := 36.0          # fighter.gd: going up; 1.2 x coming down
const R := 0.75             # the cushion's radius
const RIM := 0.1            # the rim round it
const H := 0.16             # how high it stands (a step: walked onto)
const OVER := 1.0           # the arc's top, above the higher end
const BODY_LAYER := 2       # fighter.gd LAYER_BODY
const YELLOW := Color("#ffd75e")
const YELLOW_LIGHT := Color("#ffe89a")
const CREAM := Color("#fbf6ea")

var land := Vector3.INF     # where it sets you down (global), or INF: straight up
var rise := 5.0             # with no landing: how high
var fires := 0              # (the checks)
var _cushion: Node3D
var _glow: Array[StandardMaterial3D] = []
var _area: Area3D
var _k := 0.0
var _fly := {}              # fighter instance id: {f, t, p0, vh, T}
var _cool := {}             # fighter instance id: seconds before it fires for them again

## (12 Dec) a new match in the same world (collection_game.reset_match calls the "match_reset" group): nobody in the air
func reset_match() -> void:
	_fly.clear()
	_cool.clear()
	_k = 0.0

func _ready() -> void:
	add_to_group("match_reset")
	name = "JumpPad"
	var rim := _cyl(R + RIM, R + RIM + 0.03, H * 0.75, CREAM, false)
	rim.position.y = H * 0.375
	add_child(rim)
	_cushion = Node3D.new()
	_cushion.position.y = H * 0.75
	_cushion.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON   # (5 Dec) its squash drawn between ticks
	add_child(_cushion)
	_cushion.reset_physics_interpolation()
	var pad := _cyl(R - 0.04, R, H * 0.3, YELLOW, true)
	pad.position.y = H * 0.15
	_cushion.add_child(pad)
	var mid := _cyl(R * 0.55, R * 0.58, H * 0.3 + 0.012, YELLOW_LIGHT, true)
	mid.position.y = H * 0.15
	_cushion.add_child(mid)
	# solid underfoot (a step: walked straight onto)
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = R + RIM
	sh.height = H
	cs.shape = sh
	cs.position.y = H * 0.5
	body.add_child(cs)
	add_child(body)
	# who's standing on it
	_area = Area3D.new()
	_area.collision_layer = 0
	_area.collision_mask = BODY_LAYER
	_area.monitorable = false
	var acs := CollisionShape3D.new()
	var ash := CylinderShape3D.new()
	ash.radius = R
	ash.height = 0.6
	acs.shape = ash
	acs.position.y = H + 0.3
	_area.add_child(acs)
	add_child(_area)

func _cyl(top: float, bottom: float, h: float, c: Color, glows: bool) -> MeshInstance3D:
	var cm := CylinderMesh.new()
	cm.top_radius = top
	cm.bottom_radius = bottom
	cm.height = h
	cm.radial_segments = 40
	cm.rings = 1
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.6
	if glows:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = 0.06
		_glow.append(m)
	var mi := MeshInstance3D.new()
	mi.mesh = cm
	mi.material_override = m
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	return mi

func _physics_process(dt: float) -> void:
	_k = maxf(0.0, _k - dt * 3.0)
	var sq := 1.0 - 0.45 * sin(_k * PI)
	_cushion.scale = Vector3(1.0 + (1.0 - sq) * 0.25, sq, 1.0 + (1.0 - sq) * 0.25)
	for m in _glow:
		m.emission_energy_multiplier = 0.06 + _k * 0.9
	for id in _cool.keys():
		_cool[id] = float(_cool[id]) - dt
		if float(_cool[id]) <= 0.0:
			_cool.erase(id)
	for id in _fly.keys():
		_fly_step(id, _fly[id], dt)
	for b in _area.get_overlapping_bodies():
		if not ("air_jumps" in b) or not b.alive or b.downed or b.ride >= 0 or not b.is_on_floor():
			continue
		var id: int = b.get_instance_id()
		if _cool.has(id) or _fly.has(id):
			continue
		_fire(b)

func _fire(f: Node) -> void:
	var p: Vector3 = f.global_position
	var id: int = f.get_instance_id()
	_cool[id] = 0.6
	_k = 1.0
	fires += 1
	f.air_jumps = 0
	if land == Vector3.INF:
		f.velocity.y = sqrt(2.0 * GRAV * rise)
		f.air_jumps = 1
	else:
		var apex := maxf(p.y, land.y) + OVER
		var vy := sqrt(2.0 * GRAV * (apex - p.y))
		var T := vy / GRAV + sqrt(2.0 * (apex - land.y) / (GRAV * 1.2))
		var vh := Vector3(land.x - p.x, 0, land.z - p.z) / T
		f.velocity = Vector3(vh.x, vy, vh.z)
		_fly[id] = {"f": f, "t": 0.0, "p0": p, "vh": vh, "T": T}
	Sfx.play(self, "pad_boing", p, -1.0, 1.0, 20.0, 0.04)   # (Pete, 10 Dec: "a better boing sound")

## in the air off the pad: carried along the arc (the air steering would otherwise slow you to a stop), until you land
func _fly_step(id: int, s: Dictionary, dt: float) -> void:
	var f: Node = s.f
	if not is_instance_valid(f):
		_fly.erase(id)
		return
	s.t = float(s.t) + dt
	var t: float = s.t
	if (t > 0.2 and f.is_on_floor()) or t > float(s.T) + 1.0 or f.downed or not f.alive:
		_fly.erase(id)
		f.air_jumps = 1
		return
	var vh: Vector3 = s.vh if t < float(s.T) else Vector3.ZERO
	var want: Vector3 = (s.p0 as Vector3) + (s.vh as Vector3) * minf(t, float(s.T))
	var at: Vector3 = f.global_position
	f.velocity.x = vh.x + (want.x - at.x) * 5.0
	f.velocity.z = vh.z + (want.z - at.z) * 5.0
