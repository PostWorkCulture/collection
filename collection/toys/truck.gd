extends Node3D
## The monster truck (docs/collection/plan_toybox.md section 4; reusable): it laps its road (toys/toy_track.gd) fast
## and sits at its charger a few seconds every lap. Its flat load bed is a moving floor: climb on while it charges, or
## jump on from a block as it passes. Its front harms (phase 3): at HARM_SPEED or more it knocks whoever it meets
## flying, HARM of damage; slower (pulling away, braking) it moves them to one side with no harm, as its sides and
## back always do. Its headlights and its engine say it is coming. Plain blocks for now: the art pass dresses it.
##   var tk := Truck.make(road)
##   level.add_child(tk)                   # AFTER the bots' navmesh is baked (boat.gd says why)
##   tk.fighters = fighters
##   tk.knocks = knocks                    # toys/toy_knock.gd: without it the front only moves people aside

const Parts := preload("res://toys/toy_parts.gd")
const Sfx := preload("res://audio/sfx.gd")

const LENGTH := 7.0
const WIDTH := 2.6
const BED := 1.1           # the load bed's top over the road (under the pull-up's 1.25 m: you climb straight on)
const CAB := 2.0           # the cab's length, at the front
const SPEED := 12.0        # (the plan's)
const WAIT := 6.0          # seconds at the charger
const ACCEL := 6.0
const HARM := 60.0         # (the plan's) its front at speed
const HARM_SPEED := 5.0    # m/s: under this its front only moves you aside
const AHEAD := 1.8         # seconds: a bot on the road gets out of its way when it is this near

var display_name := "The truck"   # (the kill feed and the elimination card read these off whoever did the damage)
var is_player := false
var track                  # toy_track.gd, its timetable set
var t := 0.0
var body: AnimatableBody3D
var fighters: Array = []
var knocks: Node           # toys/toy_knock.gd
var shoved := 0
var speed_now := 0.0
var _sides := {}
var _last_s := 0.0
var _engine: AudioStreamPlayer3D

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
	# its headlights: two lit lamps and one beam on the road ahead (no shadow: plan section 7)
	var lamps := Parts.begin()
	for sx: float in [-1.0, 1.0]:
		Parts.box(lamps, Vector3(0.85 * sx, 1.25, -LENGTH * 0.5 - 0.03), Vector3(0.5, 0.36, 0.06), Color("#fff3c4"))
	var lm := Parts.show(body, lamps)
	lm.name = "Lamps"
	lm.material_override = Parts.lit(Color("#fff3c4"), 2.2)
	var beam := SpotLight3D.new()
	beam.name = "Beam"
	beam.position = Vector3(0, 1.6, -LENGTH * 0.5 - 0.1)
	beam.rotation.x = deg_to_rad(-12.0)
	beam.spot_range = 16.0
	beam.spot_angle = 34.0
	beam.light_color = Color("#fff0c0")
	beam.light_energy = 3.0
	beam.shadow_enabled = false
	body.add_child(beam)
	_engine = Sfx.looping(body, "truck_engine", -9.0, 36.0)
	add_child(body)

func _ready() -> void:
	reset()
	if _engine:
		_engine.play()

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
	if _engine:   # idling at its charger, a whine that climbs with its speed
		var k := clampf(speed_now / SPEED, 0.0, 1.0)
		_engine.pitch_scale = 0.62 + 0.5 * k
		_engine.volume_db = -15.0 + 7.0 * k
	var front := body.global_transform * Transform3D(Basis(), Vector3(0, 0, -LENGTH * 0.5))
	if knocks != null and speed_now >= HARM_SPEED:
		_hit(front)
	if Parts.shove(front, WIDTH * 0.5, speed_now, fighters, dt, _sides) > 0:
		shoved += 1

## whoever its front meets at speed: HARM, and knocked flying ahead and to one side of it
func _hit(front: Transform3D) -> void:
	var reach := 0.9 + speed_now * 0.12
	for f in fighters:
		if not is_instance_valid(f) or not f.alive or f.zip_ride:
			continue
		var q: Vector3 = front.affine_inverse() * (f.global_position as Vector3)
		if q.z > 0.6 or q.z < -reach or absf(q.x) > WIDTH * 0.5 + 0.3 or q.y < -1.0 or q.y > 2.6 or (q.y > 0.6 and f.is_on_floor()):
			continue
		var side := signf(q.x) if absf(q.x) > 0.15 else (1.0 if f.get_instance_id() % 2 == 0 else -1.0)
		var vel := front.basis.x * side * 8.0 - front.basis.z * (speed_now + 3.0) + Vector3.UP * 9.0
		if knocks.knock(f, self, HARM, vel, front.origin + Vector3.UP, 0.5):
			Sfx.play(self, "truck_hit", (f.global_position as Vector3) + Vector3.UP, 1.0, 1.0, 34.0, 0.05)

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

## (a bot: the map's escape_for) where to step to when it stands on the road with the truck nearly on it, else INF
func danger_for(f: Node3D) -> Vector3:
	var p := f.global_position
	if p.y > 0.7 or not f.is_on_floor():
		return Vector3.INF
	var wt: Array = waiting()
	if speed_now < 1.0 and not (int(wt[0]) >= 0 and float(wt[1]) < 0.7):
		return Vector3.INF   # (parked, and not about to pull away)
	var sf: float = track.nearest(p)
	var on: Vector3 = track.at(sf)
	var off := Vector3(p.x - on.x, 0.0, p.z - on.z)
	if off.length() > WIDTH * 0.5 + 0.9:
		return Vector3.INF
	var gap := fposmod(sf - (_last_s + LENGTH * 0.5), track.length)   # metres from its nose to them, round the road
	if gap > maxf(speed_now, 6.0) * AHEAD + 2.0:
		return Vector3.INF
	var d: Vector3 = track.dir(sf)
	var out := off.normalized() if off.length() > 0.2 else Vector3(-d.z, 0.0, d.x)
	return on + out * 4.5
