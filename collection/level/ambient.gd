extends Node3D
## What drifts about the maps (Pete, 8 Dec: "make maps feel alive"; "Continue with the rest" of the review):
## - Cloud shadows: soft shadows of clouds slide across the ground downwind (both maps). Each is a big Decal with a
##   cloud's soft shape that darkens what it falls on, and it only falls on what's on CLOUD_LAYER: on the Valley
##   everything but the Fort's cave; on the Mansion the lawn, the hedges, the grounds and fields beyond and what's up on
##   the roof, never the rooms (so a cloud never darkens a floor indoors; the house's walls stay in the sun).
## - Leaves: now and then a leaf comes off one of the round leafy trees near you, more in a gust, flutters and tumbles
##   down, lies on the ground a while and shrinks away (both maps; never the pines).
## - Dust: indoors, specks of dust drift in the air, seen only where the sun falls on them, so they glint in the light
##   through the windows and skylights and nowhere else (the Mansion's rooms; the Valley's huts, barn, mill and boathouse).
## All a look only. How: the clouds are a few Decal nodes moved once a frame; the leaves one MultiMesh (at most 36 moved
## a frame); the dust one MultiMesh that's never touched: its specks drift in the vertex shader and wrap round a box
## that follows the camera, and they're drawn by the sun's light alone (nothing in the shade, nothing outdoors).

const Wind := preload("res://level/wind.gd")
const Trees := preload("res://level/trees.gd")
const Valley := preload("res://level/valley.gd")

const CLOUD_LAYER := 1 << 10        # render layer 11: what the cloud shadows fall on
const CAVE_LAYER := 1 << 18         # (valley_fort.gd) the Fort's cave: no sun, no clouds
const CLOUD_DRIFT := 2.4            # m/s, downwind (wind.gd DIR)
const CLOUD_DARK := 0.58           # how far a cloud's thickest middle pulls what it falls on towards its shade
const CLOUD_SHADE := Color(0.1, 0.12, 0.19)
## the Mansion's house, up to the underside of its roof: no cloud shadow on anything in it
const HOUSE := AABB(Vector3(-40.6, -0.6, -27.6), Vector3(81.2, 11.7, 55.2))
const ROOF_Y := 11.0                # above this, the roof's things are outdoors

const LEAF_MAX := 36
const LEAF_NEAR := 28.0             # only trees this near you (across) drop leaves
const LEAF_SIZE := 0.16             # m long: cartoon big, so they read
const LEAF_LIE := 7.0               # seconds a leaf lies on the ground before it shrinks away
const LEAF_COLS := [Color("#4c9638"), Color("#5aa83c"), Color("#3f8530"), Color("#79a83a"), Color("#a7b046")]

const DUST_N := 700
const DUST_BOX := 8.0               # m: the box of air round the camera the specks fill
## the Valley's buildings (1v1's units: x, z, width along x, depth along z; valley.gd HUTS and wildlife.gd BOATHOUSE)
const VALLEY_ROOMS := [[18, -40, 10, 8], [42, -38, 10, 8], [51.5, -25, 10, 8], [-48, 8, 16, 12], [-40, -38, 6, 5.5], [50.0, 14.5, 11.0, 9.4]]
const S := 1.3

const DUST := """shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, world_vertex_coords;
uniform float box = 8.0;
uniform float size = 0.011;
uniform float glow = 1.6;
uniform vec4 room = vec4(-1e4, -1e4, 1e4, 1e4);   // x0, z0, x1, z1: the specks only show inside it
uniform vec2 room_y = vec2(-1e4, 1e4);
varying float fade;
void vertex() {
	vec3 base = MODEL_MATRIX[3].xyz;
	vec3 local = VERTEX - base;
	float seed = fract(sin(dot(base, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
	vec3 drift = vec3(sin(TIME * 0.13 + seed * 6.28) * 0.5 + TIME * 0.035,
			sin(TIME * 0.07 + seed * 11.0) * 0.35 + TIME * (0.004 + seed * 0.006),
			cos(TIME * 0.11 + seed * 3.7) * 0.5 + TIME * 0.022);
	vec3 cam = CAMERA_POSITION_WORLD;
	vec3 p = mod(base + drift - cam + box * 0.5, vec3(box)) - box * 0.5 + cam;
	vec3 right = INV_VIEW_MATRIX[0].xyz;
	vec3 up = INV_VIEW_MATRIX[1].xyz;
	VERTEX = p + (right * local.x + up * local.y) * size * (0.6 + 0.8 * seed);
	NORMAL = INV_VIEW_MATRIX[2].xyz;
	float d = length(p - cam);
	float inside = step(room.x, p.x) * step(p.x, room.z) * step(room.y, p.z) * step(p.z, room.w) * step(room_y.x, p.y) * step(p.y, room_y.y);
	fade = inside * smoothstep(box * 0.5, box * 0.3, d) * smoothstep(0.35, 0.9, d) * (0.55 + 0.45 * sin(TIME * (0.6 + seed) + seed * 30.0));
}
void fragment() {
	float r = length(UV - 0.5) * 2.0;
	ALBEDO = vec3(0.0);
	ALPHA = fade * smoothstep(1.0, 0.15, r);
}
void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		SPECULAR_LIGHT += ATTENUATION * LIGHT_COLOR * glow;
	}
}
"""

## soft wisps rising and fading (steam off the hot tubs): quads facing you, each starting somewhere on a disc
const WISPS := """shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, world_vertex_coords, shadows_disabled;
uniform vec4 col : source_color = vec4(1.0, 1.0, 1.0, 0.16);
uniform float rise = 1.2;
uniform float size = 0.5;
uniform float life = 4.0;
uniform vec2 wind = vec2(0.8, 0.6);
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
varying float a;
void vertex() {
	float ph = UV2.x;
	float seed = UV2.y;
	vec3 start = VERTEX;   // (all a wisp's corners sit at its start; world_vertex_coords: already in the world)
	float k = fract(TIME / life + ph);
	vec3 p = start;
	p.y += k * rise;
	p.xz += normalize(wind) * k * k * rise * 0.35 + vec2(sin(TIME * 0.7 + seed * 20.0), cos(TIME * 0.6 + seed * 13.0)) * 0.12 * k;
	float s = size * (0.45 + k * 1.1);
	vec2 corner = UV - 0.5;
	float ang = seed * 6.28 + TIME * 0.25 * (seed - 0.5);
	corner = vec2(corner.x * cos(ang) - corner.y * sin(ang), corner.x * sin(ang) + corner.y * cos(ang));
	VERTEX = p + (INV_VIEW_MATRIX[0].xyz * corner.x + INV_VIEW_MATRIX[1].xyz * corner.y) * s;
	a = smoothstep(0.0, 0.25, k) * (1.0 - smoothstep(0.45, 1.0, k));
	UV = corner + 0.5;
}
void fragment() {
	vec2 q = (UV - 0.5) * 2.0;
	float r = length(q);
	float puff = smoothstep(1.0, 0.1, r) * (0.75 + 0.25 * sin(q.x * 5.0 + TIME * 0.8) * sin(q.y * 4.0 - TIME * 0.6));
	float depth = texture(depth_tex, SCREEN_UV).x;
	vec4 view = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	view.xyz /= view.w;
	float soft = clamp((VERTEX.z - view.z) / 0.35, 0.0, 1.0);
	ALBEDO = col.rgb;
	ALPHA = col.a * a * puff * soft;
}
"""

var level: Node3D
var valley: Node3D               # the Valley's map (null on the Mansion)
var _rng := RandomNumberGenerator.new()
var _clouds: Array = []          # [{decal, p (Vector2)}]
var _cloud_box := Rect2()
var cloud_meshes := 0            # (the checks) what the clouds fall on
var _leaves: MultiMesh
var leaves: Array = []           # [{p, v, axis, spin, t, st (0 falling, 1 lying), ph, i, rest (Basis), s}]
var leaf_trees: Array = []       # [{base, h, r, tree (the Valley's, or null)}]
var leaves_dropped := 0
var _leaf_t := 1.5
var _dust: MultiMeshInstance3D
var _dust_mat: ShaderMaterial
var _dust_room := -2             # which room the dust is in (-1 none)
var dust_shown := 0              # (the checks) frames the dust was drawn

func build(lv: Node3D, vm: Node3D) -> void:
	level = lv
	valley = vm
	name = "Ambient"
	_rng.seed = 41
	_make_clouds()
	_make_leaves()
	_make_dust()

# ---------------------------------------------------------------- cloud shadows

func _make_clouds() -> void:
	var texs: Array = []
	for k in 3:
		texs.append(_cloud_tex(k))
	var n := 10
	var y0 := -3.0
	var y1 := 16.0
	if valley:
		var hx := Valley.HX + 40.0
		var hz := Valley.HZ + 40.0
		_cloud_box = Rect2(-hx, -hz, hx * 2.0, hz * 2.0)
		y0 = -8.0
		y1 = 75.0
		n = 14
	else:
		_cloud_box = Rect2(-130, -110, 260, 220)
	for i in n:
		var d := Decal.new()
		d.name = "CloudShadow"
		var s := _rng.randf_range(38.0, 62.0)
		d.size = Vector3(s, y1 - y0, s * _rng.randf_range(0.6, 0.85))
		d.texture_albedo = texs[i % texs.size()]
		d.albedo_mix = CLOUD_DARK
		d.cull_mask = CLOUD_LAYER
		d.normal_fade = 0.0
		d.upper_fade = 0.0
		d.lower_fade = 0.0
		d.rotation.y = _rng.randf_range(-0.5, 0.5) - atan2(Wind.DIR.y, Wind.DIR.x)
		add_child(d)
		var p := Vector2(_rng.randf_range(_cloud_box.position.x, _cloud_box.end.x), _rng.randf_range(_cloud_box.position.y, _cloud_box.end.y))
		d.position = Vector3(p.x, (y0 + y1) * 0.5, p.y)
		_clouds.append({"decal": d, "p": p})
	_tag_outside()

## a cloud's soft shape: overlapping round puffs with a frayed edge, its shade in the colour, how thick it is in alpha
func _cloud_tex(k: int) -> ImageTexture:
	const N := 112
	var r := RandomNumberGenerator.new()
	r.seed = 300 + k
	var puffs: Array = []
	for j in r.randi_range(6, 9):
		var a := r.randf() * TAU
		var d := r.randf_range(0.0, 0.25)
		puffs.append(Vector3(0.5 + cos(a) * d, 0.5 + sin(a) * d * 0.8, r.randf_range(0.12, 0.2)))
	var noise := FastNoiseLite.new()
	noise.seed = 77 + k
	noise.frequency = 0.06
	noise.fractal_octaves = 3
	var img := Image.create(N, N, false, Image.FORMAT_RGBA8)
	for y in N:
		for x in N:
			var u := (x + 0.5) / N
			var v := (y + 0.5) / N
			var thick := 0.0
			for pf: Vector3 in puffs:
				thick = maxf(thick, 1.0 - Vector2(u - pf.x, v - pf.y).length() / pf.z)
			thick += noise.get_noise_2d(x, y) * 0.35
			var den := smoothstep(0.0, 0.65, thick)
			den *= smoothstep(0.5, 0.4, maxf(absf(u - 0.5), absf(v - 0.5)))
			img.set_pixel(x, y, Color(CLOUD_SHADE.r, CLOUD_SHADE.g, CLOUD_SHADE.b, den))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

## what the clouds fall on: on the Valley everything but the cave; on the Mansion what's outdoors (see the top)
func _tag_outside() -> void:
	for n in level.find_children("*", "GeometryInstance3D", true, false):
		var gi := n as GeometryInstance3D
		if (gi.layers & CAVE_LAYER) != 0 or (gi.layers & 1) == 0:
			continue
		var out := true
		if valley == null:
			var ab := gi.global_transform * gi.get_aabb()
			out = not ab.intersects(HOUSE) or ab.position.y >= ROOF_Y or (ab.size.y < 0.8 and ab.end.y < 0.4 and ab.size.x > 100.0)
		if out:
			gi.layers |= CLOUD_LAYER
			cloud_meshes += 1

func _tick_clouds(dt: float) -> void:
	var v := Wind.DIR.normalized() * CLOUD_DRIFT * dt
	for c in _clouds:
		var p: Vector2 = c.p + v
		p.x = wrapf(p.x, _cloud_box.position.x, _cloud_box.end.x)
		p.y = wrapf(p.y, _cloud_box.position.y, _cloud_box.end.y)
		c.p = p
		var d: Decal = c.decal
		d.position = Vector3(p.x, d.position.y, p.y)

# ---------------------------------------------------------------- falling leaves

func _make_leaves() -> void:
	_find_leaf_trees()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = _leaf_mesh()
	mm.instance_count = LEAF_MAX
	mm.visible_instance_count = 0
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "Leaves"
	mmi.multimesh = mm
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.75
	mmi.material_override = m
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	mmi.custom_aabb = AABB(Vector3(-1000, -100, -1000), Vector3(2000, 400, 2000))
	add_child(mmi)
	_leaves = mm

## the round leafy trees (not the pines): the Valley's own, and the Mansion's from trees.gd
func _find_leaf_trees() -> void:
	if valley:
		for tr in valley.features.trees:
			var look: MeshInstance3D = tr.get("look")
			if look == null or look.mesh == null or tr.piv == null:
				continue
			var ab := look.mesh.get_aabb()
			if ab.size.y <= 0.0 or ab.size.x / ab.size.y < 0.85:
				continue   # a pine
			var h: float = tr.h
			leaf_trees.append({"base": (tr.piv as Node3D).global_position, "h": h, "r": 0.42 * h * ab.size.x / ab.size.y, "tree": tr})
		return
	var leafy: Array = []
	for i in [0, 2]:
		var m := Trees.mesh("broad", i)
		if m:
			leafy.append(m)
	for n in level.find_children("*", "GeometryInstance3D", true, false):
		if n is MultiMeshInstance3D:
			var mm := (n as MultiMeshInstance3D).multimesh
			if mm and leafy.has(mm.mesh):
				for i in mm.instance_count:
					_add_leaf_tree((n as Node3D).global_transform * mm.get_instance_transform(i))
		elif n is MeshInstance3D and leafy.has((n as MeshInstance3D).mesh):
			_add_leaf_tree((n as Node3D).global_transform)

func _add_leaf_tree(xf: Transform3D) -> void:
	var h := xf.basis.y.length()
	leaf_trees.append({"base": xf.origin, "h": h, "r": 0.42 * xf.basis.x.length(), "tree": null})

## a leaf: pointed at both ends, folded a little along its middle, a darker midrib (0.16 m long, along +z)
func _leaf_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var L := LEAF_SIZE
	var W := L * 0.36
	var fold := W * 0.25
	var tip := Vector3(0, 0, L * 0.5)
	var stem := Vector3(0, 0, -L * 0.5)
	var mid_tip := Vector3(0, -fold * 0.3, L * 0.18)
	var mid_stem := Vector3(0, -fold * 0.3, -L * 0.22)
	var light := Color(1, 1, 1)
	var rib := Color(0.8, 0.85, 0.7)
	for s in [-1.0, 1.0]:
		var e1 := Vector3(s * W * 0.5, fold, L * 0.12)
		var e2 := Vector3(s * W * 0.42, fold * 0.8, -L * 0.2)
		for tri in [[stem, mid_stem, e2], [mid_stem, mid_tip, e1], [mid_stem, e1, e2], [mid_tip, tip, e1]]:
			for v: Vector3 in tri:
				st.set_color(rib if v.x == 0.0 else light)
				st.set_normal(Vector3.UP)
				st.add_vertex(v)
	return st.commit()

func _tick_leaves(dt: float) -> void:
	_leaf_t -= dt
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if _leaf_t <= 0.0 and cam and not leaf_trees.is_empty():
		_leaf_t = _rng.randf_range(0.2, 0.55)
		_drop_leaf(cam.global_position)
	var wd := Vector3(Wind.DIR.x, 0.0, Wind.DIR.y).normalized()
	var k := 0
	var i := 0
	while i < leaves.size():
		var lf: Dictionary = leaves[i]
		lf.t = float(lf.t) + dt
		var t: float = lf.t
		var ph: float = lf.ph
		if int(lf.st) == 0:
			var g := _gust(lf.p)
			var p: Vector3 = lf.p
			p += (wd * (0.35 + 0.9 * g) + Vector3(sin(t * 2.1 + ph) * 0.55, -0.7 - 0.3 * sin(t * 3.3 + ph), cos(t * 1.7 + ph * 1.3) * 0.5)) * dt
			var gy := _ground(p)
			if p.y <= gy + 0.012:
				p.y = gy + 0.012
				lf.st = 1
				lf.t = 0.0
				lf.rest = Basis(Vector3.UP, _rng.randf() * TAU) * Basis(Vector3.RIGHT, _rng.randf_range(-0.12, 0.12))
			lf.p = p
			var b := Basis(lf.axis, t * float(lf.spin)) * Basis(Vector3.RIGHT, sin(t * 2.6 + ph) * 0.9)
			_leaves.set_instance_transform(k, Transform3D(b, p))
		else:
			if t > LEAF_LIE + 1.2:
				leaves.remove_at(i)
				continue
			# (19 Dec, the fps review) a leaf lying still in the same slot as last frame is left as it is drawn; it was
			# sent again every frame (each send an order to the drawing thread). Slots move up when one before goes
			if t < LEAF_LIE and int(lf.slot) == k and bool(lf.posed):
				k += 1
				i += 1
				continue
			var s := 1.0 - smoothstep(LEAF_LIE, LEAF_LIE + 1.2, t)
			_leaves.set_instance_transform(k, Transform3D((lf.rest as Basis).scaled(Vector3.ONE * maxf(s, 0.001)), lf.p))
			lf.posed = true
		if int(lf.slot) != k:   # (its colour only when it comes to a slot)
			lf.slot = k
			_leaves.set_instance_color(k, lf.col)
		k += 1
		i += 1
	_leaves.visible_instance_count = k

## a leaf off a leafy tree within LEAF_NEAR of `near`, more likely in a gust
func _drop_leaf(near: Vector3) -> void:
	var near_trees: Array = []
	for tr in leaf_trees:
		var b: Vector3 = tr.base
		if Vector2(b.x - near.x, b.z - near.z).length() < LEAF_NEAR:
			var vt = tr.tree
			if vt == null or int(vt.st) == 0:
				near_trees.append(tr)
	if near_trees.is_empty():
		return
	var tr: Dictionary = near_trees[_rng.randi() % near_trees.size()]
	var base: Vector3 = tr.base
	if _rng.randf() > 0.3 + 0.7 * _gust(base):
		return
	if leaves.size() >= LEAF_MAX:   # the oldest lying leaf makes room
		var oldest := -1
		for i in leaves.size():
			if int(leaves[i].st) == 1 and (oldest < 0 or float(leaves[i].t) > float(leaves[oldest].t)):
				oldest = i
		if oldest < 0:
			return
		leaves.remove_at(oldest)
	var h: float = tr.h
	var a := _rng.randf() * TAU
	var r: float = float(tr.r) * sqrt(_rng.randf_range(0.15, 1.0))
	var p := base + Vector3(cos(a) * r, h * _rng.randf_range(0.38, 0.62), sin(a) * r)
	var axis := Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-0.3, 0.3), _rng.randf_range(-1, 1)).normalized()
	leaves.append({"p": p, "axis": axis if axis.length() > 0.1 else Vector3.RIGHT, "spin": _rng.randf_range(1.5, 4.0) * (1.0 if _rng.randf() < 0.5 else -1.0),
			"t": 0.0, "st": 0, "ph": _rng.randf() * TAU, "rest": Basis(), "col": LEAF_COLS[_rng.randi() % LEAF_COLS.size()], "slot": -1, "posed": false})
	leaves_dropped += 1

## where a falling leaf comes to rest: the ground (on the Valley the water's top where it's over water)
func _ground(p: Vector3) -> float:
	if valley == null:
		return 0.0
	var y: float = valley.height(p.x, p.z)
	var water: Node3D = valley.features.water
	if water and float(water.at(p.x, p.z).z) > 0.02:
		y = maxf(y, float(water.level_y))
	return y

## the wind's gusts at a spot (0 a lull, 1 a gust), as wind.gd's shader works them out (its TIME is the engine's)
func _gust(p: Vector3) -> float:
	var wd := Wind.DIR.normalized()
	var across := Vector2(-wd.y, wd.x)
	var t := fmod(Time.get_ticks_msec() / 1000.0, 3600.0)
	var xz := Vector2(p.x, p.z)
	var g := 0.5 + 0.5 * sin(xz.dot(wd) * 0.09 - t * 0.75 + sin(xz.dot(across) * 0.035) * 1.6)
	return g * g * (3.0 - 2.0 * g)

# ---------------------------------------------------------------- dust in the sunbeams

func _make_dust() -> void:
	var sh := Shader.new()
	sh.code = DUST
	_dust_mat = ShaderMaterial.new()
	_dust_mat.shader = sh
	_dust_mat.set_shader_parameter("box", DUST_BOX)
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = q
	mm.instance_count = DUST_N
	var r := RandomNumberGenerator.new()
	r.seed = 5
	for i in DUST_N:
		mm.set_instance_transform(i, Transform3D(Basis(), Vector3(r.randf(), r.randf(), r.randf()) * DUST_BOX))
	_dust = MultiMeshInstance3D.new()
	_dust.name = "Dust"
	_dust.multimesh = mm
	_dust.material_override = _dust_mat
	_dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_dust.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_dust.custom_aabb = AABB(Vector3(-1000, -100, -1000), Vector3(2000, 400, 2000))
	_dust.visible = false
	add_child(_dust)

## the room the camera's in: the Mansion's house (one), or which of the Valley's buildings (-1 outdoors)
func _room_of(p: Vector3) -> int:
	if valley == null:
		return 0 if absf(p.x) < 40.0 and absf(p.z) < 27.0 and p.y < 11.3 else -1
	for i in VALLEY_ROOMS.size():
		var rm: Array = VALLEY_ROOMS[i]
		if absf(p.x - float(rm[0]) * S) < float(rm[2]) * S * 0.5 and absf(p.z - float(rm[1]) * S) < float(rm[3]) * S * 0.5 and p.y < valley.height(p.x, p.z) + 8.0:
			return i
	return -1

func _tick_dust() -> void:
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam == null:
		return
	var p := cam.global_position
	var rm := _room_of(p)
	if rm != _dust_room:
		_dust_room = rm
		_dust.visible = rm >= 0
		if rm >= 0:
			if valley == null:
				_dust_mat.set_shader_parameter("room", Vector4(-40, -27, 40, 27))
				_dust_mat.set_shader_parameter("room_y", Vector2(-1.0, 11.3))
			else:
				var r: Array = VALLEY_ROOMS[rm]
				var c := Vector2(float(r[0]), float(r[1])) * S
				var hw := float(r[2]) * S * 0.5
				var hd := float(r[3]) * S * 0.5
				var gy: float = valley.height(c.x, c.y)
				_dust_mat.set_shader_parameter("room", Vector4(c.x - hw, c.y - hd, c.x + hw, c.y + hd))
				_dust_mat.set_shader_parameter("room_y", Vector2(gy - 1.0, gy + 8.0))
	if _dust.visible:
		dust_shown += 1

# ---------------------------------------------------------------- every frame

func _process(dt: float) -> void:
	dt = minf(dt, 0.05)
	_tick_clouds(dt)
	_tick_leaves(dt)
	_tick_dust()

# ---------------------------------------------------------------- shared: steam

## soft wisps rising off a disc of `radius` m (put the node at the disc's middle): `count` of them, each `size` m
## across at its start and growing, rising `rise` m over `life` seconds, `col` their colour and how see-through
static func wisps(count: int, radius: float, rise: float, size: float, life: float, col: Color) -> MeshInstance3D:
	var r := RandomNumberGenerator.new()
	r.seed = count * 31 + int(radius * 100.0)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in count:
		var a := r.randf() * TAU
		var d := radius * sqrt(r.randf())
		var p := Vector3(cos(a) * d, 0.0, sin(a) * d)
		var ph := float(i) / count + r.randf_range(-0.3, 0.3) / count
		var seed := r.randf()
		for c in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
			st.set_uv(c)
			st.set_uv2(Vector2(ph, seed))
			st.add_vertex(p)
	var mesh := st.commit()
	var sh := Shader.new()
	sh.code = WISPS
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("col", col)
	m.set_shader_parameter("rise", rise)
	m.set_shader_parameter("size", size)
	m.set_shader_parameter("life", life)
	m.set_shader_parameter("wind", Wind.DIR)
	var mi := MeshInstance3D.new()
	mi.name = "Wisps"
	mi.mesh = mesh
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	mi.custom_aabb = AABB(Vector3(-radius - 2.0, -1.0, -radius - 2.0), Vector3(radius * 2.0 + 4.0, rise + 3.0, radius * 2.0 + 4.0))
	return mi
