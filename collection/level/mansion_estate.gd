extends RefCounted
## The Mansion's estate beyond the boundary hedge (visual review 3 Dec, part B1; Pete: "lets do 1 then 2"). Scenery
## only: it all stands outside the grounds, behind the 40 m edge walls, casts no shadow and has no colliders.
## - a belt of mixed trees round all four sides, two deep, so the hedge has woods behind it instead of a lone canopy
##   sitting on its top (from the lawn the hedge hides every trunk: Pete saw "a tree poking through a wall")
## - the front stays open: a gravel drive on from the fountain to the far edge, lined with cypresses
## - fields beyond the lawn, and a ring of low wooded hills on the horizon fading into the haze
## Its trees come from props/outside/ like mansion_props.gd's GROUNDS (which keeps its four oaks and the cypress row).

const MansionProps := preload("res://level/mansion_props.gd")
const MansionEdits := preload("res://level/mansion_edits.gd")

const SEED := 3122026
const BROAD := ["outside/oak_tree", "outside/mature_oak", "outside/spreading_oak"]
const TALL := ["outside/dark_cypress", "outside/italian_cypress"]
## the belt's rows: distance out from the hedge (m), spacing along it (m), height range of the broad trees. The first
## row is far enough out that the widest canopy (an oak is ~1.6 times as wide as it is tall) stays clear of the hedge.
const ROWS := [[13.0, 11.0, 10.0, 13.5], [27.0, 13.0, 11.0, 15.0]]
const FRONT_GAP := 26.0         # no belt in front of the house within this x: the fountain, the drive and its avenue
const DRIVE_FROM := -46.0       # the drive runs from behind the fountain to the lawn's far edge
const DRIVE_TO := -150.0
const DRIVE_W := 5.0
const AVENUE_X := 6.5           # its cypresses, either side
const LAWN := 150.0             # the web lawn's half size (it's 300 m square)

static func apply(level: Node3D) -> Dictionary:
	var out := {"trees": 0, "avenue": 0, "missing": []}
	var off := OS.get_environment("COLLECTION_NO_PROPS")
	if not level.dressed or off == "1" or off == "grounds":
		return out
	var root := Node3D.new()
	root.name = "Estate"
	level.add_child(root)
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	var cache := {}
	var keep_clear: Array = []
	for t in MansionProps.GROUNDS:
		keep_clear.append(Vector2(t[0].x, t[0].z))
	for row in ROWS:
		for p in _ring(float(row[0]), float(row[1]), rng):
			if _near(p, keep_clear, 8.0):
				continue
			var tall := rng.randf() < 0.22
			var model: String = TALL[rng.randi() % TALL.size()] if tall else BROAD[rng.randi() % BROAD.size()]
			var h := rng.randf_range(8.0, 11.0) if tall else rng.randf_range(float(row[2]), float(row[3]))
			if _plant(root, cache, model, Vector3(p.x, 0, p.y), h, rng.randf_range(0.0, 360.0), out):
				out.trees += 1
				keep_clear.append(p)
	var z := -64.0
	while z > DRIVE_TO + 6.0:
		for sx in [-1.0, 1.0]:
			if _plant(root, cache, "outside/italian_cypress", Vector3(sx * AVENUE_X, 0, z), rng.randf_range(8.5, 9.5), rng.randf_range(0.0, 360.0), out):
				out.avenue += 1
		z -= 12.0
	_drive(root)
	_fields(root, rng)
	_lawn_fade(root)
	_hills(root, rng)
	for n in root.find_children("*", "GeometryInstance3D", true, false):
		var gi := n as GeometryInstance3D
		gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		gi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	return out

## points along the hedge's rectangle pushed out by `d`, every ~`step` m, jittered; none in front of the house's middle
static func _ring(d: float, step: float, rng: RandomNumberGenerator) -> Array:
	var gx: float = MansionEdits.GROUNDS.x1 + d
	var gz: float = MansionEdits.GROUNDS.z1 + d
	var pts: Array = []
	var sides := [[Vector2(-gx, -gz), Vector2(gx, -gz)], [Vector2(gx, -gz), Vector2(gx, gz)], [Vector2(gx, gz), Vector2(-gx, gz)], [Vector2(-gx, gz), Vector2(-gx, -gz)]]
	for s in sides:
		var a: Vector2 = s[0]
		var b: Vector2 = s[1]
		var n := int(ceil(a.distance_to(b) / step))
		for i in n:
			var p := a.lerp(b, (float(i) + rng.randf_range(0.2, 0.8)) / float(n))
			p += Vector2(rng.randf_range(-2.5, 2.5), rng.randf_range(-2.5, 2.5))
			if p.y < 0.0 and absf(p.x) < FRONT_GAP and absf(p.y) < gz + 4.0 and absf(p.y) > gz - 4.0:
				continue
			pts.append(p)
	return pts

static func _near(p: Vector2, others: Array, r: float) -> bool:
	for o in others:
		if p.distance_to(o) < r:
			return true
	return false

static func _plant(root: Node3D, cache: Dictionary, model: String, pos: Vector3, h: float, turn: float, out: Dictionary) -> bool:
	if not cache.has(model):
		var path := MansionProps.ROOT + model + ".glb"
		cache[model] = load(path) if ResourceLoader.exists(path) else null
	var ps: PackedScene = cache[model]
	if ps == null:
		if not model in out.missing:
			out.missing.append(model)
		return false
	MansionProps._stand(root, ps, pos, h, turn)
	return true

## a gravel drive on from the fountain, just above the lawn (the web's own path, where it runs, draws over it)
static func _drive(root: Node3D) -> void:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(DRIVE_W, DRIVE_FROM - DRIVE_TO)
	mi.mesh = pm
	var m := StandardMaterial3D.new()
	var nt := NoiseTexture2D.new()
	nt.width = 256
	nt.height = 256
	nt.seamless = true
	var fn := FastNoiseLite.new()
	fn.noise_type = FastNoiseLite.TYPE_CELLULAR
	fn.frequency = 0.09
	nt.noise = fn
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.52, 0.49, 0.44))
	ramp.set_color(1, Color(0.80, 0.77, 0.70))
	nt.color_ramp = ramp
	m.albedo_texture = nt
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3(0.6, 0.6, 0.6)
	m.roughness = 0.95
	mi.material_override = m
	root.add_child(mi)
	mi.position = Vector3(0, 0.012, (DRIVE_FROM + DRIVE_TO) * 0.5)   # (over the lawn fade, below)

## fields beyond the lawn: a patchwork of greens and straw, under the web lawn (which draws over its middle)
static func _fields(root: Node3D, rng: RandomNumberGenerator) -> void:
	var n := 40
	var img := Image.create(n, n, false, Image.FORMAT_RGB8)
	var cols := [Color(0.33, 0.45, 0.21), Color(0.42, 0.52, 0.24), Color(0.58, 0.57, 0.31), Color(0.29, 0.40, 0.19), Color(0.50, 0.50, 0.27), Color(0.38, 0.49, 0.26)]
	for y in n:
		for x in n:
			img.set_pixel(x, y, cols[rng.randi() % cols.size()])
	img.generate_mipmaps()
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	m.roughness = 1.0
	m.metallic_specular = 0.1
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(1800, 1800)
	mi.mesh = pm
	mi.material_override = m
	root.add_child(mi)
	mi.position = Vector3(0, -0.06, 0)

## the web lawn is a 300 m square of mown stripes, and its edge drew a hard line across the fields: a see-through
## meadow over it, clear behind the tree belt and fully meadow at the lawn's edge, so mown grass fades into rough
## (far off, the mown lawn's sheen at a low angle turned it a pale band before the fields: it's all meadow by FADE_FULL)
const FADE_IN := Vector2(80.0, 66.0)     # clear inside this (behind the belt's rows)
const FADE_FULL := Vector2(115.0, 100.0)
const MEADOW := Color(0.41, 0.49, 0.25)   # the fields' average, so the lawn's edge melts into them

static func _rect(h: Vector2) -> Array:
	return [Vector2(-h.x, -h.y), Vector2(h.x, -h.y), Vector2(h.x, h.y), Vector2(-h.x, h.y)]

static func _lawn_fade(root: Node3D) -> void:
	var clear := Color(MEADOW.r, MEADOW.g, MEADOW.b, 0.0)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for band in [[_rect(FADE_IN), clear, _rect(FADE_FULL), MEADOW], [_rect(FADE_FULL), MEADOW, _rect(Vector2(LAWN, LAWN)), MEADOW]]:
		var inner: Array = band[0]
		var outer: Array = band[2]
		for i in 4:
			var j := (i + 1) % 4
			var q := [[inner[i], band[1]], [inner[j], band[1]], [outer[j], band[3]], [outer[i], band[3]]]
			for k in [0, 2, 1, 0, 3, 2]:
				st.set_normal(Vector3.UP)
				st.set_color(q[k][1])
				st.add_vertex(Vector3(q[k][0].x, 0.004, q[k][0].y))
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true   # (like the fields' texture; read as linear it came out a pale cream)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.metallic_specular = 0.1
	m.roughness = 1.0
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = m
	root.add_child(mi)

## low wooded hills all round the horizon, from 400 m out, bluer and paler with distance (aerial perspective). Lit by
## the sun they came out near white whatever their colour, so they're unshaded: the colours are the final ones (sRGB,
## like the sky's own), with a little shading from the sun's direction worked out here.
const HILL_NEAR := Color(0.30, 0.40, 0.29)
const HILL_FAR := Color(0.60, 0.68, 0.78)   # a shade under the sky's horizon (0.74, 0.82, 0.91)

static func _hills(root: Node3D, rng: RandomNumberGenerator) -> void:
	var fn := FastNoiseLite.new()
	fn.seed = rng.randi()
	fn.frequency = 2.2
	var radii := [400.0, 470.0, 560.0, 680.0, 830.0, 1000.0]
	var lift := [0.0, 18.0, 42.0, 70.0, 95.0, 60.0]
	var to_sun := Basis.from_euler(Vector3(deg_to_rad(-48.0), deg_to_rad(35.0), 0.0)).z   # main.gd's sun
	var seg := 160
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var grid: Array = []
	for ri in radii.size():
		var row: Array = []
		for si in seg + 1:
			var a := TAU * float(si % seg) / float(seg)
			var dir := Vector2(cos(a), sin(a))
			var nz := fn.get_noise_2d(dir.x * (1.0 + ri * 0.35), dir.y * (1.0 + ri * 0.35)) * 0.5 + 0.5
			var h: float = float(lift[ri]) * (0.45 + 0.75 * nz)
			var r: float = float(radii[ri]) * (1.0 + (nz - 0.5) * 0.08)
			var c := HILL_NEAR.lerp(HILL_FAR, pow(float(ri) / float(radii.size() - 1), 0.8))
			row.append([Vector3(dir.x * r, h - 0.1, dir.y * r), c])
		grid.append(row)
	var last := radii.size() - 1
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
	for ri in radii.size() - 1:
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
	mi.mesh = st.commit()
	mi.material_override = m
	root.add_child(mi)
