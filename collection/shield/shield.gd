extends Node3D
## The protection bubble round whoever nothing can hurt just now: the 4 s spawn shield, the half second after getting
## back up, a new king's 2 s (Pete, 18 Dec: "The protection shield you get after respawn etc still needs improving as
## it looks really weak/unfinished atm"; till then a plain white capsule at 22%, fading). A glassy shell of honeycomb
## cells with a bright edge, bands of light climbing it and a highlight (shield.gdshader). It pops up round you with a
## white flash and a little overshoot, flickers faster and faster through its last second so you and whoever is
## waiting for you can see it going, and bursts outward as it goes (the fighter adds a ring on the floor). Seen from
## inside, in first person, it is a faint honeycomb all round you. Blue-white for a spawn or getting up, gold for the
## crown's. One per fighter (fighter.gd ticks it), all sharing one material.

const SHADER := preload("res://shield/shield.gdshader")
const BLUE := Color(0.36, 0.86, 1.0)
const GOLD := Color(1.0, 0.78, 0.25)
const IN := 0.24          # seconds to pop up
const OUT := 0.22         # seconds to burst and go
const LAST := 1.0         # it flickers through this much of its end
const SIZE := Vector3(1.02, 1.34, 1.02)   # the bubble's half widths round a standing body, in metres

static var _mat: ShaderMaterial
static var _mesh: SphereMesh

var _mi: MeshInstance3D
var _k := 0.0             # how far up it is: 0 none, 1 whole
var _on := false
var _age := 0.0
var _col := BLUE
var burst := false        # (the fighter reads and clears it) it just went: time for the ring
var shown := 0            # (the checks) times one popped up

static func material() -> ShaderMaterial:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = SHADER
		_mat.render_priority = 1   # (over the water and the glass it stands in front of)
	return _mat

func _init() -> void:
	if _mesh == null:
		_mesh = SphereMesh.new()
		_mesh.radius = 1.0
		_mesh.height = 2.0
		_mesh.radial_segments = 40
		_mesh.rings = 20
		_mesh.material = material()
	_mi = MeshInstance3D.new()
	_mi.mesh = _mesh
	_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_mi.extra_cull_margin = 0.3
	_mi.set_instance_shader_parameter("seed", randf() * 20.0)
	add_child(_mi)
	visible = false

## each frame. left: seconds of cover left (0 = none); blink: the short cover after getting up, which flickers all the
## way; inside: you, in first person; gold: the crown's; tall: the body's height now (crouched, it's lower)
func tick(dt: float, left: float, blink: bool, inside: bool, gold: bool, tall: float) -> void:
	var on := left > 0.0
	if on and not _on:
		_age = 0.0
		_col = GOLD if gold else BLUE
		shown += 1
	elif _on and not on and _k > 0.3:
		burst = true
	_on = on
	if not on and _k <= 0.0:
		visible = false
		return
	_age += dt
	_k = move_toward(_k, 1.0 if on else 0.0, dt / (IN if on else OUT))
	visible = true
	# up with a little overshoot; going, it swells and thins
	var s := 1.0
	var a := 1.0
	if on:
		var u := _k - 1.0
		s = 1.0 + 2.2 * u * u * u + 1.2 * u * u   # (ease out, a touch past and back)
		a = minf(1.0, _k * 2.0)
		if blink:
			a *= 0.45 + 0.55 * absf(sin(_age * 19.0))
		elif left < LAST:   # the end is coming: quicker and deeper as it runs out
			var e := 1.0 - left / LAST
			a *= 1.0 - (0.25 + 0.55 * e) * (0.5 + 0.5 * sin(_age * lerpf(14.0, 34.0, e)))
	else:
		s = 1.0 + 0.22 * (1.0 - _k)
		a = _k * _k
	position.y = tall * 0.5 + 0.04
	scale = Vector3(SIZE.x, SIZE.y * clampf(tall / 2.25, 0.6, 1.0), SIZE.z) * s
	_mi.set_instance_shader_parameter("tint", Color(_col.r, _col.g, _col.b, a))
	_mi.set_instance_shader_parameter("inside", 1.0 if inside else 0.0)
	_mi.set_instance_shader_parameter("flash", clampf(1.0 - _age / 0.3, 0.0, 1.0) if on else 0.0)

## straight off, no burst (a new match, the checks' stills)
func clear() -> void:
	_k = 0.0
	_on = false
	burst = false
	visible = false
