extends Node3D
## A jack-in-the-box (docs/collection/plan_toybox.md section 4; reusable): a closed box beside a way through, a mat on
## the floor in front of it marking where it reaches. Come within NEAR of the mat, or climb on its lid, and it plays
## its tune, its crank turning faster and its lid rattling; TUNE seconds later the lid flies open and a boxing glove on
## a spring punches out over the mat: HARM to everyone on it, thrown about 15 m the way it faces. Whoever stands on the
## lid is thrown up instead, unhurt, onto `land` (a high place near it), or straight up `rise` metres with none.
## It shuts after OPEN seconds and can't go again for REST more. Plain blocks for now: the art pass dresses it.
##   var jb := JackBox.make(5.0)                           # how far the glove reaches past the box's front
##   jb.land = a_ledge                                     # (global) where its lid throws you, if anywhere
##   parent.add_child(jb)                                  # BEFORE the bots' navmesh is baked: the box is solid
##   jb.global_transform = Transform3D(Basis.looking_at(facing, Vector3.UP), on_the_floor)
##   jb.fighters = fighters
##   jb.knocks = knocks                                    # toys/toy_knock.gd

const Parts := preload("res://toys/toy_parts.gd")
const Sfx := preload("res://audio/sfx.gd")

const SIZE := 3.6          # the box: this wide and deep
const TALL := 2.4          # and this tall under its lid
const TOP := 2.6           # the lid's top: where you stand on it (a jump and the pull-up's reach)
const NEAR := 2.5          # how near the mat sets it off
const TUNE := 2.5          # (the plan's) seconds of tune before it goes
const OPEN := 3.0          # (the plan's)
const REST := 12.0         # (the plan's)
const HARM := 40.0         # (the plan's)
const RINGS := 9           # the spring's coils

var display_name := "A jack-in-the-box"   # (the kill feed and the elimination card read these off whoever did the damage)
var is_player := false
var reach := 5.0           # the mat's length, from the box's front
var land := Vector3.INF    # where the lid throws you (global)
var over := 2.0            # how far over it you go
var rise := 12.0           # with no landing: how high
var exit_side := 0.0       # the side bots get off the mat by: its right (+1), its left (-1) or the nearer (0)
var fighters: Array = []
var knocks: Node           # toys/toy_knock.gd
var phase := "idle"        # idle, tune, open, rest
var pops := 0              # (the checks)
var _t := 0.0
var _lid: Node3D
var _crank: Node3D
var _glove: Node3D
var _coils: Array = []

static func make(glove_reach := 5.0) -> Node3D:
	var jb: Node3D = new()
	jb.reach = glove_reach
	jb._build()
	return jb

func _build() -> void:
	name = "JackBox"
	var red := Color("#d9534a")
	var yellow := Color("#f2cf5e")
	var blue := Color("#4e73ad")
	var dark := Color("#3d3a36")
	var sb := StaticBody3D.new()
	sb.name = "Box"
	sb.collision_layer = Parts.LAYER_WORLD
	sb.collision_mask = 0
	sb.set_meta("surface", "wood")
	sb.set_meta("finish", "toy")
	Parts.solid(sb, Vector3(0, TOP * 0.5, 0), Vector3(SIZE, TOP, SIZE))
	add_child(sb)
	var st := Parts.begin()
	Parts.box(st, Vector3(0, TALL * 0.5, 0), Vector3(SIZE, TALL, SIZE), red)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:   # its corner posts
			Parts.box(st, Vector3((SIZE * 0.5 - 0.1) * sx, TALL * 0.5, (SIZE * 0.5 - 0.1) * sz), Vector3(0.32, TALL, 0.32), yellow)
	# harlequin diamonds on every side (blue and yellow), a band round its foot and under its lid
	for k in 4:
		var turn := Basis(Vector3.UP, k * PI * 0.5)
		for i in 3:
			var x := -1.0 + 1.0 * i
			Parts.box(st, turn * Vector3(x, TALL * 0.5, -SIZE * 0.5 - 0.02), Vector3(0.82, 0.82, 0.05), blue if i == 1 else yellow, turn * Basis(Vector3.FORWARD, PI * 0.25))
			if i < 2:
				for sy: float in [-1.0, 1.0]:
					Parts.box(st, turn * Vector3(x + 0.5, TALL * 0.5 + 0.58 * sy, -SIZE * 0.5 - 0.02), Vector3(0.4, 0.4, 0.04), Color("#f4f1ea"), turn * Basis(Vector3.FORWARD, PI * 0.25))
		Parts.box(st, turn * Vector3(0, 0.14, -SIZE * 0.5 - 0.02), Vector3(SIZE - 0.5, 0.28, 0.05), blue, turn)
		Parts.box(st, turn * Vector3(0, TALL - 0.14, -SIZE * 0.5 - 0.02), Vector3(SIZE - 0.5, 0.28, 0.05), blue, turn)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:   # a round knob on each post's foot
			Parts.ball(st, Vector3((SIZE * 0.5 - 0.1) * sx, 0.2, (SIZE * 0.5 - 0.1) * sz), 0.26, yellow, 8, 5)
	Parts.box(st, Vector3(0, TALL - 0.02, 0), Vector3(SIZE - 0.3, 0.04, SIZE - 0.3), dark)                                       # inside, under the lid
	# the mat: where the glove reaches, with three arrows' worth of stripes pointing out of the box
	var mz := -(SIZE * 0.5 + reach * 0.5)
	Parts.box(st, Vector3(0, 0.02, mz), Vector3(SIZE, 0.04, reach), Color("#e79aa9"))
	for i in 3:
		Parts.box(st, Vector3(0, 0.045, -(SIZE * 0.5 + reach * (0.25 + 0.25 * i))), Vector3(SIZE - 0.6, 0.02, 0.3), red)
	Parts.show(self, st)
	var ls := Parts.begin()
	Parts.box(ls, Vector3(0, (TOP - TALL) * 0.5, -SIZE * 0.5), Vector3(SIZE + 0.2, TOP - TALL, SIZE + 0.2), yellow)
	Parts.box(ls, Vector3(0, TOP - TALL + 0.005, -SIZE * 0.5), Vector3(SIZE - 0.5, 0.01, SIZE - 0.5), red)     # its top's panel (flat)
	Parts.box(ls, Vector3(0, TOP - TALL + 0.012, -SIZE * 0.5), Vector3(1.3, 0.01, 1.3), blue, Basis(Vector3.UP, PI * 0.25))
	Parts.box(ls, Vector3(0, (TOP - TALL) * 0.5, -SIZE - 0.1), Vector3(0.6, 0.3, 0.1), dark)   # its catch
	_lid = Parts.part(self, ls, Vector3(0, TALL, SIZE * 0.5), "Lid")
	var cs := Parts.begin()
	Parts.cyl(cs, Vector3.ZERO, Vector3(0.5, 0, 0), 0.1, dark, 8)
	Parts.box(cs, Vector3(0.5, 0.3, 0), Vector3(0.12, 0.7, 0.14), dark)
	Parts.cyl(cs, Vector3(0.45, 0.6, 0), Vector3(0.95, 0.6, 0), 0.14, yellow, 8)
	Parts.ball(cs, Vector3(0.95, 0.6, 0), 0.2, yellow, 8, 5)
	Parts.cyl(cs, Vector3(0.0, 0, 0), Vector3(0.06, 0, 0), 0.3, dark, 10)
	_crank = Parts.part(self, cs, Vector3(SIZE * 0.5, 1.3, 0), "Crank")
	# the glove on its spring (out of sight in the box till it goes)
	var gs := Parts.begin()
	# (a boxing glove: a round fist, its thumb, a white cuff with a red band)
	Parts.ball(gs, Vector3(0, 0, -0.2), 1.0, red, 14, 8, Vector3(0.88, 0.78, 0.84))
	Parts.ball(gs, Vector3(0.82, -0.12, -0.1), 0.5, red.darkened(0.12), 10, 6, Vector3(0.6, 0.72, 1.0))
	Parts.cone(gs, Vector3(0, 0, 0.45), Vector3(0, 0, 1.05), 0.66, 0.72, Color("#f4f1ea"), 14)
	Parts.cyl(gs, Vector3(0, 0, 0.72), Vector3(0, 0, 0.84), 0.735, red, 14)
	_glove = Parts.part(self, gs, Vector3.ZERO, "Glove")
	for i in RINGS:
		var rs := Parts.begin()
		Parts.cyl(rs, Vector3(0, 0, -0.07), Vector3(0, 0, 0.07), 0.42, Color("#8a9199"), 12)
		_coils.append(Parts.part(self, rs, Vector3.ZERO, "Coil"))
	_out(0.0)

func reset() -> void:
	phase = "idle"
	_t = 0.0
	_lid.rotation.x = 0.0
	_out(0.0)
	for n in [_lid, _glove] + _coils:
		n.reset_physics_interpolation()

## the mat (grown by `grow`), in the box's own space
func _on_mat(q: Vector3, grow: float) -> bool:
	return absf(q.x) < SIZE * 0.5 + grow and q.z < -SIZE * 0.5 + 0.2 and q.z > -(SIZE * 0.5 + reach) - grow and q.y > -0.5 and q.y < 3.0

func _on_lid(q: Vector3) -> bool:
	return absf(q.x) < SIZE * 0.5 and absf(q.z) < SIZE * 0.5 and q.y > TOP - 0.3 and q.y < TOP + 1.6

func _physics_process(dt: float) -> void:
	_t += dt
	match phase:
		"idle":
			for f in fighters:
				if not is_instance_valid(f) or not f.alive or f.downed:
					continue
				var q := to_local(f.global_position)
				if _on_mat(q, NEAR) or _on_lid(q):
					phase = "tune"
					_t = 0.0
					Sfx.play(self, "jack_tune", global_position + Vector3.UP * 2.0, 0.0, 1.0, 32.0)
					break
		"tune":
			var k := _t / TUNE
			_crank.rotation.x -= dt * (3.0 + 10.0 * k)
			_lid.rotation.x = absf(sin(_t * (9.0 + 16.0 * k))) * (0.01 + 0.05 * k * k)   # (the lid rattling, harder as it comes)
			if _t >= TUNE:
				_pop()
		"open":
			var e := 0.0
			if _t < 0.12:
				e = 1.0 - pow(1.0 - _t / 0.12, 2.0)
			elif _t < OPEN - 0.6:
				e = 1.0 + 0.07 * sin((_t - 0.12) * 26.0) * exp(-(_t - 0.12) * 4.0)   # (the spring's wobble)
			else:
				e = 1.0 - smoothstep(0.0, 1.0, (_t - (OPEN - 0.6)) / 0.5)
			_out(e)
			_lid.rotation.x = deg_to_rad(112.0) * (minf(_t / 0.1, 1.0) if _t < OPEN - 0.4 else 1.0 - smoothstep(0.0, 1.0, (_t - (OPEN - 0.4)) / 0.4))
			if _t >= OPEN:
				phase = "rest"
				_t = 0.0
				_lid.rotation.x = 0.0
				_out(0.0)
		"rest":
			if _t >= REST:
				phase = "idle"

## it goes: the glove over the mat, the lid up under whoever is on it
func _pop() -> void:
	phase = "open"
	_t = 0.0
	pops += 1
	Sfx.play(self, "jack_pop", global_position + Vector3.UP * 2.0, 2.0, 1.0, 46.0)
	if knocks == null:
		return
	var way := -global_basis.z
	for f in fighters:
		if not is_instance_valid(f) or not f.alive or f.zip_ride:
			continue
		var q := to_local(f.global_position)
		if _on_lid(q):
			knocks.lift(f, land, over, rise)
		elif _on_mat(q, 0.0):
			knocks.knock(f, self, HARM, way * 24.0 + Vector3.UP * 12.0, global_position + Vector3.UP * 1.3, 0.6)

## the glove `e` of the way out (0: in the box), and its spring's coils behind it
func _out(e: float) -> void:
	var show := e > 0.02
	_glove.visible = show
	for c in _coils:
		c.visible = show
	if not show:
		return
	var p0 := Vector3(0, TOP - 0.3, 0)
	var p1 := Vector3(0, TOP + 2.6, -(SIZE * 0.5 + reach * 0.35))
	var p2 := Vector3(0, 1.3, -(SIZE * 0.5 + reach - 1.0))
	var at := func(s: float) -> Vector3: return p0 * (1.0 - s) * (1.0 - s) + p1 * 2.0 * (1.0 - s) * s + p2 * s * s
	var way := func(s: float) -> Vector3: return ((p1 - p0) * (1.0 - s) + (p2 - p1) * s).normalized()
	_glove.transform = Transform3D(Basis.looking_at(way.call(e), Vector3.UP), at.call(e))
	for i in RINGS:
		var s := e * (i + 0.5) / RINGS
		(_coils[i] as Node3D).transform = Transform3D(Basis.looking_at(way.call(s), Vector3.RIGHT), at.call(s))

## (a bot: the map's escape_for) off the mat while the tune plays, else INF
func danger_for(f: Node3D) -> Vector3:
	if phase != "tune":
		return Vector3.INF
	var q := to_local(f.global_position)
	if not _on_mat(q, 0.8):
		return Vector3.INF
	var side := exit_side if exit_side != 0.0 else (1.0 if q.x >= 0.0 else -1.0)
	return to_global(Vector3(side * (SIZE * 0.5 + 3.0), q.y, q.z))
