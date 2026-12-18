extends Node3D
## The remote-control truck as a ride (docs/collection/plan_toybox.md section 4; reusable): it laps its road
## (toys/toy_track.gd) fast and sits at its charger a few seconds every lap. Its flat load bed is a moving floor:
## climb on while it charges, or jump on from a block as it passes. Whoever is in its way is moved to one side with no
## harm for now (its front harming is phase 3). Plain blocks for now: the art pass dresses it.
##   var tk := Truck.make(road)
##   level.add_child(tk)                   # AFTER the bots' navmesh is baked (boat.gd says why)
##   tk.fighters = fighters

const Parts := preload("res://toys/toy_parts.gd")

const LENGTH := 7.0
const WIDTH := 2.6
const BED := 1.1           # the load bed's top over the road (under the pull-up's 1.25 m: you climb straight on)
const CAB := 2.0           # the cab's length, at the front
const SPEED := 12.0        # (the plan's)
const WAIT := 6.0          # seconds at the charger
const ACCEL := 6.0

var track                  # toy_track.gd, its timetable set
var t := 0.0
var body: AnimatableBody3D
var fighters: Array = []
var shoved := 0
var speed_now := 0.0
var _sides := {}
var _last_s := 0.0

static func make(on_track, colour := "#f2cf5e") -> Node3D:
	var tk: Node3D = new()
	tk.track = on_track
	tk._build(Color(colour))
	return tk

func _build(col: Color) -> void:
	name = "Truck"
	body = Parts.body("Body", "metal")
	var st := Parts.begin()
	var dark := Color("#3d3a36")
	Parts.box(st, Vector3(0, 0.75, 0), Vector3(WIDTH, 0.7, LENGTH), col.darkened(0.25))
	Parts.box(st, Vector3(0, BED + 0.8, -LENGTH * 0.5 + CAB * 0.5), Vector3(WIDTH, 1.6, CAB), col)
	Parts.box(st, Vector3(0, BED + 1.0, -LENGTH * 0.5 - 0.01), Vector3(WIDTH - 0.5, 0.7, 0.04), Color("#6f8fd0"))
	Parts.box(st, Vector3(0, 0.7, -LENGTH * 0.5 - 0.12), Vector3(WIDTH + 0.2, 0.5, 0.24), dark)
	Parts.cyl(st, Vector3(0.9, BED + 1.6, -LENGTH * 0.5 + CAB - 0.3), Vector3(0.9, BED + 3.4, -LENGTH * 0.5 + CAB - 0.3), 0.05, dark, 6)   # its aerial
	for sx: float in [-1.0, 1.0]:
		for z: float in [-2.3, 1.0, 2.6]:
			Parts.cyl(st, Vector3(1.05 * sx, 0.62, z), Vector3(1.45 * sx, 0.62, z), 0.62, dark, 16)
	Parts.show(body, st)
	Parts.solid(body, Vector3(0, 0.7, 0), Vector3(WIDTH, 0.8, LENGTH))
	Parts.solid(body, Vector3(0, BED + 0.8, -LENGTH * 0.5 + CAB * 0.5), Vector3(WIDTH, 1.6, CAB))
	add_child(body)

func _ready() -> void:
	reset()

func reset() -> void:
	t = 0.0
	_sides.clear()
	_last_s = track.along(0.0)
	_place(_last_s)
	body.reset_physics_interpolation()

func _physics_process(dt: float) -> void:
	t += dt
	var s: float = track.along(t)
	speed_now = fposmod(s - _last_s + track.length * 0.5, track.length) - track.length * 0.5
	speed_now = speed_now / dt if dt > 0.0 else 0.0
	_last_s = s
	_place(s)
	var front := body.global_transform * Transform3D(Basis(), Vector3(0, 0, -LENGTH * 0.5))
	if Parts.shove(front, WIDTH * 0.5, speed_now, fighters, dt, _sides) > 0:
		shoved += 1

func _place(s: float) -> void:
	var a: Vector3 = track.at(s + LENGTH * 0.3)
	var b: Vector3 = track.at(s - LENGTH * 0.3)
	body.global_transform = Transform3D(Basis.looking_at(a - b, Vector3.UP), (a + b) * 0.5)

## whether it's at its charger, and the seconds till it leaves
func waiting() -> Array:
	return track.waiting(t)

## the middle of its load bed
func bed_spot() -> Vector3:
	return body.global_transform * Vector3(0, BED, CAB * 0.5)

func aboard(f: Node3D) -> bool:
	var q := body.to_local(f.global_position)
	return absf(q.x) < WIDTH * 0.5 + 0.1 and q.z > -LENGTH * 0.5 + CAB and q.z < LENGTH * 0.5 and q.y > BED - 0.3 and q.y < BED + 1.2
