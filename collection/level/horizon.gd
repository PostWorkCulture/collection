extends RefCounted
## Far scenery for both maps (visual review 3 Dec, part B): a ring of hills or mountains round the horizon, and plain
## ground out to them. No colliders, no shadows, no bounce light.
## The ring is unshaded: lit by the sun its far rows came out near white whatever their colour, so its colours are the
## final ones (sRGB, like the sky's own), from `near` on the inside row to `far` (a shade under the sky's horizon) on
## the outside, with a little shading from the sun's direction worked out here.

const TO_SUN_DEG := Vector3(-48.0, 35.0, 0.0)   # main.gd's sun

## radii (m) and lifts (m) per row, inside out; noise `freq` round the ring; above `snow_y` (m) the rows go pale
static func ring(root: Node3D, rng: RandomNumberGenerator, radii: Array, lift: Array, near: Color, far: Color, freq: float = 2.2, snow_y: float = INF) -> MeshInstance3D:
	var fn := FastNoiseLite.new()
	fn.seed = rng.randi()
	fn.frequency = freq
	var to_sun := Basis.from_euler(TO_SUN_DEG * PI / 180.0).z
	var seg := 160
	var grid: Array = []
	var last := radii.size() - 1
	for ri in radii.size():
		var row: Array = []
		for si in seg + 1:
			var a := TAU * float(si % seg) / float(seg)
			var dir := Vector2(cos(a), sin(a))
			var nz := fn.get_noise_2d(dir.x * (1.0 + ri * 0.35), dir.y * (1.0 + ri * 0.35)) * 0.5 + 0.5
			var h: float = float(lift[ri]) * (0.45 + 0.75 * nz)
			var r: float = float(radii[ri]) * (1.0 + (nz - 0.5) * 0.08)
			var c := near.lerp(far, pow(float(ri) / float(last), 0.8))
			if h > snow_y:
				c = c.lerp(Color(0.86, 0.89, 0.93), clampf((h - snow_y) / 40.0, 0.0, 0.8))
			row.append([Vector3(dir.x * r, h - 0.1, dir.y * r), c])
		grid.append(row)
	for ri in radii.size():   # sun shading from the slope across and along the ring
		for si in seg + 1:
			var across: Vector3 = grid[mini(ri + 1, last)][si][0] - grid[maxi(ri - 1, 0)][si][0]
			var along: Vector3 = grid[ri][(si + 1) % seg][0] - grid[ri][(si - 1 + seg) % seg][0]
			var nrm := across.cross(along).normalized()
			if nrm.y < 0.0:
				nrm = -nrm
			var lit := 0.82 + 0.3 * clampf(nrm.dot(to_sun), 0.0, 1.0)
			var c: Color = grid[ri][si][1]
			grid[ri][si][1] = Color(minf(c.r * lit, 1.0), minf(c.g * lit, 1.0), minf(c.b * lit, 1.0))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ri in last:
		for si in seg:
			var q := [grid[ri][si], grid[ri][si + 1], grid[ri + 1][si + 1], grid[ri + 1][si]]
			for k in [0, 2, 1, 0, 3, 2]:
				st.set_color(q[k][1])
				st.add_vertex(q[k][0])
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.disable_fog = true
	var mi := MeshInstance3D.new()
	mi.name = "HorizonRing"
	mi.mesh = st.commit()
	mi.material_override = m
	_quiet(mi)
	root.add_child(mi)
	return mi

## flat ground `size` m across at height y: a soft mottle of the given colours (sRGB), `blot` m across
static func ground(root: Node3D, size: float, y: float, cols: Array, blot: float) -> MeshInstance3D:
	var nt := NoiseTexture2D.new()
	nt.width = 256
	nt.height = 256
	nt.seamless = true
	var fn := FastNoiseLite.new()
	fn.frequency = 0.02
	fn.fractal_octaves = 4
	nt.noise = fn
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 1.0])
	ramp.colors = PackedColorArray([cols[0], cols[cols.size() - 1]])
	for k in range(1, cols.size() - 1):
		ramp.add_point(float(k) / float(cols.size() - 1), cols[k])
	nt.color_ramp = ramp
	var m := StandardMaterial3D.new()
	m.albedo_texture = nt
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE / blot
	m.roughness = 1.0
	m.metallic_specular = 0.1
	var pm := PlaneMesh.new()
	pm.size = Vector2(size, size)
	var mi := MeshInstance3D.new()
	mi.name = "HorizonGround"
	mi.mesh = pm
	mi.material_override = m
	mi.position = Vector3(0, y, 0)
	_quiet(mi)
	root.add_child(mi)
	return mi

## a forest of simple pines (a trunk and three cones, like the Valley's own) scattered between r_in and r_out round the
## middle, none inside `keep_out` (x, z half sizes); one MultiMesh, unit pine scaled to h_min..h_max
static func pines(root: Node3D, rng: RandomNumberGenerator, count: int, r_in: float, r_out: float, keep_out: Vector2, y: float, h_min: float, h_max: float, leaf: Color) -> MultiMeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_cone(st, 0.0, 0.25, 0.07, Color(0.36, 0.24, 0.15))
	for t in [[0.18, 0.62, 0.30], [0.42, 0.85, 0.24], [0.66, 1.0, 0.16]]:
		_cone(st, t[0], t[1], t[2], leaf.lerp(Color.WHITE, 0.05 * float(t[0])))
	st.generate_normals()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = 0.9
	m.metallic_specular = 0.2
	var mesh := st.commit()
	mesh.surface_set_material(0, m)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	var clumps := FastNoiseLite.new()   # in stands and clearings, not a plantation
	clumps.seed = rng.randi()
	clumps.frequency = 0.02
	var xs: Array[Transform3D] = []
	var shade: Array[float] = []
	var tries := 0
	while xs.size() < count and tries < count * 8:
		tries += 1
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf_range(r_in * r_in, r_out * r_out))
		var p := Vector2(cos(a), sin(a)) * r
		if absf(p.x) < keep_out.x and absf(p.y) < keep_out.y:
			continue
		if clumps.get_noise_2d(p.x, p.y) < -0.15:
			continue
		var h := rng.randf_range(h_min, h_max)
		var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(h * rng.randf_range(0.85, 1.1), h, h * rng.randf_range(0.85, 1.1)))
		xs.append(Transform3D(b, Vector3(p.x, y, p.y)))
		shade.append(rng.randf_range(0.8, 1.1))
	mm.instance_count = xs.size()
	for k in xs.size():
		mm.set_instance_transform(k, xs[k])
		mm.set_instance_color(k, Color(shade[k], shade[k], shade[k]))
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "HorizonPines"
	mmi.multimesh = mm
	_quiet(mmi)
	root.add_child(mmi)
	return mmi

## a closed cone from y0 to y1 (of a unit-high tree), base radius rad, 6 sides
static func _cone(st: SurfaceTool, y0: float, y1: float, rad: float, col: Color) -> void:
	var n := 6
	for i in n:
		var a0 := TAU * float(i) / float(n)
		var a1 := TAU * float(i + 1) / float(n)
		var p0 := Vector3(cos(a0) * rad, y0, sin(a0) * rad)
		var p1 := Vector3(cos(a1) * rad, y0, sin(a1) * rad)
		var top := Vector3(0, y1, 0)
		var mid := Vector3(0, y0, 0)
		for v in [p0, top, p1, p0, p1, mid]:
			st.set_color(col)
			st.add_vertex(v)

static func _quiet(gi: GeometryInstance3D) -> void:
	gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
