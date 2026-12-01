extends Node3D
## The Valley (Pete, 1 Dec: a second map, separate from the Mansion, 160 × 130 m, with Collection's rules; once it's
## in, it comes out of imok 1v1). Grey box for now: 1v1's Valley laid out the same way, a third bigger (x × 4/3,
## z × 1.3), its pieces as plain blocks; the real look comes in a later pass.
##
## The playable ground is x ±80, z ±65, ringed by cliffs. Water: 1v1's river comes off the waterfall into the plunge pool
## by the mill, winds down into the lake in the middle and leaves east into the cliff; one water level, waist deep at
## most (you wade). The village (three walk-through cabins) is to the north-east on a low terrace, the barn on the west
## rise, the boathouse over the lower river, the lookout on its hill in the south-east. Rocks: the Crown, the Spire
## (sandstone, the focal point by the lake), the east crag, the west rocks and the NE rocks have a vertical zip up one
## face and a timber fence along two sides of the top (Pete, 1 Dec); the south crags and the lakeside rocks are cover.
## Ground: one height function on a 1.25 m grid, drawn and collided per 40 m chunk; colliders are the blocks' own
## shapes, so nobody sinks into the rocks (Pete, 1 Dec).

const HX := 80.0             # the playable ground, to the cliff foot
const HZ := 65.0
const X0 := -130.0           # the ground drawn, cliffs and high ground included
const X1 := 130.0
const Z0 := -115.0
const Z1 := 115.0
const GS := 1.25
const CHUNK := 32            # cells per chunk side (40 m)
const WATER_Y := -0.4
const RUN := 8.5             # fighter run speed, for the route times
const SX := 4.0 / 3.0        # 1v1's Valley → this one
const SZ := 1.3

## 1v1's river (its own coordinates, scaled when used): the upper river from the plunge pool to the lake, the lower
## from the lake out east
const UP := [[-30, -46], [-29, -38], [-24, -30], [-20, -22], [-21, -13], [-16, -5], [-8, 2], [1, 6]]
const LO := [[11, 10], [21, 14], [31, 14], [41, 10], [51, 13], [60, 15], [72, 15]]
const LAKE := [6, 8]
const POOL := [-30, -45]

## the pieces: name, [x, z] in 1v1's Valley, [w, h, d] (metres, this map's), colour, turn (degrees), kind:
## "" a solid block, "hollow" a walk-through building with a door in each end wall, "zip" a rock with a zip and a fenced top
const BLOCKS := [
	["the Crown", [2, -26.5], [16, 8, 12], "#7d7a70", 0.0, "zip"],
	["the Spire", [15, -9], [7, 12, 7], "#c99660", 20.0, "zip"],
	["east crag", [47.5, -15], [10, 6.6, 9], "#8f9a78", 0.0, "zip"],
	["west rocks", [-46, 25], [9, 7, 8], "#8f9a78", 0.0, "zip"],
	["NE rocks", [53, -43], [9, 7.5, 8], "#8f9a78", 0.0, "zip"],
	["south crags", [-5, 37.5], [11, 5.2, 8.5], "#8f9a78", 0.0, ""],
	["lakeside rocks", [12, 27], [8.5, 3.5, 7], "#8f9a78", 15.0, ""],
	["lookout", [27.5, 34.6], [7, 1.8, 6], "#a07850", 0.0, ""],
	["cabin 1", [19, -38], [11, 3.4, 8], "#c99660", 0.0, "hollow"],
	["cabin 2", [34, -42], [11, 3.4, 8], "#a9a397", 8.0, "hollow"],
	["cabin 3", [48, -28], [11, 3.4, 8], "#a95a44", -12.0, "hollow"],
	["barn", [-48, 8], [16, 5.0, 12], "#9a3a2a", 0.0, "hollow"],
	["mill", [-40, -38], [8, 3.4, 7], "#7a5236", 15.0, "hollow"],
	["boathouse", [50, 21], [11, 4.4, 7], "#3f7f7f", 0.0, ""],
]
## the four shops (1v1 had one, on the lake's east shore: that's the first), in 1v1's coordinates, and their names
const SHOPS := [[[24, -2], "lake shore"], [[-44, -24], "mill path"], [[-20, 42], "south meadow"], [[34, -30], "village"]]

var level: Node3D
var noise := FastNoiseLite.new()
var noise2 := FastNoiseLite.new()
var blocks: Array = []           # {name, pos (where you stand at it), aabb, kind, inside (floor spots)}
var ground_spots: Array[Vector3] = []   # open, dry, gentle ground clear of the blocks (every 3 m)
var inside_spots: Array[Vector3] = []   # on the floors of the walk-through buildings
var top_spots: Array[Vector3] = []      # on the zip rocks' tops
var zips: Array = []             # the zips up the rocks: {box, n}, as level.roof_zips
var spawns: Array = []           # {x, y, z, yaw}: 12 all round the valley, never two close, facing the middle
var shops: Array = []            # [Vector3 (on the ground), name]
var chunks := 0
var tris := 0
var _mats := {}
var _up: Array = []
var _lo: Array = []

func _init() -> void:
	noise.seed = 1101
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 1.0 / 22.0
	noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	noise.fractal_octaves = 3
	noise2.seed = 77
	noise2.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise2.frequency = 1.0 / 9.0
	for p in UP:
		_up.append(_s(p))
	for p in LO:
		_lo.append(_s(p))

static func _s(p: Array) -> Vector2:
	return Vector2(float(p[0]) * SX, float(p[1]) * SZ)

func build(lv: Node3D) -> void:
	level = lv
	name = "Valley"
	_terrain()
	_water()
	for b in BLOCKS:
		_block(b)
	_edge_wall()
	_find_spots()
	_spawns()
	for s in SHOPS:
		var at := _s(s[0])
		shops.append([Vector3(at.x, height(at.x, at.y), at.y), String(s[1])])

# ---------------------------------------------------------------- the ground

static func _ss(a: float, b: float, x: float) -> float:
	var t := clampf((x - a) / (b - a), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)

## distance outside the rectangle (negative inside)
static func _rect_d(x: float, z: float, x0: float, x1: float, z0: float, z1: float) -> float:
	var dx := maxf(maxf(x0 - x, 0.0), x - x1)
	var dz := maxf(maxf(z0 - z, 0.0), z - z1)
	if dx > 0.0 or dz > 0.0:
		return Vector2(dx, dz).length()
	return maxf(maxf(x0 - x, x - x1), maxf(z0 - z, z - z1))

static func _line_d(p: Vector2, line: Array) -> float:
	var m := INF
	for k in line.size() - 1:
		var a: Vector2 = line[k]
		var b: Vector2 = line[k + 1]
		var ab := b - a
		var t := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
		m = minf(m, p.distance_to(a + ab * t))
	return m

## 1v1's carve: a channel `w` wide down to `deep` under the water's edge, with banks easing back up over 3.5 m
static func _carve(h: float, d: float, w: float, deep: float) -> float:
	if d < w:
		var q := d / w
		return minf(h, -0.2 - deep * (1.0 - q * q))
	var k := _ss(w, w + 3.5, d)
	return -0.2 + (h + 0.2) * k if h > -0.2 else h

## flat ground for a building, a pad: radius r, height ph
static func _pad(h: float, x: float, z: float, at: Vector2, r: float, ph: float) -> float:
	var k := 1.0 - _ss(r, r + 3.0, Vector2(x, z).distance_to(at))
	return h + (ph - h) * k

func height(x: float, z: float) -> float:
	var h := noise.get_noise_2d(x, z) * 0.65
	h = maxf(h, 3.2 * (1.0 - _ss(-1.3, 9.0, _rect_d(x, z, -120.0, -50.7, -20.8, 39.0))) + noise2.get_noise_2d(x, z) * 0.2)   # the west rise
	h = maxf(h, 1.6 * (1.0 - _ss(0.0, 6.5, _rect_d(x, z, 10.7, 120.0, -117.0, -32.5))))   # the village terrace
	var dl := Vector2(x, z).distance_to(_s([28, 34]))
	if dl < 18.5:
		h = maxf(h, 4.4 * pow(cos(dl / 18.5 * PI * 0.5), 2.0))   # the lookout hill
	var dh := Vector2(x, z).distance_to(_s([-30, 41]))
	if dh < 13.0:
		h = maxf(h, 2.0 * pow(cos(dh / 13.0 * PI * 0.5), 2.0))
	var inside := -_rect_d(x, z, -HX, HX, -HZ, HZ)
	if inside < 8.0:
		h += 1.3 * (1.0 - _ss(-1.0, 8.0, inside))   # scree: the ground rises a little to the cliff foot
	h = _pad(h, x, z, _s([-48, 8]), 12.0, 3.2)       # the barn, on the rise
	h = _pad(h, x, z, _s([-40, -38]), 6.5, 0.0)      # the mill
	for c in [[19, -38], [34, -42], [48, -28]]:
		h = _pad(h, x, z, _s(c), 7.5, 1.6)           # the cabins, on the terrace
	for s in SHOPS:
		h = _pad(h, x, z, _s(s[0]), 3.5, maxf(0.05, h))
	h = maxf(h, -0.1)   # no stray puddles: only the river, lake and pool go below the water
	var p := Vector2(x, z)
	h = _carve(h, minf(_line_d(p, _up), _line_d(p, _lo)), 4.0, 0.95)
	var lk := _s(LAKE)
	var a := atan2(z - lk.y, x - lk.x)
	var lr := 17.8 + 2.9 * sin(3.0 * a + 1.0) + 1.7 * sin(5.0 * a + 2.0)
	h = _carve(h, p.distance_to(lk) / lr * 12.0, 12.0, 1.4)
	h = _carve(h, p.distance_to(_s(POOL)), 8.0, 1.3)
	# the cliffs: from the edge of the playable ground up to the high ground (darker: out of bounds)
	var e := _rect_d(x, z, -HX, HX, -HZ, HZ) + noise2.get_noise_2d(x * 0.5, z * 0.5) * 1.5
	h += 24.0 * _ss(-0.5, 6.0, e) + maxf(0.0, noise.get_noise_2d(x * 0.4, z * 0.4)) * 10.0 * _ss(5.0, 25.0, e)
	return h

func _ground_colour(x: float, z: float, h: float, ny: float) -> Color:
	var c := Color("#557f3a").lerp(Color("#7da34c"), _ss(-0.4, 0.5, noise2.get_noise_2d(x * 1.7, z * 1.7)))
	var inside := -_rect_d(x, z, -HX, HX, -HZ, HZ)
	if inside < 4.0 and noise2.get_noise_2d(x * 3.0 + 50.0, z * 3.0) > 0.1:
		c = c.lerp(Color("#a9a497"), 0.8)   # scree in patches at the cliff foot
	if inside > 0.0 and x > 14.0 and z < -32.0 + noise2.get_noise_2d(x, z) * 4.0 and h > 0.3:
		c = c.lerp(Color("#d9c99a"), 0.85)   # the village's sand terrace
	if ny < 0.8:
		c = c.lerp(Color("#8f8c7c"), _ss(0.8, 0.6, ny))   # steep ground is rock
	if h < 0.05:
		c = c.lerp(Color("#c4b48a"), _ss(0.05, -0.15, h) * 0.85)   # sandy banks
	if h < WATER_Y + 0.05:
		c = Color("#6d7556")
	if inside < -1.0:
		c = c.darkened(0.25 * _ss(-1.0, -6.0, inside))   # out of bounds reads darker and duller (1v1's rule)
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
	mat.albedo_texture = level._grid_tex   # the grey box's grid, so distances read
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
	var faces := PackedVector3Array()
	var w := i1 - i0 + 1
	var row := nx + 1
	var last_j := hg.size() / row - 1
	var lo := INF
	var hi := -INF
	for j in range(j0, j1 + 1):
		for i in range(i0, i1 + 1):
			var x := X0 + i * GS
			var z := Z0 + j * GS
			var h := hg[j * row + i]
			var nrm := Vector3(hg[j * row + maxi(i - 1, 0)] - hg[j * row + mini(i + 1, nx)], 2.0 * GS, hg[maxi(j - 1, 0) * row + i] - hg[mini(j + 1, last_j) * row + i]).normalized()
			verts.append(Vector3(x, h, z))
			norms.append(nrm)
			cols.append(_ground_colour(x, z, h, nrm.y))
			lo = minf(lo, h)
			hi = maxf(hi, h)
	for j in range(j0, j1):
		for i in range(i0, i1):
			var a := (j - j0) * w + (i - i0)
			var b := a + 1
			var c := a + w
			var d := c + 1
			for q in [a, b, c, b, d, c]:
				idx.append(q)
				faces.append(verts[q])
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
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	if hi - lo < 6.0:   # gentle ground throws no shadow worth drawing; the cliffs and hills do
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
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

# ---------------------------------------------------------------- water and the pieces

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
	pm.size = Vector2(HX * 2.0, HZ * 2.0)
	mi.mesh = pm
	mi.position.y = WATER_Y
	mi.material_override = _mat("#3f7e94", 0.82)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(mi)
	# the waterfall down the cliff behind the plunge pool (a sheet, no collider)
	var pool := _s(POOL)
	var top := height(pool.x, -HZ - 6.0)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var p := [Vector3(pool.x - 3, WATER_Y, -HZ + 0.5), Vector3(pool.x + 3, WATER_Y, -HZ + 0.5), Vector3(pool.x - 3, top, -HZ - 5.5), Vector3(pool.x + 3, top, -HZ - 5.5)]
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

func _block(b: Array) -> void:
	var nm: String = b[0]
	var at := _s(b[1])
	var size := Vector3(b[2][0], b[2][1], b[2][2])
	var turn := deg_to_rad(float(b[4]))
	var kind: String = b[5]
	var low := INF
	var high := -INF
	for o in [Vector2.ZERO, Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
		var w := (Vector2(o.x * size.x, o.y * size.z) * 0.5).rotated(-turn)
		var hh := height(at.x + w.x, at.y + w.y)
		low = minf(low, hh)
		high = maxf(high, hh)
	if nm == "boathouse":
		low = WATER_Y + 1.0   # on stilts over the river
		high = low
	var y0 := low - 0.4
	var root := Node3D.new()
	root.name = nm.replace(" ", "_")
	root.position = Vector3(at.x, y0, at.y)
	root.rotation.y = turn
	add_child(root)
	var col := String(b[3])
	var parts: Array = []
	var inside: Array[Vector3] = []
	if kind == "hollow":
		var ft := high + 0.05 - y0
		parts = _cabin_parts(size, ft, col)
		for o in [Vector2(-0.25, 0.0), Vector2(0.25, 0.0), Vector2(0.0, 0.0)]:   # spots on its floor
			var lp := Vector2(o.x * size.x, o.y * size.z).rotated(-turn)
			inside.append(Vector3(at.x + lp.x, y0 + ft, at.y + lp.y))
		inside_spots.append_array(inside)
	else:
		parts.append([Vector3(0, size.y * 0.5 + 0.2, 0), size + Vector3(0, 0.4, 0), col])
	if nm == "the Spire":   # tapering to a 14 m summit, with a red flag (1v1's focal point by the shop)
		parts.append([Vector3(0, size.y + 0.4 + 1.0, 0), Vector3(3.2, 2.0, 3.2), col])
		parts.append([Vector3(0, size.y + 0.4 + 4.5, 0), Vector3(0.12, 5.0, 0.12), "#dddddd"])
		parts.append([Vector3(0.8, size.y + 0.4 + 6.4, 0), Vector3(1.5, 0.9, 0.05), "#b02a22"])
	if kind == "zip":
		parts.append_array(_zip_rock(size, turn, at, y0))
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
	lbl.pixel_size = 0.016
	lbl.position = Vector3(0, box.end.y - y0 + 1.5, 0)
	root.add_child(lbl)
	# where you'd stand at it: 2 m out from its side towards the middle of the valley (the routes run to here)
	var out := Vector2(-at.x, -at.y).normalized() * (Vector2(size.x, size.z).length() * 0.5 + 2.0)
	var stand := Vector3(at.x + out.x, 0.0, at.y + out.y)
	stand.y = height(stand.x, stand.z)
	blocks.append({"name": nm, "pos": stand, "aabb": box.grow(1.0), "kind": kind, "inside": inside})

## a walk-through building: a floor level with its highest corner, four walls with a door (1.8 × 2.4 m) in the middle
## of each end wall, so there are two ways in and out (Pete, 1 Dec), and a roof. Parts in the block's own frame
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
## a rock you zip up (Pete, 1 Dec): a vertical zip (ziplines.gd, as up the Mansion's walls) on the face towards the
## middle of the valley, and a timber fence along two sides of the top for cover: that face (open in the middle where
## the zip sets you down) and the side beside it facing the middle more. Returns the fence parts (block frame); the zip
## goes into the level's roof_zips and `zips` (the bots' navigation links), the top into top_spots
func _zip_rock(size: Vector3, turn: float, at: Vector2, y0: float) -> Array:
	var top := size.y + 0.4
	var to_mid := Vector2(-at.x, -at.y).normalized().rotated(turn)   # in the block's frame
	var face_x := absf(to_mid.x) > absf(to_mid.y)
	var nl := Vector2(signf(to_mid.x), 0) if face_x else Vector2(0, signf(to_mid.y))
	var half := size.x * 0.5 if face_x else size.z * 0.5
	var nw := nl.rotated(-turn)   # out from the face, in the world
	var fc := at + nw * half      # the face's middle
	var foot := fc + nw * 1.2
	var floor_y := height(foot.x, foot.y)
	var n3 := Vector3(nw.x, 0, nw.y)
	var z := {"box": AABB(Vector3(fc.x - 0.3, floor_y, fc.y - 0.3), Vector3(0.6, y0 + top - floor_y, 0.6)), "n": n3}
	level.roof_zips.append(z)
	zips.append(z)
	for o in [Vector3.ZERO, Vector3(1.5, 0, 1.5), Vector3(-1.5, 0, -1.5)]:
		top_spots.append(Vector3(at.x, y0 + top, at.y) - n3 * 1.5 + o.rotated(Vector3.UP, turn))
	var p: Array = []
	var fy := top + FENCE_H * 0.5
	var wood := "#8a6a48"
	var inset := 0.2
	if face_x:
		var x: float = nl.x * (size.x * 0.5 - inset)
		var seg := size.z * 0.5 - 1.3
		for s in [-1.0, 1.0]:
			p.append([Vector3(x, fy, s * (1.3 + seg * 0.5)), Vector3(0.1, FENCE_H, seg), wood])
		var sz := signf(to_mid.y) if to_mid.y != 0.0 else 1.0
		p.append([Vector3(0, fy, sz * (size.z * 0.5 - inset)), Vector3(size.x - inset * 2.0, FENCE_H, 0.1), wood])
	else:
		var zz: float = nl.y * (size.z * 0.5 - inset)
		var seg2 := size.x * 0.5 - 1.3
		for s in [-1.0, 1.0]:
			p.append([Vector3(s * (1.3 + seg2 * 0.5), fy, zz), Vector3(seg2, FENCE_H, 0.1), wood])
		var sx := signf(to_mid.x) if to_mid.x != 0.0 else 1.0
		p.append([Vector3(sx * (size.x * 0.5 - inset), fy, 0), Vector3(0.1, FENCE_H, size.z - inset * 2.0), wood])
	return p

## invisible walls along the cliff tops, in case anyone gets up there
func _edge_wall() -> void:
	for s in [[Vector3(0, 30, -HZ - 9), Vector3(HX * 2 + 20, 80, 1)], [Vector3(0, 30, HZ + 9), Vector3(HX * 2 + 20, 80, 1)],
			[Vector3(-HX - 9, 30, 0), Vector3(1, 80, HZ * 2 + 20)], [Vector3(HX + 9, 30, 0), Vector3(1, 80, HZ * 2 + 20)]]:
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = s[1]
		cs.shape = bs
		body.add_child(cs)
		body.position = s[0]
		add_child(body)

func _clear_of_blocks(p: Vector3, m: float) -> bool:
	for b in blocks:
		if (b.aabb as AABB).grow(m).has_point(p + Vector3.UP):
			return false
	for s in SHOPS:
		var at := _s(s[0])
		if Vector2(p.x, p.z).distance_to(at) < 3.0 + m:
			return false
	return true

## open ground every 3 m: dry, gentle, inside the cliff foot, clear of the blocks
func _find_spots() -> void:
	var x := -HX + 4.0
	while x <= HX - 4.0:
		var z := -HZ + 4.0
		while z <= HZ - 4.0:
			var p := Vector3(x, height(x, z), z)
			var ok := p.y > WATER_Y + 0.3
			if ok and absf(height(x + 1.0, z) - height(x - 1.0, z)) + absf(height(x, z + 1.0) - height(x, z - 1.0)) > 1.0:
				ok = false
			if ok and _clear_of_blocks(p, 0.5):
				ground_spots.append(p)
			z += 3.0
		x += 3.0

## 1v1's spawns: 12 all round the valley on open ground, never in water, never two within 17 m, facing the middle
func _spawns() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for t in 5000:
		if spawns.size() >= 12:
			break
		var x := (rng.randf() - 0.5) * HX * 1.8
		var z := (rng.randf() - 0.5) * HZ * 1.8
		var p := Vector3(x, height(x, z), z)
		if p.y < WATER_Y + 0.35 or not _clear_of_blocks(p, 2.2):
			continue
		var close := false
		for s in spawns:
			if Vector2(float(s.x) - x, float(s.z) - z).length() < 17.0:
				close = true
				break
		if not close:
			spawns.append({"x": x, "y": p.y, "z": z, "yaw": atan2(-x, -z)})

## the start screen's backdrop (ui/menu_backdrop.gd): slow camera moves round the valley
func backdrop_shots() -> Array:
	var out := []
	for s in [[[-60, 30, -50], [-40, 30, -60], [0, 2, 0], [5, 2, 0], 12.0], [[0, 2, 40], [-6, 2, 38], [20, 6, -12], [20, 8, -12], 11.0],
			[[60, 2, 10], [56, 2, 4], [26, 3, -50], [30, 3, -52], 11.0], [[-50, 2, -30], [-44, 2, -36], [-53, 2, -49], [-53, 3, -49], 10.0]]:
		var a := Vector3(s[0][0], s[0][1], s[0][2])
		var b := Vector3(s[1][0], s[1][1], s[1][2])
		if a.y < 10.0:
			a.y = height(a.x, a.z) + 1.9
			b.y = height(b.x, b.z) + 2.2
		out.append([a, b, Vector3(s[2][0], s[2][1], s[2][2]), Vector3(s[3][0], s[3][1], s[3][2]), s[4]])
	return out

## the minimap's picture: water and the blocks over transparent ground, px_per_m to a metre
func minimap_image(px_per_m: int) -> Image:
	var img := Image.create(int(HX * 2.0), int(HZ * 2.0), false, Image.FORMAT_RGBA8)   # a pixel a metre, then scaled
	img.fill(Color(0.3, 0.36, 0.28, 0.55))
	for j in img.get_height():
		for i in img.get_width():
			if height(-HX + i + 0.5, -HZ + j + 0.5) < WATER_Y:
				img.set_pixel(i, j, Color(0.3, 0.45, 0.55, 1))
	img.resize(int(HX * 2.0) * px_per_m, int(HZ * 2.0) * px_per_m, Image.INTERPOLATE_BILINEAR)
	for b in blocks:
		var ab: AABB = b.aabb
		var r := Rect2i(int((ab.position.x + 1.0 + HX) * px_per_m), int((ab.position.z + 1.0 + HZ) * px_per_m), int((ab.size.x - 2.0) * px_per_m), int((ab.size.z - 2.0) * px_per_m))
		img.fill_rect(r, Color(0.8, 0.8, 0.8, 1))
	return img

# ---------------------------------------------------------------- pace

## how long it takes to run between the pieces, on the bots' navigation (the checks' numbers)
func routes(map: RID) -> PackedStringArray:
	var out := PackedStringArray()
	var all: Array[Vector3] = []
	all.append_array(ground_spots)
	all.append_array(inside_spots)
	all.append_array(top_spots)
	var covered := 0
	for s in all:
		if NavigationServer3D.map_get_closest_point(map, s).distance_to(s) < 1.0:
			covered += 1
	out.append("spots on the navigation mesh: %d of %d (ground %d, inside %d, rock tops %d)" % [covered, all.size(), ground_spots.size(), inside_spots.size(), top_spots.size()])
	var places := []
	for b in blocks:
		places.append([b.name, b.pos + Vector3(0, 0.5, 0)])
	for s in shops:
		places.append(["shop " + String(s[1]), (s[0] as Vector3) + Vector3(0, 0.5, 0)])
	for z in zips:
		var zc: Vector3 = (z.box as AABB).get_center()
		places.append(["top of the zip at %.0f, %.0f" % [zc.x, zc.z], Vector3(zc.x, (z.box as AABB).end.y + 0.5, zc.z) - (z.n as Vector3) * 2.0])
	var mid := ["the middle", Vector3(0, height(0, 0) + 0.5, 0)]
	for p in places:
		out.append(_route(map, mid, p))
	for pair in [["west rocks", "NE rocks"], ["mill", "lookout"], ["barn", "cabin 3"]]:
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
	q.path_search_max_polygons = 0
	var res := NavigationPathQueryResult3D.new()
	NavigationServer3D.query_path(q, res)
	var path := res.path
	var length := 0.0
	for k in range(1, path.size()):
		length += path[k - 1].distance_to(path[k])
	var reached := path.size() > 0 and path[path.size() - 1].distance_to(q.target_position) < 1.5 and q.target_position.distance_to(b[1]) < 2.0
	return "%s -> %s: %.0f m walked, %.1f s at run speed%s" % [a[0], b[0], length, length / RUN, "" if reached else " (NO PATH)"]
