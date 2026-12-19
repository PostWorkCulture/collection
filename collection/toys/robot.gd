extends Node3D
## The wind-up robot (docs/collection/plan_toybox.md section 4; reusable): a tin robot TALL metres high that walks a
## line and back, STEPS steps and then a stamp. Before each stamp it stands with a foot raised for RAISE seconds, its
## eyes turning from green to red and a red ring on the floor as wide as the stamp reaches: the time to get clear.
## The stamp hits everyone on the floor within REACH of that foot (HARM, and a push away). After WOUND seconds its
## spring has run down and it stands still for DOWN seconds while its key turns back: safe, and its shoulders
## and head are a place to stand (it carries whoever is up there when it walks on). Walking, it moves whoever is in
## its way to one side with no harm, as the train's engine does. Plain blocks for now: the art pass dresses it.
##   var rb := Robot.make(from, to)        # the two ends of its line, on the floor
##   level.add_child(rb)                   # AFTER the bots' navmesh is baked (boat.gd says why)
##   rb.fighters = fighters
##   rb.knocks = knocks                    # toys/toy_knock.gd

const Parts := preload("res://toys/toy_parts.gd")
const Sfx := preload("res://audio/sfx.gd")
const Effects := preload("res://weapons/effects.gd")

const TALL := 12.0         # (the plan's)
const LEGS := 5.0          # its legs' height: one solid round the pair of them, so nobody gets between
const LEG_R := 2.4         # round, so it turns on the spot and sweeps nobody
const SHOULDER := 9.5      # its shoulders' tops; its head's is TALL
const SPEED := 3.0         # (the plan's)
const STEP := 1.0          # seconds a step
const STEPS := 3           # steps between stamps
const RAISE := 1.0         # (the plan's) its foot up and its eyes red before a stamp
const AFTER := 0.4
const TURN := 1.6          # seconds to turn round at an end of its line
const WOUND := 40.0        # (the plan's) seconds its spring lasts
const DOWN := 15.0         # (the plan's) and seconds it stands run down
const REACH := 4.0         # (the plan's) a stamp's, from the foot
const HARM := 35.0         # (the plan's)
const GREEN := Color("#58e07a")
const RED := Color("#ff3b30")
const DIM := Color("#4d463b")

var display_name := "The robot"   # (the kill feed and the elimination card read these off whoever did the damage)
var is_player := false
var a := Vector3.ZERO      # its line's ends
var b := Vector3.ZERO
var body: AnimatableBody3D
var fighters: Array = []
var knocks: Node           # toys/toy_knock.gd
var phase := "step"        # step, raise, after, turn, down
var wound := WOUND         # seconds of spring left
var stamps := 0            # (the checks)
var shoved := 0
var _t := 0.0
var _steps := 0            # since the last stamp
var _step_n := 0           # in all: which leg lifts
var _s := 0.0              # metres along its line from a
var _dir := 1.0
var _foot := 1.0           # the foot the next stamp is with: its right (+1) or its left
var _sides := {}
var _legs: Array = []
var _arms: Array = []
var _key: Node3D
var _eyes: StandardMaterial3D
var _ring: MeshInstance3D   # the stamp's reach, drawn on the floor while the foot is up
var _ring_mat: StandardMaterial3D
var _tick: AudioStreamPlayer3D
var _wind: AudioStreamPlayer3D

static func make(from: Vector3, to: Vector3) -> Node3D:
	var rb: Node3D = new()
	rb.a = from
	rb.b = to
	rb._build()
	return rb

func _build() -> void:
	name = "Robot"
	body = Parts.body("Body", "tile")   # (tin underfoot: the hard step; there is no "metal" kind of footstep, and till 19 Dec a step up here made no sound)
	var tin := Color("#8fa6c9")
	var dark := Color("#3d4a63")
	var red := Color("#d9534a")
	var yellow := Color("#f2cf5e")
	var metal := Color("#8a9199")
	var st := Parts.begin()
	var pale := tin.lightened(0.15)
	# its chest: a tin box with riveted seams, a red belt, a panel of dials, a gauge and a speaker's slots
	Parts.box(st, Vector3(0, 7.25, 0), Vector3(5.2, 4.5, 3.0), tin)
	Parts.box(st, Vector3(0, 5.2, 0), Vector3(5.3, 0.5, 3.1), red)
	Parts.box(st, Vector3(0, 9.42, 0), Vector3(5.3, 0.18, 3.1), dark)
	for sz: float in [-1.0, 1.0]:
		for sx: float in [-1.0, 1.0]:
			Parts.box(st, Vector3(2.5 * sx, 7.3, 1.51 * sz), Vector3(0.14, 3.7, 0.04), dark)   # the seams down its corners
			for i in 6:
				Parts.ball(st, Vector3(2.5 * sx, 5.8 + 0.6 * i, 1.53 * sz), 0.085, metal, 6, 4)
	Parts.box(st, Vector3(0, 7.7, -1.53), Vector3(2.8, 1.9, 0.06), dark)
	Parts.box(st, Vector3(0, 7.7, -1.52), Vector3(3.0, 2.1, 0.04), metal)
	var dials := [red, yellow, GREEN]
	for i in 3:
		Parts.cyl(st, Vector3(-0.8 + 0.8 * i, 8.1, -1.56), Vector3(-0.8 + 0.8 * i, 8.1, -1.62), 0.27, dials[i], 12)
	Parts.cyl(st, Vector3(-0.7, 7.25, -1.56), Vector3(-0.7, 7.25, -1.6), 0.42, Color("#f4f1ea"), 14)   # a gauge and its needle
	Parts.box(st, Vector3(-0.7, 7.34, -1.62), Vector3(0.06, 0.4, 0.02), red, Basis(Vector3.FORWARD, 0.6))
	for i in 4:
		Parts.box(st, Vector3(0.65, 6.98 + 0.18 * i, -1.58), Vector3(0.9, 0.07, 0.03), metal)
	Parts.box(st, Vector3(0, 6.0, -1.53), Vector3(1.6, 0.5, 0.05), yellow)   # its maker's plate
	# its neck and head: a visor over its eyes, a grille for a mouth, round ears, an aerial with a ball
	Parts.cyl(st, Vector3(0, 9.5, 0), Vector3(0, 9.72, 0), 0.7, metal, 14)
	Parts.box(st, Vector3(0, 10.86, 0), Vector3(2.6, 2.28, 2.6), pale)
	Parts.box(st, Vector3(0, 11.92, 0), Vector3(2.7, 0.16, 2.7), dark)
	Parts.box(st, Vector3(0, 11.1, -1.31), Vector3(2.0, 0.74, 0.04), dark)
	Parts.box(st, Vector3(0, 11.56, -1.42), Vector3(2.2, 0.1, 0.26), red)
	Parts.box(st, Vector3(0, 10.2, -1.32), Vector3(1.4, 0.35, 0.06), dark)
	for i in 5:
		Parts.box(st, Vector3(-0.5 + 0.25 * i, 10.2, -1.36), Vector3(0.07, 0.3, 0.03), metal)
	for sx: float in [-1.0, 1.0]:
		Parts.cyl(st, Vector3(1.3 * sx, 10.9, 0), Vector3(1.6 * sx, 10.9, 0), 0.35, red, 12)
		Parts.cyl(st, Vector3(1.6 * sx, 10.9, 0), Vector3(1.72 * sx, 10.9, 0), 0.18, metal, 10)
		# its shoulders: a red block and the round joint the arm swings on
		Parts.box(st, Vector3(3.15 * sx, 8.85, 0), Vector3(1.1, 1.3, 1.6), red)
		Parts.cyl(st, Vector3(3.15 * sx, 8.5, -0.86), Vector3(3.15 * sx, 8.5, 0.86), 0.4, metal, 12)
		for y: float in [10.0, 11.7]:   # rivets at its face's corners
			Parts.ball(st, Vector3(1.1 * sx, y, -1.31), 0.08, metal, 6, 4)
	Parts.cyl(st, Vector3(0, 12.0, 0), Vector3(0, 12.8, 0), 0.07, metal, 6)
	Parts.ball(st, Vector3(0, 12.9, 0), 0.24, red, 10, 6)
	Parts.show(body, st)
	# its eyes: lit, their colour its mood (green walking, red before a stamp, dark run down)
	var es := Parts.begin()
	for sx: float in [-1.0, 1.0]:
		Parts.box(es, Vector3(0.55 * sx, 11.1, -1.32), Vector3(0.62, 0.46, 0.06), Color.WHITE)
	_eyes = Parts.lit(GREEN, 2.6)
	var em := Parts.show(body, es)
	em.name = "Eyes"
	em.material_override = _eyes
	# its legs, arms and key move
	for sx: float in [-1.0, 1.0]:
		var ls := Parts.begin()
		Parts.box(ls, Vector3(0, 2.75, 0), Vector3(1.7, 4.5, 1.9), dark)
		Parts.box(ls, Vector3(0, 2.9, 0), Vector3(1.8, 0.5, 2.0), metal)        # its knee's band
		Parts.cyl(ls, Vector3(-0.92, 2.9, 0), Vector3(0.92, 2.9, 0), 0.3, red, 10)
		Parts.box(ls, Vector3(0, 0.4, -0.2), Vector3(1.7, 0.8, 2.4), red)
		Parts.box(ls, Vector3(0, 0.3, -1.3), Vector3(1.8, 0.6, 0.5), yellow)     # its toe cap
		Parts.box(ls, Vector3(0, 0.06, -0.2), Vector3(1.84, 0.12, 2.54), dark)   # its sole
		_legs.append(Parts.part(body, ls, Vector3(1.0 * sx, 0, 0), "Leg"))
		var ar := Parts.begin()
		Parts.box(ar, Vector3(0, -2.0, 0), Vector3(0.9, 3.6, 1.0), tin)
		Parts.box(ar, Vector3(0, -2.2, 0), Vector3(1.0, 0.4, 1.1), metal)        # its elbow's band
		Parts.box(ar, Vector3(0, -4.0, 0), Vector3(1.1, 0.7, 1.2), dark)          # its wrist, and a claw of two fingers
		for sz: float in [-1.0, 1.0]:
			Parts.box(ar, Vector3(0, -4.8, 0.42 * sz), Vector3(0.8, 1.0, 0.3), red)
			Parts.box(ar, Vector3(0, -5.2, 0.24 * sz), Vector3(0.8, 0.26, 0.4), red)
		_arms.append(Parts.part(body, ar, Vector3(3.15 * sx, 8.5, 0), "Arm"))
	var ks := Parts.begin()
	Parts.cyl(ks, Vector3.ZERO, Vector3(0, 0, 0.9), 0.16, metal, 8)
	Parts.cyl(ks, Vector3(0, 0, 0.02), Vector3(0, 0, 0.1), 0.4, dark, 12)   # the plate it turns in
	Parts.box(ks, Vector3(0, 0, 1.0), Vector3(0.5, 0.5, 0.2), yellow)
	for sx: float in [-1.0, 1.0]:   # its two wings, round
		Parts.cyl(ks, Vector3(0.75 * sx, 0, 0.92), Vector3(0.75 * sx, 0, 1.08), 0.62, yellow, 14)
		Parts.cyl(ks, Vector3(0.75 * sx, 0, 0.9), Vector3(0.75 * sx, 0, 1.1), 0.26, dark, 10)
	_key = Parts.part(body, ks, Vector3(0, 7.4, 1.5), "Key")
	# solid: its legs as one round post, its body and its head
	var cs := CollisionShape3D.new()
	var post := CylinderShape3D.new()
	post.radius = LEG_R
	post.height = LEGS
	cs.shape = post
	cs.position.y = LEGS * 0.5
	body.add_child(cs)
	Parts.solid(body, Vector3(0, 7.25, 0), Vector3(7.4, 4.5, 3.0))
	Parts.solid(body, Vector3(0, 10.75, 0), Vector3(2.6, 2.5, 2.6))
	# the tell on the floor: a ring at the stamp's reach, faintly filled, that brightens till the foot lands
	var rs := Parts.begin()
	const SEG := 56
	for i in SEG:
		var d0 := Vector3(cos(i * TAU / SEG), 0.0, sin(i * TAU / SEG))
		var d1 := Vector3(cos((i + 1) * TAU / SEG), 0.0, sin((i + 1) * TAU / SEG))
		for tri: Array in [[d0 * REACH, d1 * REACH, d1 * (REACH - 0.22), 1.0], [d0 * REACH, d1 * (REACH - 0.22), d0 * (REACH - 0.22), 1.0],
				[Vector3.ZERO, d0 * (REACH - 0.22), d1 * (REACH - 0.22), 0.22]]:
			var face: Vector3 = ((tri[1] as Vector3) - (tri[0] as Vector3)).cross((tri[2] as Vector3) - (tri[0] as Vector3))
			for k in ([0, 2, 1] if face.y > 0.0 else [0, 1, 2]):   # (facing up: Godot's fronts wind clockwise)
				rs.set_normal(Vector3.UP)
				rs.set_color(Color(1.0, 1.0, 1.0, float(tri[3])))
				rs.add_vertex(tri[k])
	_ring_mat = StandardMaterial3D.new()
	_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ring_mat.vertex_color_use_as_albedo = true
	_ring_mat.albedo_color = Color(1.0, 0.25, 0.18, 0.0)
	_ring = MeshInstance3D.new()
	_ring.name = "Reach"
	_ring.mesh = rs.commit()
	_ring.material_override = _ring_mat
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_ring.top_level = true
	_ring.visible = false
	add_child(_ring)
	_tick = Sfx.looping(body, "robot_tick", -7.0, 34.0)
	_wind = Sfx.looping(body, "robot_wind", -7.0, 34.0)
	add_child(body)

func _ready() -> void:
	reset()

func reset() -> void:
	phase = "step"
	wound = WOUND
	_t = 0.0
	_steps = 0
	_step_n = 0
	_s = 0.0
	_dir = 1.0
	_foot = 1.0
	_sides.clear()
	_place()
	_pose(0.0)
	_ring.visible = false
	body.reset_physics_interpolation()
	for n in _legs + _arms + [_key]:
		n.reset_physics_interpolation()
	if _wind:
		_wind.stop()
	if _tick and not _tick.playing:
		_tick.play()

func _physics_process(dt: float) -> void:
	_t += dt
	match phase:
		"step":
			wound -= dt
			var long := a.distance_to(b)
			_s += _dir * SPEED * dt
			var end := _s <= 0.0 or _s >= long
			_s = clampf(_s, 0.0, long)
			if _t >= STEP or end:
				_footfall()
				_step_n += 1
				_steps += 1
				if end:
					_go("turn")
				elif wound <= 0.0:
					_go("down")
				elif _steps >= STEPS:
					_go("raise")
				else:
					_t = 0.0
		"raise":
			wound -= dt
			if _t >= RAISE:
				_stamp()
				_go("after")
		"after":
			if _t >= AFTER:
				_go("down" if wound <= 0.0 else "step")
		"turn":
			if _t >= TURN:
				_dir = -_dir
				_go("step")
		"down":
			if _t >= DOWN:
				wound = WOUND
				_go("step")
	_place()
	_pose(dt)
	if phase == "step":
		var front := body.global_transform * Transform3D(Basis(), Vector3(0, 0, -LEG_R))
		if Parts.shove(front, LEG_R, SPEED, fighters, dt, _sides) > 0:
			shoved += 1

func _go(p: String) -> void:
	var was := phase
	phase = p
	_t = 0.0
	match p:
		"raise":
			_steps = 0
			_foot = -_foot
			var at := foot_spot()
			Sfx.play(self, "robot_raise", at + Vector3.UP * 3.0, 0.0, 1.0, 40.0)
			_ring.global_transform = Transform3D(Basis(), at + Vector3.UP * 0.05)
			_ring.visible = true
		"down":
			if _tick:
				_tick.stop()
			if _wind:
				_wind.play()
	if was == "down" and p != "down":
		if _wind:
			_wind.stop()
		if _tick:
			_tick.play()

## where the foot it stamps with comes down
func foot_spot() -> Vector3:
	return body.global_transform * Vector3(1.0 * _foot, 0.0, -0.2)

func _footfall() -> void:
	var at := body.global_transform * Vector3(1.0 if _step_n % 2 == 1 else -1.0, 0.0, -0.2)
	Sfx.play(self, "robot_step", at + Vector3.UP * 0.5, -3.0, 1.0, 38.0, 0.05)
	for f in fighters:
		if is_instance_valid(f) and f.is_player:
			f.shake(clampf(0.3 * (1.0 - (f.global_position as Vector3).distance_to(at) / 18.0), 0.0, 0.3))

## the stamp: everyone on the floor within REACH of the foot is hurt and pushed away from it
func _stamp() -> void:
	stamps += 1
	var at := foot_spot()
	Sfx.play(self, "robot_stamp", at + Vector3.UP, 3.0, 1.0, 55.0)
	Effects.fx(self).ring(at + Vector3.UP * 0.06, Vector3.UP, Color(1.0, 0.92, 0.75, 0.9), 0.6, REACH, 0.3, "wave")
	for f in fighters:
		if not is_instance_valid(f) or not f.alive:
			continue
		var p: Vector3 = f.global_position
		var flat := Vector3(p.x - at.x, 0.0, p.z - at.z)
		var d := flat.length()
		if f.is_player:
			f.shake(clampf(0.9 - d / 26.0, 0.0, 0.8))
		if knocks == null or d > REACH or p.y - at.y > 2.5 or p.y - at.y < -1.0 or f.zip_ride:
			continue   # (up on its shoulders, or on something above the floor: out of it)
		var away := flat / d if d > 0.1 else -body.global_basis.z
		knocks.knock(f, self, HARM, away * 10.0 + Vector3.UP * 7.0, at + Vector3.UP * 0.5, 0.4)

func _place() -> void:
	var along := (b - a).normalized()
	var turn := PI * smoothstep(0.0, 1.0, _t / TURN) if phase == "turn" else 0.0
	body.global_transform = Transform3D(Basis.looking_at(along * _dir, Vector3.UP).rotated(Vector3.UP, turn), a + along * _s)

## its legs, arms, key and eyes, by what it's doing
func _pose(dt: float) -> void:
	var lift := [0.0, 0.0]
	var swing := 0.0
	match phase:
		"step":
			lift[_step_n % 2] = sin(PI * clampf(_t / STEP, 0.0, 1.0)) * 0.5
			swing = sin(PI * (_step_n + clampf(_t / STEP, 0.0, 1.0))) * 0.3
			_eye(GREEN)
		"turn":
			lift[int(_t / 0.4) % 2] = absf(sin(PI * _t / 0.4)) * 0.25
			_eye(GREEN)
		"raise":
			lift[1 if _foot > 0.0 else 0] = 1.6 * (1.0 - pow(1.0 - clampf(_t / (RAISE * 0.6), 0.0, 1.0), 2.0))
			_eye(GREEN.lerp(RED, clampf(_t / 0.25, 0.0, 1.0)))
		"after":
			_eye(RED)
		"down":
			_eye(DIM)
	for i in 2:
		_legs[i].position.y = lift[i]
		_arms[i].rotation.x = (swing if i == 0 else -swing) if phase != "down" else 0.12
	if phase == "raise":
		for arm in _arms:
			arm.rotation.x = -0.6 * clampf(_t / 0.4, 0.0, 1.0)
		_ring_mat.albedo_color.a = 0.3 + 0.65 * clampf(_t / RAISE, 0.0, 1.0)
	elif _ring.visible:
		_ring.visible = false
	if phase == "down":
		_key.rotation.z -= dt * 5.0   # (wound back up)
	else:
		_key.rotation.z += dt * (0.6 + 2.2 * clampf(wound / WOUND, 0.0, 1.0))
	if _tick and _tick.playing:
		_tick.pitch_scale = 0.75 + 0.45 * clampf(wound / WOUND, 0.0, 1.0)

func _eye(c: Color) -> void:
	_eyes.albedo_color = c
	_eyes.emission = c
	_eyes.emission_energy_multiplier = 0.3 if c == DIM else 2.6

## up on its shoulders or its head
func aboard(f: Node3D) -> bool:
	var q := body.to_local(f.global_position)
	return q.y > SHOULDER - 0.3 and absf(q.x) < 3.9 and absf(q.z) < 1.7

## (a bot: the map's escape_for) where to run to from a stamp that's coming, or to step out of its way, else INF
func danger_for(f: Node3D) -> Vector3:
	var p := f.global_position
	var c := body.global_position
	if p.y - c.y > 2.6 or phase == "down":
		return Vector3.INF
	var flat := Vector3(p.x - c.x, 0.0, p.z - c.z)
	var d := flat.length()
	if phase == "raise" or (phase == "step" and _steps == STEPS - 1 and _t > 0.4):
		if d < REACH + 2.5:
			return c + (flat / d if d > 0.1 else body.global_basis.x) * (REACH + 4.0) + Vector3.UP * (p.y - c.y)
		return Vector3.INF
	if phase == "step":
		var q := body.to_local(p)
		if q.z < -LEG_R + 0.5 and q.z > -LEG_R - 5.0 and absf(q.x) < LEG_R + 0.8:
			return p + body.global_basis.x * (1.0 if q.x >= 0.0 else -1.0) * 4.0
	return Vector3.INF
