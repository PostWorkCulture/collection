extends Node3D
## Valley Estate, grey box (docs/collection/plan_valley_estate.md, phase 1; Pete, 1 Dec: build the Valley round the
## Mansion first, the arenas beyond the cliffs later). Only with `--map=valley` (or "map": "valley" in autotest.json):
## the Mansion map is unchanged without it.
##
## The Mansion's plot (x ±60, z ±45, unchanged) sits in the middle of a basin about 260 × 220 m inside a ring of cliffs.
## North is +z (behind the house), east is +x; the front door faces south (-z), down the valley.
## - A ha-ha instead of the boundary hedge and walls: the plot stays at y 0 and the valley floor starts 1.6 m below it, behind a
##   stone face. Ramps at the middle of each side (the front one carries the drive) are the way down and back up.
## - Water: the river comes off the waterfall at the north cliff, past the mill, down the west side, into the lake in
##   front of the house and out east through a cave in the cliff. One flat water level; the river bed is 1.2 m below it.
##   The drive crosses the lake on a causeway to the gatehouse at the valley mouth.
## - 1v1's Valley pieces as grey blocks at their own sizes: the Crown, the village's five cabins and the barn, the Spire,
##   the lookout hill, the mill, the boathouse, outcrops. They get their real look in phase 2.
## Ground: one height function sampled on a 2.5 m grid (lines fall on the plot's edges), drawn and collided per 40 m chunk.

const PLOT := Rect2(-60, -45, 120, 90)
const RX := 130.0            # the basin's half-width (x) and half-depth (z), to the cliff foot
const RZ := 110.0
const HAHA := 1.6            # the drop from the plot's edge to the valley floor
const WATER_Y := -3.0
const BED := -4.2
const GS := 2.5              # grid step (60 and 45 are whole multiples, so the plot's edges are grid lines)
const X0 := -200.0
const X1 := 200.0
const Z0 := -180.0
const Z1 := 180.0
const CHUNK := 16            # cells per chunk side (40 m)
const RAMP_LEN := 14.0       # how far out a ramp runs before it meets the valley floor
const RUN := 8.5             # fighter run speed, for the route times

## [side, along (the coordinate along that edge), half width]
const RAMPS := [["front", 0.0, 7.0], ["back", 0.0, 5.0], ["west", 0.0, 5.0], ["east", 0.0, 5.0]]
const RIVER_IN := [Vector2(-60, 90), Vector2(-78, 70), Vector2(-86, 35), Vector2(-84, 0), Vector2(-82, -30), Vector2(-70, -58), Vector2(-40, -73), Vector2(-20, -75)]
const RIVER_OUT := [Vector2(22, -74), Vector2(55, -70), Vector2(90, -55), Vector2(118, -40), Vector2(140, -35)]
const RIVER_W := 3.5
const LAKE := Vector2(0, -75)
const LAKE_R := Vector2(24, 13)
const POOL := Vector2(-60, 90)
const POOL_R := 7.0
const ISLAND := Vector2(12, -78)
const LOOKOUT := Vector2(-76, -80)

## the landmarks: name, [x, z], [w, h, d], colour, turn (degrees). Cabins are hollow, with a door in each end wall
## (Pete, 1 Dec: fewer huts than 1v1's five, bigger, easy in and out by two doors). Outcrops marked "zip" have a
## vertical zip up the face towards the house and a timber fence along two sides of the top (Pete, 1 Dec).
const BLOCKS := [
	["mill", [-45, 90], [9, 7, 7], "#7a5236", 15.0],
	["the Crown", [-112, 0], [10, 7, 10], "#7d7a70", 20.0],
	["cabin 1", [94, 18], [11, 3.4, 8], "#c99660", 0.0],
	["cabin 2", [108, 36], [11, 3.4, 8], "#a9a397", 12.0],
	["cabin 3", [116, 2], [11, 3.4, 8], "#a95a44", -8.0],
	["barn", [100, -22], [12, 8, 9], "#8a3a2a", 0.0],
	["the Spire", [80, -70], [4, 14, 4], "#c99660", 30.0],
	["boathouse", [26, -62], [8, 4, 6], "#3f7f7f", 0.0],
	["gatehouse", [0, -108], [16, 8, 6], "#8a4a3a", 0.0],
	["lookout", [-76, -80], [4, 3, 4], "#a07850", 0.0],
	["outcrop N", [60, 84], [10, 8, 12], "#8f9a78", 25.0, "zip"],
	["outcrop W", [-102, 62], [9, 10, 9], "#8f9a78", -15.0, "zip"],
	["outcrop S", [42, -96], [12, 6, 8], "#8f9a78", 40.0],
]

var level: Node3D
var noise := FastNoiseLite.new()
var noise2 := FastNoiseLite.new()
var blocks: Array = []        # {name, pos (on the ground), aabb}
var spots: Array[Vector3] = []   # places to explore in the valley (bot_brain), on dry ground clear of the blocks
var zips: Array = []             # the zips up the outcrops: {box, n}, as level.roof_zips
var chunks := 0
var tris := 0
var _mats := {}

func _init() -> void:
	noise.seed = 1101
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 1.0 / 70.0
	noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	noise.fractal_octaves = 3
	noise2.seed = 77
	noise2.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise2.frequency = 1.0 / 25.0

## true when this run is on the Valley map
static func wanted(auto: Dictionary) -> bool:
	for a in OS.get_cmdline_user_args():
		if a == "--map=valley":
			return true
	return bool(auto.get("enabled", false)) and String(auto.get("map", "")) == "valley"

func build(lv: Node3D) -> void:
	level = lv
	name = "Valley"
	_open_plot()
	_terrain()
	_water()
	_haha_face()
	for b in BLOCKS:
		_block(b)
	_ring_wall()
	_lower_grounds()
	_find_spots()

# ---------------------------------------------------------------- the ground

static func _ss(a: float, b: float, x: float) -> float:
	var t := clampf((x - a) / (b - a), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)

## distance outside the rectangle (negative inside)
static func _rect_d(x: float, z: float, r: Rect2) -> float:
	var dx := maxf(maxf(r.position.x - x, 0.0), x - r.end.x)
	var dz := maxf(maxf(r.position.y - z, 0.0), z - r.end.y)
	if dx > 0.0 or dz > 0.0:
		return Vector2(dx, dz).length()
	return maxf(maxf(r.position.x - x, x - r.end.x), maxf(r.position.y - z, z - r.end.y))

static func _seg_d(p: Vector2, line: Array) -> float:
	var m := INF
	for k in line.size() - 1:
		var a: Vector2 = line[k]
		var b: Vector2 = line[k + 1]
		var ab := b - a
		var t := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
		m = minf(m, p.distance_to(a + ab * t))
	return m

## how far out towards the cliffs (1 = the cliff foot)
static func basin_r(x: float, z: float) -> float:
	return sqrt(pow(x / RX, 2.0) + pow(z / RZ, 2.0))

## a channel carved to the river bed: `d` from its middle, `w` its half width
static func _carve(h: float, d: float, w: float) -> float:
	return lerpf(minf(h, BED), h, _ss(w * 0.6, w * 1.7, d))

func height(x: float, z: float) -> float:
	var d := _rect_d(x, z, PLOT)
	if d < -0.01:
		return -2.0   # under the plot's own ground (never drawn)
	var n := noise.get_noise_2d(x, z)
	var h := -HAHA - 0.8 * _ss(0.0, 20.0, d) + n * 1.6 * _ss(5.0, 30.0, d)
	# the west rise under the Crown, the village terrace in the east, the lookout hill in the south-west
	h = maxf(h, -2.4 + 3.4 * (1.0 - _ss(-2.0, 12.0, _rect_d(x, z, Rect2(-140, -45, 40, 90)))) + noise2.get_noise_2d(x, z) * 0.4)
	h = maxf(h, -2.4 + 1.6 * (1.0 - _ss(0.0, 6.0, _rect_d(x, z, Rect2(82, -25, 60, 85)))))
	var dl := Vector2(x, z).distance_to(LOOKOUT)
	if dl < 18.0:
		h = maxf(h, -2.4 + 7.0 * pow(cos(dl / 18.0 * PI * 0.5), 2.0))
	# the ramps down from the plot
	var k := _ramp_k(x, z)
	if k > 0.0:
		h = lerpf(h, h * clampf(d / RAMP_LEN, 0.0, 1.0), k)
	# water: the river, the lake (not under the causeway), the plunge pool; the island
	h = _carve(h, minf(_seg_d(Vector2(x, z), RIVER_IN), _seg_d(Vector2(x, z), RIVER_OUT)), RIVER_W)
	var lp := Vector2((x - LAKE.x) / LAKE_R.x, (z - LAKE.y) / LAKE_R.y)
	var ang := atan2(lp.y, lp.x)
	var lake_d := (lp.length() - 1.0 - 0.08 * sin(3.0 * ang + 1.0)) * 14.0 + 10.0
	var lake_h := _carve(h, lake_d, 10.0)
	var cw := 1.0 - _ss(3.5, 7.0, absf(x))   # the causeway: the drive's line (x 0) straight across
	h = lerpf(lake_h, maxf(lake_h, -2.1), cw * _ss(46.0, 52.0, -z) * (1.0 - _ss(100.0, 106.0, -z)))
	h = _carve(h, Vector2(x, z).distance_to(POOL), POOL_R)
	var di := Vector2(x, z).distance_to(ISLAND)
	if di < 7.0:
		h = maxf(h, -2.2 - 2.0 * _ss(3.5, 7.0, di))
	# scree at the cliff foot, the cliff ring and the high ground beyond (darker: out of bounds)
	var r := basin_r(x, z) + noise2.get_noise_2d(x * 0.7, z * 0.7) * 0.025
	h += 2.2 * _ss(0.9, 1.0, r)
	h += 34.0 * _ss(1.0, 1.07, r) + maxf(0.0, n) * 14.0 * _ss(1.05, 1.25, r)
	return h

## how much of a ramp is here (0 none, 1 on it)
func _ramp_k(x: float, z: float) -> float:
	var side := ""
	var along := 0.0
	if absf(z) >= PLOT.end.y and absf(x) <= PLOT.end.x:   # (the edge row itself too: the ramp starts level with the plot)
		side = "front" if z < 0.0 else "back"
		along = x
	elif absf(x) >= PLOT.end.x and absf(z) <= PLOT.end.y:
		side = "west" if x < 0.0 else "east"
		along = z
	else:
		return 0.0
	var k := 0.0
	for rp in RAMPS:
		if rp[0] == side:
			k = maxf(k, 1.0 - _ss(float(rp[2]), float(rp[2]) + 3.0, absf(along - float(rp[1]))))
	return k

func _ground_colour(x: float, z: float, h: float, ny: float) -> Color:
	var r := basin_r(x, z)
	var c := Color("#557f3a").lerp(Color("#7da34c"), _ss(-0.4, 0.5, noise2.get_noise_2d(x * 1.7, z * 1.7)))
	if absf(x) < 3.4 and z < -45.0 and z > -104.0:
		c = Color("#b8ae98")   # the drive and causeway (gravel)
	if r > 0.92 and r < 1.01 and noise2.get_noise_2d(x * 3.0 + 50.0, z * 3.0) > 0.1:
		c = c.lerp(Color("#a9a497"), 0.8)   # scree in patches
	if ny < 0.8:
		c = c.lerp(Color("#8f8c7c"), _ss(0.8, 0.6, ny))   # steep ground is rock
	if h < WATER_Y + 0.4:
		c = c.lerp(Color("#c4b48a"), _ss(WATER_Y + 0.4, WATER_Y, h))   # sandy banks
	if h < WATER_Y - 0.1:
		c = Color("#6d7556")
	if r > 1.02:
		c = c.darkened(0.25 * _ss(1.02, 1.08, r))   # out of bounds reads darker and duller (1v1's rule)
	return c

func _terrain() -> void:
	var nx := int((X1 - X0) / GS)
	var nz := int((Z1 - Z0) / GS)
	var hg := PackedFloat32Array()
	hg.resize((nx + 1) * (nz + 1))
	for j in nz + 1:
		for i in nx + 1:
			hg[j * (nx + 1) + i] = height(X0 + i * GS, Z0 + j * GS)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.albedo_texture = level._grid_tex   # the grey box's 1 m grid, so distances read
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.uv1_scale = Vector3.ONE * 0.5      # (2 m squares)
	mat.roughness = 0.95
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var cj := 0
	while cj < nz:
		var ci := 0
		while ci < nx:
			_chunk(hg, nx, ci, cj, mini(ci + CHUNK, nx), mini(cj + CHUNK, nz), mat)
			ci += CHUNK
		cj += CHUNK

func _chunk(hg: PackedFloat32Array, nx: int, i0: int, j0: int, i1: int, j1: int, mat: Material) -> void:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	var w := i1 - i0 + 1
	var row := nx + 1
	for j in range(j0, j1 + 1):
		for i in range(i0, i1 + 1):
			var x := X0 + i * GS
			var z := Z0 + j * GS
			var h := hg[j * row + i]
			var hl := hg[j * row + maxi(i - 1, 0)]
			var hr := hg[j * row + mini(i + 1, nx)]
			var hd := hg[maxi(j - 1, 0) * row + i]
			var hu := hg[mini(j + 1, hg.size() / row - 1) * row + i]
			var nrm := Vector3(hl - hr, 2.0 * GS, hd - hu).normalized()
			verts.append(Vector3(x, h, z))
			norms.append(nrm)
			cols.append(_ground_colour(x, z, h, nrm.y))
	var faces := PackedVector3Array()
	for j in range(j0, j1):
		for i in range(i0, i1):
			var cx := X0 + (i + 0.5) * GS
			var cz := Z0 + (j + 0.5) * GS
			if _rect_d(cx, cz, PLOT) < 0.0:
				continue   # under the plot
			var a := (j - j0) * w + (i - i0)
			var b := a + 1
			var c := a + w
			var d := c + 1
			for q in [a, b, c, b, d, c]:
				idx.append(q)
				faces.append(verts[q])
	if idx.is_empty():
		return
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mi := MeshInstance3D.new()
	mi.name = "Ground_%d_%d" % [i0 / CHUNK, j0 / CHUNK]
	mi.mesh = mesh
	mi.material_override = mat
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED   # not in the house's bake (lightmap.gd leaves it alone)
	add_child(mi)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := ConcavePolygonShape3D.new()
	sh.set_faces(faces)
	sh.backface_collision = true
	cs.shape = sh
	body.add_child(cs)
	mi.add_child(body)
	chunks += 1
	tris += idx.size() / 3

# ---------------------------------------------------------------- the plot's edge, water, landmarks

## the Mansion's boundary hedge and walled-off sides go (their colliders are left out by level_builder.gd), the lawn
## and the drive are cut to the plot (they ran on at y 0 past the edge), and the trees beyond the old hedge stand on
## the valley floor
func _open_plot() -> void:
	if not level.dressed:
		return
	for n in level.dressing.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null:
			continue
		var ab: AABB = mi.global_transform * mi.get_aabb()
		if ab.size.x > 118.0 and ab.size.z > 88.0 and ab.size.y > 2.0 and ab.size.y < 4.0 and ab.position.y < 0.5:
			mi.reparent(level._removed, true)   # the boundary hedge (one merged mesh)
		elif ab.size.x > 110.0 and ab.size.y < 1.0 and ab.position.y > 2.3 and ab.position.y < 2.9:
			mi.reparent(level._removed, true)   # the copings of the side walls
		elif ab.size.y < 0.05 and absf(ab.position.y) < 0.05 and (ab.position.x < PLOT.position.x - 0.5 or ab.end.x > PLOT.end.x + 0.5 or ab.position.z < PLOT.position.y - 0.5 or ab.end.z > PLOT.end.y + 0.5):
			mi.mesh = _clip_flat(mi.mesh, mi.global_transform, PLOT)   # the lawn and the drive

## a flat mesh cut to a rectangle (world x/z), every vertex attribute carried across the cut
static func _clip_flat(mesh: Mesh, xf: Transform3D, r: Rect2) -> ArrayMesh:
	var out := ArrayMesh.new()
	for si in mesh.get_surface_count():
		var arr: Array = mesh.surface_get_arrays(si)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var ix: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(v.size()))
		var keys := [Mesh.ARRAY_NORMAL, Mesh.ARRAY_TANGENT, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2, Mesh.ARRAY_COLOR]
		var o := {}
		o[Mesh.ARRAY_VERTEX] = []
		for k in keys:
			if arr[k] != null:
				o[k] = []
		for t in range(0, ix.size(), 3):
			var poly: Array = []   # each corner: {k: value}, with its world x/z
			for c in 3:
				var vi := ix[t + c]
				var pt := {Mesh.ARRAY_VERTEX: v[vi]}
				for k in o:
					if k == Mesh.ARRAY_TANGENT:
						var tg: PackedFloat32Array = arr[k]
						pt[k] = Vector4(tg[vi * 4], tg[vi * 4 + 1], tg[vi * 4 + 2], tg[vi * 4 + 3])
					elif k != Mesh.ARRAY_VERTEX:
						pt[k] = arr[k][vi]
				poly.append(pt)
			for edge in [[0, r.position.x, 1.0], [0, r.end.x, -1.0], [2, r.position.y, 1.0], [2, r.end.y, -1.0]]:
				poly = _clip_poly(poly, xf, int(edge[0]), float(edge[1]), float(edge[2]))
				if poly.is_empty():
					break
			for c in range(1, poly.size() - 1):
				for p in [poly[0], poly[c], poly[c + 1]]:
					for k in o:
						o[k].append(p[k])
		if o[Mesh.ARRAY_VERTEX].is_empty():
			continue
		var na := []
		na.resize(Mesh.ARRAY_MAX)
		na[Mesh.ARRAY_VERTEX] = PackedVector3Array(o[Mesh.ARRAY_VERTEX])
		if o.has(Mesh.ARRAY_NORMAL):
			na[Mesh.ARRAY_NORMAL] = PackedVector3Array(o[Mesh.ARRAY_NORMAL])
		if o.has(Mesh.ARRAY_TANGENT):
			var tf := PackedFloat32Array()
			for tg in o[Mesh.ARRAY_TANGENT]:
				tf.append_array([tg.x, tg.y, tg.z, tg.w])
			na[Mesh.ARRAY_TANGENT] = tf
		if o.has(Mesh.ARRAY_TEX_UV):
			na[Mesh.ARRAY_TEX_UV] = PackedVector2Array(o[Mesh.ARRAY_TEX_UV])
		if o.has(Mesh.ARRAY_TEX_UV2):
			na[Mesh.ARRAY_TEX_UV2] = PackedVector2Array(o[Mesh.ARRAY_TEX_UV2])
		if o.has(Mesh.ARRAY_COLOR):
			na[Mesh.ARRAY_COLOR] = PackedColorArray(o[Mesh.ARRAY_COLOR])
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, na)
		out.surface_set_material(out.get_surface_count() - 1, mesh.surface_get_material(si))
	return out

## one Sutherland-Hodgman pass: keep the part where sign * (world[axis] - at) >= 0
static func _clip_poly(poly: Array, xf: Transform3D, axis: int, at: float, keep: float) -> Array:
	var out: Array = []
	for i in poly.size():
		var a: Dictionary = poly[i]
		var b: Dictionary = poly[(i + 1) % poly.size()]
		var da := keep * ((xf * (a[Mesh.ARRAY_VERTEX] as Vector3))[axis] - at)
		var db := keep * ((xf * (b[Mesh.ARRAY_VERTEX] as Vector3))[axis] - at)
		if da >= 0.0:
			out.append(a)
		if (da >= 0.0) != (db >= 0.0):
			var t := da / (da - db)
			var m := {}
			for k in a:
				m[k] = lerp(a[k], b[k], t)
			out.append(m)
	return out

func _mat(col: String, alpha := 1.0) -> StandardMaterial3D:
	var key := "%s%.2f" % [col, alpha]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(col)
	m.albedo_color.a = alpha
	if alpha < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.roughness = 0.08
		m.metallic_specular = 0.6
	else:
		m.albedo_texture = level._grid_tex
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.roughness = 0.88
	_mats[key] = m
	return m

func _water() -> void:
	var mi := MeshInstance3D.new()
	mi.name = "Water"
	var pm := PlaneMesh.new()
	pm.size = Vector2(RX * 2.2, RZ * 2.2)
	mi.mesh = pm
	mi.position.y = WATER_Y
	mi.material_override = _mat("#3f7e94", 0.82)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(mi)
	# the waterfall down the north cliff into the plunge pool (a sheet, no collider)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var top := height(POOL.x, 106.0)
	var p := [Vector3(POOL.x - 3, WATER_Y, 96.5), Vector3(POOL.x + 3, WATER_Y, 96.5), Vector3(POOL.x - 3, top, 104.5), Vector3(POOL.x + 3, top, 104.5)]
	for k in [0, 2, 1, 1, 2, 3]:
		st.add_vertex(p[k])
	st.generate_normals()
	var fall := MeshInstance3D.new()
	fall.name = "Waterfall"
	fall.mesh = st.commit()
	var fm := _mat("#e4f2f6", 0.7).duplicate() as StandardMaterial3D
	fm.cull_mode = BaseMaterial3D.CULL_DISABLED
	fall.material_override = fm
	fall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(fall)

## the ha-ha's stone face round the plot, open at the ramps
func _haha_face() -> void:
	var m := _mat("#b9b2a2")
	for side in ["front", "back", "west", "east"]:
		var along_x: bool = side == "front" or side == "back"
		var lo := PLOT.position.x if along_x else PLOT.position.y
		var hi := PLOT.end.x if along_x else PLOT.end.y
		var gaps: Array = []
		for rp in RAMPS:
			if rp[0] == side:
				gaps.append([float(rp[1]) - float(rp[2]) - 1.0, float(rp[1]) + float(rp[2]) + 1.0])
		var cuts: Array = [lo]
		for g in gaps:
			cuts.append_array([g[0], g[1]])
		cuts.append(hi)
		for s in range(0, cuts.size(), 2):
			var a: float = cuts[s]
			var b: float = cuts[s + 1]
			if b - a < 0.2:
				continue
			var mi := MeshInstance3D.new()
			var bm := BoxMesh.new()
			var at := (PLOT.position.y if side == "front" else PLOT.end.y) if along_x else (PLOT.position.x if side == "west" else PLOT.end.x)
			var out := -1.0 if side in ["front", "west"] else 1.0
			bm.size = Vector3(b - a, 2.3, 0.3) if along_x else Vector3(0.3, 2.3, b - a)
			mi.mesh = bm
			mi.material_override = m
			var mid := (a + b) * 0.5
			mi.position = Vector3(mid, -2.3 * 0.5 + 0.06, at + out * 0.15) if along_x else Vector3(at + out * 0.15, -2.3 * 0.5 + 0.06, mid)
			mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			add_child(mi)
			var body := StaticBody3D.new()
			var cs := CollisionShape3D.new()
			var bs := BoxShape3D.new()
			bs.size = bm.size
			cs.shape = bs
			body.add_child(cs)
			mi.add_child(body)

func _block(b: Array) -> void:
	var nm: String = b[0]
	var at := Vector2(b[1][0], b[1][1])
	var size := Vector3(b[2][0], b[2][1], b[2][2])
	var turn := deg_to_rad(float(b[4]))
	var low := INF
	var high := -INF
	for o in [Vector2.ZERO, Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
		var w := (Vector2(o.x * size.x, o.y * size.z) * 0.5).rotated(-turn)
		var hh := height(at.x + w.x, at.y + w.y)
		low = minf(low, hh)
		high = maxf(high, hh)
	if nm == "boathouse":
		low = WATER_Y + 1.0   # on stilts over the water
	var y0 := low - 0.4
	var root := Node3D.new()
	root.name = nm.replace(" ", "_")
	root.position = Vector3(at.x, y0, at.y)
	root.rotation.y = turn
	add_child(root)
	var col := String(b[3])
	var parts: Array = []
	if nm.begins_with("cabin"):
		parts = _cabin_parts(size, high + 0.05 - y0, col)
	else:
		parts.append([Vector3(0, size.y * 0.5 + 0.2, 0), size + Vector3(0, 0.4, 0), col])
	if nm == "barn":   # a roof on top
		parts.append([Vector3(0, size.y + 0.4 + 0.6, 0), Vector3(size.x + 0.8, 1.2, size.z + 0.8), "#4a3a2c"])
	if b.size() > 5 and b[5] == "zip":
		parts.append_array(_zip_rock(root, size, turn, at, y0, col))
	elif nm == "the Spire":   # tapering, with a red flag
		parts.append([Vector3(0, size.y + 0.4 + 2.0, 0), Vector3(2.6, 4.0, 2.6), String(b[3])])
		parts.append([Vector3(0, size.y + 0.4 + 6.5, 0), Vector3(0.15, 5.0, 0.15), "#dddddd"])
		parts.append([Vector3(0.9, size.y + 0.4 + 8.4, 0), Vector3(1.6, 1.0, 0.05), "#b02a22"])
	var box := AABB()
	for k in parts.size():
		var pr: Array = parts[k]
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = pr[1]
		mi.mesh = bm
		mi.position = pr[0]
		mi.material_override = _mat(pr[2])
		mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		root.add_child(mi)
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = pr[1]
		cs.shape = bs
		body.add_child(cs)
		mi.add_child(body)
		var he: Vector3 = (pr[1] as Vector3) * 0.5   # its world box, turned with the block
		var ex := Vector3(absf(cos(turn)) * he.x + absf(sin(turn)) * he.z, he.y, absf(sin(turn)) * he.x + absf(cos(turn)) * he.z)
		var wb := AABB(root.position + (pr[0] as Vector3).rotated(Vector3.UP, turn) - ex, ex * 2.0)
		box = wb if k == 0 else box.merge(wb)
	var lbl := Label3D.new()   # grey box: say what it stands for
	lbl.text = nm
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.font_size = 64
	lbl.pixel_size = 0.02
	lbl.position = Vector3(0, box.end.y - y0 + 2.0, 0)
	lbl.no_depth_test = false
	root.add_child(lbl)
	# where you'd stand at it: 2 m out from its side facing the house (the routes run to here)
	var out := Vector2(-at.x, -at.y).normalized() * (Vector2(size.x, size.z).length() * 0.5 + 2.0)
	var stand := Vector3(at.x + out.x, 0.0, at.y + out.y)
	stand.y = height(stand.x, stand.z)
	blocks.append({"name": nm, "pos": stand, "aabb": box.grow(1.0)})

## a walk-through cabin: a floor level with its highest corner, four walls with a door (1.8 × 2.4 m) in the middle of
## each end wall, so there are two ways in and out, and a roof. Parts in the block's own frame: [centre, size, colour]
func _cabin_parts(size: Vector3, ft: float, col: String) -> Array:
	var w := size.x
	var d := size.z
	var t := 0.3
	var door := 1.8
	var dh := 2.4
	var top := ft + size.y
	var seg := (d - door) * 0.5
	var p: Array = [[Vector3(0, ft * 0.5, 0), Vector3(w, ft, d), "#6b5a45"]]   # the floor
	for s in [-1.0, 1.0]:
		p.append([Vector3(0, top * 0.5, s * (d * 0.5 - t * 0.5)), Vector3(w, top, t), col])   # a long wall
		var ex: float = s * (w * 0.5 - t * 0.5)
		for s2 in [-1.0, 1.0]:   # an end wall either side of its door
			p.append([Vector3(ex, top * 0.5, s2 * (door * 0.5 + seg * 0.5)), Vector3(t, top, seg), col])
		p.append([Vector3(ex, (ft + dh + top) * 0.5, 0), Vector3(t, top - ft - dh, door), col])   # over the door
	p.append([Vector3(0, top + 0.25, 0), Vector3(w + 0.8, 0.5, d + 0.8), "#4a3a2c"])   # the roof
	return p

const FENCE_H := 1.15
## an outcrop you zip up to (Pete, 1 Dec): a vertical zip (ziplines.gd, as up the house walls) on the face towards the
## house, and a timber fence along two sides of the top for cover: that face (open in the middle where the zip lands
## you) and the side beside it that faces the house more. Returns the fence parts (block frame); the zip goes into
## the level's roof_zips and `zips` (the bots' navigation links)
func _zip_rock(root: Node3D, size: Vector3, turn: float, at: Vector2, y0: float, col: String) -> Array:
	var top := size.y + 0.4
	var to_house := Vector2(-at.x, -at.y).normalized().rotated(turn)   # in the block's frame
	var face_x := absf(to_house.x) > absf(to_house.y)
	var nl := Vector2(signf(to_house.x), 0) if face_x else Vector2(0, signf(to_house.y))
	var half := size.x * 0.5 if face_x else size.z * 0.5
	var nw := nl.rotated(-turn)   # out from the face, in the world
	var fc := at + nw * half      # the face's middle
	var foot := fc + nw * 1.2
	var floor_y := height(foot.x, foot.y)
	var n3 := Vector3(nw.x, 0, nw.y)
	var z := {"box": AABB(Vector3(fc.x - 0.3, floor_y, fc.y - 0.3), Vector3(0.6, y0 + top - floor_y, 0.6)), "n": n3}
	level.roof_zips.append(z)
	zips.append(z)
	spots.append(Vector3(at.x, y0 + top, at.y) - n3 * 2.0)   # somewhere to go up there for
	var p: Array = []
	var fy := top + FENCE_H * 0.5
	var wood := "#8a6a48"
	var inset := 0.2
	if face_x:
		var x: float = nl.x * (size.x * 0.5 - inset)
		var seg := size.z * 0.5 - 1.3
		for s in [-1.0, 1.0]:
			p.append([Vector3(x, fy, s * (1.3 + seg * 0.5)), Vector3(0.1, FENCE_H, seg), wood])
		var sz := signf(to_house.y) if to_house.y != 0.0 else 1.0
		p.append([Vector3(0, fy, sz * (size.z * 0.5 - inset)), Vector3(size.x - inset * 2.0, FENCE_H, 0.1), wood])
	else:
		var zz: float = nl.y * (size.z * 0.5 - inset)
		var seg2 := size.x * 0.5 - 1.3
		for s in [-1.0, 1.0]:
			p.append([Vector3(s * (1.3 + seg2 * 0.5), fy, zz), Vector3(seg2, FENCE_H, 0.1), wood])
		var sx := signf(to_house.x) if to_house.x != 0.0 else 1.0
		p.append([Vector3(sx * (size.x * 0.5 - inset), fy, 0), Vector3(0.1, FENCE_H, size.z - inset * 2.0), wood])
	return p

## invisible walls just past the cliff tops, in case anyone gets up there
func _ring_wall() -> void:
	var n := 64
	for i in n:
		var a0 := TAU * i / n
		var a1 := TAU * (i + 1) / n
		var p0 := Vector2(cos(a0) * RX * 1.12, sin(a0) * RZ * 1.12)
		var p1 := Vector2(cos(a1) * RX * 1.12, sin(a1) * RZ * 1.12)
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(p0.distance_to(p1) + 0.5, 100.0, 0.5)
		cs.shape = bs
		body.add_child(cs)
		var mid := (p0 + p1) * 0.5
		body.position = Vector3(mid.x, 30.0, mid.y)
		body.rotation.y = -atan2(p1.y - p0.y, p1.x - p0.x)
		body.collision_layer = 1
		body.set_meta("edge", true)
		add_child(body)

## mansion_props.gd's trees past the old hedge stood at y 0: down onto the valley floor
func _lower_grounds() -> void:
	var g := level.get_node_or_null("Grounds")
	if g == null:
		return
	for c in g.get_children():
		var n3 := c as Node3D
		if n3 and _rect_d(n3.global_position.x, n3.global_position.z, PLOT) > 0.0:
			n3.global_position.y = height(n3.global_position.x, n3.global_position.z) - 0.1

## places to explore: every 6 m on dry, gentle ground in the basin, clear of the blocks
func _find_spots() -> void:
	var x := -RX
	while x <= RX:
		var z := -RZ
		while z <= RZ:
			var p := Vector3(x, height(x, z), z)
			var ok := basin_r(x, z) < 0.93 and _rect_d(x, z, PLOT) > 3.0 and p.y > WATER_Y + 0.3
			if ok and absf(height(x + 1.0, z) - height(x - 1.0, z)) + absf(height(x, z + 1.0) - height(x, z - 1.0)) > 1.2:
				ok = false
			if ok:
				for b in blocks:
					if (b.aabb as AABB).grow(1.0).has_point(p + Vector3.UP):
						ok = false
						break
			if ok:
				spots.append(p)
			z += 6.0
		x += 6.0

# ---------------------------------------------------------------- pace

## how long it takes to run from the front door to each landmark, and across the valley, on the bots' navigation
func routes(map: RID) -> PackedStringArray:
	var out := PackedStringArray()
	var covered := 0
	for s in spots:
		if NavigationServer3D.map_get_closest_point(map, s).distance_to(s) < 1.0:
			covered += 1
	out.append("explore spots on the navigation mesh: %d of %d" % [covered, spots.size()])
	var lawn := Vector3(-6, 0, -36)   # where you start, on the front lawn
	var places := [["front lawn", lawn]]
	for b in blocks:
		places.append([b.name, b.pos + Vector3(0, 0.5, 0)])
	for i in range(1, places.size()):
		out.append(_route(map, places[0], places[i]))
	for z in zips:   # up the outcrops' zips
		var zc: Vector3 = (z.box as AABB).get_center()
		out.append(_route(map, places[0], ["the top of the zip rock at %.0f, %.0f" % [zc.x, zc.z], Vector3(zc.x, (z.box as AABB).end.y + 0.5, zc.z) - (z.n as Vector3) * 2.0]))
	for b in blocks:   # inside the cabins, on the floor
		if String(b.name).begins_with("cabin"):
			var mid: Vector3 = (b.aabb as AABB).get_center()
			var c := NavigationServer3D.map_get_closest_point(map, Vector3(mid.x, (b.aabb as AABB).position.y + 1.5, mid.z))
			out.append("inside %s: walkable floor %.1f m from its middle" % [b.name, Vector2(c.x - mid.x, c.z - mid.z).length()])
	for pair in [["the Crown", "cabin 3"], ["mill", "the Spire"], ["lookout", "outcrop N"], ["gatehouse", "mill"]]:
		var a: Array = []
		var b: Array = []
		for p in places:
			if p[0] == pair[0]:
				a = p
			if p[0] == pair[1]:
				b = p
		if not a.is_empty() and not b.is_empty():
			out.append(_route(map, a, b))
	return out

func _route(map: RID, a: Array, b: Array) -> String:
	var q := NavigationPathQueryParameters3D.new()
	q.map = map
	q.start_position = NavigationServer3D.map_get_closest_point(map, a[1])
	q.target_position = NavigationServer3D.map_get_closest_point(map, b[1])
	q.path_search_max_polygons = 0   # no cap (the default 4096 stops short in the open valley)
	var res := NavigationPathQueryResult3D.new()
	NavigationServer3D.query_path(q, res)
	var path := res.path
	var pb := q.target_position
	var length := 0.0
	for k in range(1, path.size()):
		length += path[k - 1].distance_to(path[k])
	var reached := path.size() > 0 and path[path.size() - 1].distance_to(pb) < 1.5
	return "%s -> %s: %.0f m straight, %.0f m walked, %.1f s at run speed%s" % [a[0], b[0], Vector2(a[1].x, a[1].z).distance_to(Vector2(b[1].x, b[1].z)), length, length / RUN, "" if reached else " (NO PATH)"]
