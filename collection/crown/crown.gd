extends Node3D
## The leader's crown (Pete, 2 Dec: "the character who has the most stars should also have a gold crown floating above
## their head"). One crown in the match: it floats a hand's width above the head of whoever holds the most stars
## (nobody while everyone has none), turning slowly and bobbing a little, in the stars' own gold. When the lead changes
## it shrinks away and pops in over the new leader. It is ordinary geometry: it doesn't show through walls (the 8-star
## mark does that), casts no shadow, and your own is hidden in first person, where it would only hang in your view.
## Who leads: the most stars among the living; whoever already wears it keeps it while they are level on stars (so it
## doesn't flick between two players tied); a new wearer among equals is the one with more kills.

const Star := preload("res://stars/star.gd")   # its gold is the star's own material
const R := 0.19                       # the band's radius at its foot
const FLARE := 1.14                   # ... and how much wider the tips stand
const BAND := 0.07                    # the band's height
const POINT := 0.085                  # the points above it
const POINTS := 5
const THICK := 0.012
const SIZE := 1.3                     # the whole crown this much bigger than the measures above (0.5 m across: these
                                      # heads are about 0.6 m wide, and at 0.38 m it looked like a toy on them)
const GAP := 0.16                     # from the top of the head to the crown's foot
const SPIN := 0.9                     # rad/s
const BOB := 0.02
const OUT_T := 0.15                   # seconds to shrink away when the lead changes
const IN_T := 0.3                     # ... and to pop in over the new leader

var game: Node = null
var viewer: Node = null               # the local player: their own crown is hidden in first person
var holder: Node = null               # who wears it now (null: nobody)
var changes := 0                      # (the checks) times it has changed heads
var _shown := 0.0                     # 0 gone .. 1 full size
var _t := 0.0
var _body: Node3D
var _at := Vector3.ZERO
var _moves_seen := 0                  # (King of the Hill) the mode's count of dropped crowns moved, as last seen

func setup(g: Node, v: Node) -> void:
	game = g
	viewer = v
	_body = Node3D.new()
	add_child(_body)
	var mat := Star.star_material()   # (18 Dec: the star's own, so it changes with it indoors, Star.gold_plain)
	_add(_band(), mat, Vector3.ZERO)
	# a rolled rim round the foot and a finer one where the points begin
	for rim in [[0.0, R, 0.013], [BAND, _radius(BAND), 0.008]]:
		var tm := TorusMesh.new()
		tm.inner_radius = float(rim[1]) - float(rim[2])
		tm.outer_radius = float(rim[1]) + float(rim[2])
		tm.rings = 48
		tm.ring_segments = 10
		_add(tm, mat, Vector3(0, float(rim[0]) + (float(rim[2]) if float(rim[0]) == 0.0 else 0.0), 0))
	# a small gold ball on each point
	for i in POINTS:
		var a := (i + 0.5) / float(POINTS) * TAU
		var top := BAND + POINT
		var sm := SphereMesh.new()
		sm.radius = 0.017
		sm.height = 0.034
		sm.radial_segments = 12
		sm.rings = 6
		_add(sm, mat, Vector3(cos(a), 0, sin(a)) * (_radius(top) - THICK * 0.5) + Vector3(0, top + 0.012, 0))
	visible = false

func _add(mesh: Mesh, mat: Material, at: Vector3) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = at
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_body.add_child(mi)

func _radius(y: float) -> float:
	return R * lerpf(1.0, FLARE, y / (BAND + POINT))

## the band and its points: a wall with a zigzag top, an outside, an inside and the edges between them
func _band() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := POINTS * 12
	var tilt := atan2(R * (FLARE - 1.0), BAND + POINT)   # the wall leans out by this
	for i in segs:
		var a0 := float(i) / segs * TAU
		var a1 := float(i + 1) / segs * TAU
		var h0 := _top(float(i) / segs)
		var h1 := _top(float(i + 1) / segs)
		var d0 := Vector3(cos(a0), 0, sin(a0))
		var d1 := Vector3(cos(a1), 0, sin(a1))
		var ob0 := d0 * R
		var ob1 := d1 * R
		var ot0 := d0 * _radius(h0) + Vector3.UP * h0
		var ot1 := d1 * _radius(h1) + Vector3.UP * h1
		var ib0 := d0 * (R - THICK)
		var ib1 := d1 * (R - THICK)
		var it0 := d0 * (_radius(h0) - THICK) + Vector3.UP * h0
		var it1 := d1 * (_radius(h1) - THICK) + Vector3.UP * h1
		var n0 := (d0 * cos(tilt) - Vector3.UP * sin(tilt)).normalized()
		var n1 := (d1 * cos(tilt) - Vector3.UP * sin(tilt)).normalized()
		_quad(st, ob0, ob1, ot1, ot0, [n0, n1, n1, n0])                        # outside
		_quad(st, ib1, ib0, it0, it1, [-n1, -n0, -n0, -n1])                    # inside
		var up := ((ot1 - ot0).cross(it0 - ot0)).normalized()
		if up.y < 0.0:
			up = -up
		_quad(st, ot0, ot1, it1, it0, [up, up, up, up])                        # the top edge
		_quad(st, ob1, ob0, ib0, ib1, [Vector3.DOWN, Vector3.DOWN, Vector3.DOWN, Vector3.DOWN])   # the foot
	return st.commit()

## the height of the wall's top at this fraction round the crown: the band, with POINTS straight-sided points on it
func _top(u: float) -> float:
	var f := 1.0 - absf(2.0 * fposmod(u * POINTS, 1.0) - 1.0)
	return BAND + POINT * f

## a quad of two triangles, seen from the side its normals point to (either winding given)
func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Array) -> void:
	var face := (b - a).cross(c - a)
	var flip := face.dot(n[0] as Vector3) > 0.0   # Godot's front faces wind clockwise
	var v := [a, b, c, d]
	for k in ([0, 2, 1, 0, 3, 2] if flip else [0, 1, 2, 0, 2, 3]):
		st.set_normal(n[k])
		st.add_vertex(v[k])

## who should wear it now
func leader() -> Node:
	if game == null or game.state != "fight":
		return null
	if game.get("race") != null:   # (Kill Race: the leader on points, the bounty on their head; race_mode.gd)
		return game.race.crown_on()
	var best := 0
	for f in game.fighters:
		if f.alive:
			best = maxi(best, int(f.stars))
	if best <= 0:
		return null
	if holder != null and is_instance_valid(holder) and holder.alive and int(holder.stars) == best:
		return holder
	var pick: Node = null
	for f in game.fighters:
		if f.alive and int(f.stars) == best and (pick == null or int(f.kills) > int(pick.kills)):
			pick = f
	return pick

func _process(dt: float) -> void:
	if game == null:
		return
	_t += dt
	if game.get("king") != null:
		_king_process(dt)
		return
	var want := leader()
	if holder != null and not is_instance_valid(holder):
		holder = null
		_shown = 0.0
	if want != holder:
		_shown = move_toward(_shown, 0.0, dt / OUT_T)
		if _shown <= 0.0:
			holder = want
			changes += 1
			if holder != null:
				_at = _above(holder)
	else:
		_shown = move_toward(_shown, 1.0 if holder != null else 0.0, dt / IN_T)
	if holder == null or _shown <= 0.001:
		visible = false
		return
	var to := _above(holder)
	_at = to if _at.distance_to(to) > 3.0 else _at.lerp(to, 1.0 - exp(-dt * 18.0))   # (a respawn or a portal: straight there)
	visible = not (holder == viewer and viewer.first_person())
	global_position = _at + Vector3.UP * sin(_t * 2.2) * BOB
	_body.rotation.y = _t * SPIN
	# pops in a little over size, then settles
	var s := _shown
	var k := 1.0 + 2.2 * pow(s - 1.0, 3.0) + 1.2 * pow(s - 1.0, 2.0)
	_body.scale = Vector3.ONE * SIZE * maxf(0.001, k if want == holder else s)

## King of the Hill (game/modes/king_mode.gd): the one crown is the prize. Worn, it sits over its king as above and
## pops in when taken; off a head it shows bigger where the mode puts it (floating over its stand, tumbling through the
## air when knocked off, hovering a hand over the floor where it landed)
const LOOSE_SIZE := 1.6
func _king_process(dt: float) -> void:
	var k: Node = game.king
	var h: Node = k.holder if k.holder != null and is_instance_valid(k.holder) else null
	if h != holder:
		holder = h
		changes += 1
		_shown = 0.0
		if holder != null:
			_at = _above(holder)
	_shown = move_toward(_shown, 1.0, dt / IN_T)
	if holder != null:
		var to := _above(holder)
		_at = to if _at.distance_to(to) > 3.0 else _at.lerp(to, 1.0 - exp(-dt * 18.0))
		visible = not (holder == viewer and viewer.first_person())
		global_position = _at + Vector3.UP * sin(_t * 2.2) * BOB
		_body.rotation = Vector3(0, _t * SPIN, 0)
		var s := _shown
		_body.scale = Vector3.ONE * SIZE * maxf(0.001, 1.0 + 2.2 * pow(s - 1.0, 3.0) + 1.2 * pow(s - 1.0, 2.0))
		return
	var at: Vector3 = k.crown_at
	if at == Vector3.INF or not k.on:
		visible = false
		return
	if int(k.moves) != _moves_seen:   # (14 Dec) a dropped crown has turned up somewhere else: it pops in there
		_moves_seen = int(k.moves)
		_shown = 0.0
	visible = true
	var flying: bool = k._flying
	var lift := 0.0 if flying else (0.0 if not k.loose else 0.35)
	global_position = at + Vector3.UP * (lift + (0.0 if flying else sin(_t * 2.2) * BOB * 2.0))
	_body.rotation = Vector3(sin(_t * 9.0) * 0.6 if flying else 0.0, _t * SPIN * (5.0 if flying else 1.4), 0)
	_body.scale = Vector3.ONE * SIZE * LOOSE_SIZE * maxf(0.001, _shown)

## the crown's place over this fighter: straight above the top of the head, wherever the body leans or lies
func _above(f: Node) -> Vector3:
	var m: Variant = f.get("model")
	if m != null and is_instance_valid(m) and (m as Node).has_method("head_ball"):
		var hb: Array = m.head_ball()
		return (hb[0] as Vector3) + Vector3.UP * (float(hb[1]) + GAP)
	return (f.global_position as Vector3) + Vector3.UP * (2.25 + GAP)
