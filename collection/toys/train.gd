extends Node3D
## The wooden train (docs/collection/plan_toybox.md section 4; reusable): an engine and three open wagons round a
## loop of track (toys/toy_track.gd), stopping at its stations. You run straight onto a wagon (its floor is under
## fighter.gd's STEP) and it carries you, a moving floor as the boats are. The engine moves whoever is on the track
## to one side and does no harm. Plain blocks for now: the art pass dresses it.
##   var tr := Train.make(track, ["#d9534a", "#6f8fd0", "#f2cf5e", "#9fd0b4"])   # engine, wagons
##   tr.ahead = track.lap * 0.5            # a second train on the same track, half a lap on
##   level.add_child(tr)                   # AFTER the bots' navmesh is baked (boat.gd says why)
##   tr.fighters = fighters                # who it may meet, any time

const Parts := preload("res://toys/toy_parts.gd")

const ENGINE := 5.0        # each car's length, metres
const WAGON := 4.4
const COUPLE := 0.5        # the gap between two cars
const WIDTH := 2.6
const FLOOR := 0.5         # a wagon's floor over the rails
const WAGONS := 3
const SPEED := 6.0         # (the plan's: a lap of about 400 m in about 90 s with its four stops)
const WAIT := 5.0          # seconds at a station
const ACCEL := 2.0

var track                  # toy_track.gd, its timetable set
var ahead := 0.0           # seconds ahead of the timetable
var t := 0.0
var cars: Array[AnimatableBody3D] = []
var fighters: Array = []
var shoved := 0            # (the checks) ticks spent moving someone off the track
var speed_now := 0.0
var _offs: Array[float] = []
var _lens: Array[float] = []
var _sides := {}
var _last_s := 0.0

static func make(on_track, colours: Array) -> Node3D:
	var tr: Node3D = new()
	tr.track = on_track
	tr._build(colours)
	return tr

func _build(colours: Array) -> void:
	name = "Train"
	var back := 0.0
	for k in WAGONS + 1:
		var long := ENGINE if k == 0 else WAGON
		if k > 0:
			back += (_lens[k - 1] + long) * 0.5 + COUPLE
		_offs.append(back)
		_lens.append(long)
		var col := Color(String(colours[k % colours.size()]))
		var b := Parts.body("Engine" if k == 0 else "Wagon%d" % k)
		var st := Parts.begin()
		if k == 0:
			_engine(b, st, col)
		else:
			_wagon(b, st, col)
		Parts.show(b, st)
		add_child(b)
		cars.append(b)

func _engine(b: AnimatableBody3D, st: SurfaceTool, col: Color) -> void:
	var dark := col.darkened(0.35)
	var trim := Color("#f2cf5e")
	Parts.box(st, Vector3(0, 0.6, 0), Vector3(2.4, 0.5, ENGINE), dark)
	Parts.cyl(st, Vector3(0, 1.75, -2.3), Vector3(0, 1.75, 0.65), 0.95, col, 18)
	Parts.box(st, Vector3(0, 1.95, 1.55), Vector3(2.4, 2.2, 1.9), col)
	Parts.box(st, Vector3(0, 3.15, 1.55), Vector3(2.7, 0.2, 2.3), dark)
	Parts.cyl(st, Vector3(0, 2.6, -1.6), Vector3(0, 3.5, -1.6), 0.32, dark, 12)
	Parts.cyl(st, Vector3(0, 3.5, -1.6), Vector3(0, 3.7, -1.6), 0.45, trim, 12)
	Parts.cyl(st, Vector3(0, 2.6, -0.3), Vector3(0, 3.0, -0.3), 0.3, trim, 12)
	Parts.box(st, Vector3(0, 0.6, -ENGINE * 0.5 - 0.1), Vector3(2.4, 0.4, 0.2), trim)
	for sx: float in [-1.0, 1.0]:
		for z: float in [-1.6, 0.0, 1.6]:
			Parts.cyl(st, Vector3(1.2 * sx, 0.55, z), Vector3(1.38 * sx, 0.55, z), 0.55, Color("#3d3a36"), 14)
	Parts.solid(b, Vector3(0, 1.4, -0.6), Vector3(2.4, 2.6, 3.8))
	Parts.solid(b, Vector3(0, 1.7, 1.55), Vector3(2.5, 3.1, 1.9))

func _wagon(b: AnimatableBody3D, st: SurfaceTool, col: Color) -> void:
	var dark := col.darkened(0.3)
	Parts.box(st, Vector3(0, FLOOR - 0.15, 0), Vector3(WIDTH, 0.3, WAGON), col)
	for sz: float in [-1.0, 1.0]:
		var c := Vector3(0, FLOOR + 0.3, (WAGON * 0.5 - 0.1) * sz)
		Parts.box(st, c, Vector3(WIDTH, 0.6, 0.2), dark)
		Parts.solid(b, c, Vector3(WIDTH, 0.6, 0.2))
		for sx: float in [-1.0, 1.0]:
			Parts.cyl(st, Vector3(1.2 * sx, 0.4, 1.3 * sz), Vector3(1.36 * sx, 0.4, 1.3 * sz), 0.4, Color("#3d3a36"), 12)
	Parts.solid(b, Vector3(0, FLOOR * 0.5 + 0.05, 0), Vector3(WIDTH, FLOOR - 0.1, WAGON))

func _ready() -> void:
	reset()

func reset() -> void:
	t = 0.0
	_sides.clear()
	_last_s = track.along(ahead)
	_place(_last_s)
	for c in cars:
		c.reset_physics_interpolation()

func _physics_process(dt: float) -> void:
	t += dt
	var s: float = track.along(t + ahead)
	speed_now = fposmod(s - _last_s + track.length * 0.5, track.length) - track.length * 0.5
	speed_now = speed_now / dt if dt > 0.0 else 0.0
	_last_s = s
	_place(s)
	var front := cars[0].global_transform * Transform3D(Basis(), Vector3(0, 0, -ENGINE * 0.5))
	if Parts.shove(front, WIDTH * 0.5, speed_now, fighters, dt, _sides) > 0:
		shoved += 1

func _place(s: float) -> void:
	for k in cars.size():
		var mid := s - _offs[k]
		var a: Vector3 = track.at(mid + _lens[k] * 0.32)   # (its two axles on the track: it swings through a bend as a real one does)
		var b: Vector3 = track.at(mid - _lens[k] * 0.32)
		cars[k].global_transform = Transform3D(Basis.looking_at(a - b, Vector3.UP), (a + b) * 0.5)

## the station it's waiting at and the seconds till it leaves ([-1, 0.0] on the move)
func waiting() -> Array:
	return track.waiting(t + ahead)

## the station after station i
func next_stop(i: int) -> int:
	return (i + 1) % (track.stops as Array).size()

## the middle of wagon k's floor (0 the one behind the engine) now, and while it waits at station i
func wagon_spot(k: int) -> Vector3:
	return cars[k + 1].global_position + Vector3.UP * FLOOR

func stop_spot(i: int, k: int) -> Vector3:
	return (track.at(float(track.stops[i][0]) - _offs[k + 1]) as Vector3) + Vector3.UP * FLOOR

## which wagon f is standing on, or -1
func aboard(f: Node3D) -> int:
	for k in WAGONS:
		var q := cars[k + 1].to_local(f.global_position)
		if absf(q.x) < WIDTH * 0.5 + 0.1 and absf(q.z) < WAGON * 0.5 and q.y > FLOOR - 0.3 and q.y < FLOOR + 1.2:
			return k
	return -1
