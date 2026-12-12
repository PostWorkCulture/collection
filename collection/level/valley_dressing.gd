extends Node3D
## The Valley's ways around and set dressing (Pete, 4 Dec: "textures, finishing trim and visual/graphics improvements
## around Valley ... navigation around the map ... inspired by the original Fortnite map"). In the Valley's own cartoon
## style (§9b), built in code (no imported models, 1 Dec), every texture drawn here:
## - Launch pads: three round pads on open ground (the mill rocks by the mill path, the meadow rocks and the south
##   rocks). Each throws you the way you were going when you hit it (Pete, 4 Dec: "whichever direction you hit them
##   from"): run onto it from the far side, heading for its rock, and the high arc sets you down on the rock top that
##   had no other way up; from any other side it throws you 16 m on the way you ran (standing on it: the way you face).
##   Soft rainbow rings on the top drift outwards (Pete, 4 Dec: "subtle coloured rainbow circles", in place of arrows).
##   Bots take them too (layout warps, as the Mansion's launch trampoline), and drop back off the side.
## - Bouncy tyres: stacks of three tyres that bounce you about 6 m up, enough with a double jump to get onto the village
##   huts' and the mill's roofs.
## - A wooden ramp (planks on two stringers and posts) up the rocks south of the lake to a lookout over the meadow.
## - Signposts at the trail junctions naming the places round the valley, pointing the way.
## - Cover in the open: crate stacks in the village square and hay bales by the barn (solid, so bots path round them).
## valley.gd builds this before it picks star spots (so no star lands inside a crate); the match ticks it
## (collection_game._tick_props) for the pads and tyres.

const Sfx := preload("res://audio/sfx.gd")

const GRAV := 36.0           # fighter.gd GRAV going up; 1.2 x coming down
const PAD_HALF := 1.3        # the pad's radius
const PAD_LIFT := 4.5        # the arc's top above the higher end (and 1.5 m over anything on the way)
const PAD_AIM := 0.77        # within about 40° of the pad's rock: you land on the rock
const PAD_FREE := 16.0       # any other way: thrown this far along the way you ran
const PAD_FREE_LIFT := 5.0
## the pad's top: soft rainbow rings drifting out from the middle, a cream rim, brighter for a moment after a throw
const RINGS_SHADER := "shader_type spatial;
uniform float kick = 0.0;
vec3 hsv(float h, float s, float v) { vec3 k = clamp(abs(mod(h * 6.0 + vec3(0.0, 4.0, 2.0), 6.0) - 3.0) - 1.0, 0.0, 1.0); return v * mix(vec3(1.0), k, s); }
void fragment() {
	float r = length(UV - vec2(0.5)) * 2.0;
	if (r > 1.0) { discard; }
	float t = TIME * 0.25 + kick * 0.6;
	float band = fract(r * 3.0 - t);
	vec3 c = hsv(fract(floor(r * 3.0 - t) / 6.0 + 0.95), 0.72, 0.8);
	float line = smoothstep(0.0, 0.05, band) * smoothstep(1.0, 0.9, band);
	vec3 col = mix(vec3(0.93, 0.91, 0.86), c, line);
	col = mix(col, vec3(0.93, 0.91, 0.86), smoothstep(0.86, 0.9, r));
	ALBEDO = col;
	ROUGHNESS = 0.55;
	EMISSION = col * (0.04 + kick * 0.5);
}"
## [pad x, z, landing x, z] (the landing's height is the rock top's, found when the match starts)
## (Pete, 10 Dec: "nothing (such as rocks in valley) should appear on top of jump pads") the mill one was at -52, -41,
## where a rock's foot came up through it: moved 4 m towards its landing, clear of every rock (the "pads clear" check)
const PADS := [[-50.5, -37.3, -44.5, -24.0], [-22.5, 46.0, -31.0, 39.0], [9.0, 46.5, -8.5, 49.5],
	# (Pete, 4 Dec: "you can land on the roof") three onto the Fort's roof in the pond, from the west, north-east and
	# south banks (valley_fort.gd landings; the north-east one clear of the rope bridge's arc)
	[-12.0, 9.5, 5.2, 9.6], [16.0, -2.5, 8.2, 6.6], [7.0, 30.0, 8.8, 10.8]]
const TYRE_R := 0.62
const TYRE_V := 20.8         # about 6 m up (sqrt(2 x 36 x 6))
## [x, z]: beside the first and second village huts and the mill
const TYRES := [[31.6, -47.0], [46.4, -45.0], [-44.0, -50.0]]
## the ramp: foot and top (x, z), its width and the top's height (the rock's own surface, measured from its mesh: it
## bulges out past 1v1's collider box and rises almost sheer to 4.6 m, so the ramp ends just above its edge)
## (Pete, 4 Dec: "Add more walkways up to rocks so you don't have to jump to climb too much") the rest go onto the rock
## tops you could only jump, zip or launch onto: each found from the walkable mesh's islands, straight out from the
## top's edge at about 32° to open ground, nothing over the deck. The rocks bulge, so each top is raised the little it
## takes (0.1-0.45 m over the rock's surface at the edge) for the deck to clear their shoulders: a small step off the top
const RAMPS := [[Vector2(1.6, 34.0), Vector2(11.9, 34.0), 2.4, 4.75],
	[Vector2(-20.2, 4.9), Vector2(-15.0, -3.0), 2.4, 6.30],       # the slab at the west end of the rope bridge
	[Vector2(-1.9, -53.5), Vector2(-1.2, -39.1), 2.4, 9.70],      # the Crown's rock, from the north
	[Vector2(19.1, -32.6), Vector2(13.5, -27.0), 2.4, 7.46],      # the rock beside it
	[Vector2(-52.7, -19.3), Vector2(-50.0, -22.0), 2.4, 6.99],    # the first launch pad's rock, from the hillside
	[Vector2(-44.5, 38.7), Vector2(-38.4, 38.0), 2.4, 6.90],      # the second launch pad's rock
	[Vector2(-5.0, 62.0), Vector2(-6.7, 52.0), 2.4, 7.73],        # the third launch pad's rock
	[Vector2(-15.1, 57.0), Vector2(-15.1, 50.8), 2.4, 4.45],      # the low rock in the south meadow, from the south
	[Vector2(-56.0, 20.5), Vector2(-56.5, 30.5), 2.4, 11.10],     # the west rock, from the hillside
	[Vector2(42.3, -1.5), Vector2(52.9, -2.7), 2.4, 7.15],        # the east rock
	[Vector2(46.2, 51.4), Vector2(55.0, 50.9), 2.4, 7.63],        # the south-east rock
	[Vector2(36.5, 35.0), Vector2(36.5, 43.0), 2.4, 8.65]]        # the Lookout
## the places the signposts name, and where they stand
const PLACES := [["MILL POND", Vector2(-45, -52)], ["RED BARN", Vector2(-62, 10)], ["LAKESIDE", Vector2(10, 8)],
	["THE VILLAGE", Vector2(42, -42)], ["BOATHOUSE", Vector2(65, 19)], ["THE CROWN", Vector2(3, -35)],
	["SOUTH MEADOW", Vector2(-26, 54)], ["THE SPIRE", Vector2(22.6, -9.5)], ["LOOKOUT", Vector2(36, 45)]]
## the junctions of 1v1's trails (valley_features.gd TRAILS, x 1.3), the post set 1.6 m off the trail
const POSTS := [Vector2(17.0, -13.0), Vector2(-27.3, -33.4), Vector2(-7.4, 28.6), Vector2(39.0, 26.4), Vector2(-45.0, 15.6)]
## crate stacks in the village square: [x, z, how many high, turn]
const CRATES := [[36.0, -36.0, 2, 0.2], [37.4, -35.2, 1, -0.3], [48.5, -33.5, 1, 0.5], [40.0, -46.5, 2, -0.1], [41.3, -47.4, 1, 0.4], [30.5, -40.0, 1, 0.9]]
## hay bales by the barn: [x, z, turn, stacked]
const HAY := [[-48.5, 21.0, 0.3, 0], [-48.6, 22.5, 0.3, 0], [-48.55, 21.75, 0.3, 1], [-44.5, 4.0, 1.2, 0], [-51.0, -1.5, -0.4, 0]]
const CRATE := 1.2
const S := 1.3                # 1v1's units to the game's
## the boathouse (Pete, 8 Dec: "The blue roofed building is a bit of a jump inside and no clear path out the other side,
## clean it up so it's a solid floor (small unbreakable glass showing the water under) then a path to the right to head
## round the rock"). Its boat bay, the north third over the river, open on the north side to the bank, had only
## floating planks to jump along. Now it's floored over at the deck's height, with a small pane of glass over the water
## that doesn't break; plank steps go down out of the bay's north side onto the bank and up to the door on the south
## side (its sill stood 0.4-0.6 m over the grass); and a boardwalk runs from the north steps to the right of the rocks
## behind the boathouse, round them to the open grass beyond (BOAT_PATH; valley_features.gd keeps the grass off it).
const BAY := [57.85, 72.15, 12.74, 17.42]     # x from, to, z from, to (1v1's 44.5-55.5, 9.8-13.4)
const DECK_Y := 0.78                            # the boathouse's floor (1v1's 0.6)
const PANE := [62.0, 15.0, 2.0, 1.4]            # the glass: middle x, z, size x, z
const DOOR := [62.9, 67.1, 25.2]                # the south door: x from, to, the wall's outside face (z)
## the boardwalk's line, in 1v1's units as the trails are: off the north steps, west of the tree, through the gap
## between the pale rock and the grey one, then north past the low rocks
const BOAT_PATH := [[50.0, 8.4], [50.8, 4.6], [51.9, -0.8], [53.7, -6.5], [54.3, -10.8], [54.3, -16.2]]
const PATH_W := 1.8
var boathouse := {"floor": 0, "steps": 0, "walk": 0}   # (the checks)

var valley: Node3D
var warps: Array = []        # for the bots (level_builder layout.warps): {a, b, t, c}
var pads: Array = []         # {p, land, top (Vector3), mat, k}
var tyres: Array = []        # {p (top middle), stack (Node3D), k}
var placed := {"pads": 0, "tyres": 0, "ramps": 0, "heads": 0, "closed": 0, "posts": 0, "crates": 0, "hay": 0, "moved": 0, "skipped": 0}
var launches := 0
var free_launches := 0       # (of those) thrown the way they ran, not onto the pad's rock
var roof_throws := 0         # bots thrown from a tyre onto its roof
var bounces := 0
var _rings_shader: Shader
var _fly := {}               # fighter instance id: {t0, p0, vh, T}
var _used := {}              # fighter instance id: its clock at the last pad or tyre
var _landed := false         # the landings' heights found (the first tick, once physics has the rocks)
var _mats := {}

## (12 Dec) a new match in the same world (collection_game.reset_match calls the "match_reset" group): nobody in the air
func reset_match() -> void:
	_fly.clear()
	_used.clear()

func build(v: Node3D) -> void:
	add_to_group("match_reset")
	valley = v
	name = "Dressing"
	_materials()
	for d in PADS:
		_pad(Vector3(d[0], 0, d[1]), Vector3(d[2], 0, d[3]))
	for t in TYRES:
		_tyre_stack(Vector3(t[0], 0, t[1]))
	for r in RAMPS:
		_ramp(r[0], r[1], r[2], r[3])
	for c in CRATES:
		_crates(Vector3(c[0], 0, c[1]), int(c[2]), float(c[3]))
	for h in HAY:
		_hay(Vector3(h[0], 0, h[1]), float(h[2]), int(h[3]))
	for p in POSTS:
		_post(Vector3(p.x, 0, p.y))
	_boathouse()
	_trim_cost()

## (frame rate) small pieces stop drawing far off, and the smallest and the signs' words cast no shadow
func _trim_cost() -> void:
	for n in find_children("*", "GeometryInstance3D", true, false):
		var gi := n as GeometryInstance3D
		if gi is Label3D:
			gi.visibility_range_end = 45.0
			gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			continue
		var sz: Vector3 = gi.get_aabb().size * (gi as Node3D).scale
		var big := maxf(sz.x, maxf(sz.y, sz.z))
		if big < 1.6:
			gi.visibility_range_end = 70.0
			gi.visibility_range_end_margin = 6.0
			gi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		if big < 0.45:
			gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

# ---------------------------------------------------------------- where things can stand

## open, dry, nearly flat ground here (clear of every collider, the spawns and the shops), else the nearest within 4 m;
## Vector3.INF when there's none. `r`: the piece's half size.
func _spot(p: Vector3, r: float) -> Vector3:
	for ring in [0.0, 1.0, 2.0, 3.0, 4.0]:
		for k in (1 if ring == 0.0 else 8):
			var q: Vector3 = p + Vector3(cos(k * TAU / 8.0), 0, sin(k * TAU / 8.0)) * ring
			q.y = valley.height(q.x, q.z)
			if _ok(q, r):
				if ring > 0.0:
					placed.moved += 1
				return q
	placed.skipped += 1
	push_warning("valley_dressing.gd: no room at %.1f, %.1f" % [p.x, p.z])
	return Vector3.INF

func _ok(q: Vector3, r: float) -> bool:
	if q.y < valley.WATER_Y + 0.25:
		return false
	for o in [Vector2(r, 0), Vector2(-r, 0), Vector2(0, r), Vector2(0, -r)]:
		if absf(valley.height(q.x + o.x, q.z + o.y) - q.y) > 0.45:
			return false
	var me := AABB(q + Vector3(-r, 0.15, -r), Vector3(r * 2.0, 2.0, r * 2.0))
	for b in valley.boxes:
		if (b as AABB).intersects(me):
			return false
	for s in valley.spawns:
		if Vector2(q.x - float(s.x), q.z - float(s.z)).length() < 3.0 + r:
			return false
	for s in valley.shops:
		var sp: Vector3 = s[0]
		if Vector2(q.x - sp.x, q.z - sp.z).length() < 4.0 + r:
			return false
	return true

## (surface: what footsteps sound like on it, audio/surfaces.gd; the walkways, posts and crates are wood, 8 Dec)
func _solid(mi: MeshInstance3D, size: Vector3, surface := "wood") -> void:
	var body := StaticBody3D.new()
	body.set_meta("surface", surface)
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	body.add_child(cs)
	mi.add_child(body)

## a box the colliders' list knows about (so star spots, the next piece and the checks keep out of it)
func _claim(c: Vector3, half: Vector3) -> void:
	valley.boxes.append(AABB(c - half, half * 2.0))

func _mesh(m: Mesh, mat: Material, at: Vector3, parent: Node3D = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat
	mi.position = at
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	(parent if parent else self).add_child(mi)
	return mi

func _box(size: Vector3) -> BoxMesh:
	var bm := BoxMesh.new()
	bm.size = size
	return bm

# ---------------------------------------------------------------- launch pads

func _pad(at: Vector3, land: Vector3) -> void:
	var p := _spot(at, PAD_HALF + 0.3)
	if p == Vector3.INF:
		return
	land.y = valley.floor_at(land.x, land.z, 100.0)
	var dir := Vector3(land.x - p.x, 0, land.z - p.z).normalized()
	var root := Node3D.new()
	root.name = "LaunchPad"
	add_child(root)
	root.position = p
	root.rotation.y = atan2(dir.x, dir.z)
	# a low round base, a cream rim, and the rings on top
	var base := CylinderMesh.new()
	base.top_radius = PAD_HALF + 0.12
	base.bottom_radius = PAD_HALF + 0.2
	base.height = 0.2
	base.radial_segments = 40
	var frame := _mesh(base, _mats.rim, Vector3(0, 0.08, 0), root)
	frame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var pm := PlaneMesh.new()
	pm.size = Vector2(PAD_HALF * 2.0, PAD_HALF * 2.0)
	var rings := ShaderMaterial.new()
	rings.shader = _rings_shader
	var top := _mesh(pm, rings, Vector3(0, 0.185, 0), root)
	top.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var cy := CylinderShape3D.new()
	cy.radius = PAD_HALF + 0.15
	cy.height = 0.2
	cs.shape = cy
	body.add_child(cs)
	frame.add_child(body)
	_claim(p + Vector3(0, 0.1, 0), Vector3(PAD_HALF + 0.15, 0.12, PAD_HALF + 0.15))
	var top_y := p.y + 0.18
	pads.append({"p": Vector3(p.x, top_y, p.z), "land": land, "dir": dir, "mat": rings, "k": 0.0})
	valley.top_spots.append(land)
	# the bots' way up: walk to just short of the pad, then onto it (bot_brain._path_dir), and the way down: off the side
	var a := p - dir * (PAD_HALF + 1.6)
	a.y = valley.height(a.x, a.z)
	warps.append({"a": [a.x, a.y, a.z], "b": [land.x, land.y, land.z], "t": [p.x, p.z], "c": 6.0})
	var drop := _drop_point(land, p)
	if drop != Vector3.INF:
		warps.append({"a": [land.x, land.y, land.z], "b": [drop.x, drop.y, drop.z], "t": [drop.x, drop.z], "c": 2.0})
	placed.pads += 1

## off the rock top towards the pad: the first open ground past its edge, and 2.5 m on, wide of the pad
func _drop_point(land: Vector3, pad: Vector3) -> Vector3:
	var dir := Vector3(pad.x - land.x, 0, pad.z - land.z).normalized()
	var side := Vector3(dir.z, 0, -dir.x)
	for k in range(1, 30):
		var q := land + dir * (k * 0.5)
		var g: float = valley.height(q.x, q.z)
		if valley.floor_at(q.x, q.z, 100.0) < g + 0.3:
			q += dir * 2.5
			if Vector2(q.x - pad.x, q.z - pad.z).length() < PAD_HALF + 1.5:
				q += side * 3.0
			q.y = valley.height(q.x, q.z)
			return q if q.y > valley.WATER_Y + 0.2 else Vector3.INF
	return Vector3.INF

## the way you were going when you hit the pad (standing still: the way you face); towards its rock (within about 40°)
## it's the arc onto the rock top, otherwise 16 m on that way
func _launch(f: Node, pad: Dictionary) -> void:
	var p: Vector3 = f.global_position
	var go := Vector3(f.velocity.x, 0, f.velocity.z)
	if go.length() < 1.0:
		go = f.forward() if f.has_method("forward") else (pad.dir as Vector3)
		go.y = 0.0
	go = go.normalized()
	var land: Vector3 = pad.land
	var lift := PAD_LIFT
	if go.dot(pad.dir) < PAD_AIM:
		land = p + go * PAD_FREE
		land.y = valley.floor_at(land.x, land.z, p.y + PAD_FREE_LIFT + 2.0)
		lift = PAD_FREE_LIFT
		free_launches += 1
	_throw(f, land, lift)
	pad.k = 1.0
	launches += 1
	Sfx.play(self, "pad_boing", p, 0.0, 0.9, 26.0, 0.04)   # (Pete, 10 Dec: "a better boing sound"; was bounce1 slowed)

## off in a high arc that comes down on `land`, `lift` over the higher end (and 1.5 m over anything on the way)
func _throw(f: Node, land: Vector3, lift: float) -> void:
	var p: Vector3 = f.global_position
	var apex := maxf(p.y, land.y) + lift
	for k in range(1, 10):   # and over whatever stands between
		var q := p.lerp(land, k / 10.0)
		apex = maxf(apex, valley.floor_at(q.x, q.z, 100.0) + 1.5)
	var vy := sqrt(2.0 * GRAV * (apex - p.y))
	var T := vy / GRAV + sqrt(2.0 * (apex - land.y) / (GRAV * 1.2))
	var vh := Vector3(land.x - p.x, 0, land.z - p.z) / T
	f.velocity = Vector3(vh.x, vy, vh.z)
	f.air_jumps = 0
	_fly[f.get_instance_id()] = {"t0": f.clock, "p0": p, "vh": vh, "T": T}

## in the air off a pad: carried along the arc (the air steering would otherwise slow you to a stop), until you land
func _fly_step(f: Node, s: Dictionary) -> void:
	var t: float = f.clock - float(s.t0)
	if (t > 0.2 and f.is_on_floor()) or t > float(s.T) + 1.0 or f.downed:
		_fly.erase(f.get_instance_id())
		f.air_jumps = 1
		return
	var vh: Vector3 = s.vh if t < float(s.T) else Vector3.ZERO
	var want: Vector3 = (s.p0 as Vector3) + (s.vh as Vector3) * minf(t, float(s.T))
	var at: Vector3 = f.global_position
	f.velocity.x = vh.x + (want.x - at.x) * 5.0
	f.velocity.z = vh.z + (want.z - at.z) * 5.0

# ---------------------------------------------------------------- bouncy tyres

func _tyre_stack(at: Vector3) -> void:
	var p := _spot(at, TYRE_R + 0.2)
	if p == Vector3.INF:
		return
	var stack := Node3D.new()
	stack.name = "Tyres"
	add_child(stack)
	stack.position = p
	var tm := TorusMesh.new()
	tm.inner_radius = 0.3
	tm.outer_radius = TYRE_R
	tm.rings = 24
	tm.ring_segments = 10
	for i in 3:
		var mi := _mesh(tm, _mats.tyre, Vector3(0, 0.16 + i * 0.3, 0), stack)
		mi.rotation.y = i * 0.7
	# a painted rim in the hole of the top one
	var rim := CylinderMesh.new()
	rim.top_radius = 0.31
	rim.bottom_radius = 0.31
	rim.height = 0.06
	_mesh(rim, _mats.rim, Vector3(0, 0.8, 0), stack)
	var body := StaticBody3D.new()
	body.set_meta("surface", "carpet")   # (footsteps, 8 Dec: rubber underfoot is a soft pad)
	var cs := CollisionShape3D.new()
	var cy := CylinderShape3D.new()
	cy.radius = TYRE_R
	cy.height = 0.92
	cs.shape = cy
	cs.position.y = 0.46
	body.add_child(cs)
	add_child(body)
	body.position = p
	_claim(p + Vector3(0, 0.46, 0), Vector3(TYRE_R, 0.46, TYRE_R))
	# the roof it's for (the nearest building's), for the bots: their way up is the tyre straight onto it (a person
	# bounces and double jumps; tick() throws a bot that's heading up there), and down again off the eaves
	var roof := Vector3.INF
	var best := INF
	for hd in valley.HUTS:
		var c: Vector3 = Vector3(float(hd[0]), 0, float(hd[1])) * float(valley.S)
		if Vector2(c.x - p.x, c.z - p.z).length() < best:
			best = Vector2(c.x - p.x, c.z - p.z).length()
			roof = c + Vector3(p.x - c.x, 0, p.z - c.z).normalized() * 1.5
	if roof != Vector3.INF:
		roof.y = valley.floor_at(roof.x, roof.z, 100.0)
		var dir := Vector3(roof.x - p.x, 0, roof.z - p.z).normalized()
		var a := p - dir * (TYRE_R + 1.2)
		a.y = valley.height(a.x, a.z)
		warps.append({"a": [a.x, a.y, a.z], "b": [roof.x, roof.y, roof.z], "t": [p.x, p.z], "c": 4.0})
	stack.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON   # (5 Dec) its squash drawn between ticks
	stack.reset_physics_interpolation()
	tyres.append({"p": p + Vector3(0, 0.92, 0), "base": p, "stack": stack, "k": 0.0, "roof": roof})
	placed.tyres += 1

# ---------------------------------------------------------------- ramp

## planks on two stringers from the ground up onto a rock top, on posts, like a quickly built ramp
func _ramp(foot2: Vector2, top2: Vector2, width: float, top_y: float) -> void:
	var foot := Vector3(foot2.x, valley.height(foot2.x, foot2.y), foot2.y)
	var top := Vector3(top2.x, top_y, top2.y)
	var fwd := (top - foot).normalized()
	var flat := Vector3(fwd.x, 0, fwd.z).normalized()
	var length := foot.distance_to(top)
	var x := Vector3.UP.cross(fwd).normalized()
	var y := fwd.cross(x)
	var basis := Basis(x, y, fwd)
	var th := 0.16
	# (9 Dec, Pete: "wooden platforms that have glitched edges when they lay on rocks/grass") the foot ran down to the
	# ground at its middle and stopped: on ground that tilts across it, one corner of its sawn end hung in the air. It
	# now runs on down into the ground till the whole end is under, so the planks simply go into the grass.
	var sink := 0.3
	while sink < 2.6:
		var e := foot - fwd * sink
		var under := true
		for sx: float in [-1.0, 0.0, 1.0]:
			var q := e + x * (sx * (width * 0.5 + 0.1))
			if e.y > valley.height(q.x, q.z) - 0.06:
				under = false
		if under:
			break
		sink += 0.1
	var low := foot - fwd * sink
	var run := length + sink
	var deck := _mesh(_box(Vector3(width, th, run)), _mats.planks, Vector3.ZERO)
	deck.transform = Transform3D(basis, (low + top) * 0.5 - y * (th * 0.5))
	_solid(deck, Vector3(width, th, run))
	for sx: float in [-1.0, 1.0]:   # the stringers along each side
		var st := _mesh(_box(Vector3(0.14, 0.3, run)), _mats.wood_dark, Vector3.ZERO)
		st.transform = Transform3D(basis, (low + top) * 0.5 + x * (sx * (width * 0.5 + 0.02)) - y * 0.2)
	_ramp_head(top, flat, x, width)
	var steps := int(length / 2.6)
	for k in range(1, steps + 1):   # posts down to the ground
		var c := foot.lerp(top, float(k) / float(steps + 1))
		var g: float = valley.height(c.x, c.z)
		var h := c.y - g - 0.2
		if h < 0.4:
			continue
		for sx: float in [-1.0, 1.0]:
			var q: Vector3 = c + x * (sx * (width * 0.5 - 0.1))
			var post := _mesh(_box(Vector3(0.16, h, 0.16)), _mats.wood_dark, Vector3(q.x, g + h * 0.5, q.z))
			_solid(post, Vector3(0.16, h, 0.16))
	valley.top_spots.append(top + flat * 1.5)
	placed.ramps += 1

## (9 Dec) the walkway's head. It stopped in the air 0.1-0.45 m over the rock, its sawn end, the ends of its stringers
## and the gap under it all showing. Now a landing board carries on from the head, tipping gently down till it goes
## into the rock: the shortest that reaches the rock (at its lowest across the board) at no more than 20° with the rock
## not coming up through it on the way. Where no board fits (the rock falls away), a dark board closes the end instead.
func _ramp_head(top: Vector3, flat: Vector3, x: Vector3, width: float) -> void:
	var r := width + 3.4
	var faces := _rock_faces(AABB(top - Vector3(r, 3.0, r), Vector3(r * 2.0, 6.0, r * 2.0)))
	var prof: Array = []   # [how far on, the rock's highest across the board there, its lowest]
	for k in range(1, 17):
		var s := k * 0.2
		var hi := -1e9
		var lo := 1e9
		for sx: float in [-0.5, -0.25, 0.0, 0.25, 0.5]:
			var q := top + flat * s + x * (sx * width)
			var ry := _rock_y(faces, q.x, q.z, top.y + 1.5)
			hi = maxf(hi, ry)
			lo = minf(lo, ry)
		prof.append([s, hi, lo])
	var th := 0.16
	for e in prof:
		var s: float = e[0]
		var end_y: float = float(e[2]) - 0.05
		if s < 0.6 or end_y > top.y - 0.03 or (top.y - end_y) / s > 0.364:
			continue
		var pokes := false
		for p in prof:
			if float(p[0]) <= s - 0.4 and lerpf(top.y, end_y, float(p[0]) / s) < float(p[1]) - 0.02:
				pokes = true
				break
		if pokes:
			continue
		var tip := top + flat * s
		tip.y = end_y
		var fwd := (tip - top).normalized()
		tip += fwd * 0.35   # (its end well into the rock)
		var up := fwd.cross(x).normalized()
		if up.y < 0.0:
			up = -up
		var basis := Basis(up.cross(fwd).normalized(), up, fwd)
		var run := top.distance_to(tip)
		var deck := _mesh(_box(Vector3(width, th, run)), _mats.planks, Vector3.ZERO)
		deck.transform = Transform3D(basis, (top + tip) * 0.5 - up * (th * 0.5))
		_solid(deck, Vector3(width, th, run))
		for sx: float in [-1.0, 1.0]:
			var st := _mesh(_box(Vector3(0.14, 0.3, run)), _mats.wood_dark, Vector3.ZERO)
			st.transform = Transform3D(basis, (top + tip) * 0.5 + basis.x * (sx * (width * 0.5 + 0.02)) - up * 0.2)
		placed.heads += 1
		return
	# no board fits: close the end
	var board := _mesh(_box(Vector3(width + 0.32, 0.9, 0.08)), _mats.wood_dark, Vector3.ZERO)
	board.transform = Transform3D(Basis(x, Vector3.UP, flat), top + flat * 0.03 - Vector3.UP * 0.5)
	placed.closed += 1

## the faces of the rocks that reach into `box`, in the valley's own space (three points a face)
func _rock_faces(box: AABB) -> PackedVector3Array:
	var out := PackedVector3Array()
	var look: Node3D = valley._look_root
	if look == null:
		return out
	if _rock_cache.is_empty():
		for n in look.find_children("rock_*", "MeshInstance3D", true, false):
			var mi := n as MeshInstance3D
			if mi.mesh == null or not mi.visible:
				continue
			var xf: Transform3D = look.transform * (valley.buildings._xf_to(mi, look) as Transform3D)
			var f := mi.mesh.get_faces()
			for i in f.size():
				f[i] = xf * f[i]
			_rock_cache.append([xf * mi.mesh.get_aabb(), f])
	for r in _rock_cache:
		if not (r[0] as AABB).intersects(box):
			continue
		var f: PackedVector3Array = r[1]
		for t in range(0, f.size(), 3):
			var lo := Vector3(minf(f[t].x, minf(f[t + 1].x, f[t + 2].x)), 0, minf(f[t].z, minf(f[t + 1].z, f[t + 2].z)))
			var hi := Vector3(maxf(f[t].x, maxf(f[t + 1].x, f[t + 2].x)), 0, maxf(f[t].z, maxf(f[t + 1].z, f[t + 2].z)))
			if hi.x < box.position.x or lo.x > box.end.x or hi.z < box.position.z or lo.z > box.end.z:
				continue
			out.append(f[t])
			out.append(f[t + 1])
			out.append(f[t + 2])
	return out
var _rock_cache: Array = []

## the top of what's under x, z, looking down from `from`: the rock (of `faces`), or the ground if that's higher
func _rock_y(faces: PackedVector3Array, x: float, z: float, from: float) -> float:
	var best: float = valley.height_over(x, z)
	var o := Vector3(x, from, z)
	for t in range(0, faces.size(), 3):
		var hit: Variant = Geometry3D.ray_intersects_triangle(o, Vector3.DOWN, faces[t], faces[t + 1], faces[t + 2])
		if hit != null and (hit as Vector3).y > best:
			best = (hit as Vector3).y
	return best

# ---------------------------------------------------------------- the boathouse

func _boathouse() -> void:
	var x0: float = BAY[0]
	var x1: float = BAY[1]
	var z0: float = BAY[2]
	var z1: float = BAY[3]
	var px0: float = float(PANE[0]) - float(PANE[2]) * 0.5
	var px1: float = float(PANE[0]) + float(PANE[2]) * 0.5
	var pz0: float = float(PANE[1]) - float(PANE[3]) * 0.5
	var pz1: float = float(PANE[1]) + float(PANE[3]) * 0.5
	# the bay's floor, round the pane: the strips either side of it and the pieces in front and behind
	_floor_piece(x0, px0, z0, z1, _mats.planks)
	_floor_piece(px1, x1, z0, z1, _mats.planks)
	_floor_piece(px0, px1, z0, pz0, _mats.planks)
	_floor_piece(px0, px1, pz1, z1, _mats.planks)
	# the pane, flush with the boards, in a dark frame; solid, and not one of the panes that break
	var f := 0.12
	for e in [[px0 - f, px0, pz0 - f, pz1 + f], [px1, px1 + f, pz0 - f, pz1 + f], [px0, px1, pz0 - f, pz0], [px0, px1, pz1, pz1 + f]]:
		_mesh(_box(Vector3(e[1] - e[0], 0.205, e[3] - e[2])), _mats.wood_dark, Vector3((e[0] + e[1]) * 0.5, DECK_Y - 0.1, (e[2] + e[3]) * 0.5))
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.72, 0.9, 1.0, 0.22)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.05
	glass.metallic_specular = 0.9
	var pane := _mesh(_box(Vector3(px1 - px0, 0.05, pz1 - pz0)), glass, Vector3(float(PANE[0]), DECK_Y - 0.025, float(PANE[1])))
	pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_solid(pane, Vector3(px1 - px0, 0.05, pz1 - pz0))
	_claim(Vector3((x0 + x1) * 0.5, DECK_Y - 0.1, (z0 + z1) * 0.5), Vector3((x1 - x0) * 0.5, 0.1, (z1 - z0) * 0.5))
	# down out of the bay's north side onto the bank, and up to the south door
	_steps(61.0, 69.0, z0, -1.0)
	_steps(float(DOOR[0]), float(DOOR[1]), float(DOOR[2]), 1.0)
	# the boardwalk round the rocks
	var line: Array[Vector2] = []
	for q in BOAT_PATH:
		line.append(Vector2(q[0], q[1]) * S)
	_boardwalk(line)

## a slab of the bay's floor, its top at the deck's height
func _floor_piece(xa: float, xb: float, za: float, zb: float, mat: Material) -> void:
	if xb - xa < 0.01 or zb - za < 0.01:
		return
	var size := Vector3(xb - xa, 0.2, zb - za)
	var mi := _mesh(_box(size), mat, Vector3((xa + xb) * 0.5, DECK_Y - 0.1, (za + zb) * 0.5))
	_solid(mi, size)
	boathouse.floor += 1

## plank steps from the floor's edge (z `edge`) out the way `dir` (-1 north, 1 south) down to the ground, x xa..xb
func _steps(xa: float, xb: float, edge: float, dir: float) -> void:
	var g := 1e9
	for k in 5:   # the ground where they come down, its lowest across their width
		g = minf(g, valley.height(lerpf(xa, xb, k / 4.0), edge + dir * 1.2))
	g = maxf(g, valley.WATER_Y)
	var n := maxi(1, int(ceilf((DECK_Y - g) / 0.27)))
	var rise := (DECK_Y - g) / float(n)
	for i in n - 1:
		var top := DECK_Y - rise * float(i + 1)
		var za := edge + dir * 0.45 * float(i)
		var zb := edge + dir * 0.45 * float(i + 1)
		var bot := g - 0.3
		var size := Vector3(xb - xa, top - bot, absf(zb - za))
		var mi := _mesh(_box(size), _mats.planks, Vector3((xa + xb) * 0.5, (top + bot) * 0.5, (za + zb) * 0.5))
		_solid(mi, size)
		_claim(Vector3((xa + xb) * 0.5, (top + bot) * 0.5, (za + zb) * 0.5), size * 0.5)
		boathouse.steps += 1

## the boardwalk along `line` (x, z), planks with a dark board down each side.
## (9 Dec, Pete: "wooden platforms that have glitched edges when they lay on rocks/grass") it was straight boxes 1.6 m
## long, each laid from the ground's height at one end to its height at the other: the grass came up through the planks
## wherever the ground rose between or tilted across, the boxes overlapped in a wedge at every bend, and the far end hung
## over a dip. Now it is one strip that follows the ground: a point every half metre, tilting across as the ground does, each edge
## 5 cm over the ground under it and lifted where the ground humps up between (eased along its length, only ever upwards), the bends shared
## between the lengths either side, and the side boards and both ends going down into the ground, so nothing shows under.
func _boardwalk(line: Array[Vector2]) -> void:
	var pts: Array[Vector2] = []
	for k in line.size() - 1:
		var steps := maxi(1, int(ceilf(line[k].distance_to(line[k + 1]) / 0.5)))
		for i in steps:
			pts.append(line[k].lerp(line[k + 1], float(i) / float(steps)))
	pts.append(line[-1])
	var n := pts.size()
	var half := PATH_W * 0.5
	var edge := 0.07                 # the dark board's top, each side
	var side: Array[Vector2] = []
	var top_l := PackedFloat32Array()   # the strip's top at its two outer edges: it tilts across with the ground
	var top_r := PackedFloat32Array()
	for i in n:
		var t := (pts[mini(i + 1, n - 1)] - pts[maxi(i - 1, 0)]).normalized()
		var s := Vector2(-t.y, t.x)
		side.append(s)
		var g: Array[float] = []        # the ground across it, left to right
		for a: float in [-1.0, -0.5, 0.0, 0.5, 1.0]:
			var h := -1e9
			for b: float in [-0.25, 0.0, 0.25]:
				var q := pts[i] + s * (a * (half + edge)) + t * b
				h = maxf(h, valley.height_over(q.x, q.y))
			g.append(h)
		var lift := 0.0                 # (ground humped up under the middle: both edges rise till it's covered)
		for k in 5:
			lift = maxf(lift, g[k] - lerpf(g[0], g[4], k * 0.25))
		top_l.append(g[0] + lift + 0.05)
		top_r.append(g[4] + lift + 0.05)
	for _k in 3:
		var el := top_l.duplicate()
		var er := top_r.duplicate()
		for i in range(1, n - 1):
			el[i] = maxf(top_l[i], (top_l[i - 1] + top_l[i] * 2.0 + top_l[i + 1]) * 0.25)
			er[i] = maxf(top_r[i], (top_r[i - 1] + top_r[i] * 2.0 + top_r[i + 1]) * 0.25)
		top_l = el
		top_r = er
	var inner := half / (half + edge)
	# a point on the strip's top: station i, `a` across it (-1 its left edge, 1 its right)
	var on := func(i: int, a: float) -> Vector3:
		var q := pts[i] + side[i] * (a * (half + edge))
		return Vector3(q.x, lerpf(top_l[i], top_r[i], (a + 1.0) * 0.5), q.y)
	var deck := SurfaceTool.new()
	deck.begin(Mesh.PRIMITIVE_TRIANGLES)
	var dark := SurfaceTool.new()
	dark.begin(Mesh.PRIMITIVE_TRIANGLES)
	var solid: Array[Vector3] = []
	var along := 0.0
	var quad := func(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, uv: Array, walk: bool) -> void:
		var vs: Array[Vector3] = [a, b, c, a, c, d]
		var us: Array = [uv[0], uv[1], uv[2], uv[0], uv[2], uv[3]] if not uv.is_empty() else []
		for k in 6:
			if not us.is_empty():
				st.set_uv(us[k])
			st.add_vertex(vs[k])
		if walk:
			solid.append_array(vs)
	# where a side board's foot goes: under the ground there, and at least 0.2 m of board
	var foot := func(p: Vector3) -> Vector3:
		return Vector3(p.x, minf(valley.height(p.x, p.z) - 0.15, p.y - 0.2), p.z)
	for i in n - 1:
		var step := pts[i].distance_to(pts[i + 1])
		var v0 := along * 0.5
		var v1 := (along + step) * 0.5
		quad.call(deck, on.call(i, -inner), on.call(i, inner), on.call(i + 1, inner), on.call(i + 1, -inner),
				[Vector2(0, v0), Vector2(1, v0), Vector2(1, v1), Vector2(0, v1)], true)
		for sx: float in [-1.0, 1.0]:
			var b0: Vector3 = on.call(i, sx)
			var b1: Vector3 = on.call(i + 1, sx)
			quad.call(dark, on.call(i, sx * inner), b0, b1, on.call(i + 1, sx * inner), [], true)
			# (solid too: you step up onto the strip from the side, never slide in under its planks)
			quad.call(dark, b0, foot.call(b0), foot.call(b1), b1, [], true)
		along += step
	for i: int in [0, n - 1]:   # a board across each end
		var l: Vector3 = on.call(i, -1.0)
		var r: Vector3 = on.call(i, 1.0)
		quad.call(dark, l, r, foot.call(r), foot.call(l), [], true)
	var planks := StandardMaterial3D.new()   # the planks' drawing laid along the strip: a board every half metre, across it
	planks.albedo_texture = (_mats.planks as StandardMaterial3D).albedo_texture
	planks.roughness = 0.85
	planks.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	planks.cull_mode = BaseMaterial3D.CULL_DISABLED
	var boards := (_mats.wood_dark as StandardMaterial3D).duplicate() as StandardMaterial3D
	boards.cull_mode = BaseMaterial3D.CULL_DISABLED
	deck.index()
	deck.generate_normals()
	deck.set_material(planks)
	dark.index()
	dark.generate_normals()
	dark.set_material(boards)
	var mesh := deck.commit()
	dark.commit(mesh)
	var mi := MeshInstance3D.new()
	mi.name = "Boardwalk"
	mi.mesh = mesh
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(mi)
	var body := StaticBody3D.new()
	body.set_meta("surface", "wood")
	var cs := CollisionShape3D.new()
	var sh := ConcavePolygonShape3D.new()
	sh.set_faces(PackedVector3Array(solid))
	sh.backface_collision = true
	cs.shape = sh
	body.add_child(cs)
	mi.add_child(body)
	boathouse.walk = n - 1

# ---------------------------------------------------------------- signposts

func _post(at: Vector3) -> void:
	var p := _spot(at, 0.3)
	if p == Vector3.INF:
		return
	var root := Node3D.new()
	root.name = "Signpost"
	add_child(root)
	root.position = p
	var post := _mesh(_box(Vector3(0.14, 2.7, 0.14)), _mats.wood_dark, Vector3(0, 1.35, 0), root)
	_solid(post, Vector3(0.14, 2.7, 0.14))
	var cap := PrismMesh.new()
	cap.size = Vector3(0.2, 0.12, 0.2)
	_mesh(cap, _mats.wood_dark, Vector3(0, 2.76, 0), root)
	# the three places the trails from here lead to: the nearest, at least 12 m off, spread round the compass
	var cands := []
	for pl in PLACES:
		var to: Vector2 = (pl[1] as Vector2) - Vector2(p.x, p.z)
		if to.length() > 12.0:
			cands.append([to.length(), pl[0], to.angle()])
	cands.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var picked := []
	for c in cands:
		var apart := true
		for q in picked:
			if absf(angle_difference(float(c[2]), float(q[2]))) < 0.5:
				apart = false
		if apart:
			picked.append(c)
		if picked.size() == 3:
			break
	for i in picked.size():
		_board(root, String(picked[i][1]), float(picked[i][2]), 2.35 - i * 0.38)
	placed.posts += 1

## one arrow board pointing along `ang` (Vector2.angle() of the way, in x/z)
func _board(root: Node3D, text: String, ang: float, h: float) -> void:
	var arm := Node3D.new()
	root.add_child(arm)
	arm.position.y = h
	arm.rotation.y = -ang   # the board's +x along the way
	var w := 0.3 + text.length() * 0.12
	_mesh(_box(Vector3(w, 0.3, 0.05)), _mats.board, Vector3(w * 0.5 + 0.08, 0, 0), arm)
	var tip := PrismMesh.new()
	tip.size = Vector3(0.3, 0.2, 0.05)   # (a prism points up: turned to point along +x)
	var t := _mesh(tip, _mats.board, Vector3(w + 0.18, 0, 0), arm)
	t.rotation.z = -PI * 0.5
	for side in [1.0, -1.0]:
		var lb := Label3D.new()
		lb.text = text
		lb.font_size = 44
		lb.pixel_size = 0.0042
		lb.modulate = Color(0.98, 0.95, 0.86)
		lb.outline_modulate = Color(0.2, 0.12, 0.06)
		lb.outline_size = 10
		lb.double_sided = false
		lb.shaded = true
		lb.position = Vector3(w * 0.5 + 0.1, 0, 0.03 * side)
		lb.rotation.y = 0.0 if side > 0.0 else PI
		arm.add_child(lb)

# ---------------------------------------------------------------- crates and hay

func _crates(at: Vector3, high: int, turn: float) -> void:
	var p := _spot(at, CRATE * 0.75)
	if p == Vector3.INF:
		return
	for i in high:
		var c := _mesh(_box(Vector3.ONE * CRATE), _mats.crate, p + Vector3(0, CRATE * (i + 0.5), 0))
		c.rotation.y = turn + i * 0.35
		_solid(c, Vector3.ONE * CRATE)
	_claim(p + Vector3(0, CRATE * high * 0.5, 0), Vector3(CRATE * 0.75, CRATE * high * 0.5, CRATE * 0.75))
	placed.crates += high

func _hay(at: Vector3, turn: float, up: int) -> void:
	var p := at
	if up == 0:
		p = _spot(at, 0.75)
		if p == Vector3.INF:
			return
	else:
		p.y = valley.height(at.x, at.z) + 1.15
	var cy := CylinderMesh.new()
	cy.top_radius = 0.6
	cy.bottom_radius = 0.6
	cy.height = 1.3
	cy.radial_segments = 14
	var hb := _mesh(cy, _mats.hay, p + Vector3(0, 0.58, 0))
	hb.rotation = Vector3(0, turn, PI * 0.5)
	_solid(hb, Vector3(1.15, 1.3, 1.15), "grass")   # (in the bale's own frame: its length along its axis, y; hay underfoot rustles like grass)
	if up == 0:
		_claim(p + Vector3(0, 0.6, 0), Vector3(0.75, 0.6, 0.75))
	placed.hay += 1

# ---------------------------------------------------------------- the match: pads and tyres

func tick(dt: float, fighters: Array) -> void:
	if not _landed:
		_find_landings()
	for pad in pads:   # the rings brighten and jump outwards for a moment after a throw
		pad.k = maxf(0.0, float(pad.k) - dt * 2.0)
		(pad.mat as ShaderMaterial).set_shader_parameter("kick", float(pad.k))
	for ty in tyres:   # a squash when bounced on
		ty.k = maxf(0.0, float(ty.k) - dt * 4.0)
		var sq := 1.0 - 0.18 * sin(float(ty.k) * PI)
		(ty.stack as Node3D).scale = Vector3(2.0 - sq, sq, 2.0 - sq)
	for f in fighters:
		if not is_instance_valid(f) or not f.alive:
			continue
		var id: int = f.get_instance_id()
		if _fly.has(id):
			_fly_step(f, _fly[id])
			continue
		if f.downed or f.ride >= 0 or not f.is_on_floor() or f.clock - float(_used.get(id, -9.0)) < 0.5:
			continue
		var p: Vector3 = f.global_position
		for pad in pads:
			var c: Vector3 = pad.p
			if Vector2(p.x - c.x, p.z - c.z).length() < PAD_HALF and absf(p.y - c.y) < 0.5:
				_used[id] = f.clock
				_launch(f, pad)
				break
		for ty in tyres:
			var c: Vector3 = ty.p
			# a bot at the tyre whose route goes up onto its roof: up and onto it in one throw
			if not f.is_player and ty.roof != Vector3.INF and Vector2(p.x - c.x, p.z - c.z).length() < TYRE_R + 0.8 \
					and absf(p.y - (ty.base as Vector3).y) < 0.6 and _brain_heading(f, ty.roof):
				_used[id] = f.clock
				_throw(f, ty.roof, 1.5)
				ty.k = 1.0
				bounces += 1
				roof_throws += 1
				Sfx.play(self, "bounce1", c, -2.0, 0.9 + randf() * 0.2, 18.0)
				break
			if Vector2(p.x - c.x, p.z - c.z).length() < TYRE_R and absf(p.y - c.y) < 0.3:
				_used[id] = f.clock
				f.velocity.y = TYRE_V
				f.air_jumps = 1
				ty.k = 1.0
				bounces += 1
				Sfx.play(self, "bounce1", c, -2.0, 0.9 + randf() * 0.2, 18.0)
				break

func _brain_heading(f: Node, p: Vector3) -> bool:
	for c in f.get_children():
		if c.has_method("heading_to"):
			return c.heading_to(p, 2.5)
	return false

## each landing on the rock itself (its mesh can stand a little proud of 1v1's collider box), once physics has it
func _find_landings() -> void:
	_landed = true
	var space := get_world_3d().direct_space_state
	for pad in pads:
		var land: Vector3 = pad.land
		var q := PhysicsRayQueryParameters3D.create(Vector3(land.x, land.y + 12.0, land.z), Vector3(land.x, land.y - 3.0, land.z), 1)
		var hit := space.intersect_ray(q)
		if not hit.is_empty():
			pad.land = hit.position as Vector3

# ---------------------------------------------------------------- textures (drawn here, in the Valley's cartoon style)

func _materials() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4122026
	_mats.planks = _mat(_planks_tex(rng, Color("#b07a4a"), 4), 0.5)
	_mats.wood = _mat(_planks_tex(rng, Color("#9a6a40"), 3), 1.0)
	_mats.wood_dark = _mat(_planks_tex(rng, Color("#6e4a2c"), 2), 1.0)
	_mats.board = _mat(_planks_tex(rng, Color("#c08a55"), 2), 2.2)
	_mats.crate = _mat(_crate_tex(rng), 1.0 / CRATE)
	(_mats.crate as StandardMaterial3D).uv1_offset = Vector3(0.5, 0.5, 0.5)
	_mats.hay = _mat(_hay_tex(rng), 1.0)
	_mats.tyre = StandardMaterial3D.new()
	(_mats.tyre as StandardMaterial3D).albedo_color = Color("#2b2b2e")
	(_mats.tyre as StandardMaterial3D).roughness = 0.9
	_mats.rim = StandardMaterial3D.new()
	(_mats.rim as StandardMaterial3D).albedo_color = Color("#d8d2c4")
	_mats.mat = StandardMaterial3D.new()
	(_mats.mat as StandardMaterial3D).albedo_color = Color("#30343a")
	(_mats.mat as StandardMaterial3D).roughness = 0.95
	_mats.steel = StandardMaterial3D.new()
	(_mats.steel as StandardMaterial3D).albedo_color = Color("#b9bcc0")
	(_mats.steel as StandardMaterial3D).metallic = 0.7
	(_mats.steel as StandardMaterial3D).roughness = 0.35
	_rings_shader = Shader.new()
	_rings_shader.code = RINGS_SHADER

## a texture on every face by where it is on the piece (object-space triplanar), `scale` repeats per metre
func _mat(tex: Texture2D, scale: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.uv1_triplanar = true
	m.uv1_scale = Vector3.ONE * scale
	m.roughness = 0.85
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m

func _tex(img: Image) -> ImageTexture:
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

## boards across the texture with dark gaps, a little grain, the odd knot and nail heads at the ends
func _planks_tex(rng: RandomNumberGenerator, base: Color, n: int) -> ImageTexture:
	var S := 128
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	var bh := S / n
	for b in n:
		var tone := base.lightened(rng.randf_range(-0.08, 0.1))
		var knot := Vector2(rng.randf_range(10, S - 10), b * bh + bh * 0.5)
		for y in range(b * bh, (b + 1) * bh):
			for x in S:
				var c := tone
				var grain := sin(x * 0.11 + y * 0.9 + sin(x * 0.03 + b) * 2.0)
				c = c.darkened(0.06 * (grain * 0.5 + 0.5))
				if Vector2(x, y).distance_to(knot) < 3.2:
					c = tone.darkened(0.35)
				var yy := y - b * bh
				if yy < 2 or yy >= bh - 1:
					c = base.darkened(0.55)
				elif yy < 4:
					c = c.lightened(0.08)
				if (x == 6 or x == S - 7) and absi(yy - bh / 2) < 2:
					c = Color("#3a3530")
				img.set_pixel(x, y, c)
	return _tex(img)

## a crate face: a frame round the edge, a brace corner to corner, boards behind
func _crate_tex(rng: RandomNumberGenerator) -> ImageTexture:
	var S := 128
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	var base := Color("#b8834f")
	for y in S:
		for x in S:
			var c := base.darkened(0.05 * (sin(x * 0.13 + y * 0.7) * 0.5 + 0.5))
			if y % 32 < 2:
				c = base.darkened(0.45)
			var frame := x < 14 or x >= S - 14 or y < 14 or y >= S - 14
			var brace := absi(x - y) < 9
			if frame or brace:
				c = Color("#9c6b3d").darkened(0.04 * (sin(x * 0.2 + y * 0.2) * 0.5 + 0.5))
				if x in [13, S - 14] or y in [13, S - 14] or absi(x - y) == 8:
					c = c.darkened(0.45)
			if x < 2 or y < 2 or x >= S - 2 or y >= S - 2:
				c = Color("#4a3320")
			img.set_pixel(x, y, c)
	return _tex(img)

## straw: streaks of yellow along the bale and the twine round it
func _hay_tex(rng: RandomNumberGenerator) -> ImageTexture:
	var S := 128
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	for x in S:
		var tone := Color("#d9b65a").lightened(rng.randf_range(-0.12, 0.12))
		for y in S:
			var c := tone.darkened(0.08 * (sin(y * 0.4 + x * 1.7) * 0.5 + 0.5))
			if (y + 8) % 64 < 3:
				c = Color("#8a6a3a")
			img.set_pixel(x, y, c)
	return _tex(img)
