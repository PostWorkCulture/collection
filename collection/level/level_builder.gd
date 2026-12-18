extends Node3D
## Builds the grey-box Mansion from level/mansion_layout.json, which is exported straight from the web game's Mansion
## (every solid box, ladder and spawn point, in the same metres and the same coordinates: x across, y up, z front to back,
## the front door facing -z). Grey-box look: light grey with a 1 m grid, a muted tint per room from the web colours,
## clear glass. Every box is solid, exactly as in the web game.
## Phase 6: level/mansion.glb is the web Mansion's own look (rooms, finishes, furniture, lamps), exported from the same build
## as the layout, so it lines up with these colliders box for box. When it loads, the grey-box drawing is skipped; the colliders,
## ladders and glass (drawn here so it can break) stay. Moving parts in it are named (lift_car, tramp_mat, disco_*, pool_water,
## portal_swirl) for level/mansion_features.gd to animate.

const MansionEdits := preload("res://level/mansion_edits.gd")
const MansionProps := preload("res://level/mansion_props.gd")
const MansionEstate := preload("res://level/mansion_estate.gd")
const MansionRoof := preload("res://level/mansion_roof.gd")
const Wildlife := preload("res://level/wildlife.gd")
const Ambient := preload("res://level/ambient.gd")
const MansionLife := preload("res://level/mansion_life.gd")
const MansionGrass := preload("res://level/mansion_grass.gd")
const Maps := preload("res://level/maps.gd")
const Palette := preload("res://level/palette.gd")
const Materials := preload("res://level/materials.gd")

## which map (set before build()): one of level/maps.gd's. The Mansion is built here from its layout; any other map
## by its own builder, `site` (level/maps.gd lists what the game asks of one). A site's map has no house: house,
## windows, lifts and the layout's boxes stay empty. valley_map is the site when it's the Valley (its own checks).
var map := "mansion"
var site: Node3D = null
var valley_map: Node3D = null

## the map's own words for the menus and the HUD
func text(what: String) -> String:
	return map_text(map, what)

## (the start screen, for the map chosen, built or not)
static func map_text(map: String, what: String) -> String:
	return Maps.text(map, what)

var layout: Dictionary = {}
var ladders: Array[AABB] = []
var ladder_normals: Array[Vector3] = []   # per ladder: out from the wall, towards whoever climbs it
var lifts: Array = []            # the 2 lifts and the fireman's pole: {box, nx, nz, rung}; ridden, not climbed
var cross_zips: Array = []       # (the Valley) zips from rock to rock, one entry each way: {pad, to, sag} (ziplines.gd)
var roof_zips: Array = []        # the ladders up to the roof, now fast vertical zips (Pete, 29 Nov; ziplines.gd): {box, n (out from the wall)}
var dressed := false             # mansion.glb loaded
var dressing: Node3D = null
var parts := {}                  # name -> Array of the GLB's named moving parts
var props: Array = []            # smashable furniture, crates, hedges and lamps: {body, kind, hp, hp0, node (its look), back}
var loose: Array = []            # the small things that get knocked about: {body (RigidBody3D), home (Transform3D), h, prop (index or -1)}
var box_nodes := {}              # box index -> the dressing node that draws it
var bodies := {}                 # box index -> its collider
var built_boxes: Array = []      # box index -> the box as built (after Pete's edits), null where taken out
var stair_boxes := {}            # box index -> true for a stair step
var windows: Array = []          # the 40 big windows: {body, ax (pane runs along x), at, a, b, s0 (sill), s1 (top)}
var spawns: Array = []
var house: Dictionary = {}
var step_floors: Array = []      # the floor pieces and what they're made of, for footsteps (audio/surfaces.gd, 8 Dec)
var step_floors_built := false   # (made on the first step, after Pete's edits have moved things, the rug included)
var shop_pos := Vector3.ZERO
var edits := {}                  # mansion_edits.gd's result: {scope (the telescope's pivot), ...}
var dressed_props := {}          # mansion_props.gd's result: {placed, grounds, missing}
var estate := {}                 # mansion_estate.gd's result: {trees, avenue, missing}
var roof_cover := {}             # mansion_roof.gd's result: {pieces, footprints ([Rect2, top] each, for the minimap)}
var wildlife: Node3D             # wildlife.gd: birds overhead (both maps); the Valley's roof birds, butterflies, dragonflies, fish
var ambient: Node3D              # ambient.gd: cloud shadows, falling leaves, dust in the sunbeams (both maps)
var life: Node3D                 # mansion_life.gd: the Mansion's fans, fire, tub steam, fountains, clock, robot vacuum
var grass: Node3D                # mansion_grass.gd: grass tufts on its lawns (18 Dec, G9)
var _removed: Node3D

var _grid_tex: ImageTexture
var _mats := {}
var skirting := 0     # skirting boards placed

## (9 Dec) what each part of the build took, in ms (the checks' load line)
var build_parts: PackedStringArray = []
var _part_t := 0

## (9 Dec) after each big part of the build, a new frame: built in one go, the Valley held the game in one frame for
## 5.8-8.2 s and the Mansion for 4.7 s, and Windows marks a window "not responding" when it hasn't answered for 5 s
## (Quit to menu, timed 9 Dec). main.gd pauses the tree while the map builds, so nothing in it moves half built.
func breathe(what: String) -> void:
	build_parts.append("%s %d" % [what, Time.get_ticks_msec() - _part_t])
	await get_tree().process_frame
	_part_t = Time.get_ticks_msec()

## the map, built over a few frames (await it)
func build() -> void:
	_part_t = Time.get_ticks_msec()
	if Maps.site_script(map) != null:
		await _build_site()
		return
	var f := FileAccess.open("res://level/mansion_layout.json", FileAccess.READ)
	layout = JSON.parse_string(f.get_as_text())
	layout.bounds = MansionEdits.GROUNDS.duplicate()   # (Pete, 1 Dec: the garden half as deep, open all round)
	house = layout.get("house", {})
	spawns = layout.get("spawns", [])
	var sh: Array = layout.get("shop", [])
	if sh.size() > 0:
		shop_pos = Vector3(sh[0].x, sh[0].y, sh[0].z)
	_grid_tex = _make_grid()
	_load_dressing()
	_build_ground()
	await breathe("layout, look, ground")
	_removed = Node3D.new()   # what Pete had taken out (mansion_edits.gd): its look parked here, hidden
	_removed.name = "Removed"
	_removed.visible = false
	add_child(_removed)
	built_boxes.resize(layout.boxes.size())
	for i in layout.boxes.size():
		var b: Dictionary = layout.boxes[i]
		if MansionEdits.removed(b):
			if box_nodes.has(i):
				(box_nodes[i] as Node).reparent(_removed, true)
				box_nodes.erase(i)
			continue
		var moved := MansionEdits.move_boundary(b)   # (its look: MansionEdits._move_hedges)
		if not moved.is_empty():
			b = moved
		if not MansionEdits.stair_step(b, layout.get("stairs", [])).is_empty():
			stair_boxes[i] = true
		b = MansionEdits.open_step(MansionEdits.move_scope_box(MansionEdits.move_box(b)), layout.get("stairs", []))
		b = MansionEdits.floor_glass(b)
		b = MansionEdits.move_lounger_box(b)
		built_boxes[i] = b
		_add_box(b, i)
	for l in layout.ladders:
		_add_ladder(l)
	for st in layout.get("stairs", []):
		_add_ramp(st)
	# the big windows (4.4 m wide on a 0.45 m sill since 24 Nov): {body, ax (runs along x), at, a, b, s0 (sill), s1 (top)}
	for w in layout.get("windows", []):
		var body: Variant = bodies.get(int(w.pane))
		if body == null:
			body = _glaze(w)
		windows.append({"body": body, "ax": bool(w.ax), "at": float(w.at), "a": float(w.a), "b": float(w.b), "s0": float(w.s0), "s1": float(w.s1)})
	_add_shop()
	await breathe("boxes, ladders, stairs, windows, shop")
	edits = MansionEdits.apply(self)
	dressed_props = MansionProps.apply(self)
	await breathe("edits, props")
	estate = MansionEstate.apply(self)
	roof_cover = MansionRoof.new().build(self)   # (Pete, 18 Dec, the review's M6)
	await breathe("estate")
	_add_wildlife(null)
	await breathe("life")
	_make_loose()
	if dressed:
		_add_skirting()
		_add_occluders()
	_collect_interior()
	await breathe("loose, skirting, occluders, interior")

## a map with its own builder (level/maps.gd), the Valley's level/valley.gd: its ground, water and pieces, its spawns,
## and its shops (the Mansion's kiosk) facing the middle of the map
func _build_site() -> void:
	_grid_tex = _make_grid()
	_removed = Node3D.new()
	_removed.name = "Removed"
	_removed.visible = false
	add_child(_removed)
	site = Maps.site_script(map).new()
	if map == "valley":
		valley_map = site
	add_child(site)
	await site.build(self)
	# (warps: the launch pads; ladders: a site's lifts, listed as the Mansion's are for the bots' links)
	layout = {"bounds": site.bounds(), "spawns": site.spawns,
			"ladders": site.lift_links() if site.has_method("lift_links") else [], "warps": site.warps(), "stairs": [], "windows": [], "boxes": []}
	if "lifts" in site:
		lifts.append_array(site.lifts)
	spawns = site.spawns
	var spots: Array = []
	for s in site.shops:
		var p: Vector3 = s[0]
		spots.append([p, Vector3(-p.x, 0, -p.z).normalized(), String(s[1])])
	shop_pos = spots[0][0]
	_add_shop(spots)
	if valley_map:   # (the Valley's roof birds, butterflies, dragonflies and fish are its own; the birds overhead fly on every map)
		_add_wildlife(valley_map)
	elif site.has_method("gull_flocks"):   # (Lighthouse Cove: gulls over the bay; nothing else of the Mansion's here)
		wildlife = Wildlife.new()
		add_child(wildlife)
		wildlife.build(self, null)
	await breathe("shops, life")

## (Pete, 8 Dec: maps that feel alive) the birds and the rest (level/wildlife.gd); cloud shadows, falling leaves and
## dust in the sunbeams (level/ambient.gd); on the Mansion its fans, fire, steam, fountains, clock and robot vacuum
## (level/mansion_life.gd)
func _add_wildlife(vm: Node3D) -> void:
	wildlife = Wildlife.new()
	add_child(wildlife)
	wildlife.build(self, vm)
	if vm == null and dressed:
		life = MansionLife.new()
		add_child(life)
		life.build(self)
		grass = MansionGrass.new()   # (18 Dec, G9) the Valley's tufts, thinly, on its lawns
		add_child(grass)
		grass.build(self)
	ambient = Ambient.new()   # (last: it marks what the clouds fall on, so it comes after everything outdoors is built)
	add_child(ambient)
	ambient.build(self, vm)

## the house's insides seen from outside (1 Dec, frame rate): every piece inside the house cast a shadow into the sun's
## shadow map, which drew all ~2,000 of them a second time although the roof keeps the sun off them (about half the
## draw calls looking at the house from a lawn). With the camera outside the house they cast no sun shadow; inside, as
## before (sun through a window still throws the furniture's shadow on the floor).
## Inside (AAA phase 8): only the pieces on your floor and within SHADOW_NEAR of you cast them; the rest of the house's
## furniture is behind walls, and drawing it into the sun's shadow map was most of what the slow rooms drew
var interior: Array = []         # [GeometryInstance3D, its own shadow setting, centre x/z (Vector2), bottom, top, big]
var _outside := -1               # as last applied
const SHADOW_NEAR := 24.0
const SHADOW_BIG := 4.0
const SHADOW_EVERY := 0.25       # seconds between updates inside
var _shadow_at := Vector3(1e9, 0, 0)
var _shadow_t := 0
# (AAA phase 8: the same as `interior` in packed arrays, and whether each casts now, so an update reads no node
# properties and only touches the pieces that change: 3.5 ms an update before)
var _in_xz := PackedVector2Array()
var _in_lo := PackedFloat32Array()
var _in_hi := PackedFloat32Array()
var _in_casts := PackedByteArray()

func _collect_interior() -> void:
	for n in find_children("*", "GeometryInstance3D", true, false):
		var gi := n as GeometryInstance3D
		var ab: AABB = gi.global_transform * gi.get_aabb()
		# wholly inside the outer walls (the merged meshes that span the house, its walls and roof among them, keep their shadows)
		if ab.position.x > -39.6 and ab.end.x < 39.6 and ab.position.z > -26.6 and ab.end.z < 26.6 and ab.get_center().y < 11.0:
			var c := ab.get_center()
			# (pieces over SHADOW_BIG across, the ceilings and floors among them, always keep the sun out when you're inside)
			var big := maxf(ab.size.x, ab.size.z) > SHADOW_BIG
			interior.append([gi, gi.cast_shadow, Vector2(c.x, c.z), -1e9 if big else ab.position.y, 1e9 if big else ab.end.y, big])
			_in_xz.append(Vector2(c.x, c.z))
			_in_lo.append(-1e9 if big else ab.position.y)
			_in_hi.append(1e9 if big else ab.end.y)
			_in_casts.append(1)

func _set_cast(i: int, on: bool) -> void:
	_in_casts[i] = 1 if on else 0
	var e: Array = interior[i]
	if is_instance_valid(e[0]):   # (checked before the cast: casting a freed object is an error)
		(e[0] as GeometryInstance3D).cast_shadow = e[1] if on else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func view_from(p: Vector3) -> void:
	var outside := 1 if absf(p.x) > 40.2 or absf(p.z) > 27.2 or p.y > 11.6 else 0
	if outside == 1:
		if _outside == 1:
			return
		_outside = 1
		for i in _in_casts.size():
			if _in_casts[i] == 1:
				_set_cast(i, false)
		return
	# inside: again when you've moved a metre or every SHADOW_EVERY seconds
	var now := Time.get_ticks_msec()
	if _outside == 0 and p.distance_to(_shadow_at) < 1.0 and now - _shadow_t < int(SHADOW_EVERY * 1000.0):
		return
	_outside = 0
	_shadow_at = p
	_shadow_t = now
	var fl_lo := 5.6 if p.y > 5.6 else -1.0    # your floor's band
	var fl_hi := 11.6 if p.y > 5.6 else 5.9
	var at := Vector2(p.x, p.z)
	var r2 := SHADOW_NEAR * SHADOW_NEAR
	for i in _in_casts.size():
		# (big pieces have bottom -1e9 and top 1e9, so they're always on your floor and their test is skipped by distance)
		var near := _in_hi[i] > fl_lo and _in_lo[i] < fl_hi and (_in_lo[i] < -1e8 or _in_xz[i].distance_squared_to(at) < r2)
		if near != (_in_casts[i] == 1):
			_set_cast(i, near)

## hiding what's behind the walls (AAA phase 8, frame rate): the slow views (kitchen, games room, dining, lawns) drew
## 2,500–4,300 things, most of them rooms behind walls. Every drawn, solid wall or floor box of the layout goes into
## one occluder, and the view skips whatever those hide. Glass, smashable and loose things, anything see-through and
## anything smaller than a wall are left out, so nothing that can vanish or be seen through hides what's behind it.
const OCC_SHRINK := 0.04          # each box pulled in this much on every side, so edges never hide what's just past them
var occluder_boxes := 0

func _add_occluders() -> void:
	var verts := PackedVector3Array()
	var idx := PackedInt32Array()
	for i in layout.boxes.size():
		# the boxes as built (moved, stairs cut to their treads), not as exported: built from the export, every open
		# staircase was a solid wedge here that hid anyone standing under it (review, 2 Dec); stairs never hide anything
		var bx: Variant = built_boxes[i]
		if bx == null or stair_boxes.has(i):
			continue
		# (v: it breaks, g: glass, s: see-through)
		if String(bx.get("p", "")) != "" or int(bx.g) == 1 or int(bx.get("v", 0)) == 1 or int(bx.get("s", 0)) == 1:
			continue
		var a: Array = bx.b
		var lo := Vector3(a[0], a[1], a[2])
		var hi := Vector3(a[3], a[4], a[5])
		var d := [hi.x - lo.x, hi.y - lo.y, hi.z - lo.z]
		d.sort()
		if d[0] < 0.1 or d[1] < 1.5 or d[2] < 2.0:
			continue   # too thin or too small to be a wall or a floor
		if box_nodes.has(i) and not _opaque(box_nodes[i] as Node):
			continue   # (most walls are drawn by the export's merged meshes; those with their own node are checked)
		lo += Vector3.ONE * OCC_SHRINK
		hi -= Vector3.ONE * OCC_SHRINK
		var base := verts.size()
		for k in 8:
			verts.append(Vector3(hi.x if k & 1 else lo.x, hi.y if k & 2 else lo.y, hi.z if k & 4 else lo.z))
		for t in [0, 2, 1, 1, 2, 3, 4, 5, 6, 5, 7, 6, 0, 1, 4, 1, 5, 4, 2, 6, 3, 3, 6, 7, 0, 4, 2, 2, 4, 6, 1, 3, 5, 3, 7, 5]:
			idx.append(base + t)
		occluder_boxes += 1
	if occluder_boxes == 0:
		return
	var occ := ArrayOccluder3D.new()
	occ.set_arrays(verts, idx)
	var oi := OccluderInstance3D.new()
	oi.name = "WallOccluder"
	oi.occluder = occ
	add_child(oi)
	if is_inside_tree():
		get_viewport().use_occlusion_culling = OS.get_environment("COLLECTION_NO_OCC") == ""   # (the env var: for side-by-side frame-rate runs)
	print("LEVEL wall occluder: %d boxes" % occluder_boxes)

## true when everything drawn under n is solid (no see-through or custom-shader surface)
func _opaque(n: Node) -> bool:
	var list: Array = [n]
	list.append_array(n.find_children("*", "MeshInstance3D", true, false))
	for m in list:
		if not m is MeshInstance3D:
			continue
		var mi := m as MeshInstance3D
		if mi.mesh == null:
			continue
		for s in mi.mesh.get_surface_count():
			var mat := mi.get_active_material(s)
			if mat == null:
				continue
			if not mat is BaseMaterial3D or (mat as BaseMaterial3D).transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
				return false
	return true

## skirting boards (AAA phase 3): a satin-white board along the foot of every inside wall face on both floors,
## so walls meet floors the way they do in a real house. One MultiMesh, so it costs a single draw.
const SKIRT_H := 0.13
const SKIRT_D := 0.022
func _add_skirting() -> void:
	var xf: Array[Transform3D] = []
	for i in layout.boxes.size():
		var bx: Variant = built_boxes[i]   # (as built: no boards under the open stairs, review 2 Dec)
		if bx == null or stair_boxes.has(i) or String(bx.p) != "":
			continue   # (a wall Pete had taken out keeps no board: the see-through side walls' boards lay on the brick and flickered)
		var b: Array = bx.b
		var y0: float = b[1]
		var sx: float = float(b[3]) - float(b[0])
		var sz: float = float(b[5]) - float(b[2])
		if float(b[4]) - y0 < 2.0 or minf(sx, sz) > 0.7 or maxf(sx, sz) < 0.8:
			continue
		if absf(y0) > 0.05 and absf(y0 - 5.8) > 0.05:
			continue   # only walls that stand on a floor (not lintels over doorways)
		var along_x := sx > sz
		var length := sx if along_x else sz
		var mid := Vector3((float(b[0]) + float(b[3])) * 0.5, y0 + SKIRT_H * 0.5, (float(b[2]) + float(b[5])) * 0.5)
		for side in [-1.0, 1.0]:
			var face := (sz if along_x else sx) * 0.5 + SKIRT_D * 0.5
			var off := Vector3(0, 0, side * face) if along_x else Vector3(side * face, 0, 0)
			var beyond := mid + off * (1.0 + 0.3 / face)
			if absf(beyond.x) > float(house.x) - 0.1 or absf(beyond.z) > float(house.z) - 0.1:
				continue   # the outside of the house
			var bs := Basis.from_scale(Vector3(length, SKIRT_H, SKIRT_D) if along_x else Vector3(SKIRT_D, SKIRT_H, length))
			xf.append(Transform3D(bs, mid + off))
	if xf.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = BoxMesh.new()
	mm.instance_count = xf.size()
	for i in xf.size():
		mm.set_instance_transform(i, xf[i])
	var m := Materials.kit("paint")   # (the shared kit's white trim, as on the Valley)
	var mi := MultiMeshInstance3D.new()
	mi.name = "Skirting"
	mi.multimesh = mm
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	skirting = xf.size()

## the Mansion's look: the imported scene when Godot has imported the .glb, otherwise read straight from the file
func _load_dressing() -> void:
	var path := "res://level/mansion.glb"
	var root: Node = null
	if ResourceLoader.exists(path):
		var ps: Resource = load(path)
		if ps is PackedScene:
			root = (ps as PackedScene).instantiate()
	if root == null and FileAccess.file_exists(path):
		var doc := GLTFDocument.new()
		var st := GLTFState.new()
		if doc.append_from_file(ProjectSettings.globalize_path(path), st) == OK:
			root = doc.generate_scene(st)
	if root == null or not root is Node3D:
		return
	dressing = root as Node3D
	dressing.name = "Dressing"
	add_child(dressing)
	dressed = true
	_collect_parts(dressing)
	_fix_materials(dressing, {})
	_set_ranges(dressing)

## small things stop being drawn (fading out) once they're too far away to matter, and the smallest cast no shadows:
## a cup 25 m off, a chair 45 m off. Walls, floors and big furniture always draw.
var ranged := 0
var floor_things := [[], []]     # furniture-sized meshes on the ground floor and the first floor
var _floors_shown := [true, true]

## hide the furniture of a floor you can't see into (the house's own walls and floors always draw)
func show_floors(ground: bool, upper: bool) -> void:
	for i in 2:
		var on := ground if i == 0 else upper
		if _floors_shown[i] == on:
			continue
		_floors_shown[i] = on
		for mi in floor_things[i]:
			(mi as MeshInstance3D).visible = on

## which floors can be seen from here: outside, in the hall, on a staircase or by a hole between floors, both;
## otherwise just your own
static func floors_seen(p: Vector3) -> Array:
	if absf(p.x) > 40.0 or absf(p.z) > 27.0 or p.y > 11.5:
		return [true, true]
	if absf(p.x) < 9.5 and absf(p.z) < 10.5:
		return [true, true]   # the hall and the atrium round its void
	for hole in [Vector2(-32, 0), Vector2(32, 0), Vector2(-22.35, 25.5), Vector2(22.35, -7.5), Vector2(-38.2, -13.8), Vector2(38.2, 13.8)]:
		if Vector2(p.x, p.z).distance_to(hole) < 6.5:
			return [true, true]   # pole, launch hole, lifts, back stairs
	if p.y > 1.2 and p.y < 5.6:
		return [true, true]
	return [p.y < 5.6, p.y >= 5.6]

func _set_ranges(n: Node) -> void:
	for c in n.get_children():
		var mi := c as MeshInstance3D
		if mi and mi.mesh:
			var sz := mi.mesh.get_aabb().size * mi.global_transform.basis.get_scale()
			var big := maxf(sz.x, maxf(sz.y, sz.z))
			if big < 1.4:
				mi.visibility_range_end = 25.0 if big < 0.4 else 45.0
				mi.visibility_range_end_margin = 4.0
				mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
				ranged += 1
			if big < 0.6:
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			# furniture-sized things inside the house, away from the hall void, belong to one floor
			if big < 3.0:
				var cp := mi.global_transform * mi.mesh.get_aabb().get_center()
				if absf(cp.x) < 40.0 and absf(cp.z) < 27.0 and not (absf(cp.x) < 8.0 and absf(cp.z) < 9.0) and cp.y < 11.0:
					floor_things[1 if cp.y > 5.75 else 0].append(mi)
		_set_ranges(c)

## the outside brick's texture repeat: under 1 makes each brick bigger (0.8: a quarter bigger; Pete, 2 Dec: "slightly
## bigger per brick"). Only the colour, normal and roughness maps move; the baked light (second UVs) doesn't.
const BRICK_UV := 0.8

## the web drew its light beams and glows additively (faint, never solid); glTF has no additive blend, so the faint unlit
## see-through materials go back to additive here
## the surface pass's bumps and shine by class: first toned down (visual review 3 Dec: the hedge read as dimpled plastic,
## tiled floors sparkled, planks' bevels looked like chocolate bars, terrazzo's chips lit up as bubbles), now the shared
## finishes of level/materials.gd (Pete, 4 Dec: both maps one game): soft relief and one even sheen per kind

func _fix_materials(n: Node, seen: Dictionary) -> void:
	for c in n.get_children():
		var mi := c as MeshInstance3D
		if mi and mi.mesh:
			for si in mi.mesh.get_surface_count():
				var m := mi.mesh.surface_get_material(si) as StandardMaterial3D
				if m and m.has_meta("extras") and str(m.get_meta("extras")).contains("\"grass\""):
					# the lawn doesn't bounce light: its bright green turned faces and walls lime in the shade
					mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
				if m == null or seen.has(m):
					continue
				seen[m] = true
				var ex = m.get_meta("extras") if m.has_meta("extras") else null
				if ex is Dictionary:
					Materials.restyle(m, String(ex.get("surface", "")))
				if ex is Dictionary and Materials.SURFACE_KIND.has(String(ex.get("surface", ""))):
					Materials.finish(m, Materials.SURFACE_KIND[String(ex.surface)])
				if ex is Dictionary:
					_to_palette(m, String(ex.get("surface", "")))
				if m.has_meta("extras") and str(m.get_meta("extras")).contains("\"brick\""):
					m.uv1_scale = Vector3(BRICK_UV, BRICK_UV, 1.0)   # the outside walls' red brick, a size up (Pete, 2 Dec; set, not
					# multiplied: the imported material is shared, so a second build of the house mustn't grow it again)
				if m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED and m.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED and m.albedo_color.a < 0.3:
					m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
					m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
					m.cull_mode = BaseMaterial3D.CULL_BACK   # one layer, not both sides of the cone
					m.albedo_color.a *= 0.5                  # with glow and haze on top, half the web's strength reads the same
				m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
				if m.emission_enabled and m.emission_texture == null:   # a lamp (G1): glows as before over the 1.8 threshold;
					var lc := m.emission.srgb_to_linear()                # the faint ones (a lit print) stay as they are
					if maxf(lc.r, maxf(lc.g, lc.b)) * float(m.get_meta("glow0", m.emission_energy_multiplier)) >= 0.5:
						Materials.lift(m)
		_fix_materials(c, seen)

## the house's materials that play one of the game's master colours (level/palette.gd; Pete, 4 Dec: both maps one
## game), pulled most of the way to it: the lawn to the Valley's meadow green, the hedges to its leaves, the brick and
## roof to the barn's red, floors to its timber, the cream stone, white plaster and brass to the shared ones. Rooms'
## own colours (wallpaper, carpet, coloured panelling and plaster, marble) stay as they are.
func _to_palette(m: StandardMaterial3D, surface: String) -> void:
	var c := Palette.shown(m)
	var timber := Palette.sat(c) > 0.3 and c.r > c.g and c.g > c.b   # bare wood or terracotta, not a painted colour
	match surface:
		"grass":
			Palette.pull(m, Palette.GRASS, 0.85)
		"foliage":
			Palette.pull(m, Palette.LEAF, 0.6)
		"brick":
			Palette.pull(m, Palette.BRICK, 0.55)
		"roof":
			if timber:
				Palette.pull(m, Palette.BRICK, 0.45)
		"wood_floor":
			if timber:
				Palette.pull(m, Palette.nearest(c, ["wood_light", "wood_dark"]), 0.5)
		"wood", "panelling":
			if Palette.sat(c) < 0.12 and Palette.lum(c) > 0.7:   # white paint
				Palette.pull(m, Palette.PLASTER, 0.4)
			elif timber:
				Palette.pull(m, Palette.nearest(c, ["wood_light", "wood_dark"]), 0.5)
		"brushed_metal":
			if c.r > c.b * 1.6 and c.g > c.r * 0.7:   # brass, not steel or copper
				Palette.pull(m, Palette.GOLD, 0.6)
		"stone_tile":
			if Palette.sat(c) < 0.2 and Palette.lum(c) > 0.75 and c.r >= c.b:
				Palette.pull(m, Palette.STONE, 0.5)
		"plaster":
			if Palette.sat(c) < 0.1 and Palette.lum(c) > 0.75:
				Palette.pull(m, Palette.PLASTER, 0.5)

func _collect_parts(n: Node) -> void:
	for c in n.get_children():
		var nm := String(c.name)
		if nm.begins_with("box_"):
			var bits := nm.split("_")
			if bits.size() > 1 and bits[1].is_valid_int():
				box_nodes[int(bits[1])] = c
		for key in ["lift_car", "tramp_mat", "tramp_arrow", "disco_ball", "disco_floor", "disco_beam", "pool_water", "portal_swirl"]:
			if nm.begins_with(key):
				if not parts.has(key):
					parts[key] = []
				parts[key].append(c)
				break
		_collect_parts(c)

## a 1 m grid: pale grey squares with a thin darker line, so distances read at a glance
func _make_grid() -> ImageTexture:
	var n := 128
	var img := Image.create(n, n, true, Image.FORMAT_RGBA8)
	img.fill(Color(0.86, 0.86, 0.86))
	for i in n:
		for k in [0, 1]:
			img.set_pixel(i, k, Color(0.62, 0.62, 0.62))
			img.set_pixel(k, i, Color(0.62, 0.62, 0.62))
	for i in n:   # a fainter half-metre line
		img.set_pixel(i, n >> 1, Color(0.78, 0.78, 0.78))
		img.set_pixel(n >> 1, i, Color(0.78, 0.78, 0.78))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

## the web colour, pulled most of the way to grey: rooms stay tellable apart without looking finished
func _mat(col: String, glass: bool) -> Material:
	var key := col + ("g" if glass else "")
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	if glass:
		m.albedo_color = Color(0.86, 0.94, 1.0, 0.16)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.roughness = 0.04
		m.metallic = 0.25
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	else:
		var c := Color.html(col) if Color.html_is_valid(col) else Color(0.8, 0.8, 0.8)
		var g := c.get_luminance()
		var tint := Color(g, g, g).lerp(c, 0.28)
		tint = tint.lerp(Color(0.82, 0.82, 0.82), 0.45)
		m.albedo_color = tint
		m.albedo_texture = _grid_tex
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.uv1_scale = Vector3.ONE
		m.roughness = 0.85
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_mats[key] = m
	return m

## (Pete, 10 Dec: "Make any windows in Manion smashed with single bullet/hit or running through, there's some upstairs I
## can't even shoot") the eight upstairs windows in the east and west ends had no pane in the web game's layout, only
## an unseen wall filling them: they looked open but stopped you and every shot. That wall becomes a glass pane, drawn
## with the other panes' glass, which breaks like them. Returns its body, or null when there's no such wall.
var glazed := 0   # (the checks)
func _glaze(w: Dictionary) -> Variant:
	var ax: bool = w.ax
	for i in layout.boxes.size():
		var bx: Dictionary = layout.boxes[i]
		if int(bx.get("v", 1)) != 0 or not bodies.has(i) or not (bodies[i] is StaticBody3D):
			continue
		var a: Array = bx.b
		var lo := Vector3(a[0], a[1], a[2])
		var hi := Vector3(a[3], a[4], a[5])
		var plane_lo: float = lo.z if ax else lo.x
		var plane_hi: float = hi.z if ax else hi.x
		var run_lo: float = lo.x if ax else lo.z
		var run_hi: float = hi.x if ax else hi.z
		if plane_lo > float(w.at) or plane_hi < float(w.at) or plane_hi - plane_lo > 0.3:
			continue
		if absf(lo.y - float(w.s0)) > 0.1 or absf(hi.y - float(w.s1)) > 0.1:
			continue
		if run_lo > float(w.a) + 0.2 or run_hi < float(w.b) - 0.2:
			continue
		var body := bodies[i] as StaticBody3D
		body.set_meta("glass", true)
		body.set_meta("surface", "glass")
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = (hi - lo).abs()
		mi.mesh = bm
		mi.material_override = _pane_glass()
		mi.position = (lo + hi) * 0.5
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		box_nodes[i] = mi   # (break_glass hides it with the body)
		glazed += 1
		return body
	return null

## the glass the house's own panes are drawn with (the first one found), else a pale blue see-through of its colour
var _glass_mat: Material
func _pane_glass() -> Material:
	if _glass_mat:
		return _glass_mat
	for w in layout.get("windows", []):
		var look: Variant = box_nodes.get(int(w.pane))
		if look is Node:
			var m: MeshInstance3D = look if look is MeshInstance3D else null
			if m == null:
				var found := (look as Node).find_children("*", "MeshInstance3D", true, false)
				m = found[0] if not found.is_empty() else null
			if m and m.mesh:
				_glass_mat = m.get_active_material(0)
				if _glass_mat:
					return _glass_mat
	var sm := StandardMaterial3D.new()
	sm.albedo_color = Color("#bfe6ff", 0.25)
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.roughness = 0.05
	_glass_mat = sm
	return sm

func _add_box(b: Dictionary, index: int = -1) -> void:
	var a: Array = b.b
	var p0 := Vector3(a[0], a[1], a[2])
	var p1 := Vector3(a[3], a[4], a[5])
	var size := (p1 - p0).abs()
	if size.x < 0.01 or size.y < 0.01 or size.z < 0.01:
		return
	var glass: bool = int(b.g) == 1 or b.p == "glass"
	var is_loose := _is_loose(b, size)
	var body: CollisionObject3D = RigidBody3D.new() if is_loose else StaticBody3D.new()
	body.position = (p0 + p1) * 0.5
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	body.add_child(cs)
	if index >= 0:
		body.set_meta("index", index)
		bodies[index] = body
	var kind := String(b.get("p", ""))
	var hp := float(b.get("hp", 0))
	if kind in ["crate", "bush", "lamp"] and hp > 0.0 and hp < 1e6:
		var pr := {"body": body, "kind": kind, "hp": hp, "hp0": hp, "node": box_nodes.get(index), "back": 0.0,
			"box": AABB(p0, size)}
		body.set_meta("prop", props.size())
		props.append(pr)
	if glass:
		body.set_meta("glass", true)
		# a glass railing (a low upright pane: the upstairs landing's, 1.05 m, and six 0.9 m ones downstairs) never breaks
		# (Pete, 16 Dec, asked whether running into the landing's rails should break them too: "Railings stay solid")
		if size.y >= 0.8 and size.y <= 1.2 and minf(size.x, size.z) <= 0.3 and maxf(size.x, size.z) >= 1.0:   # (not the small glass things on shelves)
			body.set_meta("rail", true)
	if is_loose:
		var rb := body as RigidBody3D
		rb.mass = clampf(size.x * size.y * size.z * 30.0, 5.0, 40.0)
		rb.linear_damp = 0.4
		rb.angular_damp = 0.8
		rb.can_sleep = true
		rb.sleeping = true
		rb.continuous_cd = rb.mass < 12.0
		rb.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON   # (5 Dec) knocked about smoothly on fast screens
		var pm := PhysicsMaterial.new()
		pm.friction = 0.7
		pm.bounce = 0.05
		rb.physics_material_override = pm
		body.set_meta("loose", loose.size())
		body.set_meta("h", size.y)
		loose.append({"body": rb, "home": Transform3D(Basis(), (p0 + p1) * 0.5), "h": size.y, "prop": int(body.get_meta("prop", -1)), "index": index})
	if dressed and not glass:   # the dressing draws it
		add_child(body)
		return
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	if glass:   # glass is drawn thin (the collider keeps its size), as in the web game
		var thin := 0.03
		if size.x <= size.y and size.x <= size.z: mesh.size.x = thin
		elif size.z <= size.y: mesh.size.z = thin
		else: mesh.size.y = thin
	mi.mesh = mesh
	mi.material_override = _mat(String(b.c), glass)
	if glass:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(mi)
	add_child(body)

## Loose things (Pete, 27 Nov: "if you run into balls or other items they should move, fall over"): stools, bins, barrels,
## floor lamps, small crates and side tables standing on a floor are rigid bodies. People push them as they run into
## them (fighter.gd), hits and blasts knock them, and they go home when they grow back and at each countdown.
const LOOSE_KINDS := ["crate", "lamp", "fuel"]
const LOOSE_MAX_W := 1.2       # across, metres
const LOOSE_MAX_H := 1.8
const LOOSE_MAX_VOL := 1.4     # cubic metres
const FLOORS := [0.0, 5.8, 11.35, -0.8]

func _is_loose(b: Dictionary, size: Vector3) -> bool:
	if not String(b.get("p", "")) in LOOSE_KINDS or int(b.g) == 1:
		return false
	if float(b.get("hp", 0)) >= 1e6 or maxf(size.x, size.z) > LOOSE_MAX_W or size.y > LOOSE_MAX_H or size.x * size.y * size.z > LOOSE_MAX_VOL:
		return false
	if minf(size.x, size.z) < 0.25:
		return false   # thin panels and shelves
	var y0: float = b.b[1]
	var on_floor := false
	for fy in FLOORS:
		if absf(y0 - float(fy)) < 0.06:
			on_floor = true
	if not on_floor:
		return false
	var c := MansionEdits.box_centre(b)
	if Vector2(c.x - MansionEdits.SCOPE_TO.x, c.z - MansionEdits.SCOPE_TO.z).length() < 0.6:
		return false   # the telescope turns on its own pivot
	return true

## each loose thing carries its look with it
func _make_loose() -> void:
	for l in loose:
		var rb: RigidBody3D = l.body
		var node: Node3D = box_nodes.get(int(l.index))
		if node and node.get_parent() != _removed:
			node.reparent(rb, true)
			l.node = node

## put every loose thing back where it started, still
func reset_loose() -> void:
	for l in loose:
		send_home(l)

func send_home(l: Dictionary) -> void:
	var rb: RigidBody3D = l.body
	rb.linear_velocity = Vector3.ZERO
	rb.angular_velocity = Vector3.ZERO
	rb.global_transform = l.home
	PhysicsServer3D.body_set_state(rb.get_rid(), PhysicsServer3D.BODY_STATE_TRANSFORM, l.home)
	rb.reset_physics_interpolation()
	rb.sleeping = true

## the indoor pool is sunk 0.8 m (x 11..21, z -5..5): the ground has a hole there and the pool floor sits below it
const POOL := Rect2(11, -5, 10, 10)
const POOL_FLOOR := -0.8

func _build_ground() -> void:
	var bd: Dictionary = layout.bounds
	var w: float = bd.x1 - bd.x0 + 80.0
	var d: float = bd.z1 - bd.z0 + 80.0
	var x0 := -w * 0.5
	var x1 := w * 0.5
	var z0 := -d * 0.5
	var z1 := d * 0.5
	var pr := POOL
	for r in [Rect2(x0, z0, w, pr.position.y - z0), Rect2(x0, pr.end.y, w, z1 - pr.end.y),
			Rect2(x0, pr.position.y, pr.position.x - x0, pr.size.y), Rect2(pr.end.x, pr.position.y, x1 - pr.end.x, pr.size.y)]:
		_ground_box(r, -1.0, 0.0)
	_ground_box(pr, POOL_FLOOR - 1.0, POOL_FLOOR)
	if dressed:
		_edge_walls(bd, w, d)
		return
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(w, 1, d)
	mi.mesh = mesh
	mi.position = Vector3(0, -0.51, 0)
	var m: StandardMaterial3D = _mat("#7fae6a", false).duplicate()
	m.albedo_color = Color(0.55, 0.66, 0.52)   # lawn: a muted green so outside reads as outside
	mi.material_override = m
	add_child(mi)
	# the house sits on a plain grey floor (the lawn stops at its walls)
	if not house.is_empty():
		var fl := MeshInstance3D.new()
		var fm := BoxMesh.new()
		fm.size = Vector3(house.x * 2.0, 0.02, house.z * 2.0)
		fl.mesh = fm
		fl.position = Vector3(0, -0.01, 0)
		fl.material_override = _mat("#c8c4bc", false)
		add_child(fl)
	_edge_walls(bd, w, d)

## an invisible ramp over a staircase, its top surface touching the front edge of every step, so you glide up and down
## instead of popping up each step (the steps still show; Pete, 24 Nov: stairs felt rough)
func _add_ramp(st: Dictionary) -> void:
	var dir: float = st.dir
	var run: float = st.run
	var rise: float = st.rise
	var n: float = st.n
	var y0: float = st.y0
	var u0: float = float(st.u0) - dir * run
	var u1: float = u0 + dir * run * n
	var h := rise * n
	var length := sqrt(pow(run * n, 2) + h * h)
	var t := 0.4
	var along := Vector3(0, h, dir * run * n) / length
	var up := Vector3(0, run * n, -dir * h) / length
	var mid := Vector3((float(st.v0) + float(st.v1)) * 0.5, y0 + h * 0.5, (u0 + u1) * 0.5)
	if not st.get("along_z", true):
		along = Vector3(along.z, along.y, 0)
		up = Vector3(up.z, up.y, 0)
		mid = Vector3(mid.z, mid.y, mid.x)
	var body := StaticBody3D.new()
	body.transform = Transform3D(Basis(up.cross(along), up, along), mid - up * t * 0.5)
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(float(st.v1) - float(st.v0), t, length)
	cs.shape = sh
	body.add_child(cs)
	body.set_meta("ramp", true)
	body.add_to_group("stair_ramp")   # the feet stand on the steps under it, not on it (characters/foot_ik.gd)
	add_child(body)

func _ground_box(r: Rect2, y0: float, y1: float) -> void:
	var body := StaticBody3D.new()
	body.position = Vector3(r.get_center().x, (y0 + y1) * 0.5 - 0.01, r.get_center().y)
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(r.size.x, y1 - y0, r.size.y)
	cs.shape = sh
	body.add_child(cs)
	add_child(body)

## invisible walls round the edge of the grounds, 40 m tall: at 10 m a double jump off the roof (11.35) cleared them
## and left you outside for good (review, 2 Dec); collection_game.gd's bounds check is the net behind them
const EDGE_H := 40.0

func _edge_walls(bd: Dictionary, w: float, d: float) -> void:
	var cy := EDGE_H * 0.5 - 1.0
	for s in [[Vector3(bd.x0 - 0.5, cy, 0), Vector3(1, EDGE_H, d)], [Vector3(bd.x1 + 0.5, cy, 0), Vector3(1, EDGE_H, d)],
			[Vector3(0, cy, bd.z0 - 0.5), Vector3(w, EDGE_H, 1)], [Vector3(0, cy, bd.z1 + 0.5), Vector3(w, EDGE_H, 1)]]:
		var wb := StaticBody3D.new()
		wb.position = s[0]
		var wc := CollisionShape3D.new()
		var ws := BoxShape3D.new()
		ws.size = s[1]
		wc.shape = ws
		wb.add_child(wc)
		add_child(wb)

## ladders: a climb zone (the player script reads `ladders`) plus two rails and rungs so you can see them
func _add_ladder(l: Dictionary) -> void:
	var a: Array = l.b
	var box := AABB(Vector3(a[0], a[1], a[2]), Vector3(a[3] - a[0], a[4] - a[1], a[5] - a[2]))
	if l.get("lift", false):
		lifts.append({"box": box, "nx": float(l.nx), "nz": float(l.nz), "rung": float(l.rung)})
		return
	if box.end.y > 11.0:   # up to the roof: a vertical zip now, not a ladder (its white ladder goes: mansion_edits.gd)
		roof_zips.append({"box": box, "n": -Vector3(float(l.get("nx", 0)), 0, float(l.get("nz", 0)))})
		return
	ladders.append(box)
	ladder_normals.append(-Vector3(float(l.get("nx", 0)), 0, float(l.get("nz", 0))))   # out from the wall (the layout's nx/nz point up and over, into it)
	if dressed:   # the dressing has the white ladders
		return
	var m := Materials.kit("paint")   # (white ladders: DESIGN.md §10)
	var along_x: bool = box.size.x > box.size.z
	var c := box.get_center()
	for side in [-1, 1]:
		var rail := MeshInstance3D.new()
		var rm := BoxMesh.new()
		rm.size = Vector3(0.08, box.size.y, 0.08)
		rail.mesh = rm
		rail.material_override = m
		var off := (box.size.x if along_x else box.size.z) * 0.5 - 0.06
		rail.position = c + (Vector3(side * off, 0, 0) if along_x else Vector3(0, 0, side * off))
		add_child(rail)
	var y := box.position.y + 0.3
	while y < box.end.y:
		var rung := MeshInstance3D.new()
		var gm := BoxMesh.new()
		gm.size = Vector3(box.size.x - 0.1, 0.05, 0.06) if along_x else Vector3(0.06, 0.05, box.size.z - 0.1)
		rung.mesh = gm
		rung.material_override = m
		rung.position = Vector3(c.x, y, c.z)
		add_child(rung)
		y += 0.35

## the four cash-in shops (Pete, 26 Nov): one in each corner of the front and back lawns, backed up against the
## boundary hedge and facing the house. Only one is open at a time (CollectionGame moves it). The web Mansion's
## kiosk (in the dressing, on the front lawn) is lifted out and copied to each corner; its own collider goes.
## (moved in with the boundary hedge, Pete 1 Dec: still 4 m in from the side hedge, backed onto the front or back one)
## three lawn corners facing the house, and the roof (Pete, 3 Dec: "Move one of the shops on to the roof", in place of
## the back right corner): on the east side of the roof, its back to the parapet, facing in, clear of the gym's skylight
const SHOP_SPOTS := [Vector3(-46, 0, -35.1), Vector3(46, 0, -35.1), Vector3(-46, 0, 35.1), Vector3(38.6, 11.35, -9.0)]
const SHOP_FACE := [Vector3(0, 0, 1), Vector3(0, 0, 1), Vector3(0, 0, -1), Vector3(-1, 0, 0)]
const SHOP_NAMES := ["front left", "front right", "back left", "roof"]   # left = -x, seen from the front lawn
const SHOP_SIZE := Vector3(2.34, 4.35, 1.34)
## the same kiosk on the Valley (Pete, 4 Dec: "the same game pieces on both maps"): the Mansion's, merged and finished,
## saved facing +z by tools/shop_export/extract_kiosk.gd
const KIOSK := "res://shop/kiosk.scn"
var shop_spots: Array = []       # {pos, face (the way it faces: where you stand), name, look, body (its collider)}

## spots: [position, facing, name] each; none = the Mansion's lawn corners
func _add_shop(spots: Array = []) -> void:
	var old := shop_pos
	for i in bodies:   # the old kiosk's collider
		var a: Array = layout.boxes[i].b
		var c := Vector3(a[0] + a[3], 0, a[2] + a[5]) * 0.5
		if absf(c.x - old.x) < 1.0 and absf(c.z - old.z) < 1.0 and float(a[4]) > 3.0:
			(bodies[i] as Node).queue_free()
			bodies.erase(i)
			break
	var look := Node3D.new()
	look.name = "ShopLook"
	add_child(look)
	look.global_position = old
	var lifted := 0
	if dressed:
		for n in dressing.find_children("*", "MeshInstance3D", true, false):
			var mi := n as MeshInstance3D
			var ab: AABB = mi.global_transform * mi.get_aabb()
			var c := ab.get_center()
			if absf(c.x - old.x) < 1.6 and absf(c.z - old.z) < 1.2 and c.y < 5.0 and ab.size.x < 3.0 and ab.size.z < 3.0:
				mi.reparent(look, true)
				lifted += 1
	if lifted == 0 and ResourceLoader.exists(KIOSK):   # the Valley: the Mansion's own kiosk, saved by tools/shop_export
		look.add_child((load(KIOSK) as PackedScene).instantiate())
		lifted = -1
	if lifted == 0:   # grey box: a kiosk with a SHOP sign
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = SHOP_SIZE
		mi.mesh = bm
		mi.material_override = _mat("#9a9a9a", false)
		mi.position.y = SHOP_SIZE.y * 0.5
		look.add_child(mi)
		var sign_lbl := Label3D.new()
		sign_lbl.text = "SHOP"
		sign_lbl.font_size = 96
		sign_lbl.pixel_size = 0.006
		sign_lbl.position = Vector3(0, 3.6, SHOP_SIZE.z * 0.5 + 0.02)
		look.add_child(sign_lbl)
	if lifted > 0:
		_merge_look(look)
	if spots.is_empty():   # the Mansion's four lawn corners, facing the house
		for i in SHOP_SPOTS.size():
			spots.append([SHOP_SPOTS[i], SHOP_FACE[i], SHOP_NAMES[i]])
	for i in spots.size():
		var pos: Vector3 = spots[i][0]
		var face: Vector3 = spots[i][1]
		var copy: Node3D = look if i == 0 else look.duplicate() as Node3D
		if i > 0:
			add_child(copy)
		copy.name = "Shop%d" % i
		copy.global_position = pos
		copy.rotation.y = atan2(face.x, face.z)
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = SHOP_SIZE
		cs.shape = sh
		body.add_child(cs)
		add_child(body)
		body.global_position = pos + Vector3(0, SHOP_SIZE.y * 0.5, 0)
		body.rotation.y = copy.rotation.y
		shop_spots.append({"pos": pos, "face": face, "name": spots[i][2], "look": copy, "body": body})

## the kiosk's 159 pieces become two meshes, one surface per material: the big pieces (casting shadows) and the small
## ones (no shadows, gone past 45 m as before); see-through pieces stay as they are. Each piece is lit by the
## lightmap's probes, which Godot updates every frame per surface: the four shops' 636 pieces cost about 0.7 ms in
## the kitchen and on the lawns (DESIGN.md, 29 Nov)
func _merge_look(look: Node3D) -> void:
	var inv := look.global_transform.affine_inverse()
	var groups := [{}, {}]   # [big, small]: material -> {v, n, t, uv, uv2, idx}
	for n in look.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null or mi.get_child_count() > 0 or not mi.visible:
			continue
		var ok := true
		for si in mi.mesh.get_surface_count():
			var m := mi.get_active_material(si) as BaseMaterial3D
			if m == null or m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or mi.mesh.surface_get_primitive_type(si) != Mesh.PRIMITIVE_TRIANGLES:
				ok = false
		if not ok:
			continue
		var g: Dictionary = groups[1 if mi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF else 0]
		var xf := inv * mi.global_transform
		var nb := xf.basis.inverse().transposed()
		for si in mi.mesh.get_surface_count():
			var m := mi.get_active_material(si)
			if not g.has(m):
				g[m] = {"v": PackedVector3Array(), "n": PackedVector3Array(), "t": PackedFloat32Array(), "uv": PackedVector2Array(), "uv2": PackedVector2Array(), "idx": PackedInt32Array()}
			var d: Dictionary = g[m]
			var a := mi.mesh.surface_get_arrays(si)
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var nr: PackedVector3Array = a[Mesh.ARRAY_NORMAL] if a[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
			var tg: PackedFloat32Array = a[Mesh.ARRAY_TANGENT] if a[Mesh.ARRAY_TANGENT] != null else PackedFloat32Array()
			var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV] if a[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
			var uv2: PackedVector2Array = a[Mesh.ARRAY_TEX_UV2] if a[Mesh.ARRAY_TEX_UV2] != null else PackedVector2Array()
			var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
			var dv: PackedVector3Array = d.v
			var dn: PackedVector3Array = d.n
			var dt: PackedFloat32Array = d.t
			var duv: PackedVector2Array = d.uv
			var duv2: PackedVector2Array = d.uv2
			var di: PackedInt32Array = d.idx
			var base := dv.size()
			var flip := xf.basis.determinant() < 0.0   # a mirrored piece: keep its faces pointing out
			for k in v.size():
				dv.append(xf * v[k])
				dn.append((nb * nr[k]).normalized() if k < nr.size() else Vector3.UP)
				if tg.size() >= (k + 1) * 4:
					var t := (xf.basis * Vector3(tg[k * 4], tg[k * 4 + 1], tg[k * 4 + 2])).normalized()
					dt.append_array([t.x, t.y, t.z, -tg[k * 4 + 3] if flip else tg[k * 4 + 3]])
				else:
					dt.append_array([1.0, 0.0, 0.0, 1.0])
				duv.append(uv[k] if k < uv.size() else Vector2.ZERO)
				duv2.append(uv2[k] if k < uv2.size() else Vector2.ZERO)
			if idx.is_empty():
				for k in v.size():
					idx.append(k)
			for k in range(0, idx.size() - 2, 3):
				di.append(base + idx[k])
				di.append(base + idx[k + 2 if flip else k + 1])
				di.append(base + idx[k + 1 if flip else k + 2])
			d.v = dv
			d.n = dn
			d.t = dt
			d.uv = duv
			d.uv2 = duv2
			d.idx = di
		mi.get_parent().remove_child(mi)
		mi.free()
	for gi in 2:
		var g: Dictionary = groups[gi]
		if g.is_empty():
			continue
		var am := ArrayMesh.new()
		for m in g:
			var d: Dictionary = g[m]
			var arr := []
			arr.resize(Mesh.ARRAY_MAX)
			arr[Mesh.ARRAY_VERTEX] = d.v
			arr[Mesh.ARRAY_NORMAL] = d.n
			arr[Mesh.ARRAY_TANGENT] = d.t
			arr[Mesh.ARRAY_TEX_UV] = d.uv
			arr[Mesh.ARRAY_TEX_UV2] = d.uv2
			arr[Mesh.ARRAY_INDEX] = d.idx
			am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			am.surface_set_material(am.get_surface_count() - 1, m)
		var out := MeshInstance3D.new()
		out.name = "KioskSmall" if gi == 1 else "Kiosk"
		out.mesh = am
		if gi == 1:
			out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			out.visibility_range_end = 45.0
			out.visibility_range_end_margin = 4.0
			out.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		look.add_child(out)
