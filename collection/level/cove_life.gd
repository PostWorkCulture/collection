extends Node3D
## Lighthouse Cove's small life (plan_lighthouse_cove.md, phase 6): crabs on the beach and round the rock pools. They
## pick their way sideways from one spot to the next near their home, stop, wave a claw, and scuttle off fast to the
## side when anyone comes near. A look only: nothing solid, nothing to shoot, the bots don't see them. One MultiMesh
## (one draw call for all of them); the script moves about a dozen transforms a frame.
## (The gulls over the bay are level/wildlife.gd's birds in gull colours; the bell buoy rings from cove.gd.)

const Wind := preload("res://level/wind.gd")

const N := 12
const WALK := 0.9          # m/s picking their way
const RUN := 3.4           # m/s off out of the way
const SHY := 3.6           # metres: closer than this and a crab runs
const SIZE := 1.25         # cartoon big (the mesh is 0.42 m across the shell)

var site: Node3D
var crabs: Array = []      # [{home, p, to, wait, yaw, run, t}]
var runs := 0              # (the checks) how many times one ran off
var _mm: MultiMesh
var _rng := RandomNumberGenerator.new()
var _t := 0.0

func build(s: Node3D, homes: Array) -> void:
	site = s
	name = "CoveLife"
	_rng.seed = 41
	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.mesh = _crab_mesh()
	_mm.instance_count = N
	var mi := MultiMeshInstance3D.new()
	mi.name = "Crabs"
	mi.multimesh = _mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(mi)
	for i in N:
		var h: Vector3 = homes[i % homes.size()]
		var p := h + Vector3(_rng.randf_range(-2.5, 2.5), 0, _rng.randf_range(-2.0, 2.0))
		crabs.append({"home": h, "p": _ground(p), "to": _ground(p), "wait": _rng.randf_range(0.0, 3.0), "yaw": _rng.randf() * TAU,
				"run": false, "t": _rng.randf() * 10.0})
	_place_all()

## (phase 8) the clifftop meadow and the dunes: grass tufts, wild flowers (thrift, campion, trefoil, scabious) and
## tall marram grass on the dunes, all swaying in wind.gd's gusts and parting round whoever runs through. Look only,
## three MultiMeshes. Only on open grass: not under or in anything solid (the kit's boxes, `solid`), not by a shop.
const TUFT_COLS := ["#6fa63c", "#82b84a", "#5d9434", "#93c057"]
const FLOWER_COLS := ["#f29ac2", "#f4f1e6", "#f2c230", "#a98be0", "#f29ac2"]
const MARRAM_COLS := ["#c9c27a", "#b5b56a", "#a9b763"]
var tufts := 0
var flowers := 0
var marram := 0
var _grass_mats: Array = []

const TILE := 32.0   # the meadow's tiles (m)
var grass_tiles := 0

func meadow(solid: Array[AABB], shops: Array, light: Vector3, hx: float, hz: float) -> void:
	# the 1 m cells something solid stands in at ground level
	var blocked := {}
	for b in solid:
		var x0 := floori(b.position.x - 0.4)
		var x1 := floori(b.end.x + 0.4)
		var z0 := floori(b.position.z - 0.4)
		var z1 := floori(b.end.z + 0.4)
		if (x1 - x0) * (z1 - z0) > 4000:
			continue
		for i in range(x0, x1 + 1):
			for j in range(z0, z1 + 1):
				var h := float(site.call("height", i + 0.5, j + 0.5))
				if b.position.y < h + 1.2 and b.end.y > h - 0.6:
					blocked[Vector2i(i, j)] = true
	var open := func(x: float, z: float) -> float:   # 1 grass, 0.5 the dunes' grassy tops, 0 neither
		if blocked.has(Vector2i(floori(x), floori(z))):
			return 0.0
		if Vector2(x - light.x, z - light.z).length() < 7.5:
			return 0.0
		for s in shops:
			var sp: Vector3 = s[0]
			if Vector2(x - sp.x, z - sp.z).length() < 3.2:
				return 0.0
		var h := float(site.call("height", x, z))
		if absf(float(site.call("height", x + 0.6, z)) - h) > 0.45 or absf(float(site.call("height", x, z + 0.6)) - h) > 0.45:
			return 0.0
		var k: Color = site.call("_ground_kind", Vector3(x, h, z))
		if k.r > 0.9:
			return 1.0
		return 0.5 if k.r > 0.4 and k.g > 0.3 else 0.0
	var tuft_xs: Array[Transform3D] = []
	var tuft_cols := PackedColorArray()
	var mar_xs: Array[Transform3D] = []
	var mar_cols := PackedColorArray()
	var tries := 0
	while tuft_xs.size() < 9000 and tries < 80000:
		tries += 1
		var x := _rng.randf_range(-hx, hx)
		var z := _rng.randf_range(-hz - 12.0, hz)
		var o: float = open.call(x, z)
		if o == 1.0:
			tuft_xs.append(_lay(x, z, 0.8 + _rng.randf() * 0.9, 0.5))
			tuft_cols.append(Color(TUFT_COLS[_rng.randi() % 4]))
		elif o == 0.5 and mar_xs.size() < 700:
			for q in 3:   # (marram grows in clumps)
				mar_xs.append(_lay(x + _rng.randf_range(-0.4, 0.4), z + _rng.randf_range(-0.4, 0.4), 1.0 + _rng.randf() * 0.7, 0.35))
				mar_cols.append(Color(MARRAM_COLS[_rng.randi() % 3]))
	tufts = tuft_xs.size()
	marram = mar_xs.size()
	_multi("Grass", Wind.sway_mesh(_tuft_mesh(7, 0.22, 0.2, 0.035), 0.42, 0.07, 0.012, 0.32), tuft_xs, tuft_cols)
	_multi("Marram", Wind.sway_mesh(_tuft_mesh(9, 0.5, 0.3, 0.025), 0.8, 0.16, 0.02, 0.4), mar_xs, mar_cols)
	var fl_xs: Array[Transform3D] = []
	var fl_cols := PackedColorArray()
	tries = 0
	while fl_xs.size() < 1700 and tries < 16000:
		tries += 1
		var x := _rng.randf_range(-hx, hx)
		var z := _rng.randf_range(-hz - 12.0, hz)
		if open.call(x, z) != 1.0:
			continue
		var col := Color(FLOWER_COLS[_rng.randi() % FLOWER_COLS.size()])
		for q in 2 + _rng.randi() % 3:
			fl_xs.append(_lay(x + _rng.randf_range(-0.3, 0.3), z + _rng.randf_range(-0.3, 0.3), 1.15 + _rng.randf() * 0.6, 0.25))
			fl_cols.append(col)
	flowers = fl_xs.size()
	_multi("Flowers", Wind.sway_mesh(_flower_mesh(), 0.33, 0.05, 0.01, 0.22), fl_xs, fl_cols)

func _lay(x: float, z: float, sc: float, tilt: float) -> Transform3D:
	var b := Basis.from_euler(Vector3((_rng.randf() - 0.5) * tilt, _rng.randf() * TAU, (_rng.randf() - 0.5) * tilt)).scaled(Vector3.ONE * sc)
	return Transform3D(b, Vector3(x, float(site.call("height", x, z)) - 0.02, z))

func _multi(nm: String, mesh: Mesh, xs: Array[Transform3D], cols: PackedColorArray) -> void:
	for s in mesh.get_surface_count():
		_grass_mats.append(mesh.surface_get_material(s))
	# (the review, 10 Dec) in 32 m tiles, not one sheet over the whole map: each tile is culled off screen and past its
	# draw distance on its own, so only the grass round you and in view is drawn
	var tiles := {}
	for k in xs.size():
		var key := Vector2i(floori(xs[k].origin.x / TILE), floori(xs[k].origin.z / TILE))
		if not tiles.has(key):
			tiles[key] = []
		(tiles[key] as Array).append(k)
	for key in tiles:
		var ks: Array = tiles[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = mesh
		mm.instance_count = ks.size()
		for n in ks.size():
			mm.set_instance_transform(n, xs[ks[n]])
			mm.set_instance_color(n, cols[ks[n]])
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "%s_%d_%d" % [nm, key.x, key.y]
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		mmi.visibility_range_end = 75.0
		mmi.visibility_range_end_margin = 10.0
		mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		add_child(mmi)
		grass_tiles += 1

func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, n: Vector3) -> void:
	if (-(b - a).cross(c - a)).dot(n) < 0.0:
		var t := b
		b = c
		c = t
	for p in [a, b, c]:
		st.set_normal(n)
		st.add_vertex(p)

func _vmat(col: Color, tinted: bool, two_sided: bool, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	if tinted:
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true
	if two_sided:
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

## a tuft: n leaning blades l (+ up to dl) long, w wide at the foot
func _tuft_mesh(n: int, l: float, dl: float, w: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in n:
		var a := k / float(n) * TAU + _rng.randf() * 0.5
		var lk := l + _rng.randf() * dl
		var lean := 0.12 + _rng.randf() * 0.14
		var cx := cos(a)
		var cz := sin(a)
		var p0 := Vector3(-cz * w, 0, cx * w)
		var tip := Vector3(cx * lean, lk, cz * lean)
		var nn := ((-p0) - p0).cross(tip - p0).normalized()
		if nn.dot(Vector3(cx, 0, cz)) < 0.0:
			nn = -nn
		_tri(st, p0, -p0, tip, (nn + Vector3.UP).normalized())
	st.set_material(_vmat(Color.WHITE, true, true, 0.9))
	return st.commit()

## a wild flower: a stem, five petals tinted per flower, a yellow eye
func _flower_mesh() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 3:
		var a0 := k / 3.0 * TAU
		var a1 := (k + 1) / 3.0 * TAU
		var b0 := Vector3(cos(a0) * 0.01, 0, sin(a0) * 0.01)
		var b1 := Vector3(cos(a1) * 0.01, 0, sin(a1) * 0.01)
		var t0 := Vector3(cos(a0) * 0.008, 0.3, sin(a0) * 0.008)
		var t1 := Vector3(cos(a1) * 0.008, 0.3, sin(a1) * 0.008)
		var nn := Vector3(cos((a0 + a1) * 0.5), 0, sin((a0 + a1) * 0.5))
		_tri(st, b0, b1, t0, nn)
		_tri(st, b1, t1, t0, nn)
	st.set_material(_vmat(Color("#4a8a2c"), false, false, 0.9))
	st.commit(mesh)
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 5:
		var a := k / 5.0 * TAU
		var o := Vector3(0, 0.3, 0)
		var m1 := Vector3(cos(a - 0.38) * 0.045, 0.31, sin(a - 0.38) * 0.045)
		var tip := Vector3(cos(a) * 0.075, 0.325, sin(a) * 0.075)
		var m2 := Vector3(cos(a + 0.38) * 0.045, 0.31, sin(a + 0.38) * 0.045)
		_tri(st, o, m1, tip, Vector3.UP)
		_tri(st, o, tip, m2, Vector3.UP)
	st.set_material(_vmat(Color.WHITE, true, true, 0.6))
	st.commit(mesh)
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var eye := SphereMesh.new()
	eye.radius = 0.022
	eye.height = 0.044
	eye.radial_segments = 6
	eye.rings = 3
	st.append_from(eye, 0, Transform3D(Basis(), Vector3(0, 0.315, 0)))
	st.set_material(_vmat(Color("#f2c230"), false, false, 0.6))
	st.commit(mesh)
	return mesh

func _ground(p: Vector3) -> Vector3:
	return Vector3(p.x, float(site.call("height", p.x, p.z)) + 0.02, p.z)

## (cove.gd tick) who's about: a crab runs from anyone close
func tick(dt: float, fighters: Array) -> void:
	_t += dt
	if not _grass_mats.is_empty():
		Wind.walk(_grass_mats, fighters)
	for c in crabs:
		var p: Vector3 = c.p
		if not c.run:
			for f in fighters:
				var fp: Vector3 = (f as Node3D).global_position
				if absf(fp.y - p.y) < 2.0 and Vector2(fp.x - p.x, fp.z - p.z).length() < SHY:
					var away := Vector3(p.x - fp.x, 0, p.z - fp.z).normalized()
					var side := Vector3(-away.z, 0, away.x) * (1.0 if _rng.randf() < 0.5 else -1.0)
					c.to = _ground(p + (away * 3.0 + side * 1.5))
					c.run = true
					c.wait = 0.0
					runs += 1
					break
		if c.wait > 0.0:
			c.wait -= dt
			continue
		var to: Vector3 = c.to
		var d := Vector3(to.x - p.x, 0, to.z - p.z)
		var step := (RUN if c.run else WALK) * dt
		if d.length() <= step:
			c.p = to
			c.run = false
			c.wait = _rng.randf_range(1.0, 4.5)
			var h: Vector3 = c.home
			c.to = _ground(h + Vector3(_rng.randf_range(-3.0, 3.0), 0, _rng.randf_range(-2.5, 2.5)))
			continue
		var dir := d.normalized()
		c.p = _ground(p + dir * step)
		# crabs go sideways: the shell's side (local x) turns to face the way it's going
		var want := atan2(dir.x, dir.z) - PI / 2.0
		c.yaw = lerp_angle(float(c.yaw), want, minf(1.0, dt * 8.0))
		c.t = float(c.t) + dt * (3.0 if c.run else 1.0)
	_place_all()

func _place_all() -> void:
	var sea := float(site.get("level_y")) if site.get("level_y") != null else -100.0
	for i in crabs.size():
		var c: Dictionary = crabs[i]
		if (c.p as Vector3).y < sea - 0.05:   # (the review, 10 Dec: under the tide a crab is tucked away in its pool, not walking the sea floor)
			_mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * 0.001), c.p as Vector3))
			continue
		var moving := float(c.wait) <= 0.0
		var t: float = c.t
		var bob := (absf(sin(t * 14.0)) * 0.03 if moving else 0.0)
		var roll := sin(t * 14.0) * 0.08 if moving else 0.0
		var b := Basis(Vector3.UP, float(c.yaw)) * Basis(Vector3.FORWARD, roll)
		_mm.set_instance_transform(i, Transform3D(b.scaled(Vector3.ONE * SIZE), (c.p as Vector3) + Vector3.UP * bob))

## the crab: a rounded shell (a squashed box with its corners cut in), two big claws held up in front, four legs a
## side, two eyes on stalks; coral red shell, darker legs, black eyes
func _crab_mesh() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var parts := {
		"#e5553f": [[Vector3(0, 0.1, 0), Vector3(0.42, 0.13, 0.32)], [Vector3(0, 0.15, 0), Vector3(0.34, 0.08, 0.26)],
				[Vector3(-0.2, 0.15, -0.24), Vector3(0.12, 0.1, 0.14)], [Vector3(0.2, 0.15, -0.24), Vector3(0.12, 0.1, 0.14)],
				[Vector3(-0.17, 0.13, -0.16), Vector3(0.05, 0.05, 0.12)], [Vector3(0.17, 0.13, -0.16), Vector3(0.05, 0.05, 0.12)]],
		"#b03a2e": [],
		"#16181c": [[Vector3(-0.07, 0.24, -0.13), Vector3(0.05, 0.05, 0.05)], [Vector3(0.07, 0.24, -0.13), Vector3(0.05, 0.05, 0.05)]],
	}
	for s in [-1.0, 1.0]:
		for k in 4:
			var z := -0.09 + k * 0.07
			(parts["#b03a2e"] as Array).append([Vector3(s * 0.26, 0.06, z), Vector3(0.14, 0.03, 0.03)])
			(parts["#b03a2e"] as Array).append([Vector3(s * 0.34, 0.03, z), Vector3(0.03, 0.07, 0.03)])
		(parts["#b03a2e"] as Array).append([Vector3(s * 0.07, 0.19, -0.13), Vector3(0.02, 0.08, 0.02)])
	for col in parts:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for b in parts[col]:
			# (rounded: each part a squashed ball, the legs thin rods; no square blocks)
			var sz: Vector3 = b[1]
			var bm: Mesh
			if col == "#b03a2e":
				var cy := CylinderMesh.new()
				cy.top_radius = 0.5
				cy.bottom_radius = 0.5
				cy.height = 1.0
				cy.radial_segments = 6
				cy.rings = 1
				bm = cy
				# (a rod along its longest side)
				var bs := Basis().scaled(Vector3(minf(sz.y, sz.z), maxf(sz.x, maxf(sz.y, sz.z)), minf(sz.x, sz.z)))
				if sz.x > sz.y and sz.x > sz.z:
					bs = Basis(Vector3.FORWARD, PI / 2.0) * Basis().scaled(Vector3(sz.y, sz.x, sz.z))
				st.append_from(bm, 0, Transform3D(bs, b[0]))
				continue
			var sp := SphereMesh.new()
			sp.radius = 0.5
			sp.height = 1.0
			sp.radial_segments = 12
			sp.rings = 6
			st.append_from(sp, 0, Transform3D(Basis().scaled(sz), b[0]))
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(String(col))
		m.roughness = 0.45 if col == "#16181c" else 0.6
		st.set_material(m)
		st.commit(mesh)
	return mesh
