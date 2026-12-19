extends Node3D
## Life about the maps (Pete, 8 Dec: "make maps feel alive ... small, low cost, high quality moving animals"):
## - Birds: small flocks wheeling high over the map, flapping and gliding, banking into their turns (both maps).
## - Blackbirds on the Valley's roofs (the huts, the barn, the mill, the boathouse): they sit, turn, hop and peck, flap
##   off with a clatter of wings when someone comes close or fires near them, wheel round over their roof, and come
##   back to land once it's been quiet there a while.
## - Butterflies about the Valley's flower clumps, dodging up and away from anyone who comes near.
## - Dragonflies over the Valley's river and lake: they hover, then dart.
## - Now and then a fish jumps in the Valley's water near you, with a splash going out and going back in.
## All a look only: nothing is solid, nothing can be shot, bots don't see them. How: the birds are one MultiMesh, the
## butterflies another, the dragonflies a third (three draws); the script only moves them (about 70 transforms a
## frame) and the wings flap in the vertex shader from each one's custom data: (beat phase, how hard it flaps, flaps
## a second in radians, the wings' rest angle: up is +, below -0.8 they fold to its sides).

const Sfx := preload("res://audio/sfx.gd")

const CRITTER := """shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform float shoulder = 0.04;   // the wings turn about this far out from the middle
uniform float sheen = 0.0;
vec3 lin(vec3 c) {
	return mix(pow((c + vec3(0.055)) * (1.0 / 1.055), vec3(2.4)), c * (1.0 / 12.92), lessThan(c, vec3(0.04045)));
}
void vertex() {
	float w = COLOR.a;   // 0 the body, up to 1 at a wing's tip
	COLOR.rgb = lin(COLOR.rgb);
	if (w > 0.001) {
		vec4 c = INSTANCE_CUSTOM;
		float s = VERTEX.x < 0.0 ? -1.0 : 1.0;
		float fold = clamp(-c.w - 0.8, 0.0, 1.0);
		float a = c.w * (1.0 - fold * 0.5) + c.y * sin(TIME * c.z + c.x) * (0.75 + 0.5 * w);
		vec2 p = vec2(abs(VERTEX.x) - shoulder, VERTEX.y);
		p.x *= 1.0 - 0.7 * fold;
		float ca = cos(a);
		float sa = sin(a);
		p = vec2(p.x * ca - p.y * sa, p.x * sa + p.y * ca);
		VERTEX.x = s * (shoulder + p.x);
		VERTEX.y = p.y;
		VERTEX.z += fold * w * 0.06;
		vec2 n = vec2(NORMAL.x * s, NORMAL.y);
		n = vec2(n.x * ca - n.y * sa, n.x * sa + n.y * ca);
		NORMAL.x = n.x * s;
		NORMAL.y = n.y;
	}
}
void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.78 - sheen * 0.45;
	SPECULAR = 0.5 + sheen * 0.3;
}
"""

const BODY := Color("#2c313b")        # the birds: slate black, a lighter breast, an orange beak
const BREAST := Color("#59606c")
const BEAK := Color("#f0a43a")
const FLY_COLS := [Color("#ffd84a"), Color("#fff4e0"), Color("#ff9a3c"), Color("#7cc8ff"), Color("#ff9ccf"), Color("#ffd84a")]
const FISH_TOP := Color("#577a91")
const FISH_BELLY := Color("#eef2f2")
const FISH_FIN := Color("#8fb4c4")

## the Valley's roofs (1v1's units: x, z, width along x, depth along z): the three huts, the barn, the mill
## (valley.gd HUTS) and the boathouse
const BOATHOUSE := [50.0, 14.5, 11.0, 9.4]
const PERCH_MAX := 8
const SCARE_NEAR := 6.0     # metres across: closer than this (and not far below) and a bird on a roof flies
const SCARE_SHOT := 32.0    # a shot fired this near
const CALM := 4.0           # seconds nobody near its roof before a bird comes back
const ROOF_BIRD := 1.5      # the roof birds' size (the mesh is a 0.9 m span; cartoon big, so they read from the ground)
const FLY_SIZE := 1.8       # the butterflies' (the mesh is a 14 cm span: cartoon big, 25 cm)
const DART_SIZE := 2.4     # the dragonflies' (the mesh is 13 cm long: cartoon big, 32 cm, so they read across the water)

var level: Node3D
var valley: Node3D          # the Valley's map (null on the Mansion)
var _t := 0.0
var _rng := RandomNumberGenerator.new()
var _mats := {}
var _birds: MultiMesh
var _flies: MultiMesh
var _darts: MultiMesh
var _fish: Array = []       # [{mi, on, t, T, p0, p1, h}]
var _flocks: Array = []     # [{c, r, w, drift, n, first}]
var crows: Array = []       # [{perch, yaw0, p, v, st, t, yaw, pitch, act, act_t, circ, calm, bank, dly}]
var flies: Array = []       # [{home, p, v, to, t, flee}]
var darts: Array = []       # [{home, p, v, to, t, yaw}]
var _perched := false
var _phys_frames := 0
var _fighters: Array = []
var _shots := {}            # fighter id -> shots seen
var _scare_n := 0           # physics steps counted, for the 30-a-second scare checks
var _wings_t := 0.0
var _fish_t := 3.0
var flock_birds := 0        # (the checks)
var gulls := false          # (Lighthouse Cove) its birds are herring gulls: white and pale grey, a yellow beak, gliding more, calling
var _c_body := BODY
var _c_breast := BREAST
var _c_beak := BEAK
var _cry_t := 3.0
var cries := 0
var fish_jumps := 0
var scares := 0

func build(lv: Node3D, vm: Node3D) -> void:
	level = lv
	valley = vm
	name = "Wildlife"
	_rng.seed = 23
	for k in ["bird", "fly", "dart", "fish"]:
		var sh := Shader.new()
		sh.code = CRITTER
		var m := ShaderMaterial.new()
		m.shader = sh
		m.set_shader_parameter("shoulder", {"bird": 0.04, "fly": 0.005, "dart": 0.004, "fish": 0.0}[k])
		m.set_shader_parameter("sheen", 0.6 if k == "dart" or k == "fish" else 0.0)
		_mats[k] = m
	var site: Node = lv.get("site")
	gulls = vm == null and site != null and site.has_method("gull_flocks")
	if gulls:
		_flocks = site.gull_flocks()
		_c_body = Color("#dfe5ec")
		_c_breast = Color("#fbfbf7")
		_c_beak = Color("#f2c230")
	elif valley:
		_flocks = [{"c": Vector3(-5, 31, -5), "r": 22.0, "w": 0.27, "drift": 14.0, "n": 7},
				{"c": Vector3(32, 27, 22), "r": 15.0, "w": -0.34, "drift": 9.0, "n": 5}]
	else:
		_flocks = [{"c": Vector3(0, 28, 0), "r": 27.0, "w": 0.24, "drift": 11.0, "n": 7},
				{"c": Vector3(-22, 23, 26), "r": 14.0, "w": -0.37, "drift": 7.0, "n": 4}]
	var n := 0
	for fl in _flocks:
		fl.first = n
		n += int(fl.n)
	flock_birds = n
	# (Lighthouse Cove, the review 10 Dec) gulls sit about the harbour too, on the lamps and the chimney pots: site.gull_perches()
	var gull_spots: Array = site.gull_perches() if gulls and site.has_method("gull_perches") else []
	var perch_room := PERCH_MAX if valley else mini(gull_spots.size(), PERCH_MAX)
	_birds = _multi("Birds", _bird_mesh(), n + perch_room, _mats.bird)
	for i in _birds.instance_count:
		_birds.set_instance_color(i, Color(1, 1, 1) if i < n or gulls else Color(0.85, 0.85, 0.9))
		_birds.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * 0.001), Vector3(0, -50, 0)))
	for at in gull_spots.slice(0, perch_room):
		var yaw0 := _rng.randf() * TAU
		crows.append({"i": n + crows.size(), "perch": at, "p": at, "v": Vector3.ZERO, "st": "sit", "t": 0.0,
			"yaw": yaw0, "yaw_to": yaw0, "pitch": 0.0, "hop": 0.0, "act_t": _rng.randf_range(0.5, 3.0),
			"circ": {}, "calm": 0.0, "bank": 0.0, "dly": -1.0, "from": Vector3.ZERO, "ph": _rng.randf() * TAU})
	if valley:
		_make_flies()
		_make_darts()
		for k in 2:
			var mi := MeshInstance3D.new()
			mi.name = "Fish"
			mi.mesh = _fish_mesh()
			mi.material_override = _mats.fish
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			mi.visible = false
			add_child(mi)
			_fish.append({"mi": mi, "on": false, "t": 0.0, "T": 0.8, "p0": Vector3.ZERO, "p1": Vector3.ZERO, "h": 0.6})

func _multi(nm: String, mesh: Mesh, count: int, mat: Material) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = count
	var mmi := MultiMeshInstance3D.new()
	mmi.name = nm
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(mmi)
	return mm

# ---------------------------------------------------------------- every frame

func _process(dt: float) -> void:
	dt = minf(dt, 0.05)
	_t += dt
	_wings_t -= dt
	_tick_flocks()
	if valley or gulls:
		_tick_crows(dt)
	if valley:
		_tick_flies(dt)
		_tick_darts(dt)
		_tick_fish(dt)

func _physics_process(_dt: float) -> void:
	if valley and not _perched:
		_phys_frames += 1
		if _phys_frames > 2:   # (the roofs' colliders are in the physics world by now)
			_find_perches()

## (collection_game.gd, every physics step) who's about: birds on the roofs fly from anyone close or a shot near
func tick(_dt: float, fighters: Array) -> void:
	if gulls and flock_birds > 0:   # now and then one of them calls, from where it is
		_cry_t -= _dt
		if _cry_t <= 0.0:
			_cry_t = _rng.randf_range(3.5, 9.0)
			var tr := _birds.get_instance_transform(_rng.randi() % flock_birds)
			Sfx.play(level, "gull1" if _rng.randf() < 0.6 else "gull2", tr.origin, -4.0, _rng.randf_range(0.9, 1.12), 90.0)
			cries += 1
	_fighters = fighters
	# (19 Dec, the fps review) who's near what, 30 times a second: every physics step (120) was 8 fighters against
	# every bird, butterfly and dragonfly. A shot is still caught: the shot count is compared with the last one seen
	_scare_n += 1
	if crows.is_empty() or _scare_n % 4 != 0:
		return
	for f in fighters:
		var id: int = f.get_instance_id()
		var shots: int = int(f.get("shots"))
		var fired: bool = shots > int(_shots.get(id, shots))
		_shots[id] = shots
		if not f.alive:
			continue
		var fp: Vector3 = f.global_position
		for c in crows:
			var cp: Vector3 = c.p
			var d := fp.distance_to(cp)
			var near: bool = Vector2(fp.x - cp.x, fp.z - cp.z).length() < SCARE_NEAR and cp.y - fp.y < 9.0 and fp.y - cp.y < 3.0
			if (c.st == "sit" or c.st == "home") and (near or (fired and d < SCARE_SHOT)):
				_scare(c, fp)
			var pp: Vector3 = c.perch
			if c.st == "fly" and Vector2(fp.x - pp.x, fp.z - pp.z).length() < SCARE_NEAR + 3.0:
				c.calm = 0.0
	# butterflies and dragonflies keep away from feet
	for b in flies:
		for f in fighters:
			if f.alive and Vector2(f.global_position.x - b.p.x, f.global_position.z - b.p.z).length() < 2.3 and absf(f.global_position.y + 0.9 - b.p.y) < 1.6:
				b.flee = f.global_position
	for d in darts:
		for f in fighters:
			if f.alive and (f.global_position + Vector3.UP * 0.8).distance_to(d.p) < 2.2:
				d.t = 0.0
				d.to = d.p + (d.p - f.global_position).normalized() * Vector3(3.0, 0.0, 3.0) + Vector3.UP * 0.4

# ---------------------------------------------------------------- the flocks

func _tick_flocks() -> void:
	for fi in _flocks.size():
		var fl: Dictionary = _flocks[fi]
		for k in int(fl.n):
			var i: int = int(fl.first) + k
			var p := _flock_at(fl, k, fi, _t)
			var ahead := _flock_at(fl, k, fi, _t + 0.08)
			var c: Vector3 = fl.c
			var b := _facing(ahead - p, Vector3(c.x, p.y, c.z) - p, 0.35)
			_birds.set_instance_transform(i, Transform3D(b.scaled(Vector3.ONE * (2.4 if gulls else 1.5)), p))   # (gulls: big, so they read against the sky)
			var flap := 0.8 * smoothstep(-0.2, 0.35, sin(_t * 0.55 + k * 0.9 + fi * 2.1))
			if gulls:   # (gulls glide: long stretches on still wings held in a shallow bend, a few slow beats now and then)
				flap = 0.55 * smoothstep(0.55, 0.9, sin(_t * 0.35 + k * 1.7 + fi * 2.1))
			_birds.set_instance_custom_data(i, Color(k * 1.3, flap, (7.5 if gulls else 13.0) + k * 0.4, 0.05 if gulls else 0.14))

func _flock_at(fl: Dictionary, k: int, fi: int, t: float) -> Vector3:
	var c: Vector3 = fl.c
	var drift: float = fl.drift
	c += Vector3(sin(t * 0.05 + fi) * drift, 0.0, cos(t * 0.04 + fi * 2.0) * drift * 0.8)
	var r: float = float(fl.r) + float(k % 3 - 1) * 1.7
	var a: float = float(fl.w) * t - k * 0.17 * signf(float(fl.w))
	var h := float((k * 37) % 5 - 2) * 0.6 + sin(t * 0.6 + k) * 0.8
	return c + Vector3(cos(a) * r, h, sin(a) * r)

## a basis looking along `dir`, banked `bank` radians into a turn towards `inward` (horizontal)
func _facing(dir: Vector3, inward: Vector3, bank: float) -> Basis:
	if dir.length() < 0.0001:
		return Basis()
	var b := Basis.looking_at(dir.normalized(), Vector3.UP)
	var side := signf(b.x.dot(Vector3(inward.x, 0.0, inward.z)))
	return b * Basis(Vector3(0, 0, 1), -side * bank)

# ---------------------------------------------------------------- the birds on the roofs

## two spots on each roof's ridge, a bird on each, up to eight. The ridge is the top of the roof that's drawn (the
## highest of the look's pieces over the building: a roof's collider sits lower, and a bird there was inside it);
## failing that, a ray down onto the collider (once the colliders are in)
var perch_from := {"look": 0, "ray": 0}
func _find_perches() -> void:
	if not is_inside_tree():
		return
	var space := get_world_3d().direct_space_state
	if space == null:
		return
	_perched = true
	var roofs: Array = valley.HUTS.duplicate()
	roofs.append(BOATHOUSE)
	var looks: Array = []   # every piece of the look: its box
	var root: Node3D = valley.get("_look_root")
	if root:
		for n in root.find_children("*", "MeshInstance3D", true, false):
			var mi := n as MeshInstance3D
			if mi.mesh and mi.is_visible_in_tree():
				looks.append(mi.global_transform * mi.get_aabb())
	var first := flock_birds
	for rd in roofs:
		var cx: float = float(rd[0]) * valley.S
		var cz: float = float(rd[1]) * valley.S
		var fw: float = float(rd[2]) * valley.S
		var fd: float = float(rd[3]) * valley.S
		var along_x: bool = fw >= fd
		var half: float = maxf(fw, fd) * 0.5
		var ridge := -INF
		for bx in looks:   # the drawn roof: pieces standing on this building, no bigger than it
			var g: AABB = bx
			var c := g.get_center()
			if absf(c.x - cx) < fw * 0.5 + 1.0 and absf(c.z - cz) < fd * 0.5 + 1.0 and g.size.x < fw * 1.6 and g.size.z < fd * 1.6 and g.size.y < 14.0:
				ridge = maxf(ridge, g.end.y)
		var best: Array = []
		for s in [-0.3, 0.32]:
			var x: float = cx + (s * half if along_x else 0.0)
			var z: float = cz + (0.0 if along_x else s * half)
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x, 40, z), Vector3(x, -5, z)))
			var y := -INF
			if hit and (hit.normal as Vector3).y > 0.3:
				y = float(hit.position.y)
			if ridge > y and ridge < y + 4.0 or (y == -INF and ridge > -INF):
				y = ridge
				perch_from.look += 1
			elif y > -INF:
				perch_from.ray += 1
			if y > valley.height(x, z) + 2.0:   # (a roof, not the ground through a gap)
				best.append(Vector3(x, y, z))
		for at in best:
			if crows.size() >= PERCH_MAX:
				break
			var yaw0 := (PI * 0.5 if along_x else 0.0) + (PI if _rng.randf() < 0.5 else 0.0)
			crows.append({"i": first + crows.size(), "perch": at, "p": at, "v": Vector3.ZERO, "st": "sit", "t": 0.0,
				"yaw": yaw0 + _rng.randf_range(-0.6, 0.6), "yaw_to": yaw0, "pitch": 0.0, "hop": 0.0, "act_t": _rng.randf_range(0.5, 3.0),
				"circ": {}, "calm": 0.0, "bank": 0.0, "dly": -1.0, "from": Vector3.ZERO, "ph": _rng.randf() * TAU})

func _scare(c: Dictionary, from: Vector3) -> void:
	if c.st == "fly" or c.dly >= 0.0:
		return
	c.dly = 0.0
	c.from = from
	for o in crows:   # the others on the same roof go a moment later
		if o != c and o.st != "fly" and o.dly < 0.0 and (o.p as Vector3).distance_to(c.p) < 8.0:
			o.dly = _rng.randf_range(0.08, 0.35)
			o.from = from

func _take_off(c: Dictionary) -> void:
	c.dly = -1.0
	c.st = "fly"
	c.t = 0.0
	c.calm = 0.0
	scares += 1
	var away: Vector3 = (c.p as Vector3) - (c.from as Vector3)
	away.y = 0.0
	away = away.normalized() if away.length() > 0.01 else Vector3(_rng.randf() - 0.5, 0, _rng.randf() - 0.5).normalized()
	c.v = away * 3.5 + Vector3.UP * 4.5
	var pp: Vector3 = c.perch
	var inward := Vector3(-pp.x, 0.0, -pp.z).normalized() * 9.0   # (their circle leans out over the valley, off the cliffs)
	c.circ = {"c": pp + inward + Vector3(_rng.randf_range(-3, 3), _rng.randf_range(12.0, 18.0), _rng.randf_range(-3, 3)),
		"r": _rng.randf_range(7.0, 12.0), "w": 0.55 if _rng.randf() < 0.5 else -0.55, "T": _rng.randf_range(9.0, 16.0)}
	if _wings_t <= 0.0:
		_wings_t = 0.35
		Sfx.play(self, "wings", c.p, -4.0, _rng.randf_range(0.92, 1.1), 34.0, 0.05)

func _tick_crows(dt: float) -> void:
	for c in crows:
		var i: int = c.i
		if c.dly >= 0.0:
			c.dly = float(c.dly) - dt
			if c.dly < 0.0:
				c.dly = 0.0
				_take_off(c)
		c.t = float(c.t) + dt
		var p: Vector3 = c.p
		match String(c.st):
			"sit":
				c.act_t = float(c.act_t) - dt
				if float(c.act_t) <= 0.0:   # a turn, a hop or a peck
					var r := _rng.randf()
					if r < 0.45:
						c.yaw_to = float(c.yaw_to) + _rng.randf_range(-1.2, 1.2)
					elif r < 0.7:
						c.hop = 1.0
						c.yaw_to = float(c.yaw_to) + _rng.randf_range(-0.5, 0.5)
					else:
						c.pitch = 1.0
					c.act_t = _rng.randf_range(0.8, 3.2)
				c.yaw = lerp_angle(float(c.yaw), float(c.yaw_to), minf(1.0, dt * 9.0))
				c.hop = maxf(0.0, float(c.hop) - dt * 3.5)
				c.pitch = maxf(0.0, float(c.pitch) - dt * 2.2)
				c.p = c.perch
				# (19 Dec, the fps review) a bird sitting still is drawn where it was: sent again only while it turns,
				# hops or pecks (each send is an order to the drawing thread)
				var still: bool = float(c.hop) <= 0.0 and float(c.pitch) <= 0.0 and absf(angle_difference(float(c.yaw), float(c.yaw_to))) < 0.0005
				if not (still and bool(c.get("posed", false))):
					c.posed = still
					var hop: float = sin(float(c.hop) * PI) * 0.09
					var peck: float = absf(sin(float(c.pitch) * TAU)) * 0.55 if float(c.pitch) > 0.0 else 0.0
					var b := Basis(Vector3.UP, float(c.yaw)) * Basis(Vector3.RIGHT, 0.32 - peck)   # (sitting up, tail down; pecking tips it over)
					_birds.set_instance_transform(i, Transform3D(b.scaled(Vector3.ONE * ROOF_BIRD), (c.perch as Vector3) + Vector3(0, 0.12 + hop, 0)))
					_birds.set_instance_custom_data(i, Color(c.ph, 0.06 if c.hop > 0.0 else 0.0, 10.0, -1.8))
			"fly", "home":
				c.posed = false
				var want: Vector3
				var speed := 7.0
				var circ: Dictionary = c.circ
				if c.st == "fly":
					var cc: Vector3 = circ.c
					var rel := Vector3(p.x - cc.x, 0, p.z - cc.z)
					var ang := atan2(rel.z, rel.x) + float(circ.w) * 0.9
					var tgt := cc + Vector3(cos(ang), 0, sin(ang)) * float(circ.r)
					want = (tgt - p).normalized() * speed
					if float(c.t) < 1.0:
						want = (c.v as Vector3).normalized() * speed + Vector3.UP * 3.0
					c.calm = float(c.calm) + dt
					if float(c.t) > float(circ.T) and float(c.calm) > CALM:
						c.st = "home"
				else:
					var perch: Vector3 = c.perch
					var to := perch - p
					var flat := Vector2(to.x, to.z).length()
					var aim := perch + Vector3(0, minf(6.0, flat * 0.45), 0)   # come in from above, glide down the last bit
					speed = clampf(to.length() * 1.3, 1.2, 7.0)
					want = (aim - p).normalized() * speed
					if to.length() < 0.25:   # down: settles on its perch next frame
						c.st = "sit"
						c.yaw = atan2(-(c.v as Vector3).x, -(c.v as Vector3).z)
						c.yaw_to = c.yaw
						c.act_t = _rng.randf_range(0.6, 2.0)
						c.v = Vector3.ZERO
						want = Vector3.ZERO
				var v0: Vector3 = c.v
				c.v = v0.lerp(want, minf(1.0, dt * (2.2 if c.st == "fly" else 3.5)))
				p += (c.v as Vector3) * dt
				c.p = p
				var turn := Vector2(v0.x, v0.z).angle_to(Vector2((c.v as Vector3).x, (c.v as Vector3).z)) / maxf(dt, 0.001)
				c.bank = lerpf(float(c.bank), clampf(turn * 0.35, -0.7, 0.7), minf(1.0, dt * 4.0))
				var b := Basis.looking_at((c.v as Vector3).normalized(), Vector3.UP) if (c.v as Vector3).length() > 0.05 else Basis(Vector3.UP, float(c.yaw))
				b = b * Basis(Vector3(0, 0, 1), float(c.bank))
				_birds.set_instance_transform(i, Transform3D(b.scaled(Vector3.ONE * ROOF_BIRD), p))
				var near_home: bool = c.st == "home" and ((c.perch as Vector3) - p).length() < 2.5
				var flapping: bool = float(c.t) < 2.0 or near_home or sin(float(c.t) * 0.9 + float(c.ph)) > -0.2 or (c.v as Vector3).y > 0.5
				_birds.set_instance_custom_data(i, Color(c.ph, 0.95 if flapping else 0.0, 21.0 if float(c.t) < 1.5 or near_home else 15.0, 0.25 if near_home else 0.1))

# ---------------------------------------------------------------- butterflies

func _make_flies() -> void:
	var fm := valley.features.get_node_or_null("Flowers") as MultiMeshInstance3D
	var spots: Array = []
	if fm and fm.multimesh:
		for k in fm.multimesh.instance_count:
			spots.append(fm.multimesh.get_instance_transform(k).origin)
	var homes: Array = []
	var tries := 0
	while homes.size() < 9 and tries < 400 and not spots.is_empty():   # nine clumps, spread out over the valley
		tries += 1
		var s: Vector3 = spots[_rng.randi() % spots.size()]
		var ok := _open(s)
		for h in homes:
			if Vector2(s.x - h.x, s.z - h.z).length() < 18.0:
				ok = false
				break
		if ok:
			homes.append(s)
	var n := homes.size() * 3
	_flies = _multi("Butterflies", _butterfly_mesh(), maxi(n, 1), _mats.fly)
	for k in n:
		var h: Vector3 = homes[k / 3]
		var p := h + Vector3(_rng.randf_range(-1.5, 1.5), 0.6 + _rng.randf() * 0.8, _rng.randf_range(-1.5, 1.5))
		flies.append({"home": h, "p": p, "v": Vector3.ZERO, "to": p, "t": 0.0, "flee": null})
		_flies.set_instance_color(k, FLY_COLS[(k + k / 3) % FLY_COLS.size()])
		_flies.set_instance_custom_data(k, Color(_rng.randf() * TAU, 1.05, _rng.randf_range(15.0, 19.0), 0.45))
	if n == 0:
		_flies.set_instance_transform(0, Transform3D(Basis().scaled(Vector3.ONE * 0.001), Vector3(0, -50, 0)))

func _tick_flies(dt: float) -> void:
	for k in flies.size():
		var b: Dictionary = flies[k]
		var p: Vector3 = b.p
		b.t = float(b.t) - dt
		var speed := 1.3
		if b.flee != null:   # up and away from whoever came close
			var away: Vector3 = p - (b.flee as Vector3)
			away.y = 0.0
			b.to = p + away.normalized() * 3.0 + Vector3.UP * 1.4
			if _solid(b.to, 0.3):
				b.to = p + Vector3.UP * 2.0
			b.t = 1.2
			b.flee = null
			speed = 3.2
		elif float(b.t) <= 0.0:
			var h: Vector3 = b.home
			var x := h.x + _rng.randf_range(-2.4, 2.4)
			var z := h.z + _rng.randf_range(-2.4, 2.4)
			b.to = Vector3(x, valley.height(x, z) + _rng.randf_range(0.35, 1.5), z)
			if _solid(b.to, 0.3) or absf(valley.height(x, z) - h.y) > 0.8:   # (not into a rock, a wall or a bank: back over the flowers instead)
				b.to = h + Vector3(0, 0.8, 0)
			b.t = _rng.randf_range(0.5, 1.4)
		var to: Vector3 = b.to
		var want := (to - p).normalized() * (speed if (to - p).length() > 0.2 else 0.3)
		b.v = (b.v as Vector3).lerp(want, minf(1.0, dt * 3.0))
		p += (b.v as Vector3) * dt + Vector3(0, sin(_t * 9.0 + k * 1.7) * 0.25, 0) * dt
		b.p = p
		var v: Vector3 = b.v
		var bs := Basis.looking_at(Vector3(v.x, v.y * 0.3, v.z).normalized(), Vector3.UP) if Vector2(v.x, v.z).length() > 0.05 else Basis(Vector3.UP, k)
		_flies.set_instance_transform(k, Transform3D(bs.scaled(Vector3.ONE * FLY_SIZE), p))

# ---------------------------------------------------------------- dragonflies

func _make_darts() -> void:
	var water: Node3D = valley.features.water
	var homes: Array = []
	if water:
		var tries := 0
		while homes.size() < 8 and tries < 3000:
			tries += 1
			var x := _rng.randf_range(-valley.HX, valley.HX)
			var z := _rng.randf_range(-valley.HZ, valley.HZ)
			if not _wet(x, z, 0.15) or _solid(Vector3(x, float(water.level_y) + 0.7, z), 2.0):
				continue
			var ok := true
			for h in homes:
				if Vector2(x - h.x, z - h.z).length() < 14.0:
					ok = false
					break
			if ok:
				homes.append(Vector3(x, float(water.level_y) + 0.7, z))
	_darts = _multi("Dragonflies", _dragonfly_mesh(), maxi(homes.size(), 1), _mats.dart)
	for k in homes.size():
		darts.append({"home": homes[k], "p": homes[k], "v": Vector3.ZERO, "to": homes[k], "t": _rng.randf_range(0.2, 1.5), "yaw": _rng.randf() * TAU})
		_darts.set_instance_color(k, Color(1, 1, 1))
		_darts.set_instance_custom_data(k, Color(_rng.randf() * TAU, 0.32, 52.0, 0.06))
	if homes.is_empty():
		_darts.set_instance_transform(0, Transform3D(Basis().scaled(Vector3.ONE * 0.001), Vector3(0, -50, 0)))

func _tick_darts(dt: float) -> void:
	var wy: float = float(valley.features.water.level_y) if valley.features.water else 0.0
	for k in darts.size():
		var d: Dictionary = darts[k]
		d.t = float(d.t) - dt
		if float(d.t) <= 0.0:   # hold a moment, then dart somewhere else near home
			var h: Vector3 = d.home
			d.to = h + Vector3(_rng.randf_range(-3.5, 3.5), 0.0, _rng.randf_range(-3.5, 3.5))
			d.to = Vector3(d.to.x, wy + _rng.randf_range(0.35, 1.1), d.to.z)
			if _solid(d.to, 0.4):
				d.to = d.p
			d.t = _rng.randf_range(0.6, 2.2)
		var p: Vector3 = d.p
		var to: Vector3 = d.to
		var gap := to - p
		var want := gap.normalized() * minf(7.0, gap.length() * 9.0)
		d.v = (d.v as Vector3).lerp(want, minf(1.0, dt * 10.0))
		p += (d.v as Vector3) * dt
		d.p = p
		if Vector2(gap.x, gap.z).length() > 0.3:
			d.yaw = lerp_angle(float(d.yaw), atan2(-gap.x, -gap.z), minf(1.0, dt * 14.0))
		var wob := Vector3(sin(_t * 3.1 + k) * 0.03, sin(_t * 4.3 + k * 2.0) * 0.04, 0.0)
		_darts.set_instance_transform(k, Transform3D(Basis(Vector3.UP, float(d.yaw)).scaled(Vector3.ONE * DART_SIZE), p + wob))

# ---------------------------------------------------------------- fish

## every few seconds a fish jumps somewhere in the water within 35 m of the camera (never right by anyone)
func _tick_fish(dt: float) -> void:
	var water: Node3D = valley.features.water
	var spray: Node3D = valley.features.spray
	if water == null:
		return
	for f in _fish:
		if not f.on:
			continue
		f.t = float(f.t) + dt
		var u: float = float(f.t) / float(f.T)
		var mi: MeshInstance3D = f.mi
		if u >= 1.0:
			f.on = false
			mi.visible = false
			if spray:
				spray.splash(f.p1, 0.3)
			Sfx.play(self, "splash", f.p1, -16.0, 1.7, 16.0, 0.1)
			continue
		var p0: Vector3 = f.p0
		var p1: Vector3 = f.p1
		var h: float = f.h
		var p := p0.lerp(p1, u) + Vector3.UP * (4.0 * h * u * (1.0 - u))
		var vel := (p1 - p0) / float(f.T) + Vector3.UP * (4.0 * h * (1.0 - 2.0 * u) / float(f.T))
		var b := Basis.looking_at(vel.normalized(), Vector3.UP) * Basis(Vector3.UP, sin(float(f.t) * 26.0) * 0.25)
		mi.global_transform = Transform3D(b.scaled(Vector3.ONE * 1.4), p)
	_fish_t -= dt
	if _fish_t > 0.0:
		return
	_fish_t = _rng.randf_range(2.5, 7.0)
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var free: Dictionary = {}
	for f in _fish:
		if not f.on:
			free = f
			break
	if free.is_empty():
		return
	var c := cam.global_position
	for tries in 14:
		var a := _rng.randf() * TAU
		var r := _rng.randf_range(6.0, 35.0)
		var x := c.x + cos(a) * r
		var z := c.z + sin(a) * r
		var dir := Vector3(cos(a + _rng.randf_range(-1.2, 1.2)), 0, sin(a + _rng.randf_range(-1.2, 1.2)))
		var len := _rng.randf_range(1.1, 1.9)
		if not _wet(x, z, 0.3) or not _wet(x + dir.x * len, z + dir.z * len, 0.3):
			continue
		if _solid(Vector3(x, float(water.level_y) + 0.3, z), 0.6) or _solid(Vector3(x + dir.x * len, float(water.level_y) + 0.3, z + dir.z * len), 0.6):
			continue
		var p0 := Vector3(x, float(water.level_y) - 0.05, z)
		var near := false
		for fg in _fighters:
			if is_instance_valid(fg) and (fg.global_position as Vector3).distance_to(p0) < 4.0:
				near = true
		if near:
			continue
		free.on = true
		free.t = 0.0
		free.T = _rng.randf_range(0.65, 0.9)
		free.h = _rng.randf_range(0.45, 0.85)
		free.p0 = p0
		free.p1 = p0 + dir * len
		(free.mi as MeshInstance3D).visible = true
		if spray:
			spray.splash(p0, 0.22)
		Sfx.play(self, "splash", p0, -18.0, 1.9, 16.0, 0.1)
		fish_jumps += 1
		return

## whether a spot is within `margin` of something solid on the Valley (the Fort in the pond, the bridges' posts, rocks)
## (19 Dec, the fps review) it tests only the boxes in the spot's 8 m square, not all ~1,500 of the map's: that was
## 0.2-0.4 ms a call, made every frame for a butterfly while anyone stood by it, and in bursts by the fish. Each box is
## filed in every square it reaches grown by the widest margin asked (2.5 m), so the answer is exactly as before; filed
## again whenever the map has more boxes than when it was filed (they're added as the map is built)
const SOLID_CELL := 8.0
const SOLID_GROW := 2.5
var _solid_grid := {}   # Vector2i square -> Array of indexes into valley.boxes
var _solid_n := -1      # how many boxes there were when they were filed
func _solid(p: Vector3, margin: float) -> bool:
	var boxes: Array[AABB] = valley.boxes
	if margin > SOLID_GROW:   # (wider than they're filed for: every box, as before)
		for b in boxes:
			if b.grow(margin).has_point(p):
				return true
		return false
	if _solid_n != boxes.size():
		_file_solids(boxes)
	var near: Variant = _solid_grid.get(Vector2i(floori(p.x / SOLID_CELL), floori(p.z / SOLID_CELL)))
	if near == null:
		return false
	for i in near:
		if boxes[i].grow(margin).has_point(p):
			return true
	return false

func _file_solids(boxes: Array[AABB]) -> void:
	_solid_n = boxes.size()
	_solid_grid.clear()
	for i in boxes.size():
		var b := boxes[i].grow(SOLID_GROW)
		for cx in range(floori(b.position.x / SOLID_CELL), floori(b.end.x / SOLID_CELL) + 1):
			for cz in range(floori(b.position.z / SOLID_CELL), floori(b.end.z / SOLID_CELL) + 1):
				var key := Vector2i(cx, cz)
				if not _solid_grid.has(key):
					_solid_grid[key] = []
				(_solid_grid[key] as Array).append(i)

## whether the ground 2.5 m round a spot is open and flat (a butterflies' clump: not at a cliff's foot, where they'd
## flit through the rock; cliffs are the ground's height, not boxes)
func _open(s: Vector3) -> bool:
	if _solid(s + Vector3.UP * 0.8, 2.5):
		return false
	for k in 8:
		var a := k * TAU / 8.0
		var x := s.x + cos(a) * 2.5
		var z := s.z + sin(a) * 2.5
		if absf(valley.height(x, z) - s.y) > 0.6:
			return false
	return true

## whether open water at least `deep` m deep lies at x/z: the flow map says so and the ground there is under the water
## (the flow map's cells are a metre or more, so at the shore it can say water over sand)
func _wet(x: float, z: float, deep: float) -> bool:
	var water: Node3D = valley.features.water
	return water.at(x, z).z >= deep and valley.height(x, z) < float(water.level_y) - deep

# ---------------------------------------------------------------- the meshes (flat shaded, coloured per corner; a
# corner's alpha is how far out along a wing it is)

## one face; `inside` (a point within the shape) turns it to face out, else it faces up
func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, ca: Color, cb: Color, cc: Color, inside: Variant = null) -> void:
	var n := (b - a).cross(c - a).normalized()
	var mid := (a + b + c) / 3.0
	if (inside != null and n.dot(mid - (inside as Vector3)) < 0.0) or (inside == null and n.y < 0.0):
		var t := b
		b = c
		c = t
		var tc := cb
		cb = cc
		cc = tc
		n = -n
	for q in [[a, ca], [b, cb], [c, cc]]:
		st.set_normal(n)
		st.set_color(q[1])
		st.add_vertex(q[0])

func _a(c: Color, w: float) -> Color:
	return Color(c.r, c.g, c.b, w)

## a round body along z: `rings` [z, half width, half height] about `at`, `sides` corners a ring; the first and last
## rings may be points. Corners below the middle get `under`'s colour
func _lathe(st: SurfaceTool, rings: Array, at: Vector3, over: Color, under: Color, sides: int) -> void:
	var pts: Array = []
	for rg in rings:
		var ring: Array = []
		for k in sides:
			var a := (k + 0.5) / float(sides) * TAU
			ring.append(at + Vector3(sin(a) * float(rg[1]), cos(a) * float(rg[2]), float(rg[0])))
		pts.append(ring)
	var mid := at + Vector3(0, 0, (float(rings[0][0]) + float(rings[-1][0])) * 0.5)
	var col := func(p: Vector3) -> Color: return under if p.y < at.y - 0.02 else over
	for j in rings.size() - 1:
		for k in sides:
			var a: Vector3 = pts[j][k]
			var b: Vector3 = pts[j][(k + 1) % sides]
			var c: Vector3 = pts[j + 1][k]
			var d: Vector3 = pts[j + 1][(k + 1) % sides]
			if (a - b).length() > 0.0001:
				_tri(st, a, b, c, col.call(a), col.call(b), col.call(c), mid)
			if (c - d).length() > 0.0001:
				_tri(st, b, d, c, col.call(b), col.call(d), col.call(c), mid)
	# close the ends that are rings, not points
	for j in [0, rings.size() - 1]:
		if float(rings[j][1]) > 0.0001:
			var cen := at + Vector3(0, 0, float(rings[j][0]))
			for k in sides:
				_tri(st, cen, pts[j][k], pts[j][(k + 1) % sides], over, col.call(pts[j][k]), col.call(pts[j][(k + 1) % sides]), mid)

## a little cartoon bird, beak along -z, wings out to ±0.46 m: a plump body (a lighter breast), a round head, an
## orange beak, a fanned tail
func _bird_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var body := _a(_c_body, 0)
	var breast := _a(_c_breast, 0)
	# the body: rings round the z axis, from the neck back to the rump; the lower corners are breast
	var rings := [[-0.14, 0.055, 0.06], [-0.05, 0.095, 0.1], [0.06, 0.085, 0.085], [0.15, 0.04, 0.04]]   # z, half width, half height
	_lathe(st, rings, Vector3(0, 0.0, 0.0), body, breast, 8)
	# the head: a ball up front, a little above the body
	var hc := Vector3(0, 0.07, -0.17)
	var head := [[-0.08, 0.0, 0.0], [-0.05, 0.06, 0.06], [0.0, 0.075, 0.075], [0.05, 0.055, 0.055], [0.07, 0.0, 0.0]]
	_lathe(st, head, hc, body, body, 8)
	var B := hc + Vector3(0, -0.012, -0.16)
	var bo := hc + Vector3(0, -0.01, -0.07)
	var beak := _a(_c_beak, 0)
	var b1 := hc + Vector3(-0.026, -0.006, -0.065)
	var b2 := hc + Vector3(0.026, -0.006, -0.065)
	var b3 := hc + Vector3(0, -0.035, -0.065)
	var b4 := hc + Vector3(0, 0.02, -0.065)
	for f in [[B, b1, b4], [B, b4, b2], [B, b2, b3], [B, b3, b1]]:
		_tri(st, f[0], f[1], f[2], beak, beak, beak, bo)
	for s in [1.0, -1.0]:   # white eyes with a dark dot, either side of the head
		var e := hc + Vector3(0.062 * s, 0.022, -0.035)
		var eye := _a(Color("#f4f4f0"), 0)
		var n := Vector3(s, 0.2, -0.5).normalized()
		var u := n.cross(Vector3.UP).normalized() * 0.022
		var v := Vector3.UP * 0.022
		_tri(st, e + u, e + v, e - u, eye, eye, eye, e - n)
		_tri(st, e - u, e - v, e + u, eye, eye, eye, e - n)
		var pd := _a(Color("#111216"), 0)
		var e2 := e + n * 0.003 - u * 0.25
		_tri(st, e2 + u * 0.45, e2 + v * 0.45, e2 - u * 0.45, pd, pd, pd, e2 - n)
		_tri(st, e2 - u * 0.45, e2 - v * 0.45, e2 + u * 0.45, pd, pd, pd, e2 - n)
	var tk := Vector3(0, 0.02, 0.12)
	for f in [[tk, Vector3(-0.085, 0.03, 0.32), Vector3(0, 0.035, 0.29)], [tk, Vector3(0, 0.035, 0.29), Vector3(0.085, 0.03, 0.32)]]:
		_tri(st, f[0], f[1], f[2], body, body, body)
	for s in [1.0, -1.0]:
		var s1 := Vector3(0.045 * s, 0.05, -0.085)
		var s2 := Vector3(0.045 * s, 0.05, 0.06)
		var m1 := Vector3(0.24 * s, 0.06, -0.065)
		var m2 := Vector3(0.24 * s, 0.06, 0.09)
		var t1 := Vector3(0.46 * s, 0.05, 0.04)
		var t2 := Vector3(0.41 * s, 0.05, 0.125)
		var c0 := _a(_c_body, 0.0)
		var c1 := _a(_c_body.lightened(0.06), 0.5)
		var c2 := _a(_c_body.darkened(0.2), 1.0)
		_tri(st, s1, m1, s2, c0, c1, c0)
		_tri(st, s2, m1, m2, c0, c1, c1)
		_tri(st, m1, t1, m2, c1, c2, c1)
		_tri(st, m2, t1, t2, c1, c2, c2)
	return st.commit()

## a butterfly, 13 cm across: a dark body and two wings a side, white (each one's colour tints them), darker at the
## edges
func _butterfly_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var dark := _a(Color("#2a2622"), 0)
	var o := Vector3.ZERO
	var F := Vector3(0, 0, -0.032)
	var K := Vector3(0, 0, 0.036)
	var T := Vector3(0, 0.008, -0.004)
	var D := Vector3(0, -0.008, -0.004)
	var L := Vector3(-0.007, 0, -0.004)
	var R := Vector3(0.007, 0, -0.004)
	for f in [[F, T, R], [F, R, D], [F, D, L], [F, L, T], [K, R, T], [K, D, R], [K, L, D], [K, T, L]]:
		_tri(st, f[0], f[1], f[2], dark, dark, dark, o)
	for s in [1.0, -1.0]:
		var root := _a(Color(1, 1, 1), 0.12)
		var mid := _a(Color(1, 1, 1), 0.6)
		var edge := _a(Color(0.62, 0.6, 0.58), 1.0)
		var s1 := Vector3(0.006 * s, 0, -0.02)
		var s2 := Vector3(0.006 * s, 0, 0.002)
		var a1 := Vector3(0.064 * s, 0, -0.04)
		var a2 := Vector3(0.07 * s, 0, -0.004)
		var am := Vector3(0.04 * s, 0, -0.016)
		_tri(st, s1, am, s2, root, mid, root)
		_tri(st, s1, a1, am, root, edge, mid)
		_tri(st, am, a1, a2, mid, edge, edge)
		_tri(st, s2, am, a2, root, mid, edge)
		var h1 := Vector3(0.006 * s, 0, 0.0)
		var h2 := Vector3(0.006 * s, 0, 0.024)
		var hA := Vector3(0.05 * s, 0, 0.012)
		var hB := Vector3(0.036 * s, 0, 0.044)
		_tri(st, h1, hA, hB, root, edge, edge)
		_tri(st, h1, hB, h2, root, edge, root)
	return st.commit()

## a dragonfly, 13 cm long before DART_SIZE: a red darter (blue went missing against the water), big dark eyes, four
## long pale wings with amber roots
func _dragonfly_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var head := _a(Color("#f06a32"), 0)
	var tail := _a(Color("#d8322a"), 0)
	var eye := _a(Color("#2a1e1c"), 0)
	for s in [1.0, -1.0]:   # the eyes: a little dark pyramid each side of the nose
		var e := Vector3(0.008 * s, 0.004, -0.05)
		var eo := e + Vector3(0.004 * s, 0, 0)
		_tri(st, e + Vector3(0, 0.007, 0), eo, e + Vector3(0, 0, -0.008), eye, eye, eye, e - Vector3(0.004 * s, 0, 0))
		_tri(st, e + Vector3(0, 0.007, 0), e + Vector3(0, 0, 0.008), eo, eye, eye, eye, e - Vector3(0.004 * s, 0, 0))
		_tri(st, e + Vector3(0, -0.006, 0), e + Vector3(0, 0, -0.008), eo, eye, eye, eye, e - Vector3(0.004 * s, 0, 0))
		_tri(st, e + Vector3(0, -0.006, 0), eo, e + Vector3(0, 0, 0.008), eye, eye, eye, e - Vector3(0.004 * s, 0, 0))
	var o := Vector3(0, 0, -0.02)
	var F := Vector3(0, 0, -0.052)
	var K := Vector3(0, 0.002, 0.08)
	var T := Vector3(0, 0.011, -0.024)
	var D := Vector3(0, -0.009, -0.024)
	var L := Vector3(-0.012, 0, -0.026)
	var R := Vector3(0.012, 0, -0.026)
	for f in [[F, T, R], [F, R, D], [F, D, L], [F, L, T]]:
		_tri(st, f[0], f[1], f[2], head, head, head, o)
	for f in [[K, R, T], [K, D, R], [K, L, D], [K, T, L]]:
		_tri(st, f[0], f[1], f[2], tail, head, head, o)
	var wing := Color("#eef6fa")
	var root := Color("#f2c27a")
	for s in [1.0, -1.0]:
		for zz in [-0.03, -0.01]:
			var r1 := Vector3(0.004 * s, 0.008, zz - 0.006)
			var r2 := Vector3(0.004 * s, 0.008, zz + 0.006)
			var t1 := Vector3(0.072 * s, 0.008, zz - 0.005)
			var t2 := Vector3(0.068 * s, 0.008, zz + 0.009)
			_tri(st, r1, t1, t2, _a(root, 0.1), _a(wing, 1.0), _a(wing, 1.0))
			_tri(st, r1, t2, r2, _a(root, 0.1), _a(wing, 1.0), _a(root, 0.1))
	return st.commit()

## a small fish, 32 cm: blue-grey back, white belly, a forked tail (nose along -z)
func _fish_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var top := _a(FISH_TOP, 0)
	var belly := _a(FISH_BELLY, 0)
	var fin := _a(FISH_FIN, 0)
	var rings := [[-0.16, 0.0, 0.0], [-0.06, 0.035, 0.05], [0.05, 0.025, 0.035], [0.11, 0.006, 0.01]]   # z, half width, half height
	var pts: Array = []
	for rg in rings:
		var ring: Array = []
		for k in 6:
			var a := k / 6.0 * TAU
			ring.append(Vector3(sin(a) * float(rg[1]), cos(a) * float(rg[2]), float(rg[0])))
		pts.append(ring)
	var col := func(p: Vector3) -> Color: return top if p.y > 0.005 else belly
	for j in rings.size() - 1:
		for k in 6:
			var a: Vector3 = pts[j][k]
			var b: Vector3 = pts[j][(k + 1) % 6]
			var c: Vector3 = pts[j + 1][k]
			var d: Vector3 = pts[j + 1][(k + 1) % 6]
			var mid := Vector3(0, 0, (a.z + c.z) * 0.5)
			if (a - b).length() > 0.0001:   # (the nose ring is one point)
				_tri(st, a, b, c, col.call(a), col.call(b), col.call(c), mid)
			_tri(st, b, d, c, col.call(b), col.call(d), col.call(c), mid)
	var tj := Vector3(0, 0, 0.1)
	_tri(st, tj, Vector3(0, 0.07, 0.2), Vector3(0, 0.0, 0.16), fin, fin, fin)
	_tri(st, tj, Vector3(0, 0.0, 0.16), Vector3(0, -0.07, 0.2), fin, fin, fin)
	_tri(st, Vector3(0, 0.035, -0.06), Vector3(0, 0.075, 0.0), Vector3(0, 0.03, 0.04), fin, fin, fin)
	return st.commit()
