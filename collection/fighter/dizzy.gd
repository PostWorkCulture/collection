extends Node3D
## (12 Dec, Pete: "Stun still doesn't seem to have much effect?") three little stars circling over a stunned fighter's
## head, cartoon-dizzy, so everyone can see who's stunned and for how long. The gold star's shape (stars/star.gd) in a
## brighter, glowing yellow-gold, a third of its size: not mistaken for a star to collect. Made the first time a fighter is
## stunned (fighter.gd), shown while they are; it pops in, and shrinks away as the stun runs out.

const Star := preload("res://stars/star.gd")
const Materials := preload("res://level/materials.gd")
const N := 3
const R := 0.4          # how far out they circle
const SIZE := 0.36      # of the gold star's size: about 30 cm across (at 0.24 they were lost against a pale wall at 10 m)
const SPIN := 4.2       # rad/s round the head

static var _mat: StandardMaterial3D

var _stars: Array[MeshInstance3D] = []
var _t := 0.0

func _ready() -> void:
	for i in N:
		var m := MeshInstance3D.new()
		m.mesh = Star.star_mesh()
		m.material_override = _material()
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(m)
		_stars.append(m)
	visible = false

static func _material() -> StandardMaterial3D:
	if _mat:
		return _mat
	_mat = StandardMaterial3D.new()
	_mat.albedo_color = Color("#ffe14d")
	_mat.metallic = 0.3
	_mat.roughness = 0.3
	_mat.emission_enabled = true
	_mat.emission = Color("#ffbf1f")
	_mat.emission_energy_multiplier = 1.8
	Materials.lift(_mat)   # (G1: glows as before over the 1.8 threshold)
	return _mat

## shown this frame: k is how much stun is left (1 down to 0 over its last second)
func show_k(dt: float, k: float) -> void:
	if not visible:
		_t = 0.0
		visible = true
	_t += dt
	var s := SIZE * minf(1.0, _t * 7.0) * minf(1.0, k * 3.0)
	rotation.z = sin(_t * 1.7) * 0.16   # the ring rocks as it goes round
	for i in N:
		var a := _t * SPIN + TAU * float(i) / N
		var m := _stars[i]
		m.position = Vector3(cos(a) * R, sin(_t * 3.0 + i * 2.1) * 0.05, sin(a) * R)
		m.rotation = Vector3(0.0, -a, sin(_t * 5.0 + i) * 0.35)
		m.scale = Vector3.ONE * maxf(s, 0.001)
