extends RefCounted
## AAA phase 4 (props and set dressing): Tripo models (collection/props/, baked from the raw exports by
## tools/tripo/bake_all.ps1) take over the look of the web Mansion's blockiest furniture in the vertical-slice rooms
## (hall, kitchen, bar, gym, master bedroom) and of the lawn hedges. Only the look changes: every collider, hit points,
## smashing, growing back and knocking about stay the box's own, because the model goes inside the box's look node
## (level_builder.gd box_nodes), which the game already hides, moves and brings back. The web meshes it replaces are
## parked in the level's hidden "Removed" node.
##
## Each model is fitted to the space the old look filled: turned so its long side runs the same way and its front
## (glTF +Z) faces away from the nearest wall, scaled evenly to fit (stretched at most FILL further on one axis to fill
## it), standing on the same floor. Long pieces (the bar, the weights rack, hedges) are a row of copies.
## Things are found by where they stand (box centre within 0.3 m), like mansion_edits.gd, so a re-export doesn't break this.
## "alt" lists the other models bought for the same spot (Pete picks; swap "model" and "alt" to try one).

const MansionEdits := preload("res://level/mansion_edits.gd")
const ROOT := "res://props/"
const FILL := 1.25
const SMALL := 1.2      # pieces smaller than this (m) cast no shadows

## at: the box centre (mansion_layout.json); model: props/<room>/<file>; optional:
##   hide_from: only the old meshes starting this high above the floor go (a sculpture on a plinth that stays)
##   keep_from: the old meshes starting this high stay and sit on the new top (the lamp on a bedside table)
##   hide: only these old meshes go (by name); floor: the new piece stands on the floor, not on the old part's foot
##   h: the space is this tall (from the old look's foot), for a pendant on its cord
##   tile: a row of copies along the long side; rows: 2 for two rows back to back (an island you walk round)
##   by_height: fit the height and let the sides overhang (palms)
##   out: pushed this far forward (m); turn: extra turn (degrees)
const SWAPS := [
	# hall
	{"at": Vector3(-7.35, 1.35, 4.2), "model": "hall/walnut_grandfather_clock", "alt": ["hall/black_grandfather_clock"]},
	{"at": Vector3(-6.6, 1.2, -6.9), "model": "hall/white_classical_bust", "hide_from": 0.48, "alt": ["hall/stone_head_with_curls"]},
	{"at": Vector3(6.6, 1.2, -8.19), "model": "hall/stone_head_with_curls", "hide_from": 0.48, "alt": ["hall/white_classical_bust"]},
	{"at": Vector3(-6.8, 1.3, 7.4), "model": "hall/palm_in_terracotta_pot", "by_height": true, "alt": ["hall/palm_in_grey_planter", "hall/fan_palm_in_clay_pot"]},
	{"at": Vector3(6.8, 1.3, 7.4), "model": "hall/palm_in_terracotta_pot", "by_height": true, "alt": ["hall/palm_in_grey_planter", "hall/fan_palm_in_clay_pot"]},
	# kitchen
	{"at": Vector3(-33.5, 0.55, -10.36), "model": "kitchen/oak_island_brass_tap", "tile": true, "rows": 2, "alt": ["kitchen/walnut_island_marble_top"]},
	{"at": Vector3(-25.0, 1.2, -25.8), "model": "kitchen/steel_side_by_side_fridge", "alt": ["kitchen/white_french_door_fridge"]},
	{"at": Vector3(-34.74, 0.55, -25.4), "model": "kitchen/sage_range_cooker", "hide": ["Mesh246", "Mesh247", "Mesh261"], "floor": true, "out": 0.04, "alt": ["kitchen/black_six_burner_range"]},
	{"at": Vector3(-24.51, 0.48, -17.1), "model": "kitchen/black_stool_caned_back", "alt": ["kitchen/black_stool_white_seat"]},
	# bar
	{"at": Vector3(-35.95, 0.58, 22.24), "model": "bar/wooden_back_bar_brass", "tile": true, "alt": ["bar/dark_bar_counter"]},
	{"at": Vector3(-27.0, 0.5, 26.3), "model": "bar/wooden_wine_rack", "alt": ["bar/brass_wall_wine_rack"]},
	{"at": Vector3(-36.74, 0.6, 12.86), "model": "bar/tan_leather_sofa", "alt": ["bar/brown_leather_sofa"]},
	{"at": Vector3(-34.24, 0.6, 22.36), "model": "bar/tan_leather_sofa", "alt": ["bar/brown_leather_sofa"]},
	{"at": Vector3(-30.24, 0.52, 13.76), "model": "bar/wood_top_pedestal_table"},
	{"at": Vector3(-27.24, 0.52, 18.26), "model": "bar/wood_top_pedestal_table"},
	{"at": Vector3(-33.74, 0.52, 19.26), "model": "bar/wood_top_pedestal_table"},
	{"at": Vector3(-34.5, 3.48, 24.6), "model": "bar/white_glass_pendant", "h": 1.6},
	{"at": Vector3(-32.5, 3.48, 24.6), "model": "bar/white_glass_pendant", "h": 1.6},
	{"at": Vector3(-30.5, 3.48, 24.6), "model": "bar/white_glass_pendant", "h": 1.6},
	{"at": Vector3(-28.5, 3.48, 24.6), "model": "bar/white_glass_pendant", "h": 1.6},
	{"at": Vector3(-37.0, 0.42, 26.49), "model": "kitchen/black_stool_white_seat"},
	{"at": Vector3(-37.6, 0.42, 26.49), "model": "kitchen/black_stool_white_seat"},
	{"at": Vector3(-25.2, 0.42, 26.49), "model": "kitchen/black_stool_white_seat"},
	{"at": Vector3(-24.51, 0.42, 23.4), "model": "kitchen/black_stool_white_seat"},
	{"at": Vector3(-31.9, 0.42, 9.51), "model": "kitchen/black_stool_white_seat"},
	{"at": Vector3(-25.0, 0.42, 9.51), "model": "kitchen/black_stool_white_seat"},
	# gym
	{"at": Vector3(26.0, 0.7, -7.7), "model": "gym/treadmill_with_console", "alt": ["gym/low_black_treadmill"]},
	{"at": Vector3(29.0, 0.7, -7.7), "model": "gym/treadmill_with_console", "alt": ["gym/low_black_treadmill"]},
	{"at": Vector3(39.24, 0.7, -0.7), "model": "gym/bench_with_rack", "alt": ["gym/adjustable_bench"]},
	{"at": Vector3(36.0, 0.65, 8.2), "model": "gym/three_tier_dumbbell_rack", "tile": true, "alt": ["gym/plate_and_dumbbell_rack"]},
	{"at": Vector3(24.66, 1.3, 0.7), "model": "gym/red_punching_bag", "alt": ["gym/punching_bag_on_stand"]},
	{"at": Vector3(39.0, 1.3, 8.34), "model": "gym/red_punching_bag", "alt": ["gym/punching_bag_on_stand"]},
	# master bedroom
	{"at": Vector3(-28.14, 6.5, -17.04), "model": "master/oak_bed_linen_headboard", "alt": ["master/upholstered_bed"]},
	{"at": Vector3(-24.61, 6.12, -10.6), "model": "master/mahogany_nightstand", "keep_from": 0.62, "alt": ["master/rustic_oak_nightstand"]},
	{"at": Vector3(-24.61, 6.12, -9.9), "model": "master/mahogany_nightstand", "keep_from": 0.62, "alt": ["master/rustic_oak_nightstand"]},
	{"at": Vector3(-39.44, 6.2, -24.5), "model": "master/walnut_chest_of_drawers", "alt": ["master/cream_carved_chest"]},
	{"at": Vector3(-34.5, 6.3, -9.81), "model": "master/grey_armchair", "tile": true, "alt": ["master/black_leather_chesterfield"]},
	# the lawn hedges: a row of clipped box hedge along each
	{"at": Vector3(-24, 0.8, -36), "model": "outside/long_box_hedge", "tile": true, "alt": ["outside/box_hedge", "outside/dense_leafy_hedge"]},
	{"at": Vector3(24, 0.8, -36), "model": "outside/long_box_hedge", "tile": true},
	{"at": Vector3(-46, 0.8, -34), "model": "outside/long_box_hedge", "tile": true},
	{"at": Vector3(46, 0.8, -34), "model": "outside/long_box_hedge", "tile": true},
	{"at": Vector3(-46, 0.8, 34), "model": "outside/long_box_hedge", "tile": true},
	{"at": Vector3(46, 0.8, 34), "model": "outside/long_box_hedge", "tile": true},
	{"at": Vector3(-24, 0.8, 36), "model": "outside/long_box_hedge", "tile": true},
	{"at": Vector3(24, 0.8, 36), "model": "outside/long_box_hedge", "tile": true},
	{"at": Vector3(-14, 0.8, 38), "model": "outside/long_box_hedge", "tile": true},
	{"at": Vector3(14, 0.8, 38), "model": "outside/long_box_hedge", "tile": true},
]

## the grounds: trees beyond the boundary hedge (new, scenery only, out of reach: oaks round the back and sides, Italian
## cypresses along the front) and clipped topiary in the lawns' five white urns. pos (its foot), model, height, turn
const GROUNDS := [
	[Vector3(-46, 0, 54), "outside/oak_tree", 11.0, 0.0], [Vector3(-14, 0, 56), "outside/spreading_oak", 12.0, 40.0],
	[Vector3(18, 0, 55), "outside/oak_tree", 10.5, 120.0], [Vector3(47, 0, 53), "outside/mature_oak", 12.0, 200.0],
	[Vector3(-70, 0, 18), "outside/mature_oak", 12.0, 80.0], [Vector3(70, 0, -16), "outside/spreading_oak", 11.5, 260.0],
	[Vector3(-70, 0, -22), "outside/oak_tree", 10.0, 300.0], [Vector3(70, 0, 22), "outside/oak_tree", 11.0, 30.0],
	[Vector3(-9, 0, -52), "outside/italian_cypress", 9.0, 0.0], [Vector3(9, 0, -52), "outside/italian_cypress", 9.0, 90.0],
	[Vector3(-19, 0, -52), "outside/italian_cypress", 8.5, 45.0], [Vector3(19, 0, -52), "outside/italian_cypress", 8.5, 135.0],
	[Vector3(-36, 1.55, -38), "outside/spiral_topiary", 1.7, 0.0], [Vector3(36, 1.55, -38), "outside/spiral_topiary", 1.7, 90.0],
	[Vector3(-36, 1.55, 38), "outside/spiral_topiary", 1.7, 180.0], [Vector3(36, 1.55, 40), "outside/spiral_topiary", 1.7, 270.0],
	[Vector3(0, 1.55, 40), "outside/spiral_topiary", 1.7, 45.0],
]
const GROUNDS_ALT := {"outside/spiral_topiary": "outside/ball_topiary", "outside/italian_cypress": "outside/dark_cypress",
	"outside/oak_tree": "outside/mature_oak"}
## the web's cartoon topiary balls in the five white urns on the lawns: one batched mesh (found by its colour and bounds),
## hidden so the topiary above can stand in the urns
const TOPIARY_BATCH := {"colour": "3f8f3a", "y": [1.5, 3.1], "min_span": 60.0}

static func apply(level: Node3D) -> Dictionary:
	var out := {"placed": 0, "grounds": 0, "missing": []}
	var off := OS.get_environment("COLLECTION_NO_PROPS")   # before/after checks: "1" none, "rooms" or "grounds" leaves that part out
	if not level.dressed or off == "1":
		return out
	var cache := {}
	for e in (SWAPS if off != "rooms" else []):
		var idx := _find(level, e.at)
		var ps := _load(cache, String(e.model))
		if idx < 0 or ps == null:
			out.missing.append("%s at %s" % [e.model, e.at])
			continue
		if _swap(level, level.box_nodes[idx], e, ps):
			out.placed += 1
	var g := Node3D.new()
	g.name = "Grounds"
	level.add_child(g)
	if not _hide_topiary_batch(level):
		out.missing.append("the urns' cartoon topiary")
	for t in (GROUNDS if off != "grounds" else []):
		var ps := _load(cache, String(t[1]))
		if ps == null:
			out.missing.append(String(t[1]))
			continue
		_stand(g, ps, t[0], float(t[2]), float(t[3]))
		out.grounds += 1
	level._set_ranges(g)
	# the trees beyond the boundary cast no shadows (their shadows would mostly fall outside the grounds, and drawing
	# them into the sun's shadow map cost 20-30 fps on the lawns)
	for n in g.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if (mi.global_transform * mi.get_aabb()).size.y > 4.0:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return out

static func _load(cache: Dictionary, model: String) -> PackedScene:
	if not cache.has(model):
		var path := ROOT + model + ".glb"
		cache[model] = load(path) if ResourceLoader.exists(path) else null
	return cache[model]

static func _find(level: Node3D, at: Vector3) -> int:
	for i in level.box_nodes:
		if MansionEdits.box_centre(level.layout.boxes[i]).distance_to(at) < 0.3:
			return int(i)
	return -1

static func _swap(level: Node3D, node: Node3D, e: Dictionary, ps: PackedScene) -> bool:
	var all: Array = node.find_children("*", "MeshInstance3D", true, false)
	if node is MeshInstance3D:
		all.insert(0, node)
	var foot := INF
	for m in all:
		foot = minf(foot, _world_aabb(m).position.y)
	var parts: Array = []
	var kept: Array = []
	for m in all:
		var ab := _world_aabb(m)
		var go := true
		if e.has("hide"):
			go = (e.hide as Array).has(String(m.name))
		elif e.has("hide_from"):
			go = ab.position.y >= foot + float(e.hide_from) - 0.02
		elif e.has("keep_from"):
			go = ab.position.y < foot + float(e.keep_from) - 0.02
		(parts if go else kept).append(m)
	if parts.is_empty():
		return false
	var target := _world_aabb(parts[0])
	for m in parts:
		target = target.merge(_world_aabb(m))
	if e.get("floor", false):
		target = AABB(Vector3(target.position.x, foot, target.position.z), Vector3(target.size.x, target.end.y - foot, target.size.z))
	if e.has("h"):
		target.size.y = float(e.h)
	# the debris keeps the old look's colour (collection_game.gd _break_prop)
	var m0 := (parts[0] as MeshInstance3D).get_active_material(0) as BaseMaterial3D
	if m0:
		node.set_meta("debris_color", m0.albedo_color)
	for m in parts:
		if m == node:
			(m as MeshInstance3D).mesh = null   # the look node itself: it stays (the game hides and moves it), empty
		else:
			(m as Node).reparent(level._removed, true)
	var holder := Node3D.new()
	holder.name = "Prop"
	node.add_child(holder)
	holder.global_transform = Transform3D.IDENTITY
	var top := _fit(holder, ps, target, _front(level, target), e)
	if e.has("keep_from"):
		var lift := top - (target.end.y)
		for m in kept:
			(m as Node3D).global_position.y += lift
	level._set_ranges(holder)
	# small pieces (stools, pendants, tables, busts, bedside tables) cast no shadows: every lamp in the room would draw
	# them again into its shadow map
	for n in holder.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		var sz := (mi.global_transform * mi.get_aabb()).size
		# pieces made of several flat colours (stools, pendants, armchairs) take the sky's ambient light instead of the
		# lightmap's probes: Godot updates a probe-lit mesh every frame, surface by surface, and these cost 5-15 fps
		# in the kitchen and bar (the textured, one-surface pieces stay probe-lit; level/lightmap.gd leaves these as they are)
		if mi.mesh.get_surface_count() > 1:
			mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		if maxf(sz.x, maxf(sz.y, sz.z)) < SMALL:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return true

## places the model (a row of copies for tile; two rows back to back for rows: 2) in `target`, its front towards
## `front`; returns the new top
static func _fit(holder: Node3D, ps: PackedScene, target: AABB, front: Vector3, e: Dictionary) -> float:
	if int(e.get("rows", 1)) == 2:
		var across_z := target.size.x >= target.size.z
		var half := target
		if across_z: half.size.z *= 0.5
		else: half.size.x *= 0.5
		var other := half
		if across_z: other.position.z += half.size.z
		else: other.position.x += half.size.x
		var axis := Vector3.BACK if across_z else Vector3.RIGHT
		return maxf(_fit_row(holder, ps, half, -axis, e), _fit_row(holder, ps, other, axis, e))
	return _fit_row(holder, ps, target, front, e)

static func _fit_row(holder: Node3D, ps: PackedScene, target: AABB, front: Vector3, e: Dictionary) -> float:
	var probe := ps.instantiate() as Node3D
	var la := _local_aabb(probe)
	probe.free()
	var yaw := _yaw(la, target, front) + deg_to_rad(float(e.get("turn", 0.0)))
	var rot := Basis.from_euler(Vector3(0, yaw, 0))
	var ra := Transform3D(rot, Vector3.ZERO) * la
	var along_x := target.size.x >= target.size.z
	var n := 1
	if e.get("tile", false):
		var s0 := minf(target.size.y / ra.size.y, (target.size.z if along_x else target.size.x) / (ra.size.z if along_x else ra.size.x))
		var piece := (ra.size.x if along_x else ra.size.z) * s0
		n = maxi(1, roundi((target.size.x if along_x else target.size.z) / piece))
	var cell := target.size
	if along_x: cell.x /= n
	else: cell.z /= n
	var s := Vector3(cell.x / ra.size.x, cell.y / ra.size.y, cell.z / ra.size.z)
	var base := s.y if e.get("by_height", false) else minf(s.x, minf(s.y, s.z))
	var fill := FILL if not e.get("by_height", false) else 1.0
	var sc := Vector3(minf(s.x, base * fill), minf(s.y, base * fill), minf(s.z, base * fill))
	if e.get("by_height", false):
		sc = Vector3(base, base, base)
	var b := Basis.from_scale(sc) * rot
	var sa := Transform3D(b, Vector3.ZERO) * la
	for k in n:
		var cc := target.get_center()
		if along_x: cc.x = target.position.x + cell.x * (k + 0.5)
		else: cc.z = target.position.z + cell.z * (k + 0.5)
		var pos := Vector3(cc.x - sa.get_center().x, target.position.y - sa.position.y, cc.z - sa.get_center().z)
		pos += front * float(e.get("out", 0.0))
		var inst := ps.instantiate() as Node3D
		holder.add_child(inst)
		inst.transform = Transform3D(b, pos)
	return target.position.y + sa.size.y

## a turn in quarter turns that lines the model's long side up with the space's, and of those the one whose front faces
## `front` best (both if the space is about square)
static func _yaw(la: AABB, target: AABB, front: Vector3) -> float:
	var best := 0.0
	var best_score := -INF
	var t_ratio := log(maxf(target.size.x, 0.01) / maxf(target.size.z, 0.01))
	for q in 4:
		var yaw := q * PI * 0.5
		var r := Transform3D(Basis.from_euler(Vector3(0, yaw, 0)), Vector3.ZERO) * la
		var m_ratio := log(maxf(r.size.x, 0.01) / maxf(r.size.z, 0.01))
		var fit := -absf(m_ratio - t_ratio)
		if absf(t_ratio) < 0.2 or absf(m_ratio) < 0.2:
			fit = 0.0   # about square: only the facing counts
		var facing := Vector3(sin(yaw), 0, cos(yaw)).dot(front)
		var score := fit * 4.0 + facing
		if score > best_score:
			best_score = score
			best = yaw
	return best

## away from the nearest wall of the room it stands in (outside: towards the house's middle)
static func _front(level: Node3D, ab: AABB) -> Vector3:
	var c := ab.get_center()
	for r in level.layout.get("rooms", []):
		if c.x > float(r.x0) and c.x < float(r.x1) and c.z > float(r.z0) and c.z < float(r.z1) and ab.position.y >= float(r.y) - 0.3 and ab.position.y < float(r.top):
			var d := [c.x - float(r.x0), float(r.x1) - c.x, c.z - float(r.z0), float(r.z1) - c.z]
			var k := 0
			for i in 4:
				if d[i] < d[k]:
					k = i
			return [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD][k]
	var to := Vector3(-c.x, 0, -c.z)
	return to.normalized() if to.length() > 0.1 else Vector3.BACK

static func _hide_topiary_batch(level: Node3D) -> bool:
	for n in level.dressing.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null or mi.mesh.get_surface_count() != 1:
			continue
		var ab := mi.global_transform * mi.get_aabb()
		var m := mi.get_active_material(0) as BaseMaterial3D
		var ys: Array = TOPIARY_BATCH.y
		if m and m.albedo_color.to_html(false) == TOPIARY_BATCH.colour and ab.position.y >= float(ys[0]) and ab.end.y <= float(ys[1]) \
				and minf(ab.size.x, ab.size.z) > float(TOPIARY_BATCH.min_span):
			mi.reparent(level._removed, true)
			return true
	return false

## a tree or topiary standing at `pos`, `h` tall
static func _stand(parent: Node3D, ps: PackedScene, pos: Vector3, h: float, turn: float) -> void:
	var inst := ps.instantiate() as Node3D
	var la := _local_aabb(inst)
	var s := h / maxf(la.size.y, 0.001)
	var b := Basis.from_euler(Vector3(0, deg_to_rad(turn), 0)).scaled(Vector3(s, s, s))
	var sa := Transform3D(b, Vector3.ZERO) * la
	parent.add_child(inst)
	inst.transform = Transform3D(b, Vector3(pos.x - sa.get_center().x, pos.y - sa.position.y, pos.z - sa.get_center().z))

static func _world_aabb(m: Node) -> AABB:
	var mi := m as MeshInstance3D
	if mi.mesh == null:
		return AABB(mi.global_position, Vector3.ZERO)
	return mi.global_transform * mi.get_aabb()

## the model's bounds in its own space (it isn't in the tree yet, so the transforms are walked by hand)
static func _local_aabb(root: Node3D) -> AABB:
	var out := AABB()
	var first := true
	var ms: Array = root.find_children("*", "MeshInstance3D", true, false)
	if root is MeshInstance3D:
		ms.insert(0, root)
	for m in ms:
		var mi := m as MeshInstance3D
		if mi.mesh == null:
			continue
		var t := Transform3D.IDENTITY
		var n: Node = mi
		while n != null and n != root:
			t = (n as Node3D).transform * t
			n = n.get_parent()
		var ab := t * mi.mesh.get_aabb()
		out = ab if first else out.merge(ab)
		first = false
	return out
