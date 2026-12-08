extends Node3D
## The Valley's moving parts and ground detail, ported from 1v1's Valley (Pete, 1 Dec: what was still open once its
## real look was in). valley.gd builds this once the look and the colliders are in.
## - Moving water: the water's layers come across in the export (level/valley/valley.glb) but stood still. Their textures
##   run here as 1v1's did: the river's flow streaks and foam edges downstream, the lake's foam ring drifting and
##   breathing, the waterfall's three sheets falling at their own speeds, the white water on its lip and the boiling
##   foam pool turning under it, the mill's chute and feed; and the mill wheel turns.
##   (4 Dec, Pete: the flat ones, the big sheet, the river's streaks and foam edges and the lake's ring, are hidden
##   under valley_water.gd's flowing surface, which is made here; the fall, the chute and the pool's foam stay.)
##   (4 Dec, Pete, later: the waterfall's sheets are redrawn and its foam disc replaced by valley_fall.gd, with spray
##   and mist where it lands; valley_spray.gd splashes whoever jumps in or wades, and throws spray up the banks.
##   Both are made here; the chute's feed and the white water on the fall's lip still run as 1v1's.)
##   (5 Dec, Pete: the chute's water, the jet off its lip onto the wheel and the water round the wheel are
##   mill_water.gd's, and the wheel turns the other way, as the water pushes it.)
## - Grass tufts, wild flowers and pebbles, as 1v1 scatters them (export.js drops instanced meshes): 3,200 tufts off the
##   trails, about 520 flowers in clumps of 2–3, 900 pebbles along the trails, the cliff foot and a few in the open.
##   Each kind is one MultiMesh.
## - Trees fall when shot (1v1's): a tree's trunk takes 320 damage (a mine blast close by fells it at once), then it
##   topples away from the shot, crashes, lies there 4.5 s and sinks away, leaving a stump. 1v1 stands it again at the
##   next round; Collection has no rounds, so it grows back 40 s later once nobody is standing there (the Mansion's
##   smashed furniture's wait), and at the countdown.
## - Window glass breaks with one hit, as the Mansion's upright glass does (studio rule), and stays broken for the match.
##   (4 Dec: the buildings' 15 small glass windows are gone, walled up or opened into big open windows by
##   valley_buildings.gd, so the export has none left to find; this stays for any glass added later.)
## - The wind (Pete, 8 Dec, level/wind.gd): the trees, grass and flowers sway, gusts rolling across the valley, and the
##   grass and flowers part round whoever runs through them (tick_grass). A felled tree stops swaying till it's back.

const Effects := preload("res://weapons/effects.gd")
const Wind := preload("res://level/wind.gd")
const Sfx := preload("res://audio/sfx.gd")
const ValleyWater := preload("res://level/valley_water.gd")
const ValleySpray := preload("res://level/valley_spray.gd")
const ValleyFall := preload("res://level/valley_fall.gd")
const MillWater := preload("res://level/mill_water.gd")
const ValleyDressing := preload("res://level/valley_dressing.gd")

const S := 1.3
const WY := -0.38            # 1v1's water level (1v1's units, as everything below until scaled by S)
const X := 60.0              # 1v1's half ground
const Z := 50.0
const TREE_HP := 320.0
const TREE_BACK := 40.0
const GLASS_KEY := 900000    # level.box_nodes keys for the panes (the Mansion's are its layout indices)
const POOL := Vector2(-30, -45)
## 1v1's trails (the grass keeps off them, pebbles line them)
const TRAILS := [[[32, -27], [22, -18], [15, -8], [24, -2], [27, 12], [30, 22], [25, 38]], [[-21, -24], [-12, -31], [0, -38], [14, -36], [26, -34]],
	[[-21, -24], [-31, -28], [-38, -35]], [[-44, 6], [-33, 12], [-18, 18], [-4, 22], [6, 24]], [[-4, 22], [-9, 29]], [[42, -22], [33, -13], [33, -2], [29, 13]],
	[[-34, -4], [-24, -4], [-10, -4], [2, -9], [15, -8]], [[30, 22], [44, 24], [50, 20]], [[-33, 12], [-38, 26], [-30, 38]], [[6, 24], [12, 22], [24, 18], [30, 22]]]
const TUFT_COLS := ["#4f8a2c", "#6aa83c", "#7fbf48", "#5a9634"]
const FLOWER_COLS := ["#ffffff", "#ffd21f", "#9b6bff", "#ff6fa8", "#ffffff"]
const PEBBLE_COLS := ["#9a9690", "#b5b2ab", "#85827c"]

var valley: Node3D
var level: Node3D
var _t := 0.0
var _rng := RandomNumberGenerator.new()
var _bld: Array[Rect2] = []   # the buildings' footprints with a margin (1v1's BLD): no grass inside
var _anims: Array = []        # {mat, kind, o0, sp, a0}
var _wheel: Node3D
var _pool_foam: Node3D
var _pool_r0 := 0.0
var water: Node3D             # valley_water.gd: the flowing surface
var spray: Node3D             # valley_spray.gd: splashes, wading, shore spray
var fall: Node3D              # valley_fall.gd: the waterfall
var mill: Node3D              # mill_water.gd: the mill's chute, jet and wheel water
var trees: Array = []         # {body, cs, piv, b0, y0, stump, h, hp, st, t, ax, back, grow, box}
var trees_felled := 0
var stand_ins := 0            # trees missing from the export, given a copy of another
var panes := 0
var panes_found := 0
var tufts := 0
var flowers := 0
var pebbles := 0
var grass_mats: Array = []    # the grass's and flowers' swaying materials (wind.gd): the walkers go into these
var trees_swaying := 0

func build(v: Node3D, look: Node3D, special: Array) -> void:
	valley = v
	level = v.level
	name = "Features"
	_rng.seed = 11
	for hd in v.HUTS:   # (x, z, w, d) in 1v1's units
		var hw := float(hd[2]) * 0.5 + 2.0
		var hz := float(hd[3]) * 0.5 + 2.0
		_bld.append(Rect2(float(hd[0]) - hw, float(hd[1]) - hz, hw * 2.0, hz * 2.0))
	if look:
		_water_motion(look)
		_trees(look, special)
		_glass(look, special)
	_ground_detail()

## the ground's height in 1v1's units
func _h(x: float, z: float) -> float:
	return valley.height(x * S, z * S) / S

# ---------------------------------------------------------------- moving water

func _water_motion(look: Node3D) -> void:
	var sheets: Array = []
	var flat: Array = []   # 1v1's flat layers, for valley_water.gd to take the place of
	for n in look.find_children("*", "Node3D", true, false):
		var nd := n as Node3D
		if not (nd is MeshInstance3D):
			# the mill wheel: 1v1's group of 23 parts on its axle at (-33.6, 1.12, -40.2)
			if _wheel == null and nd.get_child_count() >= 20 and (nd.global_position / S).distance_to(Vector3(-33.6, 1.12, -40.2)) < 0.4:
				_wheel = nd
			continue
		var mi := nd as MeshInstance3D
		if mi.mesh == null:
			continue
		var m := mi.get_active_material(0) as BaseMaterial3D
		if m == null or m.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED or m.albedo_texture == null:
			continue
		var g: AABB = mi.global_transform * mi.get_aabb()
		var c := g.get_center() / S
		var sz := g.size / S
		var a := m.albedo_color.a
		var e := {"mat": m, "o0": m.uv1_offset, "a0": a, "kind": "", "sp": 0.0}
		if sz.y > 5.0 and Vector2(c.x, c.z).distance_to(Vector2(-30, -49)) < 4.0:
			e.kind = "sheet"   # the waterfall's three sheets (speeds by depth, below)
			e.z = c.z
			e.mesh = mi
			sheets.append(e)
		elif c.y > 10.0 and Vector2(c.x, c.z).distance_to(Vector2(-30, -49)) < 4.0:
			e.kind = "fall"    # the white water over the lip
			e.sp = 0.8
		elif c.x > -36.5 and c.x < -31.5 and c.z > -48.5 and c.z < -39.5 and c.y > 1.5:
			# the mill's chute and its feed (bluish water) and the splash off its end
			e.kind = "fall"
			e.sp = 2.0 if sz.x < 1.0 and sz.z < 1.0 and sz.y > 0.5 else (1.6 if m.albedo_color.b > m.albedo_color.r + 0.05 else -0.35)
		elif sz.y < 0.2 and c.y < 0.0:
			if sz.x > 100.0:
				e.kind = "base"
				flat.append(mi)
			elif a > 0.87 and Vector2(c.x, c.z).distance_to(Vector2(-30, -46.3)) < 3.0:
				e.kind = "pool"
				_pool_foam = mi
				_pool_r0 = mi.rotation.y
			elif absf(a - 0.42) < 0.03:
				e.kind = "fall"
				e.sp = -0.55   # the river's flow streaks
				flat.append(mi)
			elif a > 0.7:
				e.kind = "fall"
				e.sp = -0.35   # its foam edges
				flat.append(mi)
			else:
				e.kind = "ring"   # the lake's foam ring
				flat.append(mi)
		if e.kind != "":
			_anims.append(e)
	sheets.sort_custom(func(p, q): return p.z < q.z)
	var speeds := [1.3, 2.0, 0.9]
	for k in sheets.size():
		sheets[k].sp = speeds[mini(k, 2)]
	water = ValleyWater.new()
	add_child(water)
	water.build(valley, flat)
	spray = ValleySpray.new()
	add_child(spray)
	spray.build(valley, water)
	fall = ValleyFall.new()
	add_child(fall)
	fall.build(water, spray, sheets.map(func(e): return e.mesh), _pool_foam as MeshInstance3D)
	if fall.sheets > 0:   # its own drawing now: 1v1's streak pictures and foam disc no longer run
		_anims = _anims.filter(func(e): return String(e.kind) != "sheet" and String(e.kind) != "pool")
		_pool_foam = null
	mill = MillWater.new()   # (5 Dec) the mill's water redrawn: down the chute, onto the wheel, round and down
	add_child(mill)
	mill.build(look, spray, water)

## whoever is in the water splashes and wades (the match calls this each physics step)
func tick_water(dt: float, fighters: Array) -> void:
	if spray:
		spray.tick(dt, fighters)

func water_layers() -> int:
	return _anims.size()

func _process(dt: float) -> void:
	_t += dt
	var t := _t
	for e in _anims:
		var m: BaseMaterial3D = e.mat
		var o0: Vector3 = e.o0
		match String(e.kind):
			"sheet", "fall":
				var sp: float = e.sp
				m.uv1_offset = Vector3(o0.x, fposmod(t * sp, 1.0) if sp > 0.0 else -fposmod(-t * sp, 1.0), 0)
			"base":
				m.uv1_offset = Vector3(sin(t * 0.06) * 0.3, fposmod(t * 0.02, 1.0), 0)
			"pool":
				m.uv1_offset = Vector3(sin(t * 2.0) * 0.05, fposmod(t * 0.7, 1.0), 0)
			"ring":
				m.uv1_offset = Vector3(sin(t * 0.4) * 0.15, o0.y, 0)
				m.albedo_color.a = 0.42 + sin(t * 1.3) * 0.1
	if _pool_foam:
		_pool_foam.rotation.y = _pool_r0 + t * 0.12
	if _wheel:
		_wheel.basis = Basis(Vector3.RIGHT, t * MillWater.SPIN)   # (5 Dec) its top moves the way the water pushes it (was -t * 0.8)
	_fall_trees(dt)

# ---------------------------------------------------------------- grass, flowers, pebbles

func _hash(i: float, j: float) -> float:
	var s := sin(i * 127.1 + j * 311.7) * 43758.5453
	return s - floorf(s)

func _vn(x: float, z: float) -> float:
	var i := floorf(x)
	var j := floorf(z)
	var fx := x - i
	var fz := z - j
	var u := fx * fx * (3.0 - 2.0 * fx)
	var v := fz * fz * (3.0 - 2.0 * fz)
	var a := _hash(i, j)
	var b := _hash(i + 1, j)
	var c := _hash(i, j + 1)
	var d := _hash(i + 1, j + 1)
	return a + (b - a) * u + (c - a) * v + (a - b - c + d) * u * v

func _fbm(x: float, z: float) -> float:
	return _vn(x, z) * 0.55 + _vn(x * 2.03 + 5.0, z * 2.03) * 0.3 + _vn(x * 4.1, z * 4.1 + 9.0) * 0.15

## signed distance to 1v1's playable rectangle (negative inside)
func _sd_bounds(x: float, z: float) -> float:
	var dx := maxf(maxf(-X - x, 0.0), x - X)
	var dz := maxf(maxf(-Z - z, 0.0), z - Z)
	if dx > 0.0 or dz > 0.0:
		return Vector2(dx, dz).length()
	return maxf(maxf(-X - x, x - X), maxf(-Z - z, z - Z))

func _trail_d(x: float, z: float) -> float:
	var m := 1e9
	for tr in TRAILS + [ValleyDressing.BOAT_PATH]:   # (the boathouse's boardwalk too: no grass through its planks)
		for k in tr.size() - 1:
			var ax: float = tr[k][0]
			var az: float = tr[k][1]
			var dx: float = float(tr[k + 1][0]) - ax
			var dz: float = float(tr[k + 1][1]) - az
			var t := clampf(((x - ax) * dx + (z - az) * dz) / (dx * dx + dz * dz), 0.0, 1.0)
			m = minf(m, Vector2(x - ax - dx * t, z - az - dz * t).length())
	return m

func _in_bld(x: float, z: float) -> bool:
	for r in _bld:
		if r.has_point(Vector2(x, z)):
			return true
	for pd in valley.dressing.pads:   # (4 Dec) and nothing poking up through the launch pads
		var p: Vector3 = pd.p
		if Vector2(x * S - p.x, z * S - p.z).length() < 1.9:
			return true
	return false

func _grassy(x: float, z: float) -> bool:
	return _h(x, z) > 0.05 and not _in_bld(x, z) and not (x > 8.0 and z < -24.0) and (-_sd_bounds(x, z) > 2.5 or _fbm(x / 5.0 + 11.0, z / 5.0) >= 0.5)

func _r() -> float:
	return _rng.randf()

func _ground_detail() -> void:
	# grass tufts: seven leaning blades
	var tuft := _tuft_mesh()
	var xs: Array[Transform3D] = []
	var cols := PackedColorArray()
	var tries := 0
	while xs.size() < 3200 and tries < 3200 * 8:
		tries += 1
		var x := (_r() - 0.5) * 118.0
		var z := (_r() - 0.5) * 98.0
		if not _grassy(x, z):
			continue
		var td := _trail_d(x, z)
		if td < 1.1 or (td > 2.6 and _r() < 0.55):
			continue
		xs.append(_place(x, z, 0.8 + _r() * 0.8, 0.5))
		cols.append(Color(TUFT_COLS[_rng.randi() % 4]))
	tufts = xs.size()
	_multi("Grass", _swaying(tuft, 0.42, 0.07, 0.012, 0.32), xs, cols)
	# wild flowers: a five-petal head on a stem, in little clumps
	xs = []
	cols = PackedColorArray()
	tries = 0
	while xs.size() < 520 and tries < 4000:
		tries += 1
		var x := (_r() - 0.5) * 114.0
		var z := (_r() - 0.5) * 94.0
		if not _grassy(x, z) or _trail_d(x, z) < 1.3:
			continue
		var col := Color(FLOWER_COLS[_rng.randi() % 5])
		var n := 2 + _rng.randi() % 2
		for q in n:
			if xs.size() >= 520:
				break
			xs.append(_place(x + (_r() - 0.5) * 0.35, z + (_r() - 0.5) * 0.35, 0.85 + _r() * 0.45, 0.25))
			cols.append(col)
	flowers = xs.size()
	_multi("Flowers", _swaying(_flower_mesh(), 0.33, 0.05, 0.01, 0.22), xs, cols)
	# pebbles: along the trails, at the cliff foot, a few anywhere
	xs = []
	cols = PackedColorArray()
	tries = 0
	while xs.size() < 900 and tries < 900 * 8:
		tries += 1
		var x := (_r() - 0.5) * 120.0
		var z := (_r() - 0.5) * 100.0
		var e := -_sd_bounds(x, z)
		var td := _trail_d(x, z)
		if _h(x, z) < WY or _in_bld(x, z):
			continue
		if not (e < 3.2 or (td > 0.9 and td < 1.8) or _r() < 0.08):
			continue
		xs.append(_place(x, z, 0.4 + _r() * 1.2, 0.5))
		cols.append(Color(PEBBLE_COLS[_rng.randi() % 3]))
	pebbles = xs.size()
	_multi("Pebbles", _pebble_mesh(), xs, cols)

## the grass's or flowers' mesh with the wind in it (wind.gd), its materials kept for tick_grass
func _swaying(mesh: Mesh, tall: float, amp: float, flutter: float, push: float) -> ArrayMesh:
	var out := Wind.sway_mesh(mesh, tall, amp, flutter, push)
	for s in out.get_surface_count():
		grass_mats.append(out.surface_get_material(s))
	return out

## (collection_game.gd, every frame) the grass and flowers part round whoever is walking through them
func tick_grass(fighters: Array) -> void:
	Wind.walk(grass_mats, fighters)

## an instance on the ground at 1v1's (x, z), tilted a little, turned at random, scaled (all scaled by S)
func _place(x: float, z: float, sc: float, tilt: float) -> Transform3D:
	var b := Basis.from_euler(Vector3((_r() - 0.5) * tilt, _r() * 6.3, (_r() - 0.5) * tilt)).scaled(Vector3.ONE * sc * S)
	return Transform3D(b, Vector3(x * S, valley.height(x * S, z * S) - 0.02 * S, z * S))

func _multi(nm: String, mesh: Mesh, xs: Array[Transform3D], cols: PackedColorArray) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = xs.size()
	for k in xs.size():
		mm.set_instance_transform(k, xs[k])
		mm.set_instance_color(k, cols[k])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = nm
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(mmi)

## one triangle facing n (Godot's front faces wind clockwise; n is set on every corner)
func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, n: Vector3) -> void:
	var g := -(b - a).cross(c - a)
	if g.dot(n) < 0.0:
		var tmp := b
		b = c
		c = tmp
	for p in [a, b, c]:
		st.set_normal(n)
		st.add_vertex(p)

func _mat(col: Color, tinted: bool, two_sided: bool, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	if tinted:
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true
	if two_sided:
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

func _tuft_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 7:
		var a := k / 7.0 * TAU + _r() * 0.5
		var l := 0.22 + _r() * 0.2
		var lean := 0.12 + _r() * 0.14
		var w := 0.035
		var cx := cos(a)
		var cz := sin(a)
		var p0 := Vector3(-cz * w, 0, cx * w)
		var p1 := -p0
		var tip := Vector3(cx * lean, l, cz * lean)
		var n := (p1 - p0).cross(tip - p0).normalized()
		if n.dot(Vector3(cx, 0, cz)) < 0.0:   # facing out and up, so the blades catch the light
			n = -n
		_tri(st, p0, p1, tip, (n + Vector3.UP).normalized())
	st.set_material(_mat(Color.WHITE, true, true, 0.9))
	return st.commit()

func _flower_mesh() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	# the stem: three narrow faces, 0.3 m
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 3:
		var a0 := k / 3.0 * TAU
		var a1 := (k + 1) / 3.0 * TAU
		var b0 := Vector3(cos(a0) * 0.01, 0, sin(a0) * 0.01)
		var b1 := Vector3(cos(a1) * 0.01, 0, sin(a1) * 0.01)
		var t0 := Vector3(cos(a0) * 0.008, 0.3, sin(a0) * 0.008)
		var t1 := Vector3(cos(a1) * 0.008, 0.3, sin(a1) * 0.008)
		var n := Vector3(cos((a0 + a1) * 0.5), 0, sin((a0 + a1) * 0.5))
		_tri(st, b0, b1, t0, n)
		_tri(st, b1, t1, t0, n)
	st.set_material(_mat(Color("#4a8a2c"), false, false, 0.9))
	st.commit(mesh)
	# the head: five petals 0.14 m across, tinted per flower
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 5:
		var a := k / 5.0 * TAU
		var r := 0.075
		var rm := 0.045
		var o := Vector3(0, 0.3, 0)
		var m1 := Vector3(cos(a - 0.38) * rm, 0.31, sin(a - 0.38) * rm)
		var tip := Vector3(cos(a) * r, 0.325, sin(a) * r)
		var m2 := Vector3(cos(a + 0.38) * rm, 0.31, sin(a + 0.38) * rm)
		_tri(st, o, m1, tip, Vector3.UP)
		_tri(st, o, tip, m2, Vector3.UP)
	st.set_material(_mat(Color.WHITE, true, true, 0.6))
	st.commit(mesh)
	# the yellow eye
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_ico(st, Vector3(0, 0.315, 0), 0.022)
	st.set_material(_mat(Color("#f2c230"), false, false, 0.6))
	st.commit(mesh)
	return mesh

func _pebble_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_ico(st, Vector3.ZERO, 0.16)
	st.set_material(_mat(Color.WHITE, true, false, 0.9))
	return st.commit()

## a flat-shaded icosahedron (1v1's pebble)
func _ico(st: SurfaceTool, at: Vector3, r: float) -> void:
	var t := (1.0 + sqrt(5.0)) * 0.5
	var v := [Vector3(-1, t, 0), Vector3(1, t, 0), Vector3(-1, -t, 0), Vector3(1, -t, 0), Vector3(0, -1, t), Vector3(0, 1, t),
		Vector3(0, -1, -t), Vector3(0, 1, -t), Vector3(t, 0, -1), Vector3(t, 0, 1), Vector3(-t, 0, -1), Vector3(-t, 0, 1)]
	var f := [[0, 11, 5], [0, 5, 1], [0, 1, 7], [0, 7, 10], [0, 10, 11], [1, 5, 9], [5, 11, 4], [11, 10, 2], [10, 7, 6], [7, 1, 8],
		[3, 9, 4], [3, 4, 2], [3, 2, 6], [3, 6, 8], [3, 8, 9], [4, 9, 5], [2, 4, 11], [6, 2, 10], [8, 6, 7], [9, 8, 1]]
	for fc in f:
		var a: Vector3 = (v[fc[0]] as Vector3).normalized() * r
		var b: Vector3 = (v[fc[1]] as Vector3).normalized() * r
		var c: Vector3 = (v[fc[2]] as Vector3).normalized() * r
		_tri(st, at + a, at + b, at + c, ((a + b + c) / 3.0).normalized())

# ---------------------------------------------------------------- trees

func _trees(look: Node3D, special: Array) -> void:
	var pivots: Array[Node3D] = []
	for n in look.find_children("*", "Node3D", true, false):
		if not (n is MeshInstance3D) and n.get_child_count() == 1 and n.get_child(0) is MeshInstance3D:
			pivots.append(n)
	var stump_mat := _mat(Color("#6b4426"), false, false, 0.9)
	var cut_mat := _mat(Color("#d9b48a"), false, false, 0.85)
	for sp in special:
		if sp.p != "tree":
			continue
		var box: AABB = sp.box
		var c := box.get_center()
		var piv: Node3D = null
		for p in pivots:
			if Vector2(p.global_position.x - c.x, p.global_position.z - c.z).length() < 0.1:
				piv = p
				break
		var body: StaticBody3D = sp.body
		if piv == null and not pivots.is_empty():
			# 3 of 1v1's 26 trees hadn't loaded when it was exported (an invisible trunk): a copy of another tree, turned
			piv = Node3D.new()
			piv.name = "TreeStandIn"
			var src: Node3D = pivots[(trees.size() * 7) % pivots.size()]
			src.get_parent().add_child(piv)
			piv.global_position = Vector3(c.x, box.position.y, c.z)
			var m := (src.get_child(0) as MeshInstance3D).duplicate() as MeshInstance3D
			piv.add_child(m)
			m.rotate_y(1.7 + trees.size())
			stand_ins += 1
		var tw := box.size.x
		var stump := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = tw * 0.42
		cm.bottom_radius = tw * 0.5
		cm.height = 0.45 * S
		cm.radial_segments = 10
		cm.rings = 1
		cm.material = stump_mat
		stump.mesh = cm
		stump.position = Vector3(c.x, box.position.y + cm.height * 0.5, c.z)
		var top := MeshInstance3D.new()
		var tm := CylinderMesh.new()
		tm.top_radius = tw * 0.42
		tm.bottom_radius = tw * 0.42
		tm.height = 0.01
		tm.radial_segments = 10
		tm.rings = 1
		tm.material = cut_mat
		top.mesh = tm
		top.position.y = cm.height * 0.5 + 0.005
		stump.add_child(top)
		stump.visible = false
		add_child(stump)
		var h := 8.0
		var look_mi: MeshInstance3D = null
		if piv:
			h = (piv.get_child(0) as Node3D).transform.basis.get_scale().y * S
			look_mi = piv.get_child(0) as MeshInstance3D
			if look_mi and look_mi.mesh:   # (8 Dec) it sways in the wind (unit high in its own units, as trees.gd's)
				look_mi.material_override = Wind.tree(look_mi.get_active_material(0))
				trees_swaying += 1
		body.set_meta("tree", trees.size())
		trees.append({"body": body, "cs": body.get_child(0), "piv": piv, "b0": piv.transform if piv else Transform3D(), "stump": stump,
			"h": h, "hp": TREE_HP, "st": 0, "t": 0.0, "ax": Vector3.RIGHT, "back": 0.0, "grow": 1.0, "box": box,
			"look": look_mi, "sway": look_mi.material_override if look_mi else null})

func trees_found() -> int:
	return trees.filter(func(tr): return tr.piv != null).size()

## a shot or swing hitting a trunk (game: collection_game.gd, for the wood chips)
func hit_tree(body: Object, dmg: float, dir: Vector3, game: Node = null) -> void:
	var i := int((body as Node).get_meta("tree", -1))
	if i < 0 or i >= trees.size():
		return
	var tr: Dictionary = trees[i]
	if tr.st != 0:
		return
	tr.hp = float(tr.hp) - dmg
	if float(tr.hp) <= 0.0:
		fell(i, dir, game)

## a blast: trunks in reach fall away from it
func blast(at: Vector3, radius: float, game: Node = null) -> void:
	for i in trees.size():
		var tr: Dictionary = trees[i]
		var c: Vector3 = (tr.box as AABB).get_center()
		if tr.st == 0 and Vector2(c.x - at.x, c.z - at.z).length() < radius and absf(c.y - at.y) < radius + 2.0:
			fell(i, c - at, game)

func fell(i: int, dir: Vector3, game: Node = null) -> void:
	var tr: Dictionary = trees[i]
	var d := Vector3(dir.x, 0, dir.z)
	if d.length() < 0.01:
		d = Vector3(randf() - 0.5, 0, randf() - 0.5)
	d = d.normalized()
	tr.ax = Vector3(d.z, 0, -d.x)   # tips the top towards d
	tr.st = 1
	tr.t = 0.0
	tr.hp = 0.0
	trees_felled += 1
	if tr.look:   # (lying down it would wave about: still till it stands again)
		(tr.look as MeshInstance3D).material_override = null
	(tr.stump as Node3D).visible = true
	(tr.cs as CollisionShape3D).set_deferred("disabled", true)
	var box: AABB = tr.box
	Sfx.play(self, "crate", box.get_center(), 2.0, 0.7, 26.0, 0.08)
	if game and game.has_method("debris"):   # wood chips off the trunk
		game.debris(AABB(box.position + Vector3(0, box.size.y * 0.4, 0), Vector3(box.size.x, box.size.y * 0.4, box.size.z)), Color("#9a6a42"), d, 8)

func _fall_trees(dt: float) -> void:
	for tr in trees:
		var st: int = tr.st
		if st == 0 or st == 4:
			continue
		tr.t = float(tr.t) + dt
		var t: float = tr.t
		var piv: Node3D = tr.piv
		var b0: Transform3D = tr.b0
		var ax: Vector3 = tr.ax
		if st == 1:   # creaks over, faster and faster
			var a := minf(PI * 0.5 * 0.97, 1.25 * t * t * 1.6)
			if piv:
				piv.transform = Transform3D(Basis(ax, a) * b0.basis, b0.origin)
			if a >= PI * 0.5 * 0.97:
				tr.st = 2
				tr.t = 0.0
				var box: AABB = tr.box
				var top: Vector3 = box.get_center() + Basis(ax, a) * Vector3(0, float(tr.h) * 0.55, 0)
				top.y = valley.height(top.x, top.z) + 0.4
				Sfx.play(self, "bush", top, 4.0, 0.8, 30.0, 0.05)
				Sfx.play(self, "land", top, 2.0, 0.6, 26.0, 0.05)
				Effects.dust_puff(self, top, 1.6)
		elif st == 2:   # bounces a little where it lies
			var k := maxf(0.0, 1.0 - t * 3.0)
			if piv:
				piv.transform = Transform3D(Basis(ax, PI * 0.5 * 0.97 + sin(t * 14.0) * 0.04 * k) * b0.basis, b0.origin)
			if t > 4.5:
				tr.st = 3
				tr.t = 0.0
		elif st == 3:   # sinks away
			if piv:
				piv.position.y = b0.origin.y - t * 1.4
			if t > 1.4:
				if piv:
					piv.visible = false
				tr.st = 4
				tr.back = TREE_BACK
		elif st == 5:   # growing back
			tr.grow = minf(1.0, float(tr.grow) + dt * 3.0)
			if piv:
				piv.transform = Transform3D(b0.basis.scaled(Vector3.ONE * maxf(0.01, ease(float(tr.grow), 0.4))), b0.origin)
			if float(tr.grow) >= 1.0:
				tr.st = 0

## (collection_game.gd, every frame) a felled tree grows back once its 40 s are up and nobody is standing there
func tick_trees(dt: float, fighters: Array) -> void:
	for tr in trees:
		if tr.st != 4:
			continue
		tr.back = float(tr.back) - dt
		if float(tr.back) > 0.0:
			continue
		var box: AABB = tr.box
		var clear := true
		for f in fighters:
			if f.alive and box.grow(1.0).has_point(f.global_position + Vector3.UP * 0.5):
				clear = false
				break
		if not clear:
			tr.back = 1.0
			continue
		_stand(tr, false)

func _stand(tr: Dictionary, now: bool) -> void:
	tr.hp = TREE_HP
	tr.back = 0.0
	tr.st = 0 if now else 5
	tr.grow = 1.0 if now else 0.0
	(tr.stump as Node3D).visible = false
	(tr.cs as CollisionShape3D).set_deferred("disabled", false)
	if tr.look:
		(tr.look as MeshInstance3D).material_override = tr.sway
	var piv: Node3D = tr.piv
	if piv:
		piv.visible = true
		var b0: Transform3D = tr.b0
		piv.transform = b0 if now else Transform3D(b0.basis.scaled(Vector3.ONE * 0.01), b0.origin)

## the countdown: every tree stands again
func reset_trees() -> void:
	for tr in trees:
		if tr.st != 0:
			_stand(tr, true)

# ---------------------------------------------------------------- window glass

## the panes' colliders become glass (collection_game.gd hit_world breaks them); their looks, found in the export by
## where they stand, hide when they break
func _glass(look: Node3D, special: Array) -> void:
	var meshes: Array[MeshInstance3D] = []
	for n in look.find_children("*", "MeshInstance3D", true, false):
		var m := (n as MeshInstance3D).get_active_material(0) as BaseMaterial3D
		if m and m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED and m.albedo_color.a < 0.3 and m.albedo_color.b > 0.9:
			meshes.append(n)
	for sp in special:
		if sp.p != "glass":
			continue
		var box: AABB = sp.box
		var body: StaticBody3D = sp.body
		var key := GLASS_KEY + panes
		body.set_meta("glass", true)
		body.set_meta("index", key)
		panes += 1
		for mi in meshes:
			var g: AABB = mi.global_transform * mi.get_aabb()
			if g.get_center().distance_to(box.get_center()) < 0.15:
				level.box_nodes[key] = mi
				panes_found += 1
				break
