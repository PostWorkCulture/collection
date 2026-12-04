extends RefCounted
## Cartoon trees for both maps (Pete, 4 Dec: both maps should feel like part of the same game). Built in code in the
## Valley's own style (1v1's chunky trees: a flared warm-brown trunk under a canopy of big faceted lumps, and pines of
## stacked cones), in the palette's colours (level/palette.gd), so the Mansion's estate and the Valley's horizon share
## one kind of tree. Three kinds, each a unit-high mesh with a few seeded variants:
## - "broad": a round leafy tree, about as wide as it is tall
## - "pine": three stacked cones, like the Valley's
## - "tall": a narrow column of lumps (a cartoon poplar or cypress), for avenues
## Colours are per point (sRGB): lighter on top, darker underneath, so a canopy reads round from any side even where
## the sun doesn't reach it. Forests are MultiMeshes (one draw per variant); a few single trees can cast shadows.

const Palette := preload("res://level/palette.gd")

const TRUNK := Color("#8a5a36")   # between the palette's two woods: the Valley's warm trunks
const VARIANTS := 3

static var _meshes := {}          # "kind:variant" -> ArrayMesh
static var _mat: StandardMaterial3D

static func material() -> StandardMaterial3D:
	if _mat == null:
		_mat = StandardMaterial3D.new()
		_mat.vertex_color_use_as_albedo = true
		_mat.vertex_color_is_srgb = true
		_mat.roughness = 0.85
		_mat.metallic_specular = 0.25
		_mat.cull_mode = BaseMaterial3D.CULL_DISABLED   # (closed shapes: no back face shows; the facets' winding needn't match)
	return _mat

## a unit-high tree mesh of `kind` ("broad", "pine", "tall"), variant 0..VARIANTS-1
static func mesh(kind: String, variant: int) -> ArrayMesh:
	var key := "%s:%d" % [kind, variant % VARIANTS]
	if _meshes.has(key):
		return _meshes[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(key) & 0x7fffffff
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	match kind:
		"pine":
			_trunk(st, rng, 0.0, 0.3, 0.06, 0.035, 0)
			var layers := [[0.16, 0.6, 0.32], [0.38, 0.82, 0.25], [0.6, 1.0, 0.17]]
			for k in layers.size():
				var t: Array = layers[k]
				_cone(st, rng, float(t[0]), float(t[1]), float(t[2]) * rng.randf_range(0.92, 1.08), Palette.PINE, 9)
		"tall":
			_trunk(st, rng, 0.0, 0.2, 0.05, 0.035, 0)
			var y := 0.24
			var r := 0.17
			while y < 0.9:
				_lump(st, rng, Vector3(rng.randf_range(-0.02, 0.02), y, rng.randf_range(-0.02, 0.02)), Vector3(r, r * 1.35, r), Palette.LEAF.darkened(0.12))
				y += r * 1.15
				r *= 0.86
		_:
			# a short, stout, flared trunk (the Valley's), the canopy hanging low over it: not a bare pole
			_trunk(st, rng, 0.0, 0.42, 0.1, 0.065, 4)
			var top := Vector3(0, 0.62, 0)
			var fork := Vector3(0, 0.36, 0)
			var b0 := rng.randf() * TAU
			for i in 3:   # branches forking up into the canopy
				var a := b0 + TAU * float(i) / 3.0 + rng.randf_range(-0.3, 0.3)
				_limb(st, fork, top + Vector3(cos(a) * 0.18, rng.randf_range(-0.06, 0.0), sin(a) * 0.18), 0.045, 0.022)
			_lump(st, rng, top + Vector3(0, 0.04, 0), Vector3(0.28, 0.23, 0.28), Palette.LEAF)
			var n := rng.randi_range(5, 6)
			var a0 := rng.randf() * TAU
			for i in n:
				var a := a0 + TAU * float(i) / float(n) + rng.randf_range(-0.25, 0.25)
				var d := rng.randf_range(0.18, 0.24)
				var rr := rng.randf_range(0.17, 0.22)
				_lump(st, rng, top + Vector3(cos(a) * d, rng.randf_range(-0.1, 0.03), sin(a) * d), Vector3(rr, rr * 0.85, rr), Palette.LEAF)
			_lump(st, rng, top + Vector3(rng.randf_range(-0.05, 0.05), 0.2, rng.randf_range(-0.05, 0.05)), Vector3(0.18, 0.15, 0.18), Palette.LEAF)
	var m := st.commit()
	m.surface_set_material(0, material())
	_meshes[key] = m
	return m

## one tree `h` m tall at `pos`, turned `turn` degrees; casts a shadow if asked
static func plant(parent: Node3D, kind: String, variant: int, pos: Vector3, h: float, turn: float, shadow: bool) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh(kind, variant)
	mi.name = "Tree_" + kind
	parent.add_child(mi)
	mi.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(turn)).scaled(Vector3(h, h, h)), pos)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	return mi

## many trees, no shadows: `trees` is an Array of [kind, pos, h, turn]; one MultiMesh per kind and variant, each tree
## a touch lighter or darker than the next
static func forest(parent: Node3D, trees: Array, rng: RandomNumberGenerator, name := "Trees") -> int:
	var groups := {}
	for t in trees:
		var key := "%s:%d" % [String(t[0]), rng.randi() % VARIANTS]
		if not groups.has(key):
			groups[key] = []
		var h: float = t[2]
		var b := Basis(Vector3.UP, deg_to_rad(float(t[3]))).scaled(Vector3(h * rng.randf_range(0.9, 1.1), h, h * rng.randf_range(0.9, 1.1)))
		groups[key].append([Transform3D(b, t[1]), rng.randf_range(0.88, 1.08)])
	for key in groups:
		var bits := String(key).split(":")
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = mesh(bits[0], int(bits[1]))
		var list: Array = groups[key]
		mm.instance_count = list.size()
		for i in list.size():
			mm.set_instance_transform(i, list[i][0])
			var s: float = list[i][1]
			mm.set_instance_color(i, Color(s, s, s))
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "%s_%s" % [name, String(key).replace(":", "_")]
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		parent.add_child(mmi)
	return trees.size()

# ---------------------------------------------------------------- pieces (all flat-faceted, colours per point)

## light from above: tops lighter, undersides darker (a cartoon's baked roundness)
static func _shade(c: Color, ny: float) -> Color:
	var k := 0.72 + 0.38 * (ny * 0.5 + 0.5)
	return Color(minf(c.r * k, 1.0), minf(c.g * k, 1.0), minf(c.b * k, 1.0))

## one flat facet; `inside` is a point inside the shape, so its normal always faces out
static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, col: Color, inside: Vector3) -> void:
	var n := (c - a).cross(b - a).normalized()
	if n.dot((a + b + c) / 3.0 - inside) < 0.0:
		n = -n
	var cc := _shade(col, n.y)
	for v in [a, b, c]:
		st.set_normal(n)
		st.set_color(cc)
		st.add_vertex(v)

## a lumpy faceted ball: an icosahedron split once, each point pushed in or out a little
static func _lump(st: SurfaceTool, rng: RandomNumberGenerator, c: Vector3, r: Vector3, col: Color) -> void:
	var t := (1.0 + sqrt(5.0)) / 2.0
	var v: Array[Vector3] = [Vector3(-1, t, 0), Vector3(1, t, 0), Vector3(-1, -t, 0), Vector3(1, -t, 0), Vector3(0, -1, t), Vector3(0, 1, t),
		Vector3(0, -1, -t), Vector3(0, 1, -t), Vector3(t, 0, -1), Vector3(t, 0, 1), Vector3(-t, 0, -1), Vector3(-t, 0, 1)]
	var f := [[0, 11, 5], [0, 5, 1], [0, 1, 7], [0, 7, 10], [0, 10, 11], [1, 5, 9], [5, 11, 4], [11, 10, 2], [10, 7, 6], [7, 1, 8],
		[3, 9, 4], [3, 4, 2], [3, 2, 6], [3, 6, 8], [3, 8, 9], [4, 9, 5], [2, 4, 11], [6, 2, 10], [8, 6, 7], [9, 8, 1]]
	for i in v.size():
		v[i] = v[i].normalized()
	var mids := {}
	var faces: Array = []
	for tri in f:
		var m: Array = []
		for k in 3:
			var a: int = tri[k]
			var b: int = tri[(k + 1) % 3]
			var key := mini(a, b) * 100 + maxi(a, b)
			if not mids.has(key):
				v.append(((v[a] + v[b]) * 0.5).normalized())
				mids[key] = v.size() - 1
			m.append(mids[key])
		faces.append_array([[tri[0], m[0], m[2]], [tri[1], m[1], m[0]], [tri[2], m[2], m[1]], [m[0], m[1], m[2]]])
	var p: Array[Vector3] = []
	for q in v:
		var j := rng.randf_range(0.88, 1.1)
		p.append(c + Vector3(q.x * r.x, q.y * r.y, q.z * r.z) * j)
	var tint := col.lerp(Color.WHITE if rng.randf() < 0.5 else Color.BLACK, rng.randf_range(0.0, 0.06))
	for tri in faces:   # soft facets: each point's normal mostly the ball's own, a little the facet's
		var a: Vector3 = p[tri[0]]
		var b: Vector3 = p[tri[1]]
		var cc: Vector3 = p[tri[2]]
		var fn := (cc - a).cross(b - a).normalized()
		if fn.dot((a + b + cc) / 3.0 - c) < 0.0:
			fn = -fn
		for q in [a, b, cc]:
			var sn := Vector3((q.x - c.x) / r.x, (q.y - c.y) / r.y, (q.z - c.z) / r.z).normalized()
			var nn := sn.lerp(fn, 0.35).normalized()
			st.set_normal(nn)
			st.set_color(_shade(tint, nn.y))
			st.add_vertex(q)

## a cone from y0 to y1, base radius rad, `n` sides, its rim a little ragged
static func _cone(st: SurfaceTool, rng: RandomNumberGenerator, y0: float, y1: float, rad: float, col: Color, n: int) -> void:
	var rim: Array[Vector3] = []
	for i in n:
		var a := TAU * float(i) / float(n)
		var r := rad * rng.randf_range(0.9, 1.08)
		rim.append(Vector3(cos(a) * r, y0 + rng.randf_range(-0.015, 0.015), sin(a) * r))
	var top := Vector3(rng.randf_range(-0.01, 0.01), y1, rng.randf_range(-0.01, 0.01))
	var mid := Vector3(0, y0 + (y1 - y0) * 0.12, 0)
	for i in n:
		var p0 := rim[i]
		var p1 := rim[(i + 1) % n]
		var inside := Vector3(0, y0 + (y1 - y0) * 0.3, 0)
		_tri(st, p0, top, p1, col, inside)
		_tri(st, p0, p1, mid, col.darkened(0.25), Vector3(0, y1, 0))

## a branch: a 5-sided tapered rod from a to b
static func _limb(st: SurfaceTool, a: Vector3, b: Vector3, r0: float, r1: float) -> void:
	var d := (b - a).normalized()
	var u := d.cross(Vector3.FORWARD if absf(d.z) < 0.9 else Vector3.RIGHT).normalized()
	var w := d.cross(u)
	var n := 5
	for i in n:
		var a0 := TAU * float(i) / float(n)
		var a1 := TAU * float(i + 1) / float(n)
		var o0 := u * cos(a0) + w * sin(a0)
		var o1 := u * cos(a1) + w * sin(a1)
		var mid := (a + b) * 0.5
		_tri(st, a + o0 * r0, b + o0 * r1, b + o1 * r1, TRUNK, mid)
		_tri(st, a + o0 * r0, b + o1 * r1, a + o1 * r0, TRUNK, mid)

## a tapered trunk from y0 to y1 with `roots` buttresses flaring out at the foot
static func _trunk(st: SurfaceTool, rng: RandomNumberGenerator, y0: float, y1: float, r0: float, r1: float, roots: int) -> void:
	var n := 7
	var rings: Array = []
	for k in 4:
		var f := float(k) / 3.0
		var y := lerpf(y0, y1, f)
		var r := lerpf(r0, r1, f)
		var ring: Array[Vector3] = []
		for i in n:
			var a := TAU * float(i) / float(n)
			var rr := r
			if k == 0 and roots > 0:
				rr *= 1.0 + 0.7 * pow(maxf(cos(a * float(roots) * 0.5), 0.0), 3.0)
			ring.append(Vector3(cos(a) * rr + rng.randf_range(-0.006, 0.006), y, sin(a) * rr))
		rings.append(ring)
	for k in 3:
		var lo: Array[Vector3] = rings[k]
		var hi: Array[Vector3] = rings[k + 1]
		for i in n:
			var j := (i + 1) % n
			var axis := Vector3(0, (lo[i].y + hi[i].y) * 0.5, 0)
			_tri(st, lo[i], hi[i], hi[j], TRUNK, axis)
			_tri(st, lo[i], hi[j], lo[j], TRUNK, axis)
