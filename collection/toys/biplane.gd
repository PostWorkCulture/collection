extends Node3D
## The toy biplane on its string (docs/collection/plan_toybox.md section 4; reusable): it hangs from a hook in the
## ceiling and flies a slow loop of the room (toys/toy_track.gd), climbing and dipping. You stand on its lower wing,
## a moving floor as the boats are, the upper wing over your head; its path runs level beside the high places you
## step on and off at, the wing's top level with them. Plain blocks for now: the art pass dresses it.
##   var pl := Biplane.make(path, Vector3(0, 72, 0))   # the path of the lower wing's top, the hook
##   level.add_child(pl)

const Parts := preload("res://toys/toy_parts.gd")

const SPAN := 9.0          # wing tip to wing tip
const CHORD := 2.6         # a wing, front to back
const WING_Z := -0.4       # the wings' middle, ahead of the body's
const GAP := 3.3           # the upper wing's underside over the lower wing's top (a figure is 2.25 m)
const SPEED := 9.5         # m/s round its loop, and
const SLOW := 3.5          # past the places you step on and off at (the map's timetable sets both)
const ACCEL := 3.0
# (at one speed all round, 9.3 m/s for the plan's 40 s lap, its wing was abeam of someone standing still for 0.3 s)

var track                  # toy_track.gd: where the middle of the lower wing's top goes
var hook := Vector3(0, 72, 0)
var t := 0.0
var body: AnimatableBody3D
var _string: MeshInstance3D
var _prop: MeshInstance3D

static func make(path, hang_from: Vector3, colour := "#d9534a") -> Node3D:
	var pl: Node3D = new()
	pl.track = path
	pl.hook = hang_from
	pl._build(Color(colour))
	return pl

func _build(col: Color) -> void:
	name = "Biplane"
	body = Parts.body("Body")
	var st := Parts.begin()
	var cream := Color("#f4f1ea")
	var dark := Color("#3d3a36")
	Parts.box(st, Vector3(0, -0.15, WING_Z), Vector3(SPAN, 0.3, CHORD), cream)
	Parts.box(st, Vector3(0, GAP + 0.125, WING_Z), Vector3(SPAN, 0.25, CHORD), cream)
	Parts.box(st, Vector3(0, 0.35, 0.6), Vector3(1.3, 1.3, 7.0), col)
	Parts.cyl(st, Vector3(0, 0.35, -2.9), Vector3(0, 0.35, -3.5), 0.6, col.darkened(0.3), 14)
	Parts.box(st, Vector3(0, 0.95, 3.7), Vector3(3.4, 0.15, 1.1), cream)
	Parts.box(st, Vector3(0, 1.6, 3.8), Vector3(0.15, 1.2, 1.0), col)
	for sx: float in [-1.0, 1.0]:
		for z: float in [WING_Z - 0.9, WING_Z + 0.9]:
			Parts.box(st, Vector3(3.2 * sx, GAP * 0.5, z), Vector3(0.12, GAP, 0.12), dark)
		Parts.box(st, Vector3(0.9 * sx, -0.75, -1.2), Vector3(0.1, 0.9, 0.1), dark)
		Parts.cyl(st, Vector3(0.95 * sx, -1.2, -1.2), Vector3(1.25 * sx, -1.2, -1.2), 0.45, dark, 12)
	Parts.show(body, st)
	Parts.solid(body, Vector3(0, -0.15, WING_Z), Vector3(SPAN, 0.3, CHORD))
	Parts.solid(body, Vector3(0, GAP + 0.125, WING_Z), Vector3(SPAN, 0.25, CHORD))
	Parts.solid(body, Vector3(0, 0.35, 0.6), Vector3(1.3, 1.3, 7.0))
	Parts.solid(body, Vector3(0, 0.95, 3.7), Vector3(3.4, 0.15, 1.1))
	add_child(body)
	# its propeller (it spins) and its string (drawn only)
	_prop = MeshInstance3D.new()
	var ps := Parts.begin()
	Parts.box(ps, Vector3.ZERO, Vector3(3.0, 0.26, 0.08), dark)
	_prop.mesh = ps.commit()
	_prop.material_override = Parts._mat
	_prop.position = Vector3(0, 0.35, -3.56)
	body.add_child(_prop)
	_string = MeshInstance3D.new()
	_string.name = "String"
	var ss := Parts.begin()
	Parts.cyl(ss, Vector3.ZERO, Vector3(0, 0, -1), 0.04, cream, 6)
	_string.mesh = ss.commit()
	_string.material_override = Parts._mat
	_string.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_string)

func _ready() -> void:
	reset()

func reset() -> void:
	t = 0.0
	_place()
	body.reset_physics_interpolation()

func _physics_process(dt: float) -> void:
	t += dt
	_prop.rotate_z(dt * 14.0)
	_place()

func _place() -> void:
	var s: float = track.along(t)
	var p: Vector3 = track.at(s)
	var d: Vector3 = track.dir(s)
	body.global_transform = Transform3D(Basis.looking_at(Vector3(d.x, 0.0, d.z), Vector3.UP), p)   # (its wings stay level: you stand on them)

func _process(_dt: float) -> void:
	var xf := body.get_global_transform_interpolated()
	var top := xf * Vector3(0, GAP + 0.25, WING_Z)
	var to := hook - top
	if to.length() > 0.5:
		var bs := Basis.looking_at(to, Vector3.UP if absf(to.normalized().y) < 0.98 else Vector3.RIGHT)
		bs.z *= to.length()   # (the string's mesh is a metre long, along -z)
		_string.global_transform = Transform3D(bs, top)

## whether f stands on it (its lower wing or its body)
func aboard(f: Node3D) -> bool:
	var q := body.to_local(f.global_position)
	return absf(q.x) < SPAN * 0.5 + 0.1 and q.z > WING_Z - CHORD * 0.5 - 0.1 and q.z < 4.2 and q.y > -0.3 and q.y < 1.8
