extends AnimatableBody3D
## A boat you ride (Pete, 10 Dec: "Create 2 boats in code that are AAA quality for the new map we are building, they
## will sit in the water, bobbing up and down, drifting from one side to the other and be useable for players to jump
## in and of to cross the water"). Made in code so any map can place them (Lighthouse Cove's harbour first), in the
## studio's look (fun and cartoony, made to a premium standard). Two kinds:
## - "rowboat": a clinker-built rowing boat, cream with a coral top plank, varnished inside: bow and stern seats, oars
##   stowed along the sides, brass rowlocks, a coil of rope, a bucket, a rope fender each side.
## - "fishing": a navy fishing boat, twice the deck: a little cream cabin amidships with room to walk past it on
##   both sides and a red roof you can jump onto, a foredeck with a mooring post (a fish box is the step up to it),
##   a mast with a lantern and a pennant, a life ring and a ship's wheel on the cabin's sides, a stern locker with a
##   lobster pot, fenders down both sides.
##   var b := Boat.make("rowboat")
##   level.add_child(b)                    # AFTER the bots' navmesh is baked (it reads static colliders: a boat
##   b.set_route(shore_a, shore_b)         #  added before would be baked in where it starts)
##   b.water_y = ...                       # the water's level, any time (a tide: set it every tick)
##   b.phase = 0.5                         # where in its crossing it starts (two boats on one crossing: 0 and 0.5)
## It moves by itself: it waits `dwell` seconds at a shore, drifts across at `speed`, waits, and drifts back, bow
## first one way and stern first the other, swaying off its line a little in the middle. It bobs and rolls on the
## water, dips and heels under whoever steps in, and carries them (it's a moving floor, as the rope bridges' planks
## are). The sides are low enough amidships to step over (fighter.gd STEP) and the whole hull is solid to shots.
## Its origin is on the water line amidships; -Z is the bow. The mesh and materials are made once a kind and shared.

const Sfx := preload("res://audio/sfx.gd")
const Palette := preload("res://level/palette.gd")
const Materials := preload("res://level/materials.gd")

const LAYER_WORLD := 1
const LAYER_BODY := 2      # standing players (fighter.gd)

## each kind's shape, in metres (the characters are big: 2.25 m tall, so the boats are about 1.3 x life size):
## len, beam (half the width at the widest), free (the side's height over the water amidships), draft, deck (the
## floor's height over the water: over the wave tops, so no water shows inside), sheer_bow / sheer_stern (how much the
## side rises to each end), transom (the stern's width as a share of the widest), widest (where along, from the
## stern), bow_full (under 1: a fuller bow), rake (how far the stem leans forward), wall (the hull's thickness),
## strakes (overlapping planks a side; 0: a smooth hull), speed (m/s across), dwell (s at each shore)
const KINDS := {
	"rowboat": {"name": "PUFFIN", "len": 5.4, "beam": 1.08, "free": 0.56, "draft": 0.3, "deck": 0.16, "sheer_bow": 0.3,
		"sheer_stern": 0.1, "transom": 0.7, "widest": 0.45, "bow_full": 0.72, "rake": 0.32, "wall": 0.05, "strakes": 7,
		"speed": 2.4, "dwell": 3.5,
		"hull": "#f3eee2", "accent": "#e2604d", "bottom": "#9c4a3a", "inside": "#c9945a", "trim": "#8a5a34"},
	"fishing": {"name": "SALTY DOG", "len": 8.6, "beam": 1.8, "free": 0.72, "draft": 0.45, "deck": 0.24, "sheer_bow": 0.4,
		"sheer_stern": 0.06, "transom": 0.74, "widest": 0.42, "bow_full": 0.68, "rake": 0.5, "wall": 0.07, "strakes": 0,
		"speed": 2.4, "dwell": 3.5,
		"hull": "#2f4f7a", "accent": "#f3eee2", "bottom": "#a8453a", "inside": "#e9e2d2", "trim": "#8a5a34"},
}
const STATIONS := 26       # cross-sections along the hull
const LAP := 0.034         # how far each overlapping plank stands out from the one above it

# how it sits and moves on the water (mine; tune freely)
const BOB := 0.045         # metres up and down
const ROLL := 1.6          # degrees side to side, at rest
const PITCH := 0.9
const SWAY := 0.28         # metres off its line in mid crossing, and
const YAW := 2.4           # degrees off its heading
const RIDER_DIP := 0.022   # metres lower for each rider (up to four)
const RIDER_ROLL := 2.6    # degrees of heel with one rider at the rail, to at most
const RIDER_MAX := 4.0
const SPRING := 26.0       # the dip and heel swing in like a weight on a spring (stiffness, damping)
const DAMP := 4.2

static var _meshes := {}   # kind -> ArrayMesh
static var _mats := {}     # material id -> Material
static var _texs := {}

var kind := "rowboat"
var water_y := 0.0
var speed := 2.4
var dwell := 3.5
var phase := 0.0           # 0..1 of the whole there-and-back
var riders := 0            # (the checks) who's aboard now
var along := 0.0           # 0 at the first shore, 1 at the second
var _a := Vector3.ZERO
var _b := Vector3(0, 0, -20)
var _routed := false
var _t := 0.0
var _seed := 0.0
var _area: Area3D
var _half := Vector3.ONE   # the deck's half-size, for the riders' weight
var _dip := 0.0
var _dip_v := 0.0
var _heel := Vector2.ZERO  # x: roll, y: pitch (radians) from the riders and the pull away
var _heel_v := Vector2.ZERO
var _last_along := 0.0

## a boat of `kind`, ready to add to the map
static func make(kind_name := "rowboat") -> AnimatableBody3D:
	var b: AnimatableBody3D = new()
	b.kind = kind_name if KINDS.has(kind_name) else "rowboat"
	b._build()
	return b

## the two spots it drifts between (their y is ignored: it rides at water_y), bow towards `b`
func set_route(a: Vector3, b: Vector3) -> void:
	_a = Vector3(a.x, 0.0, a.z)
	_b = Vector3(b.x, 0.0, b.z)
	_routed = true
	if is_inside_tree():
		_place(0.0)
		reset_physics_interpolation()   # (put there, not slid there from where _ready had it)

## where its middle is at each shore (for a map's jetties and its bots' links)
func ends() -> Array:
	return [Vector3(_a.x, water_y, _a.z), Vector3(_b.x, water_y, _b.z)]

## the top of its floor, over the water's level
func deck_y() -> float:
	return float(KINDS[kind].deck)

func _build() -> void:
	var k: Dictionary = KINDS[kind]
	name = "Boat_" + kind
	speed = float(k.speed)
	dwell = float(k.dwell)
	collision_layer = LAYER_WORLD
	collision_mask = 0
	sync_to_physics = true
	# (16 Dec) it moves at the physics tick, its riders are drawn between ticks: so is the boat, or it juddered under them
	# (the game's root turns smoothing off, main.gd; only what asks for it has it)
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	set_meta("surface", "wood")   # (footsteps: audio/surfaces.gd)
	set_meta("boat", kind)
	_seed = float(get_instance_id() % 997) * 0.013   # (two of a kind don't bob as one)
	var mi := MeshInstance3D.new()
	mi.name = "Look"
	mi.mesh = _mesh(kind)
	mi.gi_mode = GeometryInstance3D.GI_MODE_DYNAMIC
	add_child(mi)
	_name_plate(k)
	_colliders(k)

func _ready() -> void:
	if not _routed:
		_a = Vector3(global_position.x, 0.0, global_position.z)
		_b = _a + global_transform.basis * Vector3(0, 0, -1.0) * 0.01
	_place(0.0)
	reset_physics_interpolation()

func _physics_process(dt: float) -> void:
	_place(dt)

## one step of its crossing, its bob and its riders' weight
func _place(dt: float) -> void:
	_t += dt
	var span := _a.distance_to(_b)
	var travel := maxf(span / maxf(speed, 0.05), 0.01)
	var cycle := 2.0 * (travel + dwell)
	var tt := fposmod(_t + phase * cycle, cycle)
	var u := 0.0
	if tt < dwell:
		u = 0.0
	elif tt < dwell + travel:
		u = (tt - dwell) / travel
	elif tt < 2.0 * dwell + travel:
		u = 1.0
	else:
		u = 1.0 - (tt - 2.0 * dwell - travel) / travel
	along = u * u * (3.0 - 2.0 * u)   # eases away from a shore and in to the other
	var pull := 0.0                   # m/s along its heading (the end that leads lifts a little)
	if dt > 0.0:
		pull = clampf((along - _last_along) * span / dt, -4.0, 4.0)
	_last_along = along
	var head := (_b - _a)
	var yaw0 := atan2(-head.x, -head.z) if head.length() > 0.02 else rotation.y
	var mid := sin(along * PI)        # 0 at the shores, 1 in mid crossing
	var w := _t + _seed
	var side := Vector3(cos(yaw0), 0.0, -sin(yaw0))
	var p := _a.lerp(_b, along) + side * sin(w * 0.43) * SWAY * mid
	_riders(dt, pull)
	p.y = water_y + sin(w * 2.03) * BOB + sin(w * 3.3 + 1.7) * BOB * 0.3 + _dip
	var yaw := yaw0 + sin(w * 0.31 + 0.6) * deg_to_rad(YAW) * (0.35 + 0.65 * mid)
	var roll := sin(w * 1.7) * deg_to_rad(ROLL) + sin(w * 2.9 + 0.4) * deg_to_rad(ROLL) * 0.25 + _heel.x
	var pitch := sin(w * 1.47 + 1.1) * deg_to_rad(PITCH) + _heel.y
	var bs := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch) * Basis(Vector3.BACK, roll)
	global_transform = Transform3D(bs, p)

## whoever's standing in it: it sits lower, heels towards them, and rocks as they step in
func _riders(dt: float, pull: float) -> void:
	if dt <= 0.0 or _area == null:
		return
	var n := 0
	var lean := Vector2.ZERO
	for body in _area.get_overlapping_bodies():
		var cb := body as CharacterBody3D
		if cb == null or not cb.is_on_floor():
			continue
		var q := to_local(cb.global_position)
		var kd: Dictionary = KINDS[kind]
		if absf(q.x) > _beam(kd, clampf(0.5 - q.z / float(kd.len), 0.0, 1.0)) + 0.15:
			continue   # (beside it, on a jetty or in the water)
		n += 1
		lean += Vector2(clampf(q.x / _half.x, -1.0, 1.0), clampf(q.z / _half.z, -1.0, 1.0))
	if n > riders and is_inside_tree():   # someone stepped in: the boards knock, the hull creaks
		Sfx.play(self, "plank%d" % (1 + randi() % 3), global_position + Vector3.UP * 0.4, -5.0, randf_range(0.8, 0.95), 26.0)
		Sfx.play(self, "rope_creak", global_position + Vector3.UP * 0.4, -10.0, randf_range(0.7, 0.9), 22.0)
		_dip_v -= 0.22
	riders = n
	var want_dip := -RIDER_DIP * minf(n, 4.0)
	_dip_v += ((want_dip - _dip) * SPRING - _dip_v * DAMP) * dt
	_dip += _dip_v * dt
	var cap := deg_to_rad(RIDER_MAX)
	var want := Vector2(clampf(-lean.x * deg_to_rad(RIDER_ROLL), -cap, cap),
		clampf(lean.y * deg_to_rad(RIDER_ROLL) * 0.4 + pull * deg_to_rad(0.45), -cap, cap))
	_heel_v += ((want - _heel) * SPRING - _heel_v * DAMP) * dt
	_heel += _heel_v * dt

# ---------------------------------------------------------------- what's solid

func _colliders(k: Dictionary) -> void:
	var half_l := float(k.len) * 0.5
	var deck := float(k.deck)
	var wall := float(k.wall)
	# the hull under the floor: the floor's outline down to the keel's
	var pts := PackedVector3Array()
	for i in 13:
		var t := i / 12.0
		var xd := _floor_half(k, t)
		var z := _hp(k, t, 0.0, 0.0).z
		for sx: float in [-1.0, 1.0]:
			pts.append(Vector3(xd * sx, deck, z))
			pts.append(Vector3(xd * 0.35 * sx, _keel(k, t), z))
	var sh := ConvexPolygonShape3D.new()
	sh.points = pts
	_shape(sh, Transform3D.IDENTITY)
	# the sides: a run of low walls along each rail, and the stern's
	var n := 9
	for i in n:
		var t0 := i / float(n)
		var t1 := (i + 1) / float(n)
		var p0 := _hp(k, t0, 1.0, wall * 0.5)
		var p1 := _hp(k, t1, 1.0, wall * 0.5)
		var top := maxf(p0.y, p1.y) + 0.03
		for sx: float in [-1.0, 1.0]:
			var a := Vector3(p0.x * sx, 0.0, p0.z)
			var b := Vector3(p1.x * sx, 0.0, p1.z)
			var box := BoxShape3D.new()
			box.size = Vector3(wall + 0.08, top - deck, a.distance_to(b) + 0.06)
			var d := (b - a).normalized()
			_shape(box, Transform3D(Basis(Vector3.UP, atan2(-d.x, -d.z)), (a + b) * 0.5 + Vector3.UP * (deck + top) * 0.5))
	var stern := _hp(k, 0.0, 1.0, 0.0)
	var sb := BoxShape3D.new()
	sb.size = Vector3(stern.x * 2.0, stern.y + 0.03 - deck, wall + 0.08)
	_shape(sb, Transform3D(Basis(), Vector3(0, (deck + stern.y + 0.03) * 0.5, stern.z - wall * 0.5)))
	for part: Array in _solids(k):
		var bx := BoxShape3D.new()
		bx.size = part[1]
		_shape(bx, Transform3D(Basis(), part[0]))
	if kind == "fishing":   # the foredeck: a wedge to stand on
		var fp := PackedVector3Array()
		for i in 7:
			var t := lerpf(FORE_T, 1.0, i / 6.0)
			var e := _hp(k, t, 1.0, wall)
			for sx: float in [-1.0, 1.0]:
				fp.append(Vector3(e.x * sx, e.y + 0.02, e.z))
				fp.append(Vector3(e.x * sx, e.y - 0.12, e.z))
		var fs := ConvexPolygonShape3D.new()
		fs.points = fp
		_shape(fs, Transform3D.IDENTITY)
	# who's aboard: a box over the whole deck
	_half = Vector3(float(k.beam), 2.2, half_l)
	_area = Area3D.new()
	_area.name = "Aboard"
	_area.collision_layer = 0
	_area.collision_mask = LAYER_BODY
	_area.monitorable = false
	var ar := BoxShape3D.new()
	ar.size = Vector3(float(k.beam) * 2.0, 4.4, float(k.len))
	var acs := CollisionShape3D.new()
	acs.shape = ar
	acs.position.y = deck + 2.1
	_area.add_child(acs)
	add_child(_area)

func _shape(sh: Shape3D, at: Transform3D) -> void:
	var cs := CollisionShape3D.new()
	cs.shape = sh
	cs.transform = at
	add_child(cs)

## the solid boxes aboard: [centre, size] (the seats, the cabin, the locker)
static func _solids(k: Dictionary) -> Array:
	var half_l := float(k.len) * 0.5
	var deck := float(k.deck)
	var out := []
	if int(k.strakes) > 0:   # the rowing boat's stern and bow seats
		out.append([Vector3(0, deck + SEAT * 0.5, half_l - 0.47), Vector3(_floor_half(k, 0.09) * 2.0, SEAT, 0.78)])
		out.append([Vector3(0, deck + SEAT * 0.5, -half_l + 0.95), Vector3(_floor_half(k, 0.82) * 2.0, SEAT, 0.9)])
	else:
		out.append([Vector3(0, deck + CABIN_H * 0.5, (CABIN_Z0 + CABIN_Z1) * 0.5), Vector3(CABIN_W * 2.0, CABIN_H, CABIN_Z1 - CABIN_Z0)])
		out.append([Vector3(0, deck + CABIN_H + 0.05, (CABIN_Z0 + CABIN_Z1) * 0.5), Vector3(CABIN_W * 2.0, 0.1, CABIN_Z1 - CABIN_Z0 + 0.2)])
		out.append([Vector3(0, deck + STEP_BOX.y * 0.5, _hp(k, FORE_T, 1.0, float(k.wall)).z + 0.05 + STEP_BOX.z * 0.5), STEP_BOX])
		out.append([Vector3(0, deck + LOCKER * 0.5, half_l - 0.5), Vector3(_floor_half(k, 0.06) * 2.0, LOCKER, 0.72)])
		out.append([Vector3(-0.55, deck + LOCKER + 0.19, half_l - 0.5), Vector3(0.74, 0.38, 0.5)])   # the lobster pot
	return out

# ---------------------------------------------------------------- the hull's shape

## half the hull's width at the rail, `t` along from the stern (0) to the bow (1)
static func _beam(k: Dictionary, t: float) -> float:
	var tm := float(k.widest)
	if t <= tm:
		return float(k.beam) * (float(k.transom) + (1.0 - float(k.transom)) * sin(t / tm * PI * 0.5))
	return float(k.beam) * pow(maxf(cos((t - tm) / (1.0 - tm) * PI * 0.5), 0.0), float(k.bow_full))

## the rail's height over the water
static func _sheer(k: Dictionary, t: float) -> float:
	var tm := float(k.widest)
	var f := maxf(t - tm, 0.0) / (1.0 - tm)
	var a := maxf(tm - t, 0.0) / tm
	return float(k.free) + float(k.sheer_bow) * f * f + float(k.sheer_stern) * a * a

## the keel's depth: deepest amidships, sweeping up to the stem and a little to the stern
static func _keel(k: Dictionary, t: float) -> float:
	return -float(k.draft) * (1.0 - 0.8 * smoothstep(0.72, 1.0, t)) * (0.84 + 0.16 * smoothstep(0.0, 0.4, t))

## the bilge's roundness (x) and the side's fullness (y) at t: rounder amidships, a sharper V at the bow
static func _curve(t: float) -> Vector2:
	var bow := smoothstep(0.5, 1.0, t)
	return Vector2(lerpf(2.3, 1.2, bow), lerpf(1.75, 1.12, bow))

## a point on the starboard (+x) side: s from the keel (0) round to the rail (1), `inset` metres inside the skin
static func _hp(k: Dictionary, t: float, s: float, inset: float) -> Vector3:
	var b := maxf(_beam(k, t) - inset, 0.0)
	var kl := _keel(k, t) + inset
	var h := _sheer(k, t)
	var c := _curve(t)
	var yf := pow(clampf(s, 0.0, 1.0), c.y)
	var half_l := float(k.len) * 0.5
	var z := lerpf(half_l, -half_l, t) - float(k.rake) * smoothstep(0.8, 1.0, t) * yf + 0.1 * yf * pow(1.0 - t, 3.0)
	return Vector3(b * (1.0 - pow(1.0 - clampf(s, 0.0, 1.0), c.x)), kl + (h - kl) * yf, z)

## the skin's outward normal there (across the hull)
static func _hn(k: Dictionary, t: float, s: float) -> Vector3:
	var d := _hp(k, t, minf(s + 0.01, 1.0), 0.0) - _hp(k, t, maxf(s - 0.01, 0.0), 0.0)
	var n := Vector3(d.y, -d.x, 0.0)
	return n.normalized() if n.length() > 1e-6 else Vector3.RIGHT

## s where the side is `y` over the water, `inset` inside the skin
static func _s_at(k: Dictionary, t: float, y: float, inset: float) -> float:
	var kl := _keel(k, t) + inset
	var h := _sheer(k, t)
	return pow(clampf((y - kl) / maxf(h - kl, 0.001), 0.0, 1.0), 1.0 / _curve(t).y)

## half the floor's width at t
static func _floor_half(k: Dictionary, t: float) -> float:
	return _hp(k, t, _s_at(k, t, float(k.deck), float(k.wall)), float(k.wall)).x

static func _stations() -> PackedFloat32Array:
	var ts := PackedFloat32Array()
	for i in STATIONS:
		ts.append(1.0 - pow(1.0 - i / float(STATIONS - 1), 1.25))   # closer together towards the bow
	return ts

# ---------------------------------------------------------------- the model

const SEAT := 0.3          # the rowing boat's seats, over its floor
const FORE_T := 0.76       # the fishing boat's foredeck starts here
const CABIN_Z0 := -0.35    # its cabin, amidships with room to walk past each side: front and back (z), half its
const CABIN_Z1 := 1.05     # width, its height over the deck
const CABIN_W := 0.62
const STEP_BOX := Vector3(1.0, 0.34, 0.56)   # the fish box you step up to the foredeck from
const CABIN_H := 1.7
const LOCKER := 0.42       # its stern locker's height

static func _mesh(kind_name: String) -> ArrayMesh:
	if _meshes.has(kind_name):
		return _meshes[kind_name]
	var k: Dictionary = KINDS[kind_name]
	var m := {}
	_hull(m, k)
	if int(k.strakes) > 0:
		_fit_rowboat(m, k)
	else:
		_fit_fishing(m, k)
	var am := ArrayMesh.new()
	var keys := m.keys()
	keys.sort()
	for key in keys:
		var st: SurfaceTool = m[key]
		st.generate_tangents()
		st.commit(am)
		am.surface_set_material(am.get_surface_count() - 1, _material(String(key)))
	_meshes[kind_name] = am
	return am

static func _hull(m: Dictionary, k: Dictionary) -> void:
	var ts := _stations()
	var wall := float(k.wall)
	var deck := float(k.deck)
	var paint := "paint:" + String(k.hull)
	var accent := "paint:" + String(k.accent)
	var bottom := "paint:" + String(k.bottom)
	var trim := "wood:" + String(k.trim)
	var n := int(k.strakes)
	if n > 0:
		# overlapping planks: each one's lower edge stands out over the plank below, the lap's little face shows, and
		# the plank below is darker just under it (the lap's shadow, drawn in, so the planks read from any side)
		for kx in n:
			var s0 := kx / float(n)
			var s1 := (kx + 1) / float(n)
			var rows := []
			var lap_rows := []
			var lap_n := []
			var shade_rows := []
			var top := 0.8 if kx < n - 1 else 1.0   # (where its own colour stops and the shadow starts)
			for t in ts:
				var fade := LAP * (1.0 - smoothstep(0.88, 1.0, t))
				var row := PackedVector3Array()
				for c in 4:
					var f := c / 3.0 * top
					var s := lerpf(s0, s1, f)
					row.append(_hp(k, t, s, 0.0) + _hn(k, t, s) * fade * (1.0 - f))
				rows.append(row)
				if kx < n - 1:
					var sa := lerpf(s0, s1, top)
					shade_rows.append(PackedVector3Array([_hp(k, t, sa, 0.0) + _hn(k, t, sa) * fade * (1.0 - top), _hp(k, t, s1, 0.0)]))
					var base := _hp(k, t, s1, 0.0)
					lap_rows.append(PackedVector3Array([base, base + _hn(k, t, s1) * fade]))
					var down := (_hp(k, t, s1 - 0.02, 0.0) - _hp(k, t, s1 + 0.02, 0.0)).normalized()
					lap_n.append(PackedVector3Array([down, down]))
			var key := accent if kx == n - 1 else (bottom if kx < 3 else paint)
			_grid2(m, key, rows, Vector3(1.0, -0.6, 0.0))
			if kx < n - 1:
				_grid2(m, "paint:#" + Color(key.trim_prefix("paint:")).darkened(0.2).to_html(false), shade_rows, Vector3(1.0, -0.6, 0.0))
				_grid2(m, accent if kx == n - 2 else (bottom if kx < 2 else paint), lap_rows, lap_n, true)
	else:
		# a smooth hull in four bands: the bottom paint, a white boot stripe on the water line, the hull colour, and
		# a band of the trim colour under the rail
		var cols := [bottom, "paint:#f3eee2", paint, accent]
		for bi in 4:
			var rows := []
			for t in ts:
				var h := _sheer(k, t)
				var edges := [0.0, _s_at(k, t, 0.05, 0.0), _s_at(k, t, 0.14, 0.0), _s_at(k, t, h - 0.2, 0.0), 1.0]
				var row := PackedVector3Array()
				var n_c := 9 if bi == 0 else 4
				for c in n_c:
					row.append(_hp(k, t, lerpf(float(edges[bi]), float(edges[bi + 1]), c / float(n_c - 1)), 0.0))
				rows.append(row)
			_grid2(m, String(cols[bi]), rows, Vector3(1.0, -0.6, 0.0))
		# the rubbing strake: a rounded rail along the side under the top band
		var rp := PackedVector3Array()
		var rr := []
		for t in ts:
			var s := _s_at(k, t, _sheer(k, t) - 0.2, 0.0)
			rp.append(_hp(k, t, s, 0.0))
			rr.append(_plan_out(k, t))
		_sweep2(m, trim, rp, rr, Vector3.UP, -0.01, 0.045, -0.035, 0.035)
	# the inside of the sides, from the floor up to the rail
	var inside := ("wood:" if n > 0 else "paint:") + String(k.inside)
	var rows_in := []
	for t in ts:
		var sd := _s_at(k, t, deck - 0.02, wall)
		var row := PackedVector3Array()
		for c in 5:
			row.append(_hp(k, t, lerpf(sd, 1.0, c / 4.0), wall))
		rows_in.append(row)
	_grid2(m, inside, rows_in, Vector3(-1.0, 0.25, 0.0))
	# the floor: boards running fore and aft
	var rows_f := []
	var uv_f := []
	for t in ts:
		var xd := _floor_half(k, t)
		if xd < 0.03:
			break
		var z := _hp(k, t, 0.0, 0.0).z
		rows_f.append(PackedVector3Array([Vector3(-xd, deck, z), Vector3(xd, deck, z)]))
		uv_f.append(PackedVector2Array([Vector2(z, -xd), Vector2(z, xd)]))
	_grid(m, "deck:" + String(k.inside if n > 0 else "#c9a26b"), rows_f, Vector3.UP, false, uv_f)
	# the rail (gunwale): a varnished cap along the top of each side, and across the stern
	var gp := PackedVector3Array()
	var gr := []
	for t in ts:
		gp.append(_hp(k, t, 1.0, 0.0))
		gr.append(_plan_out(k, t))
	_sweep2(m, trim, gp, gr, Vector3.UP, -wall - 0.035, 0.035, -0.03, 0.035)
	var st0 := _hp(k, 0.0, 1.0, 0.0)
	_box(m, trim, Vector3(0, st0.y + 0.0025, st0.z - wall * 0.5), Vector3(st0.x * 2.0 + 0.07, 0.065, wall + 0.07))
	# the stern's flat end, outside and in
	for face: Array in [[0.0, 1.0, paint], [wall, -1.0, inside]]:
		var ring := PackedVector3Array()
		for sx: float in [-1.0, 1.0]:
			for c in 13:
				var q := _hp(k, 0.0, (c / 12.0) if sx > 0.0 else (1.0 - c / 12.0), float(face[0]))
				ring.append(Vector3(q.x * sx * -1.0, q.y, q.z - float(face[0]) * 1.2))
		var mid := Vector3.ZERO
		for q in ring:
			mid += q / ring.size()
		_fan(m, String(face[2]), mid, ring, Vector3(0, 0.05, float(face[1])).normalized())
	# the keel, running on up the bow as the stem post
	var kp := PackedVector3Array()
	for t in ts:
		kp.append(_hp(k, t, 0.0, 0.0))
	for c in range(1, 11):
		kp.append(_hp(k, 1.0, c / 10.0, 0.0))
	var top := kp[kp.size() - 1]
	kp.append(top + (top - kp[kp.size() - 2]).normalized() * 0.14)
	var ko := []
	for i in kp.size():
		var tg := (kp[mini(i + 1, kp.size() - 1)] - kp[maxi(i - 1, 0)]).normalized()
		ko.append(tg.cross(Vector3.RIGHT).normalized())
	_sweep(m, trim, kp, Vector3.RIGHT, ko, -0.04, 0.04, -0.02, 0.075)

## the rowing boat's fittings
static func _fit_rowboat(m: Dictionary, k: Dictionary) -> void:
	var half_l := float(k.len) * 0.5
	var deck := float(k.deck)
	var wall := float(k.wall)
	var wood := "wood:" + String(k.inside)
	var trim := "wood:" + String(k.trim)
	var brass := "metal:#d6a73e"
	# ribs up the inside of each side
	var z := half_l - 0.9
	while z > -half_l + 1.3:
		var t := (half_l - z) / float(k.len)
		var sd := _s_at(k, t, deck - 0.01, wall)
		var rp := PackedVector3Array()
		var ro := []
		for c in 7:
			var s := lerpf(sd, 0.97, c / 6.0)
			rp.append(_hp(k, t, s, wall))
			ro.append(-_hn(k, t, s))
		_sweep2(m, trim, rp, Vector3.BACK, ro, -0.02, 0.02, -0.005, 0.028)
		z -= 0.36
	# the stern and bow seats: a plank top, a board down its front
	for seat: Array in _solids(k):
		var c: Vector3 = seat[0]
		var sz: Vector3 = seat[1]
		var fore := -1.0 if c.z > 0.0 else 1.0   # which way its front faces
		var zt := (half_l - c.z) / float(k.len)
		var rows := []
		var uvs := []
		for i in 6:
			var zz := c.z - sz.z * 0.5 + sz.z * i / 5.0
			var tt := (half_l - zz) / float(k.len)
			var x := minf(_hp(k, tt, _s_at(k, tt, deck + SEAT, wall), wall).x, maxf(_beam(k, tt) - wall, 0.0)) + 0.01
			rows.append(PackedVector3Array([Vector3(-x, deck + SEAT, zz), Vector3(x, deck + SEAT, zz)]))
			uvs.append(PackedVector2Array([Vector2(-x, zz), Vector2(x, zz)]))
		_grid(m, "deck:" + String(k.inside), rows, Vector3.UP, false, uvs)
		var xf := _floor_half(k, zt - fore * 0.5 * sz.z / float(k.len))
		_box(m, wood, Vector3(0, deck + SEAT * 0.5 - 0.01, c.z + fore * (sz.z * 0.5 - 0.02)), Vector3(xf * 2.0 + 0.1, SEAT - 0.02, 0.04))
		_box(m, trim, Vector3(0, deck + SEAT + 0.012, c.z + fore * (sz.z * 0.5 - 0.02)), Vector3(xf * 2.0 + 0.16, 0.035, 0.07))
	# a rowlock amidships on each rail: a wooden block, a brass crutch
	for sx: float in [-1.0, 1.0]:
		var e := _hp(k, 0.47, 1.0, 0.0)
		var at := Vector3((e.x - wall * 0.5) * sx, e.y + 0.035, e.z)
		_box(m, trim, at + Vector3(0, 0.02, 0), Vector3(wall + 0.09, 0.04, 0.26))
		_cyl(m, brass, at + Vector3(0, 0.04, 0), at + Vector3(0, 0.1, 0), 0.016, 0.016, 8)
		for dz: float in [-0.045, 0.045]:
			_cyl(m, brass, at + Vector3(0, 0.1, dz * 0.2), at + Vector3(0, 0.2, dz), 0.012, 0.012, 6)
		_cyl(m, brass, at + Vector3(0, 0.1, -0.012), at + Vector3(0, 0.1, 0.012), 0.02, 0.02, 8)
	# the oars, stowed on the floor along each side, blades aft
	for sx: float in [-1.0, 1.0]:
		var x := (_floor_half(k, 0.5) - 0.13) * sx
		var a := Vector3(x * 0.82, deck + 0.04, -half_l + 1.55)
		var b := Vector3(x, deck + 0.04, half_l - 1.75)
		_cyl(m, wood, a, b, 0.026, 0.03, 8)
		_cyl(m, trim, a, a + (b - a).normalized() * 0.3, 0.031, 0.031, 8)   # the grip
		var blade := b + (b - a).normalized() * 0.36
		_box(m, wood, blade, Vector3(0.17, 0.022, 0.74), Basis(Vector3.UP, atan2((b - a).x, (b - a).z)))
		_box(m, "paint:" + String(k.accent), blade + (b - a).normalized() * 0.3, Vector3(0.172, 0.024, 0.16), Basis(Vector3.UP, atan2((b - a).x, (b - a).z)))
	# the breasthook: a varnished plate over the bow where the rails meet
	var bh := []
	for i in 6:
		var t := lerpf(0.86, 1.0, i / 5.0)
		var e := _hp(k, t, 1.0, 0.0)
		var x := maxf(e.x - wall - 0.02, 0.0)
		bh.append(PackedVector3Array([Vector3(-x, e.y + 0.038, e.z), Vector3(x, e.y + 0.038, e.z)]))
	_grid(m, trim, bh, Vector3.UP)
	# a coil of rope on the bow seat, its end run to a brass ring on the breasthook
	var coil := Vector3(0.08, deck + SEAT + 0.026, -half_l + 1.0)
	for i in 3:
		_torus(m, ["plain:#d9c9a0"], coil + Vector3(0, 0.04 * i, 0), Basis(), 0.2 - 0.035 * i, 0.024, 18, 6)
	var e9 := _hp(k, 0.93, 1.0, 0.0)
	var stem := Vector3(0, e9.y + 0.038 + 0.045, e9.z)
	_torus(m, [brass], stem, Basis(Vector3.BACK, PI * 0.5), 0.05, 0.011, 12, 6)
	_rope(m, "plain:#d9c9a0", PackedVector3Array([coil + Vector3(0.2, 0.0, 0.0), coil + Vector3(0.14, 0.03, -0.25),
		stem + Vector3(0.04, -0.2, 0.3), stem + Vector3(0.01, -0.04, 0.06), stem]), 0.02)
	# a rope fender over each side, and a red bucket on the stern seat
	for sx: float in [-1.0, 1.0]:
		_fender(m, k, 0.36, sx, "plain:#e7dcc0", "plain:#b99a66")
	var bk := Vector3(0.5, deck + SEAT + 0.015, half_l - 0.4)
	_cyl(m, "paint:#d8483e", bk, bk + Vector3(0, 0.22, 0), 0.095, 0.125, 12)
	_cyl(m, "plain:#7a2a25", bk + Vector3(0, 0.2, 0), bk + Vector3(0, 0.222, 0), 0.105, 0.115, 12)
	_torus(m, ["metal:#9aa0a8"], bk + Vector3(0, 0.225, 0), Basis(Vector3.RIGHT, 0.3), 0.125, 0.008, 12, 5, 0.0, PI)

## the fishing boat's fittings
static func _fit_fishing(m: Dictionary, k: Dictionary) -> void:
	var half_l := float(k.len) * 0.5
	var deck := float(k.deck)
	var wall := float(k.wall)
	var trim := "wood:" + String(k.trim)
	var cream := "paint:#f3eee2"
	var red := "paint:#d8483e"
	var brass := "metal:#d6a73e"
	var rope := "plain:#d9c9a0"
	# the foredeck, boarded, with a mooring post and a coil of rope
	var rows := []
	var uvs := []
	for i in 9:
		var t := lerpf(FORE_T, 1.0, i / 8.0)
		var e := _hp(k, t, 1.0, wall)
		rows.append(PackedVector3Array([Vector3(-e.x, e.y + 0.02, e.z), Vector3(e.x, e.y + 0.02, e.z)]))
		uvs.append(PackedVector2Array([Vector2(e.z, -e.x), Vector2(e.z, e.x)]))
	_grid(m, "deck:#c9a26b", rows, Vector3.UP, false, uvs)
	var f0 := _hp(k, FORE_T, 1.0, wall)
	_box(m, trim, Vector3(0, f0.y - 0.05, f0.z + 0.02), Vector3(f0.x * 2.0, 0.16, 0.05))   # its edge board
	var post := Vector3(0, _sheer(k, 0.9) + 0.02, _hp(k, 0.9, 1.0, 0.0).z)
	_cyl(m, trim, post, post + Vector3(0, 0.36, 0), 0.07, 0.06, 10)
	_cyl(m, brass, post + Vector3(0, 0.36, 0), post + Vector3(0, 0.39, 0), 0.066, 0.05, 10)
	_cyl(m, brass, post + Vector3(-0.17, 0.24, 0), post + Vector3(0.17, 0.24, 0), 0.02, 0.02, 8)
	var coil := post + Vector3(0.0, 0.026, 0.62)
	for i in 3:
		_torus(m, [rope], coil + Vector3(0, 0.045 * i, 0), Basis(), 0.24 - 0.04 * i, 0.027, 18, 6)
	# the cabin: cream boards, white corner posts, a red roof with a deep edge
	var cz := (CABIN_Z0 + CABIN_Z1) * 0.5
	var cl := CABIN_Z1 - CABIN_Z0
	_box(m, "boards:#f1dc9a", Vector3(0, deck + CABIN_H * 0.5, cz), Vector3(CABIN_W * 2.0, CABIN_H, cl))
	for sx: float in [-1.0, 1.0]:
		for zz: float in [CABIN_Z0, CABIN_Z1]:
			_box(m, cream, Vector3(CABIN_W * sx, deck + CABIN_H * 0.5, zz), Vector3(0.1, CABIN_H, 0.1))
	_box(m, cream, Vector3(0, deck + 0.06, cz), Vector3(CABIN_W * 2.0 + 0.06, 0.12, cl + 0.06))   # the skirting
	_box(m, cream, Vector3(0, deck + CABIN_H - 0.05, cz), Vector3(CABIN_W * 2.0 + 0.08, 0.1, cl + 0.08))
	_box(m, red, Vector3(0, deck + CABIN_H + 0.05, cz), Vector3(CABIN_W * 2.0 + 0.2, 0.1, cl + 0.24))
	_box(m, "paint:#b83a32", Vector3(0, deck + CABIN_H + 0.105, cz), Vector3(CABIN_W * 2.0 + 0.04, 0.012, cl + 0.08))
	# round brass portholes on its sides and front (dark discs, not glass)
	for sx: float in [-1.0, 1.0]:
		_porthole(m, Vector3((CABIN_W + 0.004) * sx, deck + 1.12, cz - 0.34), Basis(Vector3.BACK, -PI * 0.5 * sx), 0.17)
	_porthole(m, Vector3(0, deck + 1.12, CABIN_Z0 - 0.004), Basis(Vector3.RIGHT, -PI * 0.5), 0.19)
	# its back, facing the deck: a panelled door; a life ring on its port side, the ship's wheel on its starboard
	var back := CABIN_Z1 + 0.004
	_box(m, cream, Vector3(0, deck + 0.82, back + 0.012), Vector3(0.6, 1.52, 0.03))
	_box(m, "paint:" + String(k.hull), Vector3(0, deck + 0.82, back + 0.03), Vector3(0.5, 1.42, 0.02))
	for y: float in [0.46, 1.16]:
		_box(m, "paint:#3a628f", Vector3(0, deck + y, back + 0.042), Vector3(0.36, 0.5, 0.012))
	_sphere(m, brass, Vector3(0.19, deck + 0.82, back + 0.07), Vector3.ONE * 0.035)
	var ring := Vector3(-(CABIN_W + 0.07), deck + 1.05, cz + 0.36)
	_torus(m, [red, cream], ring, Basis(Vector3.BACK, PI * 0.5), 0.2, 0.055, 24, 8, 0.0, TAU, 3)
	var hub := Vector3(CABIN_W + 0.1, deck + 1.0, cz + 0.36)
	_cyl(m, brass, Vector3(CABIN_W, hub.y, hub.z), hub + Vector3(0.03, 0, 0), 0.03, 0.03, 8)
	_torus(m, [trim], hub, Basis(Vector3.BACK, -PI * 0.5), 0.19, 0.022, 20, 6)
	_sphere(m, brass, hub + Vector3(0.02, 0, 0), Vector3(0.03, 0.045, 0.045))
	for i in 6:
		var d := Vector3(0.0, sin(i * PI / 3.0), cos(i * PI / 3.0))
		_cyl(m, trim, hub, hub + d * 0.245, 0.014, 0.012, 6)
		_sphere(m, trim, hub + d * 0.245, Vector3.ONE * 0.022, 6, 4)
	# the fish box under the foredeck's edge: the step up to it
	var sb := Vector3(0, deck + STEP_BOX.y * 0.5, f0.z + 0.05 + STEP_BOX.z * 0.5)
	_box(m, "boards:#c9a26b", sb, STEP_BOX - Vector3(0.04, 0.0, 0.04))
	_box(m, trim, sb + Vector3(0, STEP_BOX.y * 0.5 - 0.02, 0), Vector3(STEP_BOX.x, 0.045, STEP_BOX.z))
	for sx: float in [-1.0, 1.0]:
		_torus(m, [rope], sb + Vector3((STEP_BOX.x * 0.5 - 0.005) * sx, 0.02, 0), Basis(Vector3.BACK, PI * 0.5), 0.07, 0.014, 10, 5)
	# on the roof: a short mast at the front with a crosstree, a lantern and a pennant
	var mast := Vector3(0, deck + CABIN_H + 0.1, CABIN_Z0 + 0.22)
	_cyl(m, trim, mast, mast + Vector3(0, 1.7, 0), 0.05, 0.035, 10)
	_sphere(m, brass, mast + Vector3(0, 1.72, 0), Vector3.ONE * 0.05)
	_cyl(m, trim, mast + Vector3(-0.42, 1.05, 0), mast + Vector3(0.42, 1.05, 0), 0.022, 0.022, 8)
	var lamp := mast + Vector3(0.36, 0.8, 0)
	_rope(m, rope, PackedVector3Array([mast + Vector3(0.36, 1.05, 0), lamp + Vector3(0, 0.14, 0)]), 0.008, 5)
	_cyl(m, brass, lamp + Vector3(0, 0.1, 0), lamp + Vector3(0, 0.14, 0), 0.07, 0.02, 10)
	_cyl(m, brass, lamp + Vector3(0, -0.11, 0), lamp + Vector3(0, -0.08, 0), 0.06, 0.06, 10)
	_sphere(m, "glow:#ffd98a", lamp, Vector3(0.062, 0.09, 0.062))
	for i in 4:
		var d := Vector3(cos(i * PI * 0.5 + 0.6), 0, sin(i * PI * 0.5 + 0.6)) * 0.062
		_cyl(m, brass, lamp + d + Vector3(0, -0.09, 0), lamp + d + Vector3(0, 0.1, 0), 0.006, 0.006, 4)
	var fl := mast + Vector3(0, 1.62, 0)
	_flag(m, "flag:" + String(k.bottom), fl, fl + Vector3(0, -0.26, 0), fl + Vector3(0, -0.13, 0.62))
	# stays from the mast head down to the roof's corners
	for sx: float in [-1.0, 1.0]:
		_rope(m, "plain:#5a5148", PackedVector3Array([mast + Vector3(0, 1.5, 0), Vector3((CABIN_W + 0.08) * sx, deck + CABIN_H + 0.1, CABIN_Z1 - 0.1)]), 0.007, 5)
	# the stern locker, boarded, with a lobster pot, two floats and a coil of rope on it
	var lz := half_l - 0.5
	var lw := _floor_half(k, 0.06)
	_box(m, "boards:#c9a26b", Vector3(0, deck + LOCKER * 0.5, lz), Vector3(lw * 2.0, LOCKER, 0.72))
	_box(m, trim, Vector3(0, deck + LOCKER + 0.015, lz), Vector3(lw * 2.0 + 0.04, 0.04, 0.78))
	for sx: float in [-0.5, 0.5]:
		_box(m, brass, Vector3(lw * sx, deck + LOCKER - 0.06, lz - 0.37), Vector3(0.1, 0.07, 0.015))
	_pot(m, Vector3(-0.55, deck + LOCKER + 0.035, lz))
	for i in 2:
		var fp := Vector3(0.45 + 0.27 * i, deck + LOCKER + 0.035 + 0.13, lz + 0.08 - 0.16 * i)
		_sphere(m, "paint:#f08a3c" if i == 0 else "paint:#f3eee2", fp, Vector3.ONE * 0.13)
		_torus(m, ["paint:#2f4f7a"], fp, Basis(Vector3.BACK, 0.4 * i), 0.128, 0.012, 14, 5)
	for i in 2:
		_torus(m, [rope], Vector3(0.1, deck + LOCKER + 0.06 + 0.045 * i, lz - 0.06), Basis(), 0.17 - 0.035 * i, 0.025, 16, 6)
	# brass cleats on the rails, and three fenders down each side
	for sx: float in [-1.0, 1.0]:
		for t: float in [0.18, 0.6]:
			var e := _hp(k, t, 1.0, wall * 0.5)
			var at := Vector3(e.x * sx, e.y + 0.04, e.z)
			_cyl(m, brass, at, at + Vector3(0, 0.05, 0), 0.018, 0.018, 6)
			_cyl(m, brass, at + Vector3(0, 0.055, -0.09), at + Vector3(0, 0.055, 0.09), 0.016, 0.016, 6)
		for t: float in [0.2, 0.42, 0.63]:
			_fender(m, k, t, sx, cream, "paint:" + String(k.hull))

## a fender hung over the side at t: a fat rounded bolster on a short rope from the rail
static func _fender(m: Dictionary, k: Dictionary, t: float, sx: float, body: String, ends: String) -> void:
	var e := _hp(k, t, 1.0, 0.0)
	var r := 0.09 if int(k.strakes) > 0 else 0.11
	var long := 0.3 if int(k.strakes) > 0 else 0.42
	var s_mid := _s_at(k, t, e.y - 0.12 - long * 0.5, 0.0)
	var side := _hp(k, t, s_mid, 0.0)
	var c := Vector3((side.x + r + 0.02) * sx, e.y - 0.12 - long * 0.5, e.z)
	_cyl(m, body, c - Vector3(0, long * 0.5 - r * 0.5, 0), c + Vector3(0, long * 0.5 - r * 0.5, 0), r, r, 10, false)
	for end: float in [-1.0, 1.0]:
		_sphere(m, ends, c + Vector3(0, (long * 0.5 - r * 0.5) * end, 0), Vector3(r, r * 0.8, r), 10, 6)
	_rope(m, "plain:#d9c9a0", PackedVector3Array([c + Vector3(0, long * 0.5, 0), Vector3((e.x + 0.03) * sx, e.y + 0.03, e.z),
		Vector3((e.x - 0.06) * sx, e.y + 0.02, e.z)]), 0.014, 5)

## a porthole: a brass rim round a dark disc with a glint (its face along the basis's y)
static func _porthole(m: Dictionary, at: Vector3, bs: Basis, r: float) -> void:
	_torus(m, ["metal:#d6a73e"], at + bs.y * 0.012, bs, r, r * 0.2, 18, 6)
	var ring := PackedVector3Array()
	for i in 18:
		ring.append(at + bs.y * 0.008 + (bs.x * cos(-i * TAU / 18.0) + bs.z * sin(-i * TAU / 18.0)) * r)
	_fan(m, "plain:#1c2b3f", at + bs.y * 0.008, ring, bs.y)
	var g := PackedVector3Array()
	var gc := at + bs.y * 0.011 + (bs.x * -0.35 + bs.z * -0.35) * r
	for i in 8:
		g.append(gc + (bs.x * cos(-i * TAU / 8.0) * 0.3 + bs.z * sin(-i * TAU / 8.0) * 0.14) * r)
	_fan(m, "plain:#6f8fb5", gc, g, bs.y)

## a lobster pot: a slatted base, three hoops and thin battens over them
static func _pot(m: Dictionary, at: Vector3) -> void:
	var wood := "wood:#8a5a34"
	var w := 0.34
	var long := 0.7
	_box(m, wood, at + Vector3(0, 0.015, 0), Vector3(long, 0.03, w * 2.0))
	for i in 3:
		var x := -long * 0.5 + 0.03 + (long - 0.06) * i / 2.0
		_torus(m, [wood], at + Vector3(x, 0.03, 0), Basis(Vector3.BACK, PI * 0.5), w - 0.02, 0.018, 12, 5, -PI * 0.5, PI * 0.5)
	for i in 7:
		var a := PI * (i + 0.5) / 7.0
		var q := Vector3(0, 0.03 + sin(a) * (w - 0.02), cos(a) * (w - 0.02))
		_cyl(m, "plain:#b59a78", at + q + Vector3(-long * 0.5, 0, 0), at + q + Vector3(long * 0.5, 0, 0), 0.011, 0.011, 5)
	_torus(m, ["plain:#3c6b5d"], at + Vector3(long * 0.5 - 0.01, 0.17, 0), Basis(Vector3.BACK, PI * 0.5), 0.09, 0.014, 10, 5)

## the boat's name, painted across the stern
func _name_plate(k: Dictionary) -> void:
	var st := _hp(k, 0.0, 0.62, 0.0)
	var lb := Label3D.new()
	lb.name = "Name"
	lb.text = String(k.name)
	lb.font_size = 56
	lb.pixel_size = 0.0034 if int(k.strakes) > 0 else 0.0046
	lb.modulate = Color(String(k.accent)) if int(k.strakes) > 0 else Color("#f3eee2")
	lb.outline_modulate = Color(0.16, 0.1, 0.07, 0.85)
	lb.outline_size = 6
	lb.double_sided = false
	lb.shaded = true
	lb.position = Vector3(0, st.y, st.z + 0.014)
	lb.rotation.x = 0.1
	add_child(lb)

# ---------------------------------------------------------------- materials

## the material for an id: "paint:#hex" (gloss paint), "wood:#hex" (varnished, the grain along it), "deck:#hex"
## (floor boards with grooves), "boards:#hex" (painted upright boards), "metal:#hex", "plain:#hex" (matte: rope,
## rubber), "glow:#hex" (a lit lamp), "flag:#hex" (cloth, seen from both sides)
static func _material(id: String) -> Material:
	if _mats.has(id):
		return _mats[id]
	var parts := id.split(":")
	var col := Color(parts[1])
	var mt := StandardMaterial3D.new()
	mt.albedo_color = col
	if parts[0] in ["paint", "wood", "deck", "boards"]:   # (the drawn texture is light grey: lift the colour to show as itself)
		mt.albedo_color = Color(minf(col.r / TEX_GREY, 1.0), minf(col.g / TEX_GREY, 1.0), minf(col.b / TEX_GREY, 1.0))
	mt.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	match parts[0]:
		"paint":
			mt.albedo_texture = _tex(1, 0.035, 0.0, 5)
			mt.uv1_scale = Vector3(0.6, 0.6, 1)
			mt.roughness = 0.42
			mt.metallic_specular = 0.5
		"wood":
			mt.albedo_texture = _tex(1, 0.11, 0.0, 11)
			mt.uv1_scale = Vector3(0.8, 2.4, 1)
			mt.roughness = 0.38
			mt.metallic_specular = 0.5
		"deck":
			mt.albedo_texture = _tex(4, 0.09, 0.42, 23)
			mt.uv1_scale = Vector3(0.7, 1.0 / 0.72, 1)   # four boards every 0.72 m
			mt.roughness = 0.7
			mt.metallic_specular = 0.35
		"boards":
			mt.albedo_texture = _tex(4, 0.04, 0.2, 31)
			mt.uv1_scale = Vector3(0.5, 1.0 / 0.6, 1)
			mt.roughness = 0.6
			mt.metallic_specular = 0.4
		"metal":
			mt.metallic = 0.9
			mt.roughness = 0.3
		"glow":
			mt.emission_enabled = true
			mt.emission = col
			mt.emission_energy_multiplier = 2.2
			Materials.lift(mt)   # (G1)
			mt.roughness = 0.4
		"flag":
			mt.cull_mode = BaseMaterial3D.CULL_DISABLED
			mt.roughness = 0.9
		_:
			mt.roughness = 0.9
			mt.metallic_specular = 0.25
	_mats[id] = mt
	return mt

## soft cartoon paint or wood (crates/crate.gd's way), drawn in light grey for a material's colour to tint: long
## gentle streaks along u, and with `planks` over one, each board a touch lighter or darker with a groove (`dark`
## deep) between them. Tiles both ways.
const TEX_GREY := 0.9
static func _tex(planks: int, grain: float, dark: float, seed_n: int) -> ImageTexture:
	var key := "%d/%.3f/%.2f/%d" % [planks, grain, dark, seed_n]
	if _texs.has(key):
		return _texs[key]
	const W := 256
	var img := Image.create(W, W, true, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_n
	var noise := FastNoiseLite.new()
	noise.seed = seed_n
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.02
	var shade := []
	for i in planks:
		shade.append(rng.randf_range(-0.05, 0.05) if planks > 1 else 0.0)
	var ph := float(W) / planks
	for y in W:
		var pi := mini(int(y / ph), planks - 1)
		var in_p := fmod(float(y), ph)
		for x in W:
			var ax := x * TAU / W   # (round a circle: the streaks meet themselves at the tile's edge)
			var g := noise.get_noise_3d(cos(ax) * 5.0, sin(ax) * 5.0, y * 2.4) * 0.6 + noise.get_noise_3d(cos(ax) * 14.0, sin(ax) * 14.0, y * 0.9 + 50.0) * 0.4
			var v := clampf(TEX_GREY + g * grain + float(shade[pi]), 0.0, 1.0)
			if planks > 1 and (in_p < 3.0 or in_p > ph - 2.0):
				v *= 1.0 - dark * (1.0 if in_p < 2.0 or in_p > ph - 2.0 else 0.5)
			img.set_pixel(x, y, Color(v, v, v))
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	_texs[key] = tex
	return tex

# ---------------------------------------------------------------- mesh tools

static func _st(m: Dictionary, key: String) -> SurfaceTool:
	if not m.has(key):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		m[key] = st
	return m[key]

## one triangle, wound to face its normals (Godot's front faces wind clockwise)
static func _tri(st: SurfaceTool, p: Array, n: Array, uv: Array) -> void:
	var face: Vector3 = (p[1] - p[0]).cross(p[2] - p[0])
	if face.length_squared() < 1e-14:
		return
	var order := [0, 2, 1] if face.dot(n[0] + n[1] + n[2]) > 0.0 else [0, 1, 2]
	for i in order:
		st.set_normal(n[i])
		st.set_uv(uv[i])
		st.add_vertex(p[i])

static func _pick(x: Variant, i: int) -> Vector3:
	if x is Vector3:
		return x
	return x[i]

## a sheet through rows of points (each row the same length). `hint`: roughly which way it faces (one Vector3, or
## rows of them); exact: the hints ARE its normals. UVs in metres along and across it, unless given.
static func _grid(m: Dictionary, key: String, rows: Array, hint: Variant, exact := false, uvs: Array = []) -> void:
	var st := _st(m, key)
	var ni := rows.size()
	if ni < 2:
		return
	var nj: int = rows[0].size()
	var ns := []
	var us := []
	for i in ni:
		var nr := PackedVector3Array()
		var ur := PackedVector2Array()
		for j in nj:
			var h: Vector3 = hint if hint is Vector3 else (hint[i] as PackedVector3Array)[j]
			var nn := h
			if not exact:
				var du: Vector3 = rows[mini(i + 1, ni - 1)][j] - rows[maxi(i - 1, 0)][j]
				var dv: Vector3 = rows[i][mini(j + 1, nj - 1)] - rows[i][maxi(j - 1, 0)]
				nn = du.cross(dv)
				if nn.length_squared() < 1e-12:
					nn = h
				elif nn.dot(h) < 0.0:
					nn = -nn
			nr.append(nn.normalized())
			if uvs.is_empty():
				var u := 0.0 if i == 0 else (us[i - 1][j] as Vector2).x + (rows[i][j] as Vector3).distance_to(rows[i - 1][j])
				var v := 0.0 if j == 0 else ur[j - 1].y + (rows[i][j] as Vector3).distance_to(rows[i][j - 1])
				ur.append(Vector2(u, v))
			else:
				ur.append(uvs[i][j])
		ns.append(nr)
		us.append(ur)
	for i in ni - 1:
		for j in nj - 1:
			var a := [i, j]
			var b := [i + 1, j]
			var c := [i + 1, j + 1]
			var d := [i, j + 1]
			for t: Array in [[a, b, c], [a, c, d]]:
				_tri(st, [rows[t[0][0]][t[0][1]], rows[t[1][0]][t[1][1]], rows[t[2][0]][t[2][1]]],
					[ns[t[0][0]][t[0][1]], ns[t[1][0]][t[1][1]], ns[t[2][0]][t[2][1]]],
					[us[t[0][0]][t[0][1]], us[t[1][0]][t[1][1]], us[t[2][0]][t[2][1]]])

static func _flip(v: Vector3) -> Vector3:
	return Vector3(-v.x, v.y, v.z)

## the same sheet on both sides of the boat (the rows are the starboard side's)
static func _grid2(m: Dictionary, key: String, rows: Array, hint: Variant, exact := false) -> void:
	_grid(m, key, rows, hint, exact)
	var other := []
	var oh := []
	for i in rows.size():
		var r := PackedVector3Array()
		var hr := PackedVector3Array()
		for j in rows[i].size():
			r.append(_flip(rows[i][j]))
			if not hint is Vector3:
				hr.append(_flip(hint[i][j]))
		other.append(r)
		oh.append(hr)
	if hint is Vector3:
		_grid(m, key, other, _flip(hint), exact)
	else:
		_grid(m, key, other, oh, exact)

## a bar swept along a line of points: at each, it spans w0..w1 along `rights` and d0..d1 along `outs` (one
## Vector3 each, or one a point)
static func _sweep(m: Dictionary, key: String, pts: PackedVector3Array, rights: Variant, outs: Variant, w0: float, w1: float, d0: float, d1: float) -> void:
	var n := pts.size()
	var faces := [[w0, d0, w1, d0, 0.0, -1.0], [w0, d1, w1, d1, 0.0, 1.0], [w0, d0, w0, d1, -1.0, 0.0], [w1, d0, w1, d1, 1.0, 0.0]]
	for f: Array in faces:
		var rows := []
		var hints := []
		for i in n:
			var r := _pick(rights, i)
			var o := _pick(outs, i)
			rows.append(PackedVector3Array([pts[i] + r * float(f[0]) + o * float(f[1]), pts[i] + r * float(f[2]) + o * float(f[3])]))
			var h := (r * float(f[4]) + o * float(f[5])).normalized()
			hints.append(PackedVector3Array([h, h]))
		_grid(m, key, rows, hints, true)
	for e: int in [0, n - 1]:
		var r := _pick(rights, e)
		var o := _pick(outs, e)
		var nn := (pts[1] - pts[0]).normalized() * -1.0 if e == 0 else (pts[n - 1] - pts[n - 2]).normalized()
		var q := [pts[e] + r * w0 + o * d0, pts[e] + r * w1 + o * d0, pts[e] + r * w1 + o * d1, pts[e] + r * w0 + o * d1]
		var st := _st(m, key)
		var uv := [Vector2(0, 0), Vector2(w1 - w0, 0), Vector2(w1 - w0, d1 - d0), Vector2(0, d1 - d0)]
		_tri(st, [q[0], q[1], q[2]], [nn, nn, nn], [uv[0], uv[1], uv[2]])
		_tri(st, [q[0], q[2], q[3]], [nn, nn, nn], [uv[0], uv[2], uv[3]])

## the same bar down both sides of the boat
static func _sweep2(m: Dictionary, key: String, pts: PackedVector3Array, rights: Variant, outs: Variant, w0: float, w1: float, d0: float, d1: float) -> void:
	_sweep(m, key, pts, rights, outs, w0, w1, d0, d1)
	var p2 := PackedVector3Array()
	for p in pts:
		p2.append(_flip(p))
	var r2: Variant = _flip(rights) if rights is Vector3 else rights.map(func(v: Vector3) -> Vector3: return _flip(v))
	var o2: Variant = _flip(outs) if outs is Vector3 else outs.map(func(v: Vector3) -> Vector3: return _flip(v))
	_sweep(m, key, p2, r2, o2, w0, w1, d0, d1)

## which way is out from the starboard rail at t, seen from above
static func _plan_out(k: Dictionary, t: float) -> Vector3:
	var d := _hp(k, minf(t + 0.01, 1.0), 1.0, 0.0) - _hp(k, maxf(t - 0.01, 0.0), 1.0, 0.0)
	var n := Vector3(-d.z, 0.0, d.x)
	return n.normalized() if n.length() > 1e-6 else Vector3.RIGHT

## a flat fan from `mid` round a ring of points
static func _fan(m: Dictionary, key: String, mid: Vector3, ring: PackedVector3Array, n: Vector3) -> void:
	var st := _st(m, key)
	for i in ring.size():
		var a := ring[i]
		var b := ring[(i + 1) % ring.size()]
		_tri(st, [mid, a, b], [n, n, n], [Vector2(mid.x, mid.y), Vector2(a.x, a.y), Vector2(b.x, b.y)])

## a box: centre c, size s, turned by bs; UVs in metres
static func _box(m: Dictionary, key: String, c: Vector3, s: Vector3, bs := Basis()) -> void:
	var st := _st(m, key)
	var hs := s * 0.5
	for ax in 3:
		for sg: float in [-1.0, 1.0]:
			var n := Vector3.ZERO
			n[ax] = sg
			var u := Vector3.ZERO
			u[(ax + 1) % 3] = 1.0
			var v := Vector3.ZERO
			v[(ax + 2) % 3] = 1.0
			var hu: float = hs[(ax + 1) % 3]
			var hv: float = hs[(ax + 2) % 3]
			var q := []
			var uv := []
			for kk: Array in [[-1.0, -1.0], [1.0, -1.0], [1.0, 1.0], [-1.0, 1.0]]:
				q.append(c + bs * (n * hs[ax] + u * hu * float(kk[0]) + v * hv * float(kk[1])))
				# the longer way along u, so grain and boards run the long way of a plank
				uv.append(Vector2(hu * float(kk[0]), hv * float(kk[1])) if hu >= hv else Vector2(hv * float(kk[1]), hu * float(kk[0])))
			var wn := (bs * n).normalized()
			_tri(st, [q[0], q[1], q[2]], [wn, wn, wn], [uv[0], uv[1], uv[2]])
			_tri(st, [q[0], q[2], q[3]], [wn, wn, wn], [uv[0], uv[2], uv[3]])

## two vectors square to `axis` and each other
static func _frame(axis: Vector3) -> Array:
	var a := axis.normalized()
	var x := a.cross(Vector3.UP if absf(a.y) < 0.95 else Vector3.RIGHT).normalized()
	return [x, a.cross(x).normalized()]

## a round bar from a to b (radius r0 at a, r1 at b), its ends closed
static func _cyl(m: Dictionary, key: String, a: Vector3, b: Vector3, r0: float, r1: float, sides := 10, caps := true) -> void:
	var fr := _frame(b - a)
	var rows := [PackedVector3Array(), PackedVector3Array()]
	var hints := [PackedVector3Array(), PackedVector3Array()]
	var lean := (r0 - r1) / maxf(a.distance_to(b), 0.001)
	for i in sides + 1:
		var d: Vector3 = fr[0] * cos(i * TAU / sides) + fr[1] * sin(i * TAU / sides)
		rows[0].append(a + d * r0)
		rows[1].append(b + d * r1)
		var nn := (d + (b - a).normalized() * lean).normalized()
		hints[0].append(nn)
		hints[1].append(nn)
	_grid(m, key, rows, hints, true)
	if caps:
		var ax := (b - a).normalized()
		rows[0].remove_at(sides)
		rows[1].remove_at(sides)
		_fan(m, key, a, rows[0], -ax)
		_fan(m, key, b, rows[1], ax)

## a ball (or an egg: `r` is its three half-sizes)
static func _sphere(m: Dictionary, key: String, c: Vector3, r: Vector3, seg := 12, rings := 8) -> void:
	var rows := []
	var hints := []
	for i in rings + 1:
		var la := -PI * 0.5 + PI * i / rings
		var row := PackedVector3Array()
		var hr := PackedVector3Array()
		for j in seg + 1:
			var d := Vector3(cos(la) * cos(j * TAU / seg), sin(la), cos(la) * sin(j * TAU / seg))
			row.append(c + d * r)
			hr.append((d / r).normalized())
		rows.append(row)
		hints.append(hr)
	_grid(m, key, rows, hints, true)

## a ring lying in the basis's x-z plane (R: its radius, r: its thickness), or the arc of one from a0 to a1; with
## more keys than one, `band` segments of each in turn (a life ring's stripes)
static func _torus(m: Dictionary, keys: Array, c: Vector3, bs: Basis, big: float, r: float, seg := 20, sides := 8, a0 := 0.0, a1 := TAU, band := 0) -> void:
	for s in seg:
		var rows := []
		var hints := []
		for e in 2:
			var a := lerpf(a0, a1, (s + e) / float(seg))
			var out := bs.x * cos(a) + bs.z * sin(a)
			var row := PackedVector3Array()
			var hr := PackedVector3Array()
			for j in sides + 1:
				var d := out * cos(j * TAU / sides) + bs.y * sin(j * TAU / sides)
				row.append(c + out * big + d * r)
				hr.append(d.normalized())
			rows.append(row)
			hints.append(hr)
		_grid(m, String(keys[int(float(s) / maxi(band, 1)) % keys.size()]), rows, hints, true)

## a rope along a line of points
static func _rope(m: Dictionary, key: String, pts: PackedVector3Array, r: float, sides := 6) -> void:
	var rows := []
	var hints := []
	for i in pts.size():
		var fr := _frame(pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)])
		var row := PackedVector3Array()
		var hr := PackedVector3Array()
		for j in sides + 1:
			var d: Vector3 = fr[0] * cos(j * TAU / sides) + fr[1] * sin(j * TAU / sides)
			row.append(pts[i] + d * r)
			hr.append(d)
		rows.append(row)
		hints.append(hr)
	_grid(m, key, rows, hints, true)

## a pennant: a long triangle from the mast (a, b) out to its point
static func _flag(m: Dictionary, key: String, a: Vector3, b: Vector3, tip: Vector3) -> void:
	var n := (b - a).cross(tip - a).normalized()
	_tri(_st(m, key), [a, b, tip], [n, n, n], [Vector2(0, 0), Vector2(0, 1), Vector2(1, 0.5)])
