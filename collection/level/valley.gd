extends Node3D
## The Valley (Pete, 1 Dec: a second map, with Collection's rules; once it's in, it comes out of imok 1v1). Its look is
## 1v1's own Valley (level/valley/valley.glb), exported from the web game by tools/valley_export/ with the layout that
## goes with it (valley_layout.json: every collider box, the zips, spawns, the shop and the ground's heights). Both are
## scaled up uniformly by 1.3 here, so the playable ground is 156 × 130 m (1v1: 120 × 100).
## Pete's changes, 1 Dec: three bigger huts with a door at each end (made in the export: tools/valley_export/README.md);
## rocks collide by their own shape, so nobody sinks into them (the 31 rock meshes, rock_<n>, get colliders from their
## faces, on top of 1v1's boxes); a timber fence along two sides of the top of every rock you zip up to.
## The seven lift zips up the rocks ride like the Mansion's roof zips (ziplines.gd), with 1v1's landing on top; the two
## zips from rock to rock ride both ways. Water is one level you wade through.
## The moving water, grass and flowers, trees that fall when shot and window glass that breaks: valley_features.gd.
## The Fort in the middle (its roof, its cave and the cave's dragon, 4 Dec): valley_fort.gd, in place of 1v1's pond island.

const ValleyFeatures := preload("res://level/valley_features.gd")
const Horizon := preload("res://level/horizon.gd")
const ValleyDressing := preload("res://level/valley_dressing.gd")
const Decor := preload("res://level/valley_decor.gd")
const RopeBridges := preload("res://level/rope_bridges.gd")
const JumpPad := preload("res://jump_pad/jump_pad.gd")
const Buildings := preload("res://level/valley_buildings.gd")
const MillChute := preload("res://level/mill_chute.gd")
const Fort := preload("res://level/valley_fort.gd")
const Perches := preload("res://level/valley_perches.gd")
const Palette := preload("res://level/palette.gd")
const Materials := preload("res://level/materials.gd")
const RockLook := preload("res://level/rock_look.gd")
const MinimapPlan := preload("res://ui/minimap_plan.gd")
const S := 1.3
const LAYOUT := "res://level/valley/valley_layout.json"
const LOOK := "res://level/valley/valley.glb"
const HX := 78.0             # half the playable ground (1v1's 60 × 50, × 1.3)
const HZ := 65.0
const WATER_Y := -0.494      # 1v1's -0.38, × 1.3
const RUN := 8.6   # (fighter.gd RUN)
const CHUNK := 64            # ground collider cells per chunk side
const FENCE_H := 1.15
## 1v1's huts after the export's change (x, z, door side), its barn and mill: the walk-through buildings
const HUTS := [[18, -40, 10, 8], [42, -38, 10, 8], [51.5, -25, 10, 8], [-48, 8, 16, 12], [-40, -38, 6, 5.5]]
## a sharper copy of the rock drawing (tools/valley_hd/: the same cartoon drawing at 4x, so up close the cracks stay
## crisp instead of going soft; Pete, 4 Dec: the Valley keeps its cartoon look)
## (Pete, 4 Dec: "Valley looks washed out and not as sharp as Mansion") and of the 128 px planks, sidings and crates
const HD := {"valley_17.png": "res://level/valley/hd/valley_17_hd.png", "valley_4.png": "res://level/valley/hd/valley_4_hd.png",
	"valley_6.png": "res://level/valley/hd/valley_6_hd.png", "valley_7.png": "res://level/valley/hd/valley_7_hd.png",
	"valley_8.png": "res://level/valley/hd/valley_8_hd.png", "valley_9.png": "res://level/valley/hd/valley_9_hd.png",
	"valley_10.png": "res://level/valley/hd/valley_10_hd.png"}
## the rocks went a milky blue: a sky sheen on their faces. They get the shared matte finish (no sheen) and are pulled
## this far to the palette's warm rock grey (each keeps some of its own tint; the palest come down most)
const ROCK_PULL := 0.5
const SHOPS := [[[24, -1], "lake shore"], [[-44, -24], "mill path"], [[-20, 42], "south meadow"], [[34, -30], "village"]]

var level: Node3D
var layout: Dictionary = {}
var blocks: Array = []           # {name, pos (where you stand at it), aabb, kind ("hollow", "zip")}
var ground_spots: Array[Vector3] = []
var inside_spots: Array[Vector3] = []
var top_spots: Array[Vector3] = []
var zips: Array = []             # the lift zips: {box, n, over}, as level.roof_zips
var spawns: Array = []
var shops: Array = []
var boxes: Array[AABB] = []      # every collider box, scaled
var chunks := 0
var tris := 0
var rock_meshes := 0
var _g: Dictionary = {}          # the height grid
var _mat_fence: StandardMaterial3D
var _look_root: Node3D
var special: Array = []          # 1v1's tree trunks and window panes: {p ("tree" / "glass"), box, body}
var features: Node3D             # valley_features.gd
var dressing: Node3D             # valley_dressing.gd: launch pads, tyres, the ramp, signposts, crates and hay
var decor: Node3D                # valley_decor.gd: the three huts' shelves, pictures and hanging things
var bridges: Node3D              # rope_bridges.gd: the planks give under your feet
var barn_pad: Node3D             # jump_pad.gd: up to the barn's loft
var fort: Node3D                 # valley_fort.gd: the Fort in the pond, its roof and its cave (and dragon)
var perches: Node3D              # valley_perches.gd: a rock ledge high on each end wall, up a rope ladder
var island_faces := 0            # (the checks) faces of 1v1's pond island cut out of the look for it
var island_boxes := 0            # (the checks) and its collider boxes left out
var ladder_hidden := 0           # the loft ladder's look, taken out (the checks)
var armour_hidden := 0           # pieces of 1v1's armour plates taken out of the look (the checks)
# 1v1 lays armour plates (a dark plate, blue chevrons, a glowing ring) on its highest spots, and the export caught the
# two it had out, as scenery: one on a crag top by the zips, one up by the far corner. Collection has no armour (Pete,
# 4 Dec: "I saw armour on top of a rock by a zip in valley"), so they go. Where they stand, in the export's units.
const ARMOUR_AT := [Vector3(13.75, 9.4, -10.75), Vector3(48.75, 8.1, 39.25)]
## 1v1's own shop kiosk (a taller red one with a lit SHOP sign) came across in the export where the lake-shore shop
## stands. All four shops are now the Mansion's kiosk (level_builder.gd KIOSK; Pete, 4 Dec: "the same game pieces on
## both maps"), and a shop's sign only shows close up when it's open (30 Nov), so it goes: every piece inside this box
## (the export's units)
const OLD_KIOSK := AABB(Vector3(23.2, -0.6, -2.3), Vector3(1.7, 5.2, 2.6))
var kiosk_hidden := 0            # (the checks) pieces of it taken out
var buildings: Node3D            # valley_buildings.gd: big windows, empty rooms
var mill_chute: Node3D           # mill_chute.gd: the mill's chute in line with its wheel
var kit_faces := 0               # (the checks) faces of 1v1's zip kit cut out of the look
var load_ms := ""                # (the checks) what the buildings and the kit cost at load

func build(lv: Node3D) -> void:
	level = lv
	name = "Valley"
	layout = JSON.parse_string(FileAccess.open(LAYOUT, FileAccess.READ).get_as_text())
	_g = layout.grid
	_look()
	await lv.breathe("layout, look")   # (level_builder.gd breathe: a new frame between the big parts, 9 Dec)
	_ground()
	_colliders()
	await lv.breathe("ground, colliders")
	_zips()
	_edge_wall()
	bridges = RopeBridges.new()
	add_child(bridges)
	bridges.build(self, _look_root)
	await lv.breathe("zips, wall, bridges")
	var t0 := Time.get_ticks_msec()
	buildings = Buildings.new()
	add_child(buildings)
	buildings.build(self, _look_root)
	mill_chute = MillChute.new()   # (9 Dec) the mill's chute straight down onto its wheel
	add_child(mill_chute)
	mill_chute.build(_look_root)
	var t1 := Time.get_ticks_msec()
	_zip_kit()
	load_ms = "buildings %d ms, zip kit %d ms" % [t1 - t0, Time.get_ticks_msec() - t1]
	await lv.breathe("buildings, chute, zip kit")
	for s in layout.spawns:
		var p := Vector3(float(s.x) * S, float(s.y) * S, float(s.z) * S)
		spawns.append({"x": p.x, "y": maxf(p.y, height(p.x, p.z)), "z": p.z, "yaw": float(s.get("yaw", atan2(-p.x, -p.z)))})
	for s in SHOPS:
		var at := Vector2(float(s[0][0]), float(s[0][1])) * S
		shops.append([Vector3(at.x, height(at.x, at.y), at.y), String(s[1])])
	fort = Fort.new()   # (before the dressing: its pads land on the Fort's roof)
	add_child(fort)
	fort.build(self, _look_root)
	perches = Perches.new()   # (after the Fort: its rock; before the star spots: theirs are two of the tops)
	add_child(perches)
	perches.build(self)
	dressing = ValleyDressing.new()   # (before the star spots, so none lands in a crate)
	add_child(dressing)
	dressing.build(self)
	decor = Decor.new()   # (9 Dec) the three huts' own characters, on their walls and under new roof beams
	add_child(decor)
	decor.build(self)
	fort.bot_ways(dressing)
	await lv.breathe("fort, dressing, decor")
	_barn_pad()
	_buildings()
	_find_spots()
	_spawns_off_shops()
	features = ValleyFeatures.new()
	add_child(features)
	features.build(self, _look_root, special)
	await lv.breathe("pad, buildings, star spots, features")

# ---------------------------------------------------------------- the ground

## the ground's height here (1v1's grid, scaled), bilinear
func height(x: float, z: float) -> float:
	var fx := clampf((x / S - float(_g.x0)) / float(_g.step), 0.0, float(_g.nx) - 1.001)
	var fz := clampf((z / S - float(_g.z0)) / float(_g.step), 0.0, float(_g.nz) - 1.001)
	var i := int(fx)
	var j := int(fz)
	var u := fx - i
	var v := fz - j
	var h: Array = _g.h
	var nx: int = int(_g.nx)
	var a: float = h[j * nx + i]
	var b: float = h[j * nx + i + 1]
	var c: float = h[(j + 1) * nx + i]
	var d: float = h[(j + 1) * nx + i + 1]
	return (a * (1 - u) * (1 - v) + b * u * (1 - v) + c * (1 - u) * v + d * u * v) * S

## the ground's height here at most: the highest of the bilinear height and of either way a grid square splits into
## two triangles (the look and the collider needn't split alike). For laying a thing on the ground with nothing of the
## ground poking up through it (valley_dressing.gd's boardwalk and the feet of its walkways, 9 Dec).
func height_over(x: float, z: float) -> float:
	var fx := clampf((x / S - float(_g.x0)) / float(_g.step), 0.0, float(_g.nx) - 1.001)
	var fz := clampf((z / S - float(_g.z0)) / float(_g.step), 0.0, float(_g.nz) - 1.001)
	var i := int(fx)
	var j := int(fz)
	var u := fx - i
	var v := fz - j
	var h: Array = _g.h
	var nx: int = int(_g.nx)
	var a: float = h[j * nx + i]
	var b: float = h[j * nx + i + 1]
	var c: float = h[(j + 1) * nx + i]
	var d: float = h[(j + 1) * nx + i + 1]
	var bil := a * (1 - u) * (1 - v) + b * u * (1 - v) + c * (1 - u) * v + d * u * v
	var t1 := (a + (b - a) * u + (c - a) * v) if u + v <= 1.0 else (d + (c - d) * (1.0 - u) + (b - d) * (1.0 - v))
	var t2 := (a + (b - a) * u + (d - b) * v) if u >= v else (a + (c - a) * v + (d - c) * u)
	return maxf(bil, maxf(t1, t2)) * S

## the ground's collider, from the same grid the look was made from, in chunks
func _ground() -> void:
	var nx: int = int(_g.nx)
	var nz: int = int(_g.nz)
	var st: float = float(_g.step) * S
	var x0: float = float(_g.x0) * S
	var z0: float = float(_g.z0) * S
	var h: Array = _g.h
	var cj := 0
	while cj < nz - 1:
		var ci := 0
		while ci < nx - 1:
			var faces := PackedVector3Array()
			for j in range(cj, mini(cj + CHUNK, nz - 1)):
				for i in range(ci, mini(ci + CHUNK, nx - 1)):
					var a := Vector3(x0 + i * st, float(h[j * nx + i]) * S, z0 + j * st)
					var b := Vector3(x0 + (i + 1) * st, float(h[j * nx + i + 1]) * S, z0 + j * st)
					var c := Vector3(x0 + i * st, float(h[(j + 1) * nx + i]) * S, z0 + (j + 1) * st)
					var d := Vector3(x0 + (i + 1) * st, float(h[(j + 1) * nx + i + 1]) * S, z0 + (j + 1) * st)
					faces.append_array(PackedVector3Array([a, b, c, b, d, c]))
			var body := StaticBody3D.new()
			body.name = "GroundCollider"
			body.set_meta("surface", "grass")   # (footsteps, 8 Dec: audio/surfaces.gd)
			var cs := CollisionShape3D.new()
			var sh := ConcavePolygonShape3D.new()
			sh.set_faces(faces)
			sh.backface_collision = true
			cs.shape = sh
			body.add_child(cs)
			add_child(body)
			chunks += 1
			tris += faces.size() / 3
			ci += CHUNK
		cj += CHUNK

# ---------------------------------------------------------------- the look and the colliders

func _look() -> void:
	var root: Node = null
	if ResourceLoader.exists(LOOK):
		var ps: Resource = load(LOOK)
		if ps is PackedScene:
			root = (ps as PackedScene).instantiate()
	if root == null and FileAccess.file_exists(LOOK):
		var doc := GLTFDocument.new()
		var st := GLTFState.new()
		if doc.append_from_file(ProjectSettings.globalize_path(LOOK), st) == OK:
			root = doc.generate_scene(st)
	if root == null:
		push_warning("valley.gd: no look (%s)" % LOOK)
		return
	var look := root as Node3D
	look.name = "Look"
	look.scale = Vector3.ONE * S
	add_child(look)
	_look_root = look
	_horizon()
	for n in look.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		var nm := String(mi.name)
		mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		var ab := mi.get_aabb()
		if ab.size.x > 400.0 and ab.size.y < 0.01:   # 1v1's flat blue sea round the rocks: _horizon() instead
			mi.visible = false
			continue
		if _is_loft_ladder(look.global_transform.affine_inverse() * mi.global_transform * ab):   # the barn's loft ladder: a jump pad instead (4 Dec, _barn_pad)
			mi.queue_free()
			ladder_hidden += 1
			continue
		if _is_armour(look.global_transform.affine_inverse() * mi.global_transform * ab):   # 1v1's armour plates (4 Dec)
			mi.queue_free()
			armour_hidden += 1
			continue
		if OLD_KIOSK.encloses(look.global_transform.affine_inverse() * mi.global_transform * ab):   # 1v1's own shop (4 Dec)
			mi.queue_free()
			kiosk_hidden += 1
			continue
		if nm != "valley_ground":   # 1v1's pond island, its ramp and its flag: the Fort stands there (valley_fort.gd)
			island_faces += Fort.cut_mesh(mi, look.global_transform.affine_inverse() * mi.global_transform)
		if nm == "valley_ground":
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_ground_look(mi)
		elif nm.begins_with("rock_"):   # (Pete, 1 Dec: nobody sinks into a rock) collide with the rock's own faces
			rocks_out += _rock_cut(mi, look.global_transform.affine_inverse() * mi.global_transform)
			mi.create_trimesh_collision()
			rock_meshes += 1
		for si in mi.get_surface_override_material_count():
			var m := mi.get_active_material(si) as BaseMaterial3D
			if m:
				m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
				if m.albedo_texture and HD.has(m.albedo_texture.resource_path.get_file()):
					m.albedo_texture = load(HD[m.albedo_texture.resource_path.get_file()])
				if m and nm.begins_with("rock_"):
					Palette.pull(m, Palette.ROCK, ROCK_PULL)
					Materials.finish(m, "matte")
					mi.set_surface_override_material(si, RockLook.make(m))   # (4 Dec) the rock look: rock.gdshader
				elif m:
					_to_palette(m)

## Whole rocks taken out of the map, look and collider (1v1's units). The rock meshes are many rocks in one mesh each,
## so a rock is found as a lump: faces joined at their corners. Every lump wholly inside one of these boxes goes, and
## so does each of 1v1's collider boxes wholly inside one (_colliders).
const ROCKS_OUT := [
	[45.3, -3.0, -38.3, 50.7, 4.0, -33.4],   # (the rock is 45.77..50.23, 0.4..3.3, -37.73..-33.47; the barrels just south of it stay) (Pete, 9 Dec) the boulder that came through the music hut's east wall, onto its floor and across half its door
]
var rocks_out := 0               # (the checks) rock faces taken out
var rock_boxes := 0              # (the checks) and their collider boxes left out

func _rock_box(r: Array) -> AABB:
	return AABB(Vector3(r[0], r[1], r[2]), Vector3(r[3], r[4], r[5]) - Vector3(r[0], r[1], r[2]))

## a 1v1 collider box (metres) that belonged to a rock taken out
func _rock_gone(box: AABB) -> bool:
	for r: Array in ROCKS_OUT:
		var b := _rock_box(r)
		if AABB(b.position * S, b.size * S).encloses(box):
			return true
	return false

func _lump(parent: Dictionary, k: Vector3i) -> Vector3i:
	while parent[k] != k:
		parent[k] = parent[parent[k]]
		k = parent[k]
	return k

## xf: from the mesh to the look's root (1v1's units). Returns how many faces went.
func _rock_cut(mi: MeshInstance3D, xf: Transform3D) -> int:
	if not mi.mesh is ArrayMesh:
		return 0
	var ab := xf * mi.get_aabb()
	var any := false
	for r: Array in ROCKS_OUT:
		any = any or ab.intersects(_rock_box(r))
	if not any:
		return 0
	var src := mi.mesh as ArrayMesh
	var out := ArrayMesh.new()
	var mats: Array = []
	var gone := 0
	for si in src.get_surface_count():
		mats.append(mi.get_surface_override_material(si))
		var arr := src.surface_get_arrays(si)
		var prim := src.surface_get_primitive_type(si)
		if prim == Mesh.PRIMITIVE_TRIANGLES:
			var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			for r: Array in ROCKS_OUT:
				var box := _rock_box(r)
				var inside := PackedByteArray()
				inside.resize(vs.size())
				var hit := false
				for i in vs.size():
					if box.has_point(xf * vs[i]):
						inside[i] = 1
						hit = true
				if not hit:
					continue
				var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(vs.size()))
				var parent := {}   # a corner's place -> its lump (corners at one place are one corner)
				var open := {}     # places in the box that a face reaching out of the box uses too
				for t in range(0, idx.size(), 3):
					var whole := inside[idx[t]] == 1 and inside[idx[t + 1]] == 1 and inside[idx[t + 2]] == 1
					var first := Vector3i.ZERO
					for k in 3:
						if inside[idx[t + k]] == 0:
							continue
						var key := Vector3i((vs[idx[t + k]] * 1000.0).round())
						if not whole:
							open[key] = true
							continue
						if not parent.has(key):
							parent[key] = key
						if k == 0:
							first = key
						else:
							parent[_lump(parent, key)] = _lump(parent, first)
				var stays := {}    # lumps that run on out of the box
				for key: Vector3i in open:
					if parent.has(key):
						stays[_lump(parent, key)] = true
				var keep := PackedInt32Array()
				for t in range(0, idx.size(), 3):
					if inside[idx[t]] == 1 and inside[idx[t + 1]] == 1 and inside[idx[t + 2]] == 1 \
							and not stays.has(_lump(parent, Vector3i((vs[idx[t]] * 1000.0).round()))):
						gone += 1
						continue
					keep.append(idx[t])
					keep.append(idx[t + 1])
					keep.append(idx[t + 2])
				arr[Mesh.ARRAY_INDEX] = keep
			if arr[Mesh.ARRAY_INDEX] != null and (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).is_empty():
				mats.pop_back()
				continue
		out.add_surface_from_arrays(prim, arr)
		out.surface_set_material(out.get_surface_count() - 1, src.surface_get_material(si))
	if gone > 0:
		mi.mesh = out
		for si in mats.size():
			if mats[si] and si < out.get_surface_count():
				mi.set_surface_override_material(si, mats[si])
	return gone

## the ground: its grass, path and sand colours are per point (1v1 tints its grass drawing with them), and its own
## shader (valley_ground.gdshader) draws the paths' edges crisp and gives the paths the shared gravel drawing
## (Pete, 4 Dec: "Valley looks washed out and not as sharp as Mansion")
const GROUND_SHADER := preload("res://level/valley_ground.gdshader")
const GROUND_DIRT := "res://level/style/kit_gravel.png"

func _ground_look(mi: MeshInstance3D) -> void:
	var old := mi.get_active_material(0) as BaseMaterial3D
	var sm := ShaderMaterial.new()
	sm.shader = GROUND_SHADER
	sm.set_shader_parameter("grass_tex", old.albedo_texture if old else null)
	var dirt: Texture2D = load(GROUND_DIRT)
	sm.set_shader_parameter("dirt_tex", dirt)
	var mean := Palette.tex_mean(dirt).srgb_to_linear()
	sm.set_shader_parameter("dirt_mean", Vector3(mean.r, mean.g, mean.b))
	for si in mi.mesh.get_surface_count():
		mi.set_surface_override_material(si, sm)

## the Valley's timber, its barn red and its water onto the shared palette, as the Mansion's are (level_builder.gd
## _to_palette, same shares), so the huts and the Mansion's floors are one wood, the barn and the brick one red, the
## lake and the pool one water. Painted planks (green, teal) keep their colour; the game pieces aren't touched.
const WOOD_TEX := ["valley_4.png", "valley_6.png", "valley_7.png", "valley_8.png"]
const WATER_TEX := "valley_1.png"

func _to_palette(m: BaseMaterial3D) -> void:
	if m.albedo_texture == null or m.has_meta("palette"):
		return
	var file := m.albedo_texture.resource_path.get_file()
	if file.ends_with("_hd.png"):   # (swapped above: go by its original's name)
		for k in HD:
			if HD[k] == m.albedo_texture.resource_path:
				file = k
	var c := Palette.shown(m)
	if file == WATER_TEX:
		Palette.pull(m, Palette.WATER, 0.5)
	elif file in WOOD_TEX and Palette.sat(c) > 0.3 and c.r > c.g and c.g > c.b:   # bare timber or barn paint
		if c.g < c.r * 0.45:
			Palette.pull(m, Palette.BRICK, 0.55)
		else:
			Palette.pull(m, Palette.nearest(c, ["wood_light", "wood_dark"]), 0.5)
		Materials.finish(m, "wood")

## a piece of the look that is just the loft ladder (local, unscaled 1v1 units: a thin piece standing in its box)
## a small piece (under 0.9 m) within a metre of one of 1v1's armour plates
func _is_armour(ab: AABB) -> bool:
	if ab.size[ab.get_longest_axis_index()] > 0.9:
		return false
	for p in ARMOUR_AT:
		if ab.get_center().distance_to(p) < 1.0:
			return true
	return false

func _is_loft_ladder(ab: AABB) -> bool:
	for l in layout.get("ladders", []):
		var box := AABB(Vector3(l.x0, l.y0, l.z0), Vector3(l.x1, l.y1, l.z1) - Vector3(l.x0, l.y0, l.z0)).grow(0.3)
		box.size.y += 1.5   # (its rails stand up past the loft floor)
		if box.encloses(ab) and ab.size.length() < 6.0:
			return true
	return false

## the world beyond the rock ring (visual review 3 Dec, B2): 1v1 stood the rocks in a flat blue sea that showed from
## every rock top. Now wooded ground runs out from under the rocks (the sea's height) to a ring of mountains, the
## farthest with snow on top, fading into the haze (horizon.gd)
func _horizon() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1122026
	var root := Node3D.new()
	root.name = "Horizon"
	add_child(root)
	Horizon.ground(root, 2400.0, -1.43, [Color(0.17, 0.27, 0.15), Color(0.24, 0.35, 0.19), Color(0.30, 0.40, 0.22)], 60.0)
	Horizon.pines(root, rng, 3000, 120.0, 300.0, Vector2(116.0, 112.0), -1.43, 9.0, 17.0, Color(0.13, 0.30, 0.19))
	Horizon.ring(root, rng, [300.0, 420.0, 600.0, 850.0, 1150.0, 1500.0], [0.0, 12.0, 45.0, 120.0, 210.0, 160.0],
		Color(0.22, 0.33, 0.23), Color(0.62, 0.70, 0.80), 2.6, 185.0)

## 1v1's collider boxes, scaled (the look draws them; the tree trunks and window panes are kept for valley_features.gd)
func _colliders() -> void:
	for b in layout.boxes:
		var a: Array = b.b
		var box := AABB(Vector3(a[0], a[1], a[2]) * S, (Vector3(a[3], a[4], a[5]) - Vector3(a[0], a[1], a[2])) * S)
		if box.size.x < 0.01 or box.size.y < 0.01 or box.size.z < 0.01:
			continue
		if float(a[3]) - float(a[0]) < 0.3 and float(a[5]) - float(a[2]) < 0.3 and float(a[4]) - float(a[1]) > 8.5:
			continue   # 1v1's zip posts (9 m tall so nobody stands on one): gone with the kit (_zip_kit)
		if Buildings.drops(box):
			continue   # a window filled in or made bigger, or something taken out of a building (valley_buildings.gd)
		if MillChute.drops(box):
			continue   # the mill's old feed trough (mill_chute.gd)
		if Fort.drops(box):
			island_boxes += 1
			continue   # 1v1's pond island: the Fort stands there
		if _lift_slab(a) != AABB():
			continue   # the stone slab at a lift's foot: gone with the kit
		if _rock_gone(box):
			rock_boxes += 1
			continue   # a rock taken out (ROCKS_OUT)
		boxes.append(box)
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = box.size
		cs.shape = sh
		body.add_child(cs)
		body.position = box.get_center()
		add_child(body)
		if String(b.get("p", "")) in ["tree", "glass"]:
			special.append({"p": String(b.p), "box": box, "body": body})
	# the barn's loft ladder (layout.ladders) was a vertical zip; since 4 Dec it's gone, ladder and zip, for a jump pad
	# (_barn_pad)

## the barn's loft (Pete, 4 Dec: "The ladder inside the red wooden building is still there, as well as a zip, remove
## both"; "In terms of the jump up use a small pastel yellow round jump pad"): the pad stands on the barn floor where the
## ladder's foot was, in the gap in the loft's rail, and throws you up onto the loft. Bots take it too (a short cut up,
## and one back down off the edge).
func _barn_pad() -> void:
	if layout.ladders.is_empty():
		return
	var l: Dictionary = layout.ladders[0]
	var out := -Vector3(float(l.get("nx", 0)), 0, float(l.get("nz", 0)))   # from the loft's edge out over the barn floor
	var floor_y := float(l.y0) * S
	var top_y := float(l.y1) * S
	var edge := Vector3((float(l.x0) + float(l.x1)) * 0.5, 0, (float(l.z0) + float(l.z1)) * 0.5) * S
	var foot := edge + out * 1.7
	foot.y = floor_y
	var land := edge - out * 1.6
	land.y = top_y
	barn_pad = JumpPad.new()
	barn_pad.land = land
	add_child(barn_pad)
	barn_pad.position = foot
	boxes.append(AABB(foot + Vector3(-0.9, 0, -0.9), Vector3(1.8, 0.2, 1.8)))   # (nothing else lands on it)
	var a := foot + out * 1.8
	var side := Vector3(out.z, 0, -out.x) * 1.4   # (down beside the pad, not on it)
	var drop := edge + out * 2.5 + side + Vector3(0, floor_y, 0)
	var off := edge + out * 0.6 + side
	dressing.warps.append({"a": [a.x, floor_y, a.z], "b": [land.x, land.y, land.z], "t": [foot.x, foot.z], "c": 3.0})
	dressing.warps.append({"a": [land.x, land.y, land.z], "b": [drop.x, drop.y, drop.z], "t": [off.x, off.z], "c": 2.0})

## the highest collider top under (x, z) below `below`, or the ground
func floor_at(x: float, z: float, below: float) -> float:
	var y := height(x, z)
	for b in boxes:
		if x > b.position.x and x < b.end.x and z > b.position.z and z < b.end.z and b.end.y < below and b.end.y > y:
			y = b.end.y
	return y

## 1v1's lift zips up the rocks: ridden like the Mansion's roof zips, from the foot (a) up and over onto the landing on
## top (b); each top gets a timber fence along two sides (Pete, 1 Dec)
func _zips() -> void:
	_mat_fence = StandardMaterial3D.new()
	_mat_fence.albedo_color = Color("#8a6a48")
	_mat_fence.roughness = 0.85
	for zd in layout.zips:
		if not zd.get("vert", false):   # from rock to rock: ridden both ways (ziplines.gd _add_cross; it draws the first's kit)
			var pa := Fort.roof_spot(Vector3(zd.a.x, zd.a.y, zd.a.z) * S)
			var pb := Fort.roof_spot(Vector3(zd.b.x, zd.b.y, zd.b.z) * S)
			var sag := float(zd.get("sag", 0.0)) * S
			level.cross_zips.append({"pad": pa, "to": pb, "sag": sag, "kit": true})
			level.cross_zips.append({"pad": pb, "to": pa, "sag": sag})
			continue
		var a := Vector3(zd.a.x, zd.a.y, zd.a.z) * S
		var b := Vector3(zd.b.x, zd.b.y, zd.b.z) * S
		var n := Vector3(a.x - b.x, 0, a.z - b.z).normalized()   # out from the rock, towards the rider at the foot
		var z := {"box": AABB(Vector3(a.x - 0.3, a.y, a.z - 0.3), Vector3(0.6, b.y - a.y, 0.6)), "n": n, "over": b + Vector3.UP * 0.02,
				"edge": _edge(b, n)}
		level.roof_zips.append(z)
		zips.append(z)
		top_spots.append(b)
		_fence_top(b, n)

## where a lift zip's post stands (ziplines.gd draws it): on the rock top just in from its edge, on the way from the
## landing `b` out towards the foot (`n`)
func _edge(b: Vector3, n: Vector3) -> Vector3:
	var last := b
	for k in range(1, 120):
		var q := b + n * (k * 0.1)
		if floor_at(q.x, q.z, b.y + 0.5) < b.y - 1.0:
			break
		last = q
	last -= n * 0.3
	last.y = floor_at(last.x, last.z, b.y + 0.5)
	return last

## one of 1v1's collider boxes (its units: min, max) if it is the 3 m stone slab a lift zip's foot stands on (its
## top level with the foot), else an empty AABB
func _lift_slab(a: Array) -> AABB:
	var lo := Vector3(float(a[0]), float(a[1]), float(a[2]))
	var hi := Vector3(float(a[3]), float(a[4]), float(a[5]))
	var sz := hi - lo
	if sz.x < 2.4 or sz.x > 3.6 or sz.z < 2.4 or sz.z > 3.6 or sz.y > 1.5:
		return AABB()
	for zd in layout.zips:
		if zd.get("vert", false) and float(zd.a.x) > lo.x and float(zd.a.x) < hi.x and float(zd.a.z) > lo.z and float(zd.a.z) < hi.z and absf(hi.y - float(zd.a.y)) < 0.15:
			return AABB(lo, sz)
	return AABB()

## 1v1's zip kit (Pete, 4 Dec: "Zip lines take up less space, less architecture and be super simple"): its 2.8 m plank
## pads, posts, jibs, braces, brass caps, pulleys and cables are cut out of the look (they are merged into bigger meshes
## by the export, so by where they stand: every face wholly inside the kit's space goes). ziplines.gd draws a slim post
## with a short arm and one cable in their place, and a handle; no pads.
func _zip_kit() -> void:
	if _look_root == null:
		return
	var boxes_k: Array[AABB] = []
	for b in layout.boxes:   # 1v1's stone slab at each lift's foot
		var sl := _lift_slab(b.b)
		if sl != AABB():
			boxes_k.append(sl.grow(0.05))
	var segs: Array = []   # [from, to, radius] (1v1's units)
	for zd in layout.zips:
		var a := Vector3(zd.a.x, zd.a.y, zd.a.z)
		var b := Vector3(zd.b.x, zd.b.y, zd.b.z)
		for p in [a, b]:
			boxes_k.append(AABB((p as Vector3) + Vector3(-1.5, -0.12, -1.5), Vector3(3.0, 0.32, 3.0)))
		var u := Vector3(float(zd.get("ux", 0.0)), 0, float(zd.get("uz", 0.0)))
		if zd.get("vert", false):
			var hy := b.y + 3.15
			var e := b + u * 1.85
			var dl := Vector2(b.x - a.x, b.z - a.z).length()
			var ye := hy + (b.y + 2.2 - hy) * (dl + 1.85) / maxf(dl, 0.1)
			segs.append([a + Vector3.UP * 1.2, Vector3(a.x, hy + 0.3, a.z), 0.45])   # the cable up and the handle on it
			segs.append([Vector3(a.x, hy, a.z), Vector3(e.x, ye, e.z), 0.35])        # the cable over to the post
			segs.append([Vector3(e.x, hy + 0.3, e.z) + u * 0.12, Vector3(a.x, hy + 0.3, a.z) - u * 0.35, 0.35])   # the jib
			segs.append([Vector3(e.x, b.y + 1.9, e.z), Vector3(e.x, hy + 0.22, e.z) - u * 2.4, 0.3])   # its brace
			segs.append([Vector3(e.x, b.y - 0.3, e.z), Vector3(e.x, hy + 0.7, e.z), 0.35])   # the post and its cap
		else:
			var A := Vector3(zd.A.x, zd.A.y, zd.A.z)
			var B := Vector3(zd.B.x, zd.B.y, zd.B.z)
			for pe in [[a, A], [b, B]]:
				var pp: Vector3 = pe[0]
				var ee: Vector3 = pe[1]
				segs.append([Vector3(ee.x, pp.y - 0.1, ee.z), Vector3(ee.x, ee.y + 0.7, ee.z), 0.35])
			var sag := float(zd.get("sag", 0.0))
			var prev := A
			for k in range(1, 49):   # the sagging cable (1v1's zipAt)
				var s := k / 48.0
				var q := A.lerp(B, s) - Vector3.UP * sag * 4.0 * s * (1.0 - s)
				segs.append([prev, q, 0.3])
				prev = q
	# (load time) which pieces are near each 4 m cell, so each point is tried against a few, not all
	var grid := {}
	var vols: Array = []
	for bx in boxes_k:
		vols.append(bx)
	for sg in segs:
		vols.append(sg)
	for vi in vols.size():
		var v: Variant = vols[vi]
		var box: AABB = v if v is AABB else AABB((v[0] as Vector3), Vector3.ZERO).expand(v[1]).grow(float(v[2]))
		for gx in range(floori(box.position.x / 4.0), floori(box.end.x / 4.0) + 1):
			for gz in range(floori(box.position.z / 4.0), floori(box.end.z / 4.0) + 1):
				var key := Vector2i(gx, gz)
				if not grid.has(key):
					grid[key] = []
				(grid[key] as Array).append(vi)
	for n in _look_root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		var nm := String(mi.name)
		if nm == "valley_ground" or nm.begins_with("rock_") or not mi.mesh is ArrayMesh:
			continue
		var xf: Transform3D = buildings._xf_to(mi, _look_root)   # (1v1's units)
		var src := mi.mesh as ArrayMesh
		var out := ArrayMesh.new()
		var cut := false
		for si in src.get_surface_count():
			var arr := src.surface_get_arrays(si)
			if src.surface_get_primitive_type(si) != Mesh.PRIMITIVE_TRIANGLES:
				out.add_surface_from_arrays(src.surface_get_primitive_type(si), arr)
				out.surface_set_material(si, src.surface_get_material(si))
				continue
			var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var inside := PackedByteArray()
			inside.resize(vs.size())
			var any := false
			for i in vs.size():
				var p := xf * vs[i]
				var hit := false
				for vi in grid.get(Vector2i(floori(p.x / 4.0), floori(p.z / 4.0)), []):
					var v: Variant = vols[vi]
					if (v is AABB and (v as AABB).has_point(p)) or (v is Array and _seg_dist(p, v[0], v[1]) < float(v[2])):
						hit = true
						break
				inside[i] = 1 if hit else 0
				any = any or hit
			if not any:
				out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
				out.surface_set_material(si, src.surface_get_material(si))
				continue
			var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(vs.size()))
			var keep := PackedInt32Array()
			for t in range(0, idx.size(), 3):
				if inside[idx[t]] == 1 and inside[idx[t + 1]] == 1 and inside[idx[t + 2]] == 1:
					kit_faces += 1
					cut = true
					continue
				keep.append_array(PackedInt32Array([idx[t], idx[t + 1], idx[t + 2]]))
			if keep.is_empty():
				keep = PackedInt32Array([0, 0, 0])
			arr[Mesh.ARRAY_INDEX] = keep
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			out.surface_set_material(si, src.surface_get_material(si))
		if cut:
			mi.mesh = out

static func _seg_dist(p: Vector3, a: Vector3, b: Vector3) -> float:
	var ab := b - a
	var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 1e-6), 0.0, 1.0)
	return p.distance_to(a + ab * t)

func _fence_top(b: Vector3, n: Vector3) -> void:
	var top := AABB()
	var found := false
	for bx in boxes:
		if absf(bx.end.y - b.y) < 0.35 and b.x > bx.position.x - 0.2 and b.x < bx.end.x + 0.2 and b.z > bx.position.z - 0.2 and b.z < bx.end.z + 0.2:
			if not found or bx.size.x * bx.size.z > top.size.x * top.size.z:
				top = bx
				found = true
	if not found:
		return
	blocks.append({"name": "zip rock at %.0f, %.0f" % [b.x, b.z], "pos": b, "aabb": top.grow(0.5), "kind": "zip"})
	# the edge the zip comes up (nearest the foot): fenced either side of a 2.6 m gap where you land; and the edge beside
	# it facing the middle of the valley
	var to_mid := Vector3(-b.x, 0, -b.z).normalized()
	var along_x := absf(n.z) > absf(n.x)   # the zip edge runs along x
	var y := top.end.y + FENCE_H * 0.5
	if along_x:
		var zz := top.end.z - 0.15 if n.z > 0.0 else top.position.z + 0.15
		_fence_run(Vector3(top.position.x, y, zz), Vector3(b.x - 1.3, y, zz))
		_fence_run(Vector3(b.x + 1.3, y, zz), Vector3(top.end.x, y, zz))
		var xx := top.end.x - 0.15 if to_mid.x > 0.0 else top.position.x + 0.15
		_fence_run(Vector3(xx, y, top.position.z), Vector3(xx, y, top.end.z))
	else:
		var xx2 := top.end.x - 0.15 if n.x > 0.0 else top.position.x + 0.15
		_fence_run(Vector3(xx2, y, top.position.z), Vector3(xx2, y, b.z - 1.3))
		_fence_run(Vector3(xx2, y, b.z + 1.3), Vector3(xx2, y, top.end.z))
		var zz2 := top.end.z - 0.15 if to_mid.z > 0.0 else top.position.z + 0.15
		_fence_run(Vector3(top.position.x, y, zz2), Vector3(top.end.x, y, zz2))

func _fence_run(p0: Vector3, p1: Vector3) -> void:
	var length := p0.distance_to(p1)
	if length < 0.4:
		return
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(length, FENCE_H, 0.1)
	mi.mesh = bm
	mi.material_override = _mat_fence
	mi.position = (p0 + p1) * 0.5
	mi.rotation.y = -atan2(p1.z - p0.z, p1.x - p0.x)
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(mi)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = bm.size
	cs.shape = sh
	body.add_child(cs)
	mi.add_child(body)
	boxes.append(AABB((p0 + p1) * 0.5 - Vector3(0.1, FENCE_H * 0.5, 0.1), Vector3(0.2, FENCE_H, 0.2)))

## invisible walls just past the edge of the playable ground (1v1's cliffs stand there)
func _edge_wall() -> void:
	for s in [[Vector3(0, 30, -HZ - 1.5), Vector3(HX * 2 + 6, 80, 1)], [Vector3(0, 30, HZ + 1.5), Vector3(HX * 2 + 6, 80, 1)],
			[Vector3(-HX - 1.5, 30, 0), Vector3(1, 80, HZ * 2 + 6)], [Vector3(HX + 1.5, 30, 0), Vector3(1, 80, HZ * 2 + 6)]]:
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = s[1]
		cs.shape = bs
		body.add_child(cs)
		body.position = s[0]
		add_child(body)

## the walk-through buildings: spots on their floors, and an entry each for the checks' routes
func _buildings() -> void:
	var names := ["hut 1", "hut 2", "hut 3", "barn", "mill"]
	for k in HUTS.size():
		var hdef: Array = HUTS[k]
		var c := Vector2(float(hdef[0]), float(hdef[1])) * S
		var w := float(hdef[2]) * S
		var d := float(hdef[3]) * S
		var fy := floor_at(c.x, c.y, height(c.x, c.y) + 1.0)   # (the floor, not the roof)
		for o in [Vector2(-0.25, 0), Vector2(0.25, 0), Vector2(0, 0.2)]:
			inside_spots.append(Vector3(c.x + o.x * w, fy, c.y + o.y * d))
		var out := Vector2(-c.x, -c.y).normalized() * (maxf(w, d) * 0.5 + 2.5)
		var stand := Vector3(c.x + out.x, 0, c.y + out.y)
		stand.y = floor_at(stand.x, stand.z, height(stand.x, stand.z) + 1.0)
		blocks.append({"name": names[k], "pos": stand, "aabb": AABB(Vector3(c.x - w * 0.5, fy - 0.5, c.y - d * 0.5), Vector3(w, 4.0 * S, d)), "kind": "hollow"})

func _clear(p: Vector3, m: float) -> bool:
	for b in boxes:
		if b.grow(m).has_point(p + Vector3.UP * 0.9):
			return false
	return true

## (18 Dec, the review's M9) no spawn within SHOP_CLEAR of a shop, the Cove's rule (11 Dec): seven of 1v1's fifteen
## were, the closest 11.6 m. Each of those moves to the nearest open ground spot SHOP_CLEAR from every shop and 8 m from
## every other spawn, facing the map's middle
const SHOP_CLEAR := 24.0
var spawns_moved := 0   # (the checks)
func _spawns_off_shops() -> void:
	for i in spawns.size():
		var s: Dictionary = spawns[i]
		var at := Vector3(float(s.x), float(s.y), float(s.z))
		if shop_dist(at) >= SHOP_CLEAR:
			continue
		var best := Vector3.INF
		var best_d := 1e9
		for g in ground_spots:
			if shop_dist(g) < SHOP_CLEAR:
				continue
			var near := false
			for j in spawns.size():
				if j != i and Vector2(g.x - float(spawns[j].x), g.z - float(spawns[j].z)).length() < 8.0:
					near = true
					break
			var d := Vector2(g.x - at.x, g.z - at.z).length()
			if not near and d < best_d:
				best_d = d
				best = g
		if best != Vector3.INF:
			spawns[i] = {"x": best.x, "y": best.y, "z": best.z, "yaw": atan2(-best.x, -best.z)}
			spawns_moved += 1

## metres (across the ground) to the nearest shop
func shop_dist(p: Vector3) -> float:
	var d := 1e9
	for s in shops:
		var q: Vector3 = s[0]
		d = minf(d, Vector2(p.x - q.x, p.z - q.z).length())
	return d

## open ground every 3 m: dry, gentle, clear of every collider
func _find_spots() -> void:
	var x := -HX + 3.0
	while x <= HX - 3.0:
		var z := -HZ + 3.0
		while z <= HZ - 3.0:
			var p := Vector3(x, height(x, z), z)
			if p.y > WATER_Y + 0.3 and absf(height(x + 1.0, z) - height(x - 1.0, z)) + absf(height(x, z + 1.0) - height(x, z - 1.0)) < 1.0 and _clear(p, 0.5):
				ground_spots.append(p)
			z += 3.0
		x += 3.0

## the start screen's backdrop (ui/menu_backdrop.gd): slow camera moves round the valley
func backdrop_shots() -> Array:
	var out := []
	for s in [[[-60, 28, -50], [-40, 28, -60], [0, 2, 0], [5, 2, 0], 12.0], [[0, 0, 40], [-6, 0, 38], [20, 8, -12], [20, 10, -12], 11.0],
			[[60, 0, 10], [56, 0, 4], [36, 3, -50], [40, 3, -52], 11.0], [[-50, 0, -30], [-44, 0, -36], [-52, 3, -58], [-52, 4, -58], 10.0]]:
		var a := Vector3(s[0][0], s[0][1], s[0][2])
		var b := Vector3(s[1][0], s[1][1], s[1][2])
		if a.y < 10.0:
			a.y = height(a.x, a.z) + 1.9
			b.y = height(b.x, b.z) + 2.2
		out.append([a, b, Vector3(s[2][0], s[2][1], s[2][2]), Vector3(s[3][0], s[3][1], s[3][2]), s[4]])
	return out

## the minimap's picture: water and the colliders' footprints, px_per_m to a metre
## (15 Dec: drawn smooth, ui/minimap_plan.gd; the pieces are minimap_blocks())
func minimap_image(px_per_m: int) -> Image:
	return MinimapPlan.ground(-HX, -HZ, int(HX * 2.0), int(HZ * 2.0), px_per_m, height, WATER_Y,
			Color(0.3, 0.36, 0.28, 0.55), Color(0.3, 0.36, 0.28, 0.55), 1.0)

## the minimap's solid pieces: every collider over a metre square and a metre tall
func minimap_blocks() -> Array:
	var out: Array = []
	for b in boxes:
		if b.end.y - b.position.y > 1.0 and b.size.x * b.size.z > 1.0:
			out.append(Rect2(b.position.x, b.position.z, b.size.x, b.size.z))
	return out

# ---------------------------------------------------------------- what the game asks a map's builder (level/maps.gd)

var slope := 58.0            # (fighter.gd VALLEY_SLOPE) the rocks' steeper faces are walked up here
var climb_help := true       # jumping at a ledge just out of reach pulls you up (fighter._mantle), and bots get ledge links

func bounds() -> Dictionary:
	return {"x0": -HX, "x1": HX, "z0": -HZ, "z1": HZ}

## one-way bot links: the launch pads (valley_dressing.gd)
func warps() -> Array:
	return dressing.warps

## the climbs the bots' map joins foot to top, as the Mansion's layout lists a ladder: the perches' rope ladders
func lift_links() -> Array:
	return perches.links()

## where a star always comes as two: the perches (valley_perches.gd)
func twin_spots() -> Array[Vector3]:
	return perches.twin_spots

## Hide & Seek's hiding places (bot_brain _pick_hide_spot), as the Cove has (18 Dec, the review's M5: with none the bots
## hid out on the open ground the Valley's star spots mostly are): the buildings' floors, the barn's loft, and the open
## ground with something over it (under the footbridge, the boathouse, an overhang). Not the Fort's cave: its dragon.
var _hide_spots: Array[Vector3] = []
func hiding_spots() -> Array:
	if _hide_spots.is_empty() and is_inside_tree():
		_hide_spots.append_array(inside_spots)
		if barn_pad:
			_hide_spots.append(barn_pad.land)
		var space := get_world_3d().direct_space_state
		for p in ground_spots:
			var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.4, p + Vector3.UP * 7.0, 1)
			if not space.intersect_ray(q).is_empty():
				_hide_spots.append(p)
	return _hide_spots

## one-way bot links up stepping rocks, a jump each: the Fort's climb (valley_fort.gd)
func step_links() -> Array:
	return fort.step_links()

## one-way bot links by way of a perch their map has no floor on: [take-off, perch, landing, cost]. The boathouse
## roof (Pete, 11 Dec: "Ensure that bots climb/jump and scale all areas a human can"): you get onto it from the top of
## the pine at its south end (up the pine with a jump, a second and the pull-up; from its top a jump, a second and the
## pull-up onto the eaves), and nothing else reaches it
const VIA_LINKS := [[Vector3(68.0, 0.3, 5.0), Vector3(68.0, 4.14, 6.0), Vector3(68.0, 9.0, 13.2), 6.0]]

func via_links() -> Array:
	return VIA_LINKS

## the bots' navmesh, lowest y and height: from the river beds to the tops of the rocks
func nav_y() -> Vector2:
	return Vector2(-2.5, 22.0)

## King of the Hill's stand: the Fort's roof (game/modes/king_mode.gd)
## (Pete, 18 Dec, the review's M7) its landmarks on the minimap (ui/minimap.gd): the Fort and the mill
func minimap_marks() -> Array:
	var out: Array = [[Vector3((Fort.X0 + Fort.X1) * 0.5, Fort.ROOF_Y, (Fort.Z0 + Fort.Z1) * 0.5), "fort"]]
	for b in blocks:
		if String(b.name) == "mill":
			out.append([(b.aabb as AABB).get_center(), "mill"])
	return out

func crown_home(space: PhysicsDirectSpaceState3D) -> Vector3:
	var c := Vector3((Fort.X0 + Fort.X1) * 0.5, Fort.ROOF_Y, (Fort.Z0 + Fort.Z1) * 0.5 - 1.2)
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(c + Vector3.UP * 4.0, c + Vector3.DOWN * 3.0, 1))
	return hit.position if not hit.is_empty() else c

## Hide & Seek's pen, where the seekers count: [the spot (under it, the floor is found), yaw]: the Fort's roof
func pen_at() -> Array:
	return [Vector3((Fort.X0 + Fort.X1) * 0.5, Fort.ROOF_Y, (Fort.Z0 + Fort.Z1) * 0.5), 0.0]

## every frame of a match (collection_game.gd _tick_props)
func tick(dt: float, fighters: Array, game: Node) -> void:
	features.tick_trees(dt, fighters)   # felled trees grow back
	features.tick_water(dt, fighters)   # splashes and wading
	features.tick_grass(fighters)       # the grass parts round whoever runs through it
	dressing.tick(dt, fighters)         # launch pads and bouncy tyres
	bridges.tick(dt, fighters)          # the rope bridges' planks give underfoot
	if game.state == "fight":
		fort.tick(dt, fighters, game)   # the Fort's cave: its goodies or its dragon

## the countdown: everything back as it was
func reset_match() -> void:
	features.reset_trees()
	if fort:   # (12 Dec: Play again and Quit to menu keep the world)
		fort.reset_match()

## a shot hit col: a tree trunk falls at 320 (true: handled here)
func hit(col: Object, dmg: float, dir: Vector3, game: Node) -> bool:
	if col is StaticBody3D and col.has_meta("tree"):
		features.hit_tree(col, dmg, dir, game)
		return true
	return false

## a mine went off: trees close by fall away from it
func blast(at: Vector3, radius: float, game: Node) -> void:
	features.blast(at, radius, game)

## what a shot hit is made of, for its puff and its hole ("" for the game's own guess)
func surface(n: Node, normal: Vector3) -> String:
	if n.name.begins_with("GroundCollider"):
		return "dirt"
	if n.get_parent() and String(n.get_parent().name).begins_with("rock_"):
		return "stone"
	return "wood" if normal.y < 0.7 else "stone"   # (the huts, barn and fences are timber)

## where a bot runs from the Fort cave's dragon while it's awake, else Vector3.INF
func escape_for(f: Node) -> Vector3:
	return fort.escape_for(f) if fort else Vector3.INF

# ---------------------------------------------------------------- pace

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
	out.append("spots on the navigation mesh: %d of %d (ground %d, inside %d, rock tops %d); rock meshes colliding %d" % [covered, all.size(), ground_spots.size(), inside_spots.size(), top_spots.size(), rock_meshes])
	out.append("dressing: %s; bot short cuts %d" % [str(dressing.placed), dressing.warps.size()])
	out.append("hut decor: %d huts, %d pieces in %d draws; nothing that stands out from a wall comes lower than %.2f m over the floor (want %.2f or more)" % [decor.huts, decor.pieces, decor.draws, decor.lowest, decor.LOW])
	out.append("rocks taken out: %d faces, %d of 1v1's boxes (the boulder in the music hut's east door)" % [rocks_out, rock_boxes])
	out.append("rope bridges: %d planks that give underfoot, %d faces lifted out of the look" % [bridges.planks, bridges.faces])
	var spawn_near := 1e9
	var spawn_on := 0
	for s in spawns:
		var sp := Vector3(float(s.x), float(s.y), float(s.z))
		spawn_near = minf(spawn_near, shop_dist(sp))
		if NavigationServer3D.map_get_closest_point(map, sp).distance_to(sp) < 1.0:
			spawn_on += 1
	out.append("spawns: %d, %d moved off the shops; the nearest any is to a shop %.1f m (want %.0f or more); on the navigation mesh %d; hiding places %d" % [spawns.size(), spawns_moved, spawn_near, SHOP_CLEAR, spawn_on, hiding_spots().size()])
	var mid := ["the middle", Vector3(0, height(0, 0) + 0.5, 0)]
	for b in blocks:
		out.append(_route(map, mid, [b.name, (b.pos as Vector3) + Vector3(0, 0.5, 0)]))
	for s in shops:
		out.append(_route(map, mid, ["shop " + String(s[1]), (s[0] as Vector3) + Vector3(0, 0.5, 0)]))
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
