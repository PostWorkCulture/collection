extends Node3D
## A crate bursting open (Pete, 4 Dec: pickups in crates "that explode on collection"): its boards, beams and a few
## splinters fly out and up, tumble, bounce once on the floor and shrink away. Plain wood only (studio rules: no
## confetti or coloured bits). Frees itself.
##   CrateBurst.at(parent, global_pos, 0.8)

const Crate := preload("res://crates/crate.gd")
const GRAV := 22.0
const LIFE := 1.1           # then they shrink away over SHRINK
const SHRINK := 0.3

var _bits: Array = []       # {n, v, w (spin axis * speed)}
var _t := 0.0
var _lift := 0.0            # the crate was this far over the floor

## pos: the floor under the crate; lift: how far over it the crate was (it was hovering)
static func at(parent: Node, pos: Vector3, size := 0.8, finish := "pine", lift := 0.0) -> Node3D:
	var b: Node3D = load("res://crates/crate_burst.gd").new()
	parent.add_child(b)
	b.global_position = pos
	b.call("_build", size, finish, lift)
	return b

func _build(size: float, finish: String, lift := 0.0) -> void:
	_lift = lift
	var mats: Array = Crate.materials(finish)
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var h := size * 0.5
	# each side's boards (two a side), the lid's two, and four beams
	for side in 4:
		var yaw := side * PI * 0.5 + rng.randf_range(-0.2, 0.2)
		var out := Vector3(sin(yaw), 0, cos(yaw))
		for k in 2:
			var c := out * h + Vector3(0, h * (0.5 + k), 0)
			_bit(_board(Vector3(size * 0.95, size * 0.45, size * 0.06), mats[0]), c, Basis(Vector3.UP, yaw),
				out * rng.randf_range(3.5, 6.0) + Vector3(0, rng.randf_range(4.0, 7.0), 0), rng)
	for k in 2:
		var c := Vector3((k - 0.5) * h, size, 0)
		_bit(_board(Vector3(size * 0.47, size * 0.06, size * 0.95), mats[0]), c, Basis(),
			Vector3((k - 0.5) * 4.0, rng.randf_range(7.0, 9.0), rng.randf_range(-1.5, 1.5)), rng)
	for k in 4:
		var a := k * PI * 0.5 + PI * 0.25
		var out := Vector3(sin(a), 0, cos(a))
		_bit(_board(Vector3(size * 0.11, size, size * 0.11), mats[1]), out * h * 1.2 + Vector3(0, h, 0), Basis(),
			out * rng.randf_range(2.5, 4.5) + Vector3(0, rng.randf_range(3.0, 5.0), 0), rng)
	for k in 8:   # splinters
		var a := rng.randf() * TAU
		var out := Vector3(sin(a), 0, cos(a))
		_bit(_board(Vector3(size * 0.04, size * 0.04, size * rng.randf_range(0.15, 0.3)), mats[1]), Vector3(0, h, 0) + out * h * 0.5,
			Basis(Vector3.UP, a), out * rng.randf_range(4.0, 8.0) + Vector3(0, rng.randf_range(5.0, 9.0), 0), rng)

func _board(s: Vector3, m: Material) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = s
	var mi := MeshInstance3D.new()
	mi.mesh = bm
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	return mi

func _bit(n: Node3D, at: Vector3, bs: Basis, v: Vector3, rng: RandomNumberGenerator) -> void:
	add_child(n)
	n.position = at + Vector3(0, _lift, 0)
	n.basis = bs
	var axis := Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)).normalized()
	_bits.append({"n": n, "v": v, "w": axis * rng.randf_range(6.0, 14.0), "bounced": false})

func _process(dt: float) -> void:
	_t += dt
	var k := clampf((_t - LIFE) / SHRINK, 0.0, 1.0)
	for b in _bits:
		var n: Node3D = b.n
		var v: Vector3 = b.v
		v.y -= GRAV * dt
		var p := n.position + v * dt
		if p.y < 0.04 and v.y < 0.0:   # the floor: one bounce, then it lies there
			p.y = 0.04
			if not b.bounced:
				v = Vector3(v.x * 0.45, -v.y * 0.3, v.z * 0.45)
				b.bounced = true
			else:
				v = Vector3(v.x * 0.8, 0.0, v.z * 0.8)
				b.w = (b.w as Vector3) * 0.9
		b.v = v
		n.position = p
		var w: Vector3 = b.w
		if w.length() > 0.01:
			n.basis = Basis(w.normalized(), w.length() * dt) * n.basis
		n.scale = Vector3.ONE * maxf(0.01, 1.0 - k)
	if _t > LIFE + SHRINK:
		queue_free()
