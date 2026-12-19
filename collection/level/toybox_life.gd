extends Node3D
## Toybox's life (docs/collection/plan_toybox.md phase 6): what moves in the room and does no harm, and the room's own
## sounds. Looks only, but for the music box's stand:
## - three clockwork mice along the skirting boards, which scurry off with a squeak from anyone who comes close (the
##   Cove's crabs), and dust bunnies drifting about the den under the bed, which roll out of your way;
## - dust in the sun through the window (one mesh of specks, moved by its shader);
## - a mobile turning over the bed (a moon, clouds, a planet, a rocket, a balloon: no star shapes, the stars keep those),
##   a paper windmill turning in the desk's pencil pot, the wall clock's second hand;
## - the curtains breathing at the window (the room's shader moves them: `sway`);
## - the rocking horse rocks towards whoever runs along its back and the lamp's shade wobbles when someone lands on it.
##   Only their looks move, by a hand's width at most: what you stand on stays where it is, so the movement and the
##   bots' map are the grey box's (toybox.gd keeps their colliders);
## - the music box on the desk: its ballerina's stand turns and carries you round (a moving floor, as the rides are;
##   it goes in with them, once the bots' map is baked), her tune playing;
## - the clock's tick and the birds outside the window (loops on the Beds bus).
## toybox.gd builds it after the toys are dressed, ticks it with who is about, and resets it with the match.

const Kit := preload("res://level/cove_kit.gd")
const Look := preload("res://level/toybox_look.gd")
const Toys := preload("res://level/toybox_toys.gd")
const Parts := preload("res://toys/toy_parts.gd")
const Sfx := preload("res://audio/sfx.gd")

const MICE := 3
const MOUSE_WALK := 2.4       # m/s pottering along its skirting board
const MOUSE_RUN := 10.0       # m/s off out of the way (faster than you run)
const MOUSE_SHY := 7.0        # metres: closer than this and it runs
const MOUSE_DASH := 16.0      # how far it runs
const BUNNIES := 5
const BUNNY_SHY := 2.6
const DEN := [Rect2(-73.5, -57.0, 7.5, 49.0), Rect2(-57.5, -57.0, 13.0, 49.0)]   # the den's floor each side of the train's track
const DUST_N := 260
const MOBILE := Vector3(-52.0, 64.0, -32.0)    # its hub, over the bed and over the biplane's string
const WINDMILL := Vector3(59.4, 33.2, -30.7)   # its pin, over the pencil pot
const CLOCK := Vector3(74.75, 46.0, 2.0)       # on the east wall, between the desk and the bookcase
const CLOCK_R := 3.2
const HORSE := Vector3(-42.5, 0.0, 48.5)       # what it rocks about: the middle of its rockers, on the floor
const HORSE_MAX := 1.0        # degrees its look tips (a tenth of a metre at the ends of its back)
const SHADE := Vector3(68.0, 35.0, -56.0)      # the top of the lamp's stem
const SHADE_MAX := 0.8        # degrees
const TIP_MAX := 0.03                           # the most the horse's or the shade's look ever leans, wobble and all (radians: 12 cm at the shade's rim)
const BOX := Vector3(66.2, 22.0, -45.5)        # the music box, on the desk (clear of the shop at 62, -40, the globe and the lamp's ramp)
const BOX_R := 2.6
const BOX_H := 0.15           # (a step: walked onto, as a jump pad is)
const BOX_TURN := 0.5         # radians a second: a turn in 12.6 s

const DUST := """shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded, world_vertex_coords;
uniform float size = 0.09;
uniform vec3 tint : source_color = vec3(1.0, 0.93, 0.78);
varying float fade;
void vertex() {
	vec3 base = MODEL_MATRIX[3].xyz;
	vec3 local = VERTEX - base;
	float seed = fract(sin(dot(base, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
	float ph = fract(TIME * (0.016 + seed * 0.02) + seed * 7.0);   // sinking slowly, fading out and back in higher up
	vec3 p = base + vec3(sin(TIME * 0.13 + seed * 6.28) * 1.2, 1.5 - ph * 3.0 + sin(TIME * 0.09 + seed * 11.0) * 0.4,
			cos(TIME * 0.11 + seed * 3.7) * 1.2);
	VERTEX = p + (INV_VIEW_MATRIX[0].xyz * local.x + INV_VIEW_MATRIX[1].xyz * local.y) * size * (0.5 + seed);
	NORMAL = INV_VIEW_MATRIX[2].xyz;
	float d = length(p - CAMERA_POSITION_WORLD);
	fade = smoothstep(60.0, 28.0, d) * smoothstep(0.8, 2.5, d) * (0.5 + 0.5 * sin(TIME * (0.7 + seed) + seed * 30.0)) * sin(ph * 3.14159);
}
void fragment() {
	float r = length(UV - 0.5) * 2.0;
	ALBEDO = tint * fade * smoothstep(1.0, 0.1, r) * 0.5;
}
"""

var site: Node3D
var fighters: Array = []
var mice: Array = []          # [{a, b (its skirting board's ends), s, to, wait, run, calm, yaw, t}]
var bunnies: Array = []       # [{zone, p, to, wait, run, roll, axis}]
var mouse_runs := 0           # (the checks) how many times a mouse ran off
var bunny_runs := 0
var box: AnimatableBody3D     # the music box's turning stand (null till the rides are in)
var horse_tip := 0.0          # (the checks) the most the horse's look has tipped, degrees
var shade_tip := 0.0
var _mice_mm: MultiMesh
var _bun_mm: MultiMesh
var _mobile: Node3D
var _sails: Node3D
var _hand: Node3D
var _horse: Node3D
var _horse_a := 0.0
var _horse_v := 0.0
var _shade: Node3D
var _shade_a := Vector2.ZERO
var _shade_v := Vector2.ZERO
var _shade_on := {}
var _loops: Array[AudioStreamPlayer3D] = []
var _rng := RandomNumberGenerator.new()
var _t := 0.0

func build(s: Node3D) -> void:
	site = s
	name = "ToyboxLife"
	# what it moves, it moves every drawn frame (_process), not at the physics tick: nothing to draw between ticks
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_rng.seed = 73
	_make_mice()
	_make_bunnies()
	_make_dust()
	_make_mobile()
	_make_windmill()
	_make_clock()
	_make_curtains()
	_make_horse()
	_make_shade()
	# no star or weapon lands where the music box will stand
	site.kit.aabbs.append(AABB(BOX + Vector3(-BOX_R, 0.0, -BOX_R), Vector3(BOX_R * 2.0, 0.3, BOX_R * 2.0)))
	var birds := Node3D.new()
	birds.name = "Birdsong"
	birds.position = Vector3((float(Look.WIN[0]) + float(Look.WIN[1])) * 0.5, (float(Look.WIN[2]) + float(Look.WIN[3])) * 0.5, Look.WIN_Z)
	add_child(birds)
	_loops.append(Sfx.looping(birds, "birdsong", -13.0, 95.0))
	_loops.append(Sfx.looping(_hand, "clock_tick", -12.0, 48.0))

func _ready() -> void:
	for p in _loops:
		if p != null and not p.playing:
			p.play()

## (toybox.gd, once the bots' map is baked, with the rides) the music box: a round stand that turns, its ballerina
func rides_in() -> void:
	if box != null:
		return
	box = Parts.body("MusicBox", "tile")
	var cs := CollisionShape3D.new()
	var disc := CylinderShape3D.new()
	disc.radius = BOX_R
	disc.height = BOX_H
	cs.shape = disc
	cs.position = Vector3(0, BOX_H * 0.5, 0)
	box.add_child(cs)
	var ps := CollisionShape3D.new()   # (she is solid: nobody walks through her)
	var pole := CylinderShape3D.new()
	pole.radius = 0.42
	pole.height = 2.9
	ps.shape = pole
	ps.position = Vector3(0, BOX_H + 1.45, 0)
	box.add_child(ps)
	var st := Parts.begin()
	var cream := Color("#f1ecd8")
	var pink := Color("#e79aa9")
	var skin := Color("#f0c9a6")
	Parts.cyl(st, Vector3.ZERO, Vector3(0, BOX_H, 0), BOX_R, cream, 28)
	Parts.cyl(st, Vector3(0, 0.03, 0), Vector3(0, BOX_H - 0.04, 0), BOX_R + 0.03, pink, 28)
	for k in 8:   # petals on its top, so its turning shows
		var a := k * TAU / 8.0
		var d := Vector3(cos(a), 0, sin(a))
		Parts.ball(st, d * 1.55 + Vector3(0, BOX_H, 0), 0.5, pink if k % 2 == 0 else Color("#9bb8dc"), 10, 4, Vector3(1.7, 0.03, 0.75),
				Basis(d, Vector3.UP, d.cross(Vector3.UP)))
	# the ballerina: on one point, the other leg out behind, a tutu, her arms up over her head, her hair in a bun
	var y0 := BOX_H
	Parts.cyl(st, Vector3(0, y0, 0), Vector3(0, y0 + 1.25, 0), 0.09, Color("#f4f1e8"), 8)
	Parts.cyl(st, Vector3(0, y0 + 1.25, 0), Vector3(0, y0 + 1.1, 0.95), 0.08, Color("#f4f1e8"), 8)
	Parts.cone(st, Vector3(0, y0 + 1.2, 0), Vector3(0, y0 + 1.42, 0), 0.95, 0.22, pink, 16)
	Parts.cone(st, Vector3(0, y0 + 1.16, 0), Vector3(0, y0 + 1.2, 0), 0.6, 0.95, Color("#f3d9d6"), 16)
	Parts.cone(st, Vector3(0, y0 + 1.4, 0), Vector3(0, y0 + 2.12, 0), 0.2, 0.26, pink, 10)
	Parts.cyl(st, Vector3(0, y0 + 2.1, 0), Vector3(0, y0 + 2.3, 0), 0.09, skin, 8)
	Parts.ball(st, Vector3(0, y0 + 2.52, 0), 0.3, skin, 12, 7)
	Parts.ball(st, Vector3(0, y0 + 2.6, 0.06), 0.3, Color("#6b4a35"), 12, 7, Vector3(1.03, 0.85, 1.0))
	Parts.ball(st, Vector3(0, y0 + 2.86, 0.1), 0.15, Color("#6b4a35"), 8, 5)
	for sx: float in [-1.0, 1.0]:
		Parts.cyl(st, Vector3(0.24 * sx, y0 + 2.08, 0), Vector3(0.5 * sx, y0 + 2.6, -0.05), 0.06, skin, 6)
		Parts.cyl(st, Vector3(0.5 * sx, y0 + 2.6, -0.05), Vector3(0.1 * sx, y0 + 3.1, -0.08), 0.055, skin, 6)
	Parts.show(box, st)
	box.position = BOX
	add_child(box)
	var tune := Sfx.looping(box, "music_box", -13.0, 28.0)
	if tune != null:
		tune.play()
	box.reset_physics_interpolation()

func reset() -> void:
	_horse_a = 0.0
	_horse_v = 0.0
	_shade_a = Vector2.ZERO
	_shade_v = Vector2.ZERO
	_shade_on.clear()

## (toybox.gd tick) who is about
func tick(_dt: float, fs: Array) -> void:
	fighters = fs

func _physics_process(dt: float) -> void:
	if box != null:
		box.rotate_y(dt * BOX_TURN)

func _process(dt: float) -> void:
	_t += dt
	_tick_mice(dt)
	_tick_bunnies(dt)
	_mobile.rotation = Vector3(sin(_t * 0.5) * 0.02, _t * 0.14, cos(_t * 0.37) * 0.02)
	_sails.rotate_object_local(Vector3.BACK, dt * (4.0 + 2.5 * sin(_t * 0.31)))   # (the breeze from the window comes and goes)
	var sec := floorf(_t)
	_hand.rotation.x = (sec + minf(1.0, (_t - sec) * 9.0)) * TAU / 60.0   # a tick a second
	_tick_horse(dt)
	_tick_shade(dt)

# ---------------------------------------------------------------- shapes

## a flat piece seen from both sides (paper, a crescent's face)
func _tri2(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, col: Color, back := Color(0, 0, 0, 0)) -> void:
	var n := (b - a).cross(c - a).normalized()
	for side: Array in [[n, col], [-n, back if back.a > 0.0 else col]]:
		var sn: Vector3 = side[0]
		var face := (b - a).cross(c - a)
		for p: Vector3 in ([a, c, b] if face.dot(sn) > 0.0 else [a, b, c]):   # (fronts wind clockwise)
			st.set_normal(sn)
			st.set_color(side[1])
			st.add_vertex(p)

func _plain(mi: GeometryInstance3D, shadow := false) -> void:
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

## whether the floor at p is clear of everything solid that stands on it, by r
func _free(p: Vector3, r: float) -> bool:
	for bx: AABB in site.kit.aabbs:
		if bx.end.y > 0.5 and bx.position.y < 1.2 and p.x > bx.position.x - r and p.x < bx.end.x + r and p.z > bx.position.z - r and p.z < bx.end.z + r:
			return false
	return true

# ---------------------------------------------------------------- the clockwork mice

func _mouse_mesh() -> ArrayMesh:
	var st := Parts.begin()
	var grey := Color("#9aa0a8")
	var pink := Color("#f2a7b5")
	var dark := Color("#22252b")
	Parts.ball(st, Vector3(0, 0.42, 0), 0.5, grey, 12, 7, Vector3(0.78, 0.8, 1.55))
	Parts.cone(st, Vector3(0, 0.37, -0.5), Vector3(0, 0.3, -1.06), 0.3, 0.06, grey, 10)
	Parts.ball(st, Vector3(0, 0.3, -1.08), 0.085, pink, 8, 5)
	for sx: float in [-1.0, 1.0]:
		Parts.ball(st, Vector3(0.3 * sx, 0.84, -0.3), 0.25, pink, 10, 5, Vector3(1.0, 1.0, 0.22))
		Parts.ball(st, Vector3(0.3 * sx, 0.84, -0.27), 0.3, grey, 10, 5, Vector3(1.0, 1.0, 0.2))
		Parts.ball(st, Vector3(0.17 * sx, 0.53, -0.73), 0.065, dark, 6, 4)
		Parts.cyl(st, Vector3(0.3 * sx, 0.15, 0.25), Vector3(0.42 * sx, 0.15, 0.25), 0.15, dark, 10)   # its wheels
		Parts.ball(st, Vector3(0.17 * sx, 1.22, 0.25), 0.17, Color("#d9534a"), 8, 5, Vector3(1.0, 1.0, 0.3))   # its key's wings
	Parts.cyl(st, Vector3(0, 0.76, 0.25), Vector3(0, 1.2, 0.25), 0.05, Color("#8a9199"), 6)
	var tail := [Vector3(0, 0.3, 0.74), Vector3(0.12, 0.2, 1.15), Vector3(0.0, 0.26, 1.5), Vector3(-0.14, 0.4, 1.8)]
	for i in 3:
		Parts.cyl(st, tail[i], tail[i + 1], 0.04 - 0.008 * i, pink, 6)
	return st.commit()

## the clear runs along the skirting boards, 0.9 m off each wall, the longest of each wall first
func _rails() -> Array:
	var hx: float = float(site.HX) - 0.9
	var hz: float = float(site.HZ) - 0.9
	var out: Array = []
	for w: Array in [[Vector3(-hx, 0, hz), Vector3(-hx, 0, -hz)], [Vector3(-hx, 0, -hz), Vector3(hx, 0, -hz)], [Vector3(hx, 0, -hz), Vector3(hx, 0, hz)],
			[Vector3(hx, 0, hz), Vector3(-hx, 0, hz)]]:
		var a: Vector3 = w[0]
		var b: Vector3 = w[1]
		var n := int(a.distance_to(b))
		var best: Array = []
		var start := -1
		for i in n + 1:
			var ok := _free(a.lerp(b, float(i) / n), 0.8)
			if ok and start < 0:
				start = i
			if start >= 0 and (not ok or i == n):
				var e := i if ok else i - 1
				if e - start >= 14 and (best.is_empty() or e - start > int(best[2])):
					best = [a.lerp(b, float(start + 1) / n), a.lerp(b, float(e - 1) / n), e - start]
				start = -1
		if not best.is_empty():
			out.append(best)
	out.sort_custom(func(p: Array, q: Array) -> bool: return int(p[2]) > int(q[2]))
	return out

func _make_mice() -> void:
	var rails := _rails()
	_mice_mm = MultiMesh.new()
	_mice_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mice_mm.mesh = _mouse_mesh()
	var count := mini(MICE, rails.size())
	_mice_mm.instance_count = count
	var mi := MultiMeshInstance3D.new()
	mi.name = "Mice"
	mi.multimesh = _mice_mm
	mi.material_override = Parts.mat()
	_plain(mi)
	add_child(mi)
	for i in count:
		var a: Vector3 = rails[i][0]
		var b: Vector3 = rails[i][1]
		var ln := a.distance_to(b)
		var s := _rng.randf_range(0.2, 0.8) * ln
		mice.append({"a": a, "b": b, "s": s, "to": s, "wait": _rng.randf_range(0.5, 3.0), "run": false, "calm": 0.0, "face": 1.0,
				"yaw": 0.0, "t": _rng.randf() * 10.0})
	_place_mice()

func _tick_mice(dt: float) -> void:
	for m: Dictionary in mice:
		var a: Vector3 = m.a
		var b: Vector3 = m.b
		var ln := a.distance_to(b)
		var along := (b - a) / ln
		var p := a + along * float(m.s)
		m.calm = maxf(0.0, float(m.calm) - dt)
		if not m.run and float(m.calm) <= 0.0:
			for f in fighters:
				if not is_instance_valid(f):
					continue
				var fp: Vector3 = (f as Node3D).global_position
				if absf(fp.y - p.y) < 3.0 and Vector2(fp.x - p.x, fp.z - p.z).length() < MOUSE_SHY:
					var fs := clampf((fp - a).dot(along), 0.0, ln)
					var way := 1.0 if float(m.s) >= fs else -1.0
					if (way > 0.0 and ln - float(m.s) < 3.0) or (way < 0.0 and float(m.s) < 3.0):
						way = -way   # (cornered: it dashes back past you)
					m.to = clampf(float(m.s) + way * MOUSE_DASH, 0.0, ln)
					m.run = true
					m.wait = 0.0
					mouse_runs += 1
					Sfx.play(self, "mouse_squeak", p + Vector3.UP * 0.4, -6.0, _rng.randf_range(0.92, 1.1), 26.0)
					break
		if float(m.wait) > 0.0:
			m.wait = float(m.wait) - dt
			continue
		var d := float(m.to) - float(m.s)
		var step := (MOUSE_RUN if m.run else MOUSE_WALK) * dt
		if absf(d) <= step:
			m.s = m.to
			if m.run:
				m.calm = 1.5
			m.run = false
			m.wait = _rng.randf_range(0.6, 3.0)
			m.to = clampf(float(m.s) + _rng.randf_range(-9.0, 9.0), 0.0, ln)
		else:
			m.s = float(m.s) + signf(d) * step
			m.face = signf(d)
			m.t = float(m.t) + dt * (3.0 if m.run else 1.0)
		var dirv := along * float(m.face)
		m.yaw = lerp_angle(float(m.yaw), atan2(-dirv.x, -dirv.z), minf(1.0, dt * 10.0))
	_place_mice()

func _place_mice() -> void:
	for i in mice.size():
		var m: Dictionary = mice[i]
		var a: Vector3 = m.a
		var b: Vector3 = m.b
		var p := a + (b - a).normalized() * float(m.s)
		var moving := float(m.wait) <= 0.0
		var bs := Basis(Vector3.UP, float(m.yaw)) * Basis(Vector3.BACK, sin(float(m.t) * 16.0) * 0.05 if moving else 0.0)
		_mice_mm.set_instance_transform(i, Transform3D(bs, p))

# ---------------------------------------------------------------- the den's dust bunnies

func _bunny_mesh() -> ArrayMesh:
	var st := Parts.begin()
	var r := RandomNumberGenerator.new()
	r.seed = 12
	for k in 11:   # a lump of fluff: soft warm grey tufts, no two the same
		var c := Vector3(r.randf_range(-0.3, 0.3), r.randf_range(-0.1, 0.16), r.randf_range(-0.3, 0.3))
		Parts.ball(st, c, r.randf_range(0.2, 0.36), Color("#8c8782").lerp(Color("#b9b3ab"), r.randf()), 8, 5,
				Vector3(r.randf_range(0.8, 1.25), r.randf_range(0.7, 1.0), r.randf_range(0.8, 1.25)))
	return st.commit()

func _den_spot(zone: Rect2) -> Vector3:
	for i in 8:
		var p := Vector3(_rng.randf_range(zone.position.x, zone.end.x), 0.0, _rng.randf_range(zone.position.y, zone.end.y))
		if _free(p, 0.9):
			return p
	return Vector3.INF

func _make_bunnies() -> void:
	_bun_mm = MultiMesh.new()
	_bun_mm.transform_format = MultiMesh.TRANSFORM_3D
	_bun_mm.mesh = _bunny_mesh()
	for i in BUNNIES:
		var zone: Rect2 = DEN[i % DEN.size()]
		var p := _den_spot(zone)
		if p != Vector3.INF:
			bunnies.append({"zone": zone, "p": p, "to": p, "wait": _rng.randf_range(0.0, 4.0), "run": false, "turn": Basis(Vector3.UP, _rng.randf() * TAU),
					"size": _rng.randf_range(0.8, 1.25)})
	_bun_mm.instance_count = bunnies.size()
	var mi := MultiMeshInstance3D.new()
	mi.name = "DustBunnies"
	mi.multimesh = _bun_mm
	mi.material_override = Look.make(Look.TOY, Color.WHITE, {"rough": 1.0})   # (fluff: the toys' paint with no shine; in gloss they read as glass)
	_plain(mi)
	add_child(mi)
	_tick_bunnies(0.0)

func _tick_bunnies(dt: float) -> void:
	for i in bunnies.size():
		var u: Dictionary = bunnies[i]
		var p: Vector3 = u.p
		var zone: Rect2 = u.zone
		if not u.run:
			for f in fighters:
				if not is_instance_valid(f):
					continue
				var fp: Vector3 = (f as Node3D).global_position
				if fp.y < 4.0 and Vector2(fp.x - p.x, fp.z - p.z).length() < BUNNY_SHY:
					var away := Vector3(p.x - fp.x, 0, p.z - fp.z).normalized() * 4.5
					var to := Vector3(clampf(p.x + away.x, zone.position.x, zone.end.x), 0.0, clampf(p.z + away.z, zone.position.y, zone.end.y))
					if to.distance_to(p) > 1.0 and _free(to, 0.8) and _free((to + p) * 0.5, 0.8):
						u.to = to
						u.run = true
						u.wait = 0.0
						bunny_runs += 1
					break
		if float(u.wait) > 0.0:
			u.wait = float(u.wait) - dt
		else:
			var to: Vector3 = u.to
			var d := to - p
			var step := (3.2 if u.run else 0.35) * dt
			if d.length() <= step or step <= 0.0:
				u.run = false
				u.wait = _rng.randf_range(2.0, 7.0)
				var nxt := _den_spot(Rect2(p.x - 4.0, p.z - 4.0, 8.0, 8.0).intersection(zone))
				if nxt != Vector3.INF and _free((nxt + p) * 0.5, 0.8):
					u.to = nxt
			else:
				var dir := d.normalized()
				p += dir * step
				u.p = p
				u.turn = Basis(Vector3.UP.cross(dir).normalized(), step / 0.4) * (u.turn as Basis)   # it rolls
		var sz: float = u.size
		_bun_mm.set_instance_transform(i, Transform3D((u.turn as Basis).scaled(Vector3.ONE * sz), p + Vector3.UP * 0.36 * sz))

# ---------------------------------------------------------------- dust in the sun

func _make_dust() -> void:
	var dir: Vector3 = Look.sun_dir()
	if dir.y > -0.2:
		return
	var sh := Shader.new()
	sh.code = DUST
	var mat := ShaderMaterial.new()
	mat.shader = sh
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = q
	var spots: Array[Vector3] = []
	var tries := 0
	while spots.size() < DUST_N and tries < DUST_N * 6:
		tries += 1
		var g := Vector3(_rng.randf_range(float(Look.WIN[0]), float(Look.WIN[1])), _rng.randf_range(float(Look.WIN[2]), float(Look.WIN[3])), Look.WIN_Z)
		var p := g + dir * (g.y / -dir.y) * _rng.randf_range(0.06, 0.97)   # somewhere down its ray, the glass to the floor
		if absf(p.x) < float(site.HX) - 1.5 and absf(p.z) < float(site.HZ) - 1.5 and p.y > 1.0:
			spots.append(p)
	mm.instance_count = spots.size()
	for i in spots.size():
		mm.set_instance_transform(i, Transform3D(Basis(), spots[i]))
	var mi := MultiMeshInstance3D.new()
	mi.name = "SunDust"
	mi.multimesh = mm
	mi.material_override = mat
	mi.extra_cull_margin = 3.0
	_plain(mi)
	add_child(mi)

# ---------------------------------------------------------------- the mobile over the bed

func _crescent(st: SurfaceTool, c: Vector3, r: float, w: float, col: Color) -> void:
	const A := 2.0
	var d := 0.55 * r
	var tip := Vector2(-cos(A) * r - d, sin(A) * r)
	var ri := tip.length()
	var bb := atan2(tip.y, -tip.x)
	var n := 14
	var last_o := Vector3.ZERO
	var last_i := Vector3.ZERO
	for i in n + 1:
		var t := float(i) / n * 2.0 - 1.0
		var o := c + Vector3(-cos(t * A) * r, sin(t * A) * r, 0)
		var inn := c + Vector3(d - cos(t * bb) * ri, sin(t * bb) * ri, 0)
		if i > 0:
			for sg: float in [-1.0, 1.0]:
				var z := Vector3(0, 0, w * sg)
				Parts._quad(st, [last_o + z, o + z, inn + z, last_i + z], Vector3(0, 0, sg), col)
			var z2 := Vector3(0, 0, w)
			Parts._quad(st, [last_o - z2, o - z2, o + z2, last_o + z2], (o + last_o - c * 2.0).normalized(), col)
			Parts._quad(st, [last_i - z2, inn - z2, inn + z2, last_i + z2], (c + Vector3(d, 0, 0) - (inn + last_i) * 0.5).normalized(), col)
		last_o = o
		last_i = inn

func _make_mobile() -> void:
	_mobile = Node3D.new()
	_mobile.name = "Mobile"
	_mobile.position = MOBILE
	add_child(_mobile)
	var st := Parts.begin()
	var white := Color("#f4f1e8")
	var wood := Color("#cfae7c")
	Parts.cyl(st, Vector3.ZERO, Vector3(0, float(site.CEIL) - MOBILE.y, 0), 0.05, white, 6)
	Parts.ball(st, Vector3.ZERO, 0.32, wood, 10, 6)
	Parts.cyl(st, Vector3.ZERO, Vector3(0, -1.0, 0), 0.05, white, 6)
	var ends: Array[Vector3] = []
	for arm: Array in [[0.3, 5.0, 0.0], [0.3 + PI * 0.5, 4.2, -1.0]]:
		var d := Vector3(cos(float(arm[0])), 0, sin(float(arm[0]))) * float(arm[1])
		var y := Vector3(0, float(arm[2]), 0)
		Parts.cyl(st, y - d, y + d, 0.08, wood, 8)
		ends.append(y - d)
		ends.append(y + d)
	# the moon in the middle, a crescent
	Parts.cyl(st, Vector3(0, -1.0, 0), Vector3(0, -4.2, 0), 0.03, white, 5)
	_crescent(st, Vector3(0.5, -5.9, 0), 1.7, 0.22, Color("#f1ecd8"))
	var drops := [3.6, 5.4, 4.4, 2.8]
	for i in 4:
		var top := ends[i]
		var at := top - Vector3(0, drops[i], 0)
		Parts.cyl(st, top, at + Vector3(0, 0.9, 0), 0.03, white, 5)
		match i:
			0:   # a cloud
				for b: Array in [[-0.8, 0.0, 0.62], [0.0, 0.25, 0.85], [0.85, 0.0, 0.6], [0.1, -0.15, 0.7]]:
					Parts.ball(st, at + Vector3(float(b[0]), float(b[1]), 0), float(b[2]), white, 10, 6, Vector3(1.0, 0.85, 0.6))
			1:   # a planet and its ring
				Parts.ball(st, at, 0.95, Color("#6f8fd0"), 14, 8)
				var tilt := Vector3(0.35, 1.0, 0.2).normalized()
				Parts.cyl(st, at - tilt * 0.03, at + tilt * 0.03, 1.6, Color("#e79aa9"), 20)
			2:   # a rocket
				var up := Vector3(0.25, 1.0, 0.0).normalized()
				Parts.cyl(st, at - up * 0.8, at + up * 0.6, 0.42, white, 12)
				Parts.cone(st, at + up * 0.6, at + up * 1.4, 0.42, 0.0, Color("#d9534a"), 12)
				Parts.ball(st, at + up * 0.1 + Vector3(0, 0, 0.38), 0.17, Color("#6f8fd0"), 8, 5)
				for k in 3:
					var fa := k * TAU / 3.0
					var fo := (Vector3(cos(fa), 0, sin(fa)) - up * up.dot(Vector3(cos(fa), 0, sin(fa)))).normalized()
					Parts.box(st, at - up * 0.75 + fo * 0.5, Vector3(0.5, 0.7, 0.1), Color("#d9534a"), Basis(fo, up, fo.cross(up)))
			3:   # a balloon and its basket
				Parts.ball(st, at + Vector3(0, 0.3, 0), 0.9, Color("#9fd0b4"), 12, 8, Vector3(1.0, 1.15, 1.0))
				Parts.cone(st, at + Vector3(0, -0.75, 0), at + Vector3(0, -1.15, 0), 0.45, 0.2, Color("#9fd0b4"), 10)
				Parts.box(st, at + Vector3(0, -1.6, 0), Vector3(0.5, 0.42, 0.5), wood)
				for k in 4:
					var ca := k * TAU / 4.0 + 0.78
					Parts.cyl(st, at + Vector3(cos(ca) * 0.2, -1.15, sin(ca) * 0.2), at + Vector3(cos(ca) * 0.3, -1.4, sin(ca) * 0.3), 0.02, white, 4)
	_plain(Parts.show(_mobile, st), true)

# ---------------------------------------------------------------- the paper windmill in the pencil pot

func _make_windmill() -> void:
	var still := Parts.begin()
	Parts.cyl(still, Vector3(60.2, 22.7, -31.25), WINDMILL, 0.09, Color("#cfae7c"), 7)   # its stick, down into the pot
	var holder := Node3D.new()
	holder.name = "Windmill"
	add_child(holder)
	_plain(Parts.show(holder, still))
	var ax := Vector3(-0.85, 0.1, 0.5).normalized()   # it faces out over the room
	var x := ax.cross(Vector3.UP).normalized()
	_sails = Node3D.new()
	_sails.name = "Sails"
	_sails.transform = Transform3D(Basis(x, ax.cross(x), ax), WINDMILL + ax * 0.2)
	holder.add_child(_sails)
	var st := Parts.begin()
	var cols := [Color("#d9534a"), Color("#6f8fd0"), Color("#f2cf5e"), Color("#9fd0b4")]
	var paper := Color("#f4f1e8")
	var pin := Vector3(0, 0, 0.5)
	for k in 4:
		var a := k * PI * 0.5
		var c := Vector3(cos(a), sin(a), 0) * 1.7                             # a corner of the paper square
		var c2 := Vector3(cos(a + PI * 0.5), sin(a + PI * 0.5), 0) * 1.7
		var mid := (c + c2) * 0.5
		_tri2(st, Vector3.ZERO, c, mid, cols[k], paper)                        # the flat half of this sail
		var belly := c2 * 0.5 + Vector3(0, 0, 0.42)                            # the other half's corner, curled over to the pin
		_tri2(st, mid, belly, pin, paper, cols[k])
		_tri2(st, Vector3.ZERO, mid, belly, paper, cols[k])
	Parts.ball(st, pin, 0.14, Color("#d9534a"), 8, 5)
	_plain(Parts.show(_sails, st))

# ---------------------------------------------------------------- the wall clock

func _make_clock() -> void:
	var st := Parts.begin()
	var x := Vector3.LEFT   # it faces out from the east wall
	var dark := Color("#2b3140")
	Parts.cyl(st, CLOCK + Vector3(0.25, 0, 0), CLOCK + x * 0.3, CLOCK_R, Color("#4e73ad"), 28)
	Parts.cyl(st, CLOCK + x * 0.3, CLOCK + x * 0.34, CLOCK_R - 0.4, Color("#f4f1e8"), 28)
	for k in 12:
		var a := k * TAU / 12.0
		var d := Vector3(0, cos(a), sin(a))
		Parts.box(st, CLOCK + x * 0.36 + d * (CLOCK_R - 0.85), Vector3(0.04, 0.5 if k % 3 == 0 else 0.26, 0.14 if k % 3 == 0 else 0.09), dark,
				Basis(x, d, x.cross(d)))
	# ten past four: a late afternoon
	for h: Array in [[TAU * (4.0 + 10.0 / 60.0) / 12.0, 1.35, 0.2], [TAU * 10.0 / 60.0, 2.1, 0.14]]:
		var d := Vector3(0, cos(float(h[0])), -sin(float(h[0])))   # (seen from the room, looking east: clockwise is towards -z)
		Parts.box(st, CLOCK + x * 0.4 + d * float(h[1]) * 0.42, Vector3(0.05, float(h[1]), float(h[2])), dark, Basis(x, d, x.cross(d)))
	var holder := Node3D.new()
	holder.name = "Clock"
	add_child(holder)
	_plain(Parts.show(holder, st))
	_hand = Node3D.new()
	_hand.name = "SecondHand"
	_hand.position = CLOCK + x * 0.46
	holder.add_child(_hand)
	var hs := Parts.begin()
	Parts.box(hs, Vector3(0, 0.95, 0), Vector3(0.04, 2.7, 0.06), Color("#d9534a"))
	Parts.cyl(hs, Vector3(-0.03, 0, 0), Vector3(0.04, 0, 0), 0.17, Color("#d9534a"), 10)
	_plain(Parts.show(_hand, hs))

# ---------------------------------------------------------------- the curtains

func _make_curtains() -> void:
	var holder := Node3D.new()
	holder.name = "Curtains"
	add_child(holder)
	var k = Kit.new(holder)
	Look.finish(k, "dress")
	var cloth: ShaderMaterial = (k.looks["cream"] as ShaderMaterial).duplicate()
	cloth.set_shader_parameter("sway", 1.0)
	k.looks["cream"] = cloth
	Look.curtains(k)
	k.commit()
	for c in holder.get_children():
		if c is GeometryInstance3D:
			_plain(c as GeometryInstance3D)

# ---------------------------------------------------------------- the rocking horse and the lamp's shade

## a look of its own that turns about `pivot`: a kit on a holder set back by the pivot, so the kit's own room
## positions still say where things are
func _turning(nm: String, pivot: Vector3, table: String) -> Array:
	var n := Node3D.new()
	n.name = nm
	n.position = pivot
	add_child(n)
	var holder := Node3D.new()
	holder.position = -pivot
	n.add_child(holder)
	var k = Kit.new(holder)
	Look.finish(k, table)
	return [n, k, holder]

func _make_horse() -> void:
	var made := _turning("RockingHorse", HORSE, "toys")
	_horse = made[0]
	var k = made[1]
	k.looks["cream"] = site.kit.looks["cream"]   # (its body and legs: the paint toybox.gd's blocks had)
	k.box(Vector3(-42.5, 10.5, 48.5), Vector3(11.0, 3.0, 3.0), "cream", Basis(), false)
	for lx: float in [-47.5, -39.0]:
		for lz: float in [45.0, 50.5]:
			k.box(Vector3(lx + 0.75, 4.5, lz + 0.75), Vector3(1.5, 9.0, 1.5), "cream", Basis(), false)
	Toys._horse(k)
	k.commit()
	for c in (made[2] as Node3D).get_children():
		if c is GeometryInstance3D:
			_plain(c as GeometryInstance3D, String(c.name).ends_with("_cream"))

func _tick_horse(dt: float) -> void:
	var lean := 0.0
	for f in fighters:
		if not is_instance_valid(f):
			continue
		var q: Vector3 = (f as Node3D).global_position - HORSE
		if absf(q.x) < 6.3 and absf(q.z) < 2.2 and q.y > 11.4 and q.y < 14.0:
			lean += q.x / 5.5
	var want := -clampf(lean, -1.0, 1.0) * deg_to_rad(HORSE_MAX)   # the end you stand at dips
	_horse_v += (-6.8 * (_horse_a - want) - 0.85 * _horse_v) * dt
	_horse_a = clampf(_horse_a + _horse_v * dt, -TIP_MAX, TIP_MAX)
	_horse.rotation.z = _horse_a
	horse_tip = maxf(horse_tip, absf(rad_to_deg(_horse_a)))

func _make_shade() -> void:
	var made := _turning("LampShade", SHADE, "dress")
	_shade = made[0]
	var k = made[1]
	k.box(Vector3(68.0, 35.5, -56.0), Vector3(8.0, 1.0, 8.0), "brass", Basis(), false)
	Look.shade(k)
	k.commit()
	for c in (made[2] as Node3D).get_children():
		if c is GeometryInstance3D:
			_plain(c as GeometryInstance3D, String(c.name).ends_with("_brass"))

func _tick_shade(dt: float) -> void:
	var want := Vector2.ZERO
	var on := {}
	for f in fighters:
		if not is_instance_valid(f):
			continue
		var q: Vector3 = (f as Node3D).global_position - SHADE
		if absf(q.x) < 4.2 and absf(q.z) < 4.2 and q.y > 0.8 and q.y < 3.5:
			var tip := Vector2(q.z, -q.x) / 4.0   # the side you stand on dips
			want += tip
			on[f.get_instance_id()] = true
			if not _shade_on.has(f.get_instance_id()):
				_shade_v += tip * 0.09   # landing on it sets it wobbling
	_shade_on = on
	want = want.limit_length(1.0) * deg_to_rad(SHADE_MAX)
	_shade_v += (-25.0 * (_shade_a - want) - 1.1 * _shade_v) * dt
	_shade_a = (_shade_a + _shade_v * dt).limit_length(TIP_MAX)
	_shade.rotation = Vector3(_shade_a.x, 0.0, _shade_a.y)
	shade_tip = maxf(shade_tip, rad_to_deg(_shade_a.length()))

## (the checks) what is alive in the room
func report() -> String:
	return "%d mice (%d ran off), %d dust bunnies (%d rolled away), the music box %s, the horse's look tipped %.2f degrees at most, the shade's %.2f" % [
			mice.size(), mouse_runs, bunnies.size(), bunny_runs, "in" if box != null else "not in", horse_tip, shade_tip]
