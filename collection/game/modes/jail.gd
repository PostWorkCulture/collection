extends Node3D
## Hide & Seek's jail (Pete, 14 Dec: "jailed in the pen until another hider comes and unlocks you, they must smash the
## lock on the pen 10 times to release everyone, the pen must be in a visible place in the middle of the map").
## hide_mode.gd makes one, moves its pen (where the seekers count) to the jail's door and ticks it.
## - A barred cage with a red roof and a JAIL sign by the crown's stand in the middle of every map (in the Mansion's
##   grand hall; on the open ground nearest the Valley's Fort and the Cove's bandstand, which have no room for it):
##   spot() picks the place before the bots' map is baked, and collection_game.gd keeps their paths round it (carve()).
## - The caught stand inside (slot()); its bars are solid to people (fighter.gd LAYER_BODY) but not to eyes or tags.
## - A gold padlock on the door: a free hider's punch at it is a hit (hide_mode.gd lock_hit); the lock glows hotter as
##   it's beaten, and at HITS it bursts, the door swings open (everyone inside walks free: hide_mode.gd _jailbreak) and
##   shuts again with a new lock. Left alone a dented lock mends, a hit every MEND_T after MEND_WAIT.

const Effects := preload("res://weapons/effects.gd")
const Sfx := preload("res://audio/sfx.gd")
const Materials := preload("res://level/materials.gd")

const W := 3.6            # outside, square
const H := 2.5            # the bars' height
const DOOR_W := 1.1
const DOOR_H := 2.05
const HITS := 10          # (Pete, 14 Dec) punches to break the lock
const MEND_WAIT := 3.0    # a dented lock left this long starts to mend
const MEND_T := 1.0       # one hit mended every this long after that
const OPEN_T := 2.4       # the door stands open this long after the lock breaks
const BODY_LAYER := 2     # fighter.gd LAYER_BODY
const LOCK_Y := 1.12      # the lock's height on the door
const LOCK_X := 0.36      # and how far along it from the door's middle (its latch side)

const GOLD := Color(1.0, 0.74, 0.22)
const HOT := Color(1.0, 0.36, 0.12)

var hits := 0
var open_k := 0.0         # the door: 0 shut, 1 wide open
var _open_t := 0.0
var _idle_t := 0.0
var _shake := 0.0
var _pop := 1.0           # a new lock's pop in (0 → 1)
var _door: Node3D
var _door_cs: CollisionShape3D
var _lock: Node3D
var _lock_mat: StandardMaterial3D
var _pips: Label3D
var _body: StaticBody3D

# ---------------------------------------------------------------- where it stands

## where the jail stands, [its floor centre, yaw (local +z, its door)]: near King of the Hill's stand (the middle of every
## map), with flat floor and nothing in the way of the cage or its door
static func spot(game: Node) -> Array:
	var lv: Node3D = game.level
	var space: PhysicsDirectSpaceState3D = lv.get_world_3d().direct_space_state
	var home := Vector3.ZERO
	if lv.site:
		home = lv.site.crown_home(space)
	else:   # (the Mansion: as king_mode.gd _find_home, the ground floor spot nearest the middle: the grand hall)
		var best_d := INF
		for p in game.cand_in:
			if float(p.y) > 1.0:
				continue
			var d := Vector2(p.x, p.z).length()
			if d < best_d:
				best_d = d
				home = p
	if not lv.site:   # the Mansion: on the same floor a few metres from the stand, in the grand hall
		for r in [4.2, 5.0, 3.4, 6.0, 7.0, 8.0]:
			for i in 16:
				var a := TAU * float(i) / 16.0
				var fl := _floor(space, home + Vector3(sin(a), 0, cos(a)) * float(r), home.y)
				if fl == Vector3.INF:
					continue
				var yaw := atan2(home.x - fl.x, home.z - fl.z)
				if _fits(space, fl, yaw):
					return [fl, yaw]
	# (the Valley, whose stand is on the Fort's crowded roof, and the Cove's on the bandstand) the open ground nearest the
	# stand, out of doors where it's seen from about, its door towards the stand if it fits that way round
	var pool: Array = (game.cand_out as Array).filter(func(p): return Vector2(p.x - home.x, p.z - home.z).length() > 3.4)
	pool.sort_custom(func(a, b): return Vector2(a.x - home.x, a.z - home.z).length() < Vector2(b.x - home.x, b.z - home.z).length())
	for p in pool.slice(0, 400):
		var fl := _floor(space, p, float(p.y))
		if fl == Vector3.INF:
			continue
		var face := atan2(home.x - fl.x, home.z - fl.z)
		for k in 8:
			var yaw := face + float((k + 1) / 2) * (1.0 if k % 2 == 0 else -1.0) * PI * 0.25
			if _fits(space, fl, yaw):
				return [fl, yaw]
	push_warning("jail: no clear spot by the stand at %s" % str(home))
	return [home + Vector3(4.5, 0, 0), -PI * 0.5]

## the floor under p, near height y (INF if there's none, or it's not flat)
static func _floor(space: PhysicsDirectSpaceState3D, p: Vector3, y: float) -> Vector3:
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(p.x, y + 2.5, p.z), Vector3(p.x, y - 2.5, p.z), 1))
	if hit.is_empty() or (hit.normal as Vector3).y < 0.95 or absf(float(hit.position.y) - y) > 0.6:
		return Vector3.INF
	return hit.position

## flat floor under the whole cage and in front of its door, and nothing standing in either
static func _fits(space: PhysicsDirectSpaceState3D, c: Vector3, yaw: float) -> bool:
	var b := Basis(Vector3.UP, yaw)
	for k in [Vector3(-1, 0, -1), Vector3(1, 0, -1), Vector3(-1, 0, 1), Vector3(1, 0, 1), Vector3(0, 0, 1.75), Vector3(0.8, 0, 1.6), Vector3(-0.8, 0, 1.6)]:
		var q: Vector3 = c + b * (k * (W * 0.5 + 0.1))
		var f := _floor(space, q, c.y)
		if f == Vector3.INF or absf(f.y - c.y) > 0.12:
			return false
	for box in [[Vector3(W + 0.5, H + 0.6, W + 0.5), Vector3(0, 0.25 + (H + 0.6) * 0.5, 0)], [Vector3(2.0, 1.8, 2.0), Vector3(0, 1.15, W * 0.5 + 1.2)]]:
		var sh := BoxShape3D.new()
		sh.size = box[0]
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = sh
		q.collision_mask = 1
		q.transform = Transform3D(b, c + b * (box[1] as Vector3))
		if not space.intersect_shape(q, 1).is_empty():
			return false
	return true

## (collection_game.gd _bake_nav) the bots' paths keep out of the cage, in every mode (it's just floor when it's away)
static func carve(src: NavigationMeshSourceGeometryData3D, at: Array) -> void:
	var c: Vector3 = at[0]
	var b := Basis(Vector3.UP, float(at[1]))
	var r := W * 0.5 + 0.05
	var pts := PackedVector3Array()
	for k in [Vector3(-r, 0, -r), Vector3(r, 0, -r), Vector3(r, 0, r), Vector3(-r, 0, r)]:
		var p: Vector3 = c + b * k
		pts.append(Vector3(p.x, 0, p.z))
	src.add_projected_obstruction(pts, c.y - 0.5, H + 1.5, false)

# ---------------------------------------------------------------- building it

func build(at: Vector3, yaw: float) -> void:
	global_position = at
	rotation.y = yaw
	var iron := _mat(Color(0.15, 0.16, 0.2), 0.75, 0.36)
	var gold := _mat(GOLD, 0.85, 0.28)
	var red := _mat(Color(0.84, 0.13, 0.1), 0.0, 0.5)
	var stone := _mat(Color(0.36, 0.34, 0.36), 0.0, 0.85)
	# the floor slab, a step up
	var slab := BoxMesh.new()
	slab.size = Vector3(W + 0.2, 0.08, W + 0.2)
	_mesh(self, slab, stone, Vector3(0, 0.04, 0))
	# the bars: a MultiMesh down every side (the door's own are on the door)
	var bar := CylinderMesh.new()
	bar.top_radius = 0.032
	bar.bottom_radius = 0.032
	bar.height = H
	bar.radial_segments = 8
	bar.rings = 1
	var xf: Array[Transform3D] = []
	var n := 12
	for side in 4:
		var sb := Basis(Vector3.UP, PI * 0.5 * side)
		for i in range(1, n):
			var x := -W * 0.5 + W * float(i) / float(n)
			if side == 0 and absf(x) < DOOR_W * 0.5 + 0.08:
				continue   # (the doorway)
			xf.append(Transform3D(sb, sb * Vector3(x, H * 0.5, W * 0.5)))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = bar
	mm.instance_count = xf.size()
	for i in xf.size():
		mm.set_instance_transform(i, xf[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = iron
	add_child(mmi)
	# corner posts with gold balls on top, rails round the top and bottom, a lintel over the door
	var post := CylinderMesh.new()
	post.top_radius = 0.07
	post.bottom_radius = 0.08
	post.height = H + 0.08
	post.radial_segments = 12
	var ball := SphereMesh.new()
	ball.radius = 0.1
	ball.height = 0.2
	ball.radial_segments = 14
	ball.rings = 7
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_mesh(self, post, iron, Vector3(sx * W * 0.5, (H + 0.08) * 0.5, sz * W * 0.5))
	for side in 4:
		var sb := Basis(Vector3.UP, PI * 0.5 * side)
		for y in [0.12, H - 0.03]:
			var rail := BoxMesh.new()
			rail.size = Vector3(W, 0.07, 0.07)
			var m := _mesh(self, rail, iron, Vector3.ZERO)
			m.transform = Transform3D(sb, sb * Vector3(0, y, W * 0.5))
	var lintel := BoxMesh.new()
	lintel.size = Vector3(DOOR_W + 0.2, 0.08, 0.08)
	_mesh(self, lintel, iron, Vector3(0, DOOR_H + 0.06, W * 0.5))
	# the roof: a red pyramid with a gold ball on top
	var roof := CylinderMesh.new()
	roof.top_radius = 0.0
	roof.bottom_radius = (W * 0.5 + 0.28) * sqrt(2.0)
	roof.height = 1.05
	roof.radial_segments = 4
	roof.rings = 1
	var rm := _mesh(self, roof, red, Vector3(0, H + 0.52, 0))
	rm.rotation.y = PI * 0.25
	var top := SphereMesh.new()
	top.radius = 0.16
	top.height = 0.32
	top.radial_segments = 16
	top.rings = 8
	_mesh(self, top, gold, Vector3(0, H + 1.1, 0))
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_mesh(self, ball, gold, Vector3(sx * W * 0.5, H + 0.1, sz * W * 0.5))
	# the sign over the door
	var board := BoxMesh.new()
	board.size = Vector3(1.5, 0.36, 0.06)
	_mesh(self, board, red, Vector3(0, DOOR_H + 0.3, W * 0.5 + 0.06))
	var sign := Label3D.new()
	sign.text = "JAIL"
	sign.font = load("res://ui/fonts/lilita_one.ttf")
	sign.font_size = 72
	sign.pixel_size = 0.0036
	sign.modulate = GOLD
	sign.outline_size = 14
	sign.outline_modulate = Color(0.3, 0.04, 0.03)
	sign.position = Vector3(0, DOOR_H + 0.3, W * 0.5 + 0.1)
	add_child(sign)
	# the door, hung on its left post, swinging out
	_door = Node3D.new()
	_door.position = Vector3(-DOOR_W * 0.5, 0, W * 0.5)
	add_child(_door)
	for i in 5:
		var db := CylinderMesh.new()
		db.top_radius = 0.03
		db.bottom_radius = 0.03
		db.height = DOOR_H - 0.12
		db.radial_segments = 8
		_mesh(_door, db, iron, Vector3(0.1 + (DOOR_W - 0.2) * float(i) / 4.0, DOOR_H * 0.5, 0))
	for y in [0.14, DOOR_H * 0.55, DOOR_H - 0.06]:
		var dr := BoxMesh.new()
		dr.size = Vector3(DOOR_W, 0.06, 0.06)
		_mesh(_door, dr, iron, Vector3(DOOR_W * 0.5, y, 0))
	var hinge := CylinderMesh.new()
	hinge.top_radius = 0.05
	hinge.bottom_radius = 0.05
	hinge.height = 0.16
	hinge.radial_segments = 10
	for y in [0.4, DOOR_H - 0.4]:
		_mesh(_door, hinge, gold, Vector3(0, y, 0))
	# the padlock, on the door's latch side
	_lock = Node3D.new()
	_lock.position = Vector3(DOOR_W * 0.5 + LOCK_X, LOCK_Y, 0.1)
	_door.add_child(_lock)
	_lock_mat = _mat(GOLD, 0.8, 0.3)
	var body := CylinderMesh.new()
	body.top_radius = 0.15
	body.bottom_radius = 0.15
	body.height = 0.12
	body.radial_segments = 20
	var bm := _mesh(_lock, body, _lock_mat, Vector3.ZERO)
	bm.rotation.x = PI * 0.5
	var shackle := TorusMesh.new()
	shackle.inner_radius = 0.075
	shackle.outer_radius = 0.11
	shackle.rings = 20
	shackle.ring_segments = 8
	var sm := _mesh(_lock, shackle, _mat(Color(0.78, 0.8, 0.84), 0.9, 0.25), Vector3(0, 0.13, 0))
	sm.rotation.x = PI * 0.5
	var hole := CylinderMesh.new()
	hole.top_radius = 0.03
	hole.bottom_radius = 0.03
	hole.height = 0.02
	hole.radial_segments = 10
	var hm := _mesh(_lock, hole, _mat(Color(0.05, 0.04, 0.04), 0.0, 0.9), Vector3(0, -0.02, 0.065))
	hm.rotation.x = PI * 0.5
	# its dents, as pips over it while it's being beaten
	_pips = Label3D.new()
	_pips.font = load("res://ui/fonts/inter_variable.ttf")
	_pips.font_size = 40
	_pips.pixel_size = 0.0035
	_pips.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_pips.no_depth_test = true
	_pips.outline_size = 10
	_pips.outline_modulate = Color(0.1, 0.05, 0.03, 0.9)
	_pips.position = Vector3(DOOR_W * 0.5 + LOCK_X, LOCK_Y + 0.5, 0.15)
	_pips.visible = false
	_door.add_child(_pips)
	# solid to people: three walls, the front beside the door, the door, the roof
	_body = StaticBody3D.new()
	_body.collision_layer = BODY_LAYER
	_body.collision_mask = 0
	add_child(_body)
	var seg := (W - DOOR_W) * 0.5
	for s in [[Vector3(W, H, 0.12), Vector3(0, H * 0.5, -W * 0.5)], [Vector3(0.12, H, W), Vector3(-W * 0.5, H * 0.5, 0)],
			[Vector3(0.12, H, W), Vector3(W * 0.5, H * 0.5, 0)], [Vector3(seg, H, 0.12), Vector3(-W * 0.5 + seg * 0.5, H * 0.5, W * 0.5)],
			[Vector3(seg, H, 0.12), Vector3(W * 0.5 - seg * 0.5, H * 0.5, W * 0.5)], [Vector3(DOOR_W, H - DOOR_H, 0.12), Vector3(0, (H + DOOR_H) * 0.5, W * 0.5)],
			[Vector3(W, 0.12, W), Vector3(0, H + 0.06, 0)]]:
		_box(s[0], s[1])
	_door_cs = _box(Vector3(DOOR_W, DOOR_H, 0.12), Vector3(0, DOOR_H * 0.5, W * 0.5))

func _box(size: Vector3, at: Vector3) -> CollisionShape3D:
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	cs.shape = b
	cs.position = at
	_body.add_child(cs)
	return cs

static func _mat(col: Color, metal: float, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.metallic = metal
	m.roughness = rough
	return m

func _mesh(parent: Node3D, mesh: Mesh, mat: Material, at: Vector3) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = mat
	m.position = at
	parent.add_child(m)
	return m

# ---------------------------------------------------------------- in play

## out (Hide & Seek chosen) or away; either way shut, with a whole lock
func set_on(on_: bool) -> void:
	visible = on_
	_body.collision_layer = BODY_LAYER if on_ else 0
	reset()

func reset() -> void:
	hits = 0
	open_k = 0.0
	_open_t = 0.0
	_idle_t = 0.0
	_shake = 0.0
	_pop = 1.0
	_door.rotation.y = 0.0
	_door_cs.disabled = false
	_lock.visible = true
	_look()

## the way its door faces
func fwd() -> Vector3:
	return global_basis * Vector3(0, 0, 1)

## the i-th place inside for the caught (a 3 by 3 grid, the back row first)
func slot(i: int) -> Vector3:
	var g := [Vector3(0, 0, -1), Vector3(-1, 0, -1), Vector3(1, 0, -1), Vector3(-1, 0, 0), Vector3(1, 0, 0), Vector3(0, 0, 0),
		Vector3(-1, 0, 1), Vector3(1, 0, 1), Vector3(0, 0, 1)]
	return to_global((g[i % g.size()] as Vector3) * 0.95 + Vector3.UP * 0.12)

## the i-th place out of the door for the freed, in a fan
func out_spot(i: int) -> Vector3:
	var row := i / 4
	return to_global(Vector3((float(i % 4) - 1.5) * 0.85, 0.08, W * 0.5 + 1.5 + float(row) * 0.9))

## whether a point is inside the bars
func inside(p: Vector3) -> bool:
	var l := to_local(p)
	return absf(l.x) < W * 0.5 and absf(l.z) < W * 0.5 and l.y > -0.5 and l.y < H

## the lock, where it hangs shut
func lock_pos() -> Vector3:
	return to_global(Vector3(LOCK_X, LOCK_Y, W * 0.5 + 0.1))

## where a hider stands to smash it (the bots: bot_brain.gd "rescue")
func lock_stand() -> Vector3:
	return to_global(Vector3(LOCK_X, 0.05, W * 0.5 + 0.85))

## (Pete, 15 Dec: "you can hit the bars to make cling sounds") where a swing from `from` along `dir` (flat) meets the
## bars from inside, within reach; INF if it doesn't
func bar_hit(from: Vector3, dir: Vector3, reach: float) -> Vector3:
	var p := to_local(from)
	var d := global_basis.inverse() * Vector3(dir.x, 0, dir.z).normalized()
	var t := INF
	for ax in [0, 2]:
		var v: float = d[ax]
		if absf(v) > 0.001:
			t = minf(t, (signf(v) * (W * 0.5 - 0.04) - p[ax]) / v)
	if t < 0.0 or t > reach:
		return Vector3.INF
	return to_global(Vector3(p.x + d.x * t, clampf(p.y, 0.3, H - 0.3), p.z + d.z * t))

## a bat on the bars at `at`: a clang heard across the map (only if `heard`: the hiders' call, Pete 16 Dec), a few sparks
func clang(at: Vector3, heard := true) -> void:
	if heard:
		Sfx.play(self, "bar_clang1" if randf() < 0.5 else "bar_clang2", at, 0.0, randf_range(0.94, 1.06), 45.0, 0.05)
	var out := (Vector3(global_position.x, at.y, global_position.z) - at).normalized()
	Effects._burst(get_parent(), at + out * 0.05, Effects._drop_mesh(0.012, Color(1.0, 0.88, 0.55), true), 5, 0.25, Vector2(1.4, 3.0), 9.0, out + Vector3.UP * 0.3, 70.0)

## the way to face the bars nearest p (a bot calling for help)
func wall_yaw(p: Vector3) -> float:
	var l := to_local(p)
	var d := Vector3(signf(l.x), 0, 0) if absf(l.x) > absf(l.z) else Vector3(0, 0, signf(l.z) if l.z != 0.0 else -1.0)
	var g := global_basis * d
	return atan2(g.x, g.z)

## shut and locked (not while it stands open after a break)
func locked() -> bool:
	return _open_t <= 0.0 and open_k < 0.05

## a punch on the lock: true if it broke
func hit() -> bool:
	if not locked():
		return false
	hits += 1
	_idle_t = 0.0
	_shake = 1.0
	var at := lock_pos()
	Sfx.play(self, "swordhit", at, -3.0, 0.6 + 0.04 * float(hits), 26.0, 0.05)
	Effects._burst(get_parent(), at + fwd() * 0.08, Effects._drop_mesh(0.014, Color(1.0, 0.84, 0.4), true), 6, 0.3, Vector2(1.6, 3.4), 9.0, fwd() + Vector3.UP * 0.4, 60.0)
	if hits >= HITS:
		_break()
		return true
	_look()
	return false

func _break() -> void:
	var at := lock_pos()
	hits = 0
	_open_t = OPEN_T
	_lock.visible = false
	_pips.visible = false
	Sfx.play(self, "swordhit", at, 0.0, 0.42, 34.0)
	Sfx.play(self, "crate_open", at, -2.0, 0.9, 30.0)
	var out := fwd() + Vector3.UP * 0.6
	Effects._burst(get_parent(), at, Effects._drop_mesh(0.04, GOLD), 9, 0.9, Vector2(2.2, 4.6), 12.0, out, 55.0, Vector2(0.7, 1.4))
	Effects._burst(get_parent(), at, Effects._drop_mesh(0.016, Color(1.0, 0.9, 0.55), true), 14, 0.45, Vector2(2.5, 5.5), 8.0, out, 80.0)
	Effects.dust_puff(get_parent(), at, 0.5)

func tick(dt: float) -> void:
	if not visible:
		return
	if _open_t > 0.0:
		_open_t -= dt
		if _open_t <= 0.0:   # shut again, a new lock popping on
			_pop = 0.0
			_lock.visible = true
			_look()
	var want := 1.0 if _open_t > 0.0 else 0.0
	open_k = move_toward(open_k, want, dt * (2.6 if want > 0.5 else 1.6))
	var e := open_k * open_k * (3.0 - 2.0 * open_k)
	_door.rotation.y = -e * 1.9
	_door_cs.disabled = open_k > 0.05
	if hits > 0:   # a dented lock mends, left alone
		_idle_t += dt
		if _idle_t > MEND_WAIT + MEND_T:
			_idle_t = MEND_WAIT
			hits -= 1
			_look()
	_shake = maxf(0.0, _shake - dt * 5.0)
	_pop = minf(1.0, _pop + dt * 3.0)
	var base := Vector3(DOOR_W * 0.5 + LOCK_X, LOCK_Y, 0.1)
	_lock.position = base + Vector3(sin(Time.get_ticks_msec() * 0.09), cos(Time.get_ticks_msec() * 0.13), 0) * 0.025 * _shake
	var s := 1.0 + 0.25 * _shake
	var p := _pop * (1.0 + 0.35 * sin(_pop * PI))
	_lock.scale = Vector3.ONE * s * maxf(0.01, p)

## the lock's colour and pips by its dents: hotter the more it's been beaten
func _look() -> void:
	var k := float(hits) / float(HITS)
	_lock_mat.albedo_color = GOLD.lerp(HOT, k)
	_lock_mat.emission_enabled = hits > 0
	_lock_mat.emission = HOT
	_lock_mat.emission_energy_multiplier = (1.6 + Materials.glow_lift(HOT)) * k   # (G1)
	_pips.visible = hits > 0
	_pips.text = "●".repeat(hits) + "○".repeat(HITS - hits)
	_pips.modulate = Color(1.0, 0.9, 0.5).lerp(HOT, k)
