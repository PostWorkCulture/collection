extends Node3D
## The wooden train (docs/collection/plan_toybox.md section 4; reusable): an engine and three open wagons round a
## loop of track (toys/toy_track.gd), stopping at its stations. You run straight onto a wagon (its floor is under
## fighter.gd's STEP) and it carries you, a moving floor as the boats are. The engine moves whoever is on the track
## to one side and does no harm. Painted wood: its boiler's bands, dome, funnel, cab windows, buffers and coupling rods.
##   var tr := Train.make(track, ["#d9534a", "#6f8fd0", "#f2cf5e", "#9fd0b4"])   # engine, wagons
##   tr.ahead = track.lap * 0.5            # a second train on the same track, half a lap on
##   level.add_child(tr)                   # AFTER the bots' navmesh is baked (boat.gd says why)
##   tr.fighters = fighters                # who it may meet, any time

const Parts := preload("res://toys/toy_parts.gd")
const Sfx := preload("res://audio/sfx.gd")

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
var _wheels: AudioStreamPlayer3D
var _whistled := -1         # the station it has whistled for
var whistles := 0          # (the checks)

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
	_wheels = Sfx.looping(cars[0], "train_wheels", -50.0, 34.0)

func _engine(b: AnimatableBody3D, st: SurfaceTool, col: Color) -> void:
	var dark := col.darkened(0.35)
	var trim := Color("#f2cf5e")
	var black := Color("#3d3a36")
	var glass := Color("#cfe3f5")
	var red := Color("#d9534a")
	Parts.box(st, Vector3(0, 0.6, 0), Vector3(2.4, 0.5, ENGINE), dark)
	for sx: float in [-1.0, 1.0]:   # the running board's edge
		Parts.box(st, Vector3(1.21 * sx, 0.8, 0), Vector3(0.06, 0.1, ENGINE), trim)
	# the boiler, its bands and its smokebox door
	Parts.cyl(st, Vector3(0, 1.75, -2.3), Vector3(0, 1.75, 0.65), 0.95, col, 18)
	for z: float in [-1.75, -0.95, -0.15]:
		Parts.cyl(st, Vector3(0, 1.75, z - 0.07), Vector3(0, 1.75, z + 0.07), 0.985, trim, 18)
	Parts.cyl(st, Vector3(0, 1.75, -2.42), Vector3(0, 1.75, -2.3), 0.97, black, 18)
	Parts.cyl(st, Vector3(0, 1.75, -2.47), Vector3(0, 1.75, -2.42), 0.62, dark, 14)
	Parts.ball(st, Vector3(0, 1.75, -2.5), 0.12, trim, 8, 5)
	Parts.cyl(st, Vector3(0, 2.75, -2.25), Vector3(0, 2.75, -2.5), 0.2, black, 10)   # its lamp
	Parts.cyl(st, Vector3(0, 2.75, -2.5), Vector3(0, 2.75, -2.54), 0.15, Color("#fff3c4"), 10)
	# the cab: windows each side and two round ones looking forward, its roof
	Parts.box(st, Vector3(0, 1.95, 1.55), Vector3(2.4, 2.2, 1.9), col)
	for sx: float in [-1.0, 1.0]:
		Parts.box(st, Vector3(1.2 * sx, 2.4, 1.55), Vector3(0.05, 0.85, 1.15), glass)
		Parts.box(st, Vector3(1.21 * sx, 2.4, 1.55), Vector3(0.05, 0.85, 0.08), trim)
		Parts.cyl(st, Vector3(0.75 * sx, 2.6, 0.62), Vector3(0.75 * sx, 2.6, 0.57), 0.3, glass, 12)
	Parts.box(st, Vector3(0, 2.4, 2.5), Vector3(1.3, 0.85, 0.05), glass)
	Parts.box(st, Vector3(0, 3.15, 1.55), Vector3(2.7, 0.2, 2.3), dark)
	Parts.box(st, Vector3(0, 3.28, 1.55), Vector3(2.3, 0.1, 1.9), dark)
	# its funnel, dome and whistle
	Parts.cone(st, Vector3(0, 2.6, -1.6), Vector3(0, 3.4, -1.6), 0.3, 0.34, black, 12)
	Parts.cone(st, Vector3(0, 3.4, -1.6), Vector3(0, 3.75, -1.6), 0.34, 0.52, black, 12)
	Parts.cyl(st, Vector3(0, 3.75, -1.6), Vector3(0, 3.85, -1.6), 0.55, trim, 12)
	Parts.cyl(st, Vector3(0, 2.6, -0.5), Vector3(0, 2.8, -0.5), 0.36, trim, 12)
	Parts.ball(st, Vector3(0, 2.8, -0.5), 0.36, trim, 12, 6)
	Parts.cyl(st, Vector3(0, 2.6, 0.25), Vector3(0, 3.05, 0.25), 0.08, trim, 8)
	# its buffer beam and buffers, and a coupling hook behind
	Parts.box(st, Vector3(0, 0.6, -ENGINE * 0.5 - 0.1), Vector3(2.4, 0.4, 0.2), red)
	for sx: float in [-1.0, 1.0]:
		Parts.cyl(st, Vector3(0.8 * sx, 0.6, -ENGINE * 0.5 - 0.2), Vector3(0.8 * sx, 0.6, -ENGINE * 0.5 - 0.4), 0.09, black, 8)
		Parts.cyl(st, Vector3(0.8 * sx, 0.6, -ENGINE * 0.5 - 0.4), Vector3(0.8 * sx, 0.6, -ENGINE * 0.5 - 0.46), 0.2, black, 10)
	Parts.box(st, Vector3(0, 0.5, ENGINE * 0.5 + 0.2), Vector3(0.18, 0.14, 0.5), black)
	# its wheels, their red hubs, and the rod that joins them
	for sx: float in [-1.0, 1.0]:
		for z: float in [-1.6, 0.0, 1.6]:
			Parts.wheel(st, Vector3(1.2 * sx, 0.55, z), Vector3(sx, 0, 0), 0.55, 0.18, black, red)
		Parts.box(st, Vector3(1.47 * sx, 0.42, 0), Vector3(0.05, 0.1, 3.5), Color("#b9bec4"))
	Parts.solid(b, Vector3(0, 1.4, -0.6), Vector3(2.4, 2.6, 3.8))
	Parts.solid(b, Vector3(0, 1.7, 1.55), Vector3(2.5, 3.1, 1.9))

func _wagon(b: AnimatableBody3D, st: SurfaceTool, col: Color) -> void:
	var dark := col.darkened(0.3)
	var black := Color("#3d3a36")
	var trim := Color("#f2cf5e")
	Parts.box(st, Vector3(0, FLOOR - 0.15, 0), Vector3(WIDTH, 0.3, WAGON), col)
	for i in 5:   # its floor's planks (drawn lines, flat)
		Parts.box(st, Vector3(-1.04 + 0.52 * i, FLOOR + 0.004, 0), Vector3(0.04, 0.008, WAGON - 0.4), dark)
	for sx: float in [-1.0, 1.0]:   # a stripe along each side
		Parts.box(st, Vector3((WIDTH * 0.5 + 0.01) * sx, FLOOR - 0.15, 0), Vector3(0.03, 0.12, WAGON - 0.5), trim)
	for sz: float in [-1.0, 1.0]:
		var c := Vector3(0, FLOOR + 0.3, (WAGON * 0.5 - 0.1) * sz)
		Parts.box(st, c, Vector3(WIDTH, 0.6, 0.2), dark)
		Parts.box(st, c + Vector3(0, 0.32, 0), Vector3(WIDTH + 0.06, 0.08, 0.26), trim)   # the end board's cap
		Parts.solid(b, c, Vector3(WIDTH, 0.6, 0.2))
		Parts.box(st, Vector3(0, 0.4, (WAGON * 0.5 + 0.2) * sz), Vector3(0.18, 0.14, 0.5), black)   # its coupling
		for sx: float in [-1.0, 1.0]:
			Parts.wheel(st, Vector3(1.2 * sx, 0.4, 1.3 * sz), Vector3(sx, 0, 0), 0.4, 0.16, black, trim)
	Parts.solid(b, Vector3(0, FLOOR * 0.5 + 0.05, 0), Vector3(WIDTH, FLOOR - 0.1, WAGON))

func _ready() -> void:
	reset()
	if _wheels:
		_wheels.play()

func reset() -> void:
	t = 0.0
	_whistled = -1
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
	if _wheels:   # its wheels on the rails, by its speed: nothing standing at a station
		var k := clampf(absf(speed_now) / SPEED, 0.0, 1.0)
		_wheels.volume_db = lerpf(-50.0, -9.0, sqrt(k))
		_wheels.pitch_scale = 0.75 + 0.3 * k
	# its whistle, a second and a half before it stops at a station
	var now := fposmod(t + ahead, float(track.lap))
	for i in (track.stops as Array).size():
		var due := fposmod(float(track.stops[i][2]) - now, float(track.lap))
		if due > 0.4 and due < 1.6:
			if _whistled != i:
				_whistled = i
				whistles += 1
				Sfx.play(self, "train_whistle", cars[0].global_position + Vector3.UP * 2.0, -3.0, 1.0, 48.0)
		elif _whistled == i and due > 3.0:
			_whistled = -1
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
