extends RefCounted
## Pete's room changes (26 Nov), made on top of the imported Mansion: the colliders come from mansion_layout.json and
## the look from mansion.glb, both exported from the web game, so these are applied as the level is built rather
## than by editing the export.
## - Stairs kept clear: the garage shelf at the foot of the garage stairs, the drum and crate at the foot of the kitchen
##   back stairs and the wardrobe at their top (in the master bedroom) are taken out.
## - Roof terrace: the hot tub goes into the far corner (the back wall's end away from the garage stairs, so the stairs
##   stay clear) and is 25% bigger; the sun loungers and the palm that stood in that corner are taken out.
## - Hall of Fame (the trophy room): rock singers and guitarists in glittery gold frames.
## - Observatory (the space room): a ceiling of twinkling stars, and the telescope spins round when you walk up to it.
## - Hot tubs (27 Nov): you walk in and out without jumping. The web's rim was 0.55 m above the deck, exactly the most a
##   step can climb, so it always needed a jump. Now a low stone step runs round the outside and a seat round the inside,
##   both 0.28 m, and the rim's collider matches the white stone you see.
## - Roof ladders (29 Nov): the four white ladders up to the roof are taken out; fast vertical zips stand in their
##   place (ziplines.gd).
## - Stairs open underneath (30 Nov): the three staircases (grand, kitchen back, garage) already look open (treads on a
##   stringer), but the web's colliders were a block per step down to the floor, so they were solid. Each step's
##   collider is now just its own tread, one run deep and a rise (and a little) tall: you can walk under wherever
##   there's head room. The invisible ramp you walk up on (level_builder._add_ramp) is unchanged.
## - Cinema (1 Dec): the middle of its three rows of seats is taken out, for room to fight; its step stays, so the
##   front step, the middle step and the back row still go up 0.3 m at a time.
## - Master bedroom (1 Dec): the rug moved to sit centred under the bed (it was off to one side of it).
## - Grounds (1 Dec): all four sides of the house open, the boundary hedge pulled in to halve the garden's depth, and
##   the lawns' bushes taken out (GROUNDS, below).
## - Gym (3 Dec): the blue and red bouncy trampolines are taken out; the launch one stays (GONE_TRAMPS).
## - Glass floor panels (8 Dec): the six upstairs are breakable glass, as the roof skylights (FLOOR_GLASS).
## - Pool (8 Dec): the three sun loungers turned round, their backs against the back wall (LOUNGERS).
## - Deck screens (14 Dec): the three screens over the decks upstairs read "FUNTAZEEYAH FM" (they read "IMOK FM").
## Things are found by where they stand (centre within 0.3 m), not by box number, so a re-export doesn't break this.

const UF := 5.8

## boxes to leave out: centre, and what it is
const REMOVE := [
	[Vector3(37.5, 0.55, 9.76), "garage: the shelf at the foot of the stairs"],
	[Vector3(-37.9, 0.53, -9.47), "kitchen: the fuel drum at the foot of the back stairs"],
	[Vector3(-36.5, 0.48, -9.51), "kitchen: the crate at the foot of the back stairs"],
	[Vector3(-33.5, 0.55, -10.36), "kitchen: the big unit (the oak island) at the foot of the back stairs (Pete, 1 Dec)"],
	[Vector3(-39.2, 7.1, -19.5), "master bedroom: the wardrobe at the top of the back stairs"],
	[Vector3(34.0, 6.05, 24.5), "terrace: sun lounger"],
	[Vector3(36.0, 6.05, 24.5), "terrace: sun lounger"],
	[Vector3(25.5, 7.1, 26.0), "terrace: the palm in the corner the tub now fills"],
	[Vector3(-20.8, 1.15, -3.1), "cinema: middle row seat 1"],
	[Vector3(-19.05, 1.15, -3.1), "cinema: middle row seat 2"],
	[Vector3(-17.3, 1.15, -3.1), "cinema: middle row seat 3"],
	[Vector3(-15.55, 1.15, -3.1), "cinema: middle row seat 4"],
	[Vector3(-13.8, 1.15, -3.1), "cinema: middle row seat 5"],
	[Vector3(-19.44, 1.45, -5.6), "cinema: back row middle seat, the way in from the bar's doorway (Pete, 2 Dec)"],
	# the grounds (Pete, 1 Dec): the sides open, so the hedges across the side yards and the see-through walls that
	# closed them up past the roof go
	[Vector3(-50.1, 1.5, -27.45), "grounds: hedge across the left side yard, front"],
	[Vector3(-50.1, 1.5, 27.45), "grounds: hedge across the left side yard, back"],
	[Vector3(50.1, 1.5, -27.45), "grounds: hedge across the right side yard, front"],
	[Vector3(50.1, 1.5, 27.45), "grounds: hedge across the right side yard, back"],
	[Vector3(-40.4, 7.25, 0.0), "grounds: see-through wall along the left side"],
	[Vector3(40.4, 7.25, 0.0), "grounds: see-through wall along the right side"],
	[Vector3(-50.1, 7.25, -27.45), "grounds: see-through wall over the left side yard, front"],
	[Vector3(-50.1, 7.25, 27.45), "grounds: see-through wall over the left side yard, back"],
	[Vector3(50.1, 7.25, -27.45), "grounds: see-through wall over the right side yard, front"],
	[Vector3(50.1, 7.25, 27.45), "grounds: see-through wall over the right side yard, back"],
	[Vector3(53.25, 0.5, -25.25), "grounds: fuel can, now beyond the right side hedge"],
	[Vector3(53.432, 0.5, -24.42), "grounds: fuel can, now beyond the right side hedge"],
	# ... and the bushes on the lawns (the ten low clipped hedges)
	[Vector3(-24, 0.8, -36), "lawn bush"], [Vector3(24, 0.8, -36), "lawn bush"],
	[Vector3(-46, 0.8, -34), "lawn bush"], [Vector3(46, 0.8, -34), "lawn bush"],
	[Vector3(-46, 0.8, 34), "lawn bush"], [Vector3(46, 0.8, 34), "lawn bush"],
	[Vector3(-24, 0.8, 36), "lawn bush"], [Vector3(24, 0.8, 36), "lawn bush"],
	[Vector3(-14, 0.8, 38), "lawn bush"], [Vector3(14, 0.8, 38), "lawn bush"],
]
## the grounds (Pete, 1 Dec: "reopen all sides of the house so that you can access the whole outside but reduce the
## depth of the outside area by half"): the boundary hedge comes in from x ±60, z ±45 to x ±50, z ±36, so the
## garden all round the house is 9-10 m deep (it was 18-20 m, and only the front and back were open)
const GROUNDS := {"x0": -50.0, "x1": 50.0, "z0": -36.0, "z1": 36.0}
const OLD_EDGE := Vector2(60.0, 45.0)

## a piece of the boundary hedge (3 m tall, along an old edge) moved in to GROUNDS; {} for anything else
static func move_boundary(b: Dictionary) -> Dictionary:
	var a: Array = b.b
	var lo := Vector3(a[0], a[1], a[2])
	var hi := Vector3(a[3], a[4], a[5])
	var c := (lo + hi) * 0.5
	var size := hi - lo
	if size.y > 4.0:
		return {}
	var gx: float = GROUNDS.x1
	var gz: float = GROUNDS.z1
	var nb: Array
	if size.x > 100.0 and absf(absf(c.z) - OLD_EDGE.y) < 0.5:      # front or back
		var z := signf(c.z) * gz
		nb = [-gx, lo.y, z - size.z * 0.5, gx, hi.y, z + size.z * 0.5]
	elif size.z > 80.0 and absf(absf(c.x) - OLD_EDGE.x) < 0.5:     # a side
		var x := signf(c.x) * gx
		nb = [x - size.x * 0.5, lo.y, -gz, x + size.x * 0.5, hi.y, gz]
	else:
		return {}
	var out := b.duplicate()
	out.b = nb
	return out
## the terrace tub: where it was, where it goes, how much bigger (across; the heights stay)
const TUB_FROM := Vector3(30, UF, 23)
const TUB_SCALE := 1.25
const TUB_TO := Vector3(28.45, UF, 22.45)      # its 8.5 m deck in the corner of the back wall and the house's middle wall
const TUB_AREA := AABB(Vector3(26.4, 5.7, 19.4), Vector3(7.2, 2.2, 7.2))
## the telescope: moved 1.2 m out from the wall so its tube clears the wall as it spins
const SCOPE_FROM := Vector3(25.36, UF, -21.0)
const SCOPE_TO := Vector3(26.56, UF, -21.0)
## the hot tubs: centre and how much bigger than the spa's; the deck is 0.3 m, the white stone surround runs from
## 1.5 m to 2.1 m out and stands 0.56 m above the deck (all × the tub's scale across)
const TUBS := [[Vector3(-16, UF, 4), 1.0], [TUB_TO, TUB_SCALE]]
const TUB_DECK := 0.3
const TUB_RIM := [1.5, 2.1, 0.56]
const TUB_STEP := [2.1, 2.55, 0.28]     # outside: from, to, height above the deck
const TUB_SEAT := [1.15, 1.5, 0.28]     # inside, under the water
## the cinema's way through (Pete, 2 Dec): with the back row's middle seat gone, a step up from the floor behind it
## (between the bar's doorway and the 0.9 m back riser), so you walk floor 0, step 0.45, back riser 0.9, middle 0.6,
## front 0.3, floor: every rise within a stride (fighter STEP 0.55)
const CINEMA_STEP := AABB(Vector3(-20.49, 0.0, -8.0), Vector3(2.1, 0.45, 0.8))
const CINEMA_RISER := Vector3(-19.44, 0.45, -6.0)

## the glass floor panels (Pete, 8 Dec: "I still can't jump and smash through the ceiling glass in Mansion on the first
## floor (not the very top roof ones)"): the web's six 4 m glass panels in the upstairs floor, the ceilings of the rooms
## under them. The export made their colliders plain floor (g 0) and drew all six as one see-through mesh, so they
## never broke. Now each is a glass pane (level_builder draws it), and jumping on it or landing on it from a jump or
## a drop breaks it and you drop to the room below, like the roof skylights. Shots don't break them (studio rule:
## floor glass is tougher). Centres, as for REMOVE.
const FLOOR_GLASS := [Vector3(0, 5.65, -18), Vector3(16, 5.65, -18), Vector3(-16, 5.65, -18),
	Vector3(0, 5.65, 18), Vector3(16, 5.65, 18), Vector3(-32, 5.65, 18)]

## the pool's three sun loungers (Pete, 8 Dec: "the sun loungers in that room should be against the wall with the
## headboard against the wall (wrong way round atm)"): in the export they stand 0.5 m off the back wall (z 8.8) with
## their raised backs to the pool. Each is turned round on the spot and pushed back to the wall. Centres, as for REMOVE.
const LOUNGERS := [Vector3(10.5, 0.25, 7.3), Vector3(13.0, 0.25, 7.3), Vector3(15.5, 0.25, 7.3)]
const LOUNGER_BACK := 0.45

static func _lounger(c: Vector3) -> bool:
	for l in LOUNGERS:
		if c.distance_to(l) < 0.3:
			return true
	return false

## a lounger's box pushed back to the wall; anything else unchanged
static func move_lounger_box(b: Dictionary) -> Dictionary:
	if b.get("p", "") != "crate" or not _lounger(box_centre(b)):
		return b
	var a: Array = b.b
	var out := b.duplicate()
	out.b = [a[0], a[1], a[2] + LOUNGER_BACK, a[3], a[4], a[5] + LOUNGER_BACK]
	return out

## the deck screens' label (Pete, 14 Dec: "Yes, rename"; nothing a player sees says "imok", CLAUDE.md): the web game
## drew "IMOK FM · NOW PLAYING" on the three screens over the decks upstairs, and the export baked that into
## mansion.glb's pictures. Each screen's picture (the only ones 256 x 186) gets the new label row painted over the old
## one, here and not in the .glb, so a re-export doesn't bring the old name back. The row is
## level/mansion_fm_label.png, drawn by tools/mansion_export/fm_label.py (upside down, as the pictures are stored).
## Returns how many screens were done (3).
const FM_LABEL := "res://level/mansion_fm_label.png"
const FM_AT := Vector3(21.7, 7.1, 15.4)     # the middle screen
const FM_SIZE := Vector2i(256, 186)
const FM_ROW := 140                          # the picture's row the label strip starts at
static func _rename_fm(meshes: Array) -> int:
	var strip_tex := load(FM_LABEL) as Texture2D
	if strip_tex == null:
		return 0
	var strip := strip_tex.get_image()
	if strip.is_compressed():
		strip.decompress()
	strip.convert(Image.FORMAT_RGBA8)
	var done := 0
	for n in meshes:
		var mi := n as MeshInstance3D
		if mi.mesh == null or (mi.global_transform * mi.get_aabb()).get_center().distance_to(FM_AT) > 3.0:
			continue
		for s in mi.mesh.get_surface_count():
			var m := mi.get_active_material(s) as BaseMaterial3D
			if m == null or m.albedo_texture == null or Vector2i(m.albedo_texture.get_size()) != FM_SIZE:
				continue
			var img := m.albedo_texture.get_image()
			if img == null:
				continue
			if img.is_compressed():
				img.decompress()
			img.convert(Image.FORMAT_RGBA8)
			img.blit_rect(strip, Rect2i(Vector2i.ZERO, strip.get_size()), Vector2i(0, FM_ROW))
			img.generate_mipmaps()
			var tex := ImageTexture.create_from_image(img)
			var m2 := m.duplicate() as BaseMaterial3D
			if m2.emission_texture == m2.albedo_texture:   # (a screen that glows with its own picture)
				m2.emission_texture = tex
			m2.albedo_texture = tex
			mi.set_surface_override_material(s, m2)
			done += 1
	return done

## each lounger's look turned round about its own middle and pushed back with its box. Returns how many (3).
static func _turn_loungers(level: Node3D) -> int:
	var n := 0
	for i in level.box_nodes:
		var b: Dictionary = level.layout.boxes[i]
		if b.get("p", "") != "crate":
			continue
		var c := box_centre(b)
		if not _lounger(c):
			continue
		var node: Node3D = level.box_nodes[i]
		var turn := Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)
		var at := Transform3D(Basis(), c + Vector3(0, 0, LOUNGER_BACK)) * turn * Transform3D(Basis(), -c)
		node.global_transform = at * node.global_transform
		n += 1
	return n

## a glass floor panel's box made glass; anything else unchanged
static func floor_glass(b: Dictionary) -> Dictionary:
	var c := box_centre(b)
	for g in FLOOR_GLASS:
		if c.distance_to(g) < 0.3:
			var out := b.duplicate()
			out.g = 1
			out.p = "glass"
			out.c = "#bfe6ff"   # (the skylights' colour)
			return out
	return b

## the export's look of the six panels (one see-through mesh in the upstairs floor) is put away: each pane is drawn
## by itself now, so it can break on its own. Returns how many meshes went (1).
static func _hide_floor_glass(meshes: Array) -> int:
	var n := 0
	for m in meshes:
		var mi := m as MeshInstance3D
		if mi.mesh == null:
			continue
		var ab: AABB = mi.global_transform * mi.get_aabb()
		if absf(ab.position.y - 5.5) > 0.05 or absf(ab.end.y - 5.8) > 0.05:
			continue
		var clear := true
		for s in mi.mesh.get_surface_count():
			var mt := mi.get_active_material(s) as BaseMaterial3D
			if mt == null or mt.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED:
				clear = false
		if clear:
			mi.visible = false   # (hidden where it is: moving it would lose its place in the baked lightmap)
			n += 1
	return n

static func box_centre(b: Dictionary) -> Vector3:
	var a: Array = b.b
	return Vector3(a[0] + a[3], a[1] + a[4], a[2] + a[5]) * 0.5

## true for a box Pete had taken out (level_builder skips its collider and hides its look)
static func removed(b: Dictionary) -> bool:
	var c := box_centre(b)
	for r in REMOVE:
		if c.distance_to(r[0]) < 0.3:
			return true
	return false

## a terrace tub box (deck or rim) moves with the tub
static func move_box(b: Dictionary) -> Dictionary:
	var c := box_centre(b)
	if not TUB_AREA.has_point(c) or b.get("p", "") != "":
		return b
	var a: Array = b.b
	var lo := Vector3(a[0], a[1], a[2])
	var hi := Vector3(a[3], a[4], a[5])
	var size := hi - lo
	var nc := TUB_TO + Vector3((c.x - TUB_FROM.x) * TUB_SCALE, c.y - TUB_FROM.y, (c.z - TUB_FROM.z) * TUB_SCALE)
	size.x *= TUB_SCALE
	size.z *= TUB_SCALE
	var out := b.duplicate()
	out.b = [nc.x - size.x * 0.5, lo.y, nc.z - size.z * 0.5, nc.x + size.x * 0.5, hi.y, nc.z + size.z * 0.5]
	return out

## the telescope's box moves out from the wall with it
static func move_scope_box(b: Dictionary) -> Dictionary:
	var c := box_centre(b)
	if Vector2(c.x - SCOPE_FROM.x, c.z - SCOPE_FROM.z).length() > 0.3 or b.get("p", "") != "crate":
		return b
	var a: Array = b.b
	var d := SCOPE_TO.x - SCOPE_FROM.x
	var out := b.duplicate()
	out.b = [a[0] + d, a[1], a[2], a[3] + d, a[4], a[5]]
	return out

## ---- open stairs (see the top)
const STEP_UNDER := 0.05    # each step's collider reaches this far below the step before it

## which step of which staircase a layout box is: [stair, k] (k = 0 at the bottom), or [] for anything else. A web step
## spans the stairs' width, stands on the floor and runs back to the top end
static func stair_step(b: Dictionary, stairs: Array) -> Array:
	var a: Array = b.b
	for st in stairs:
		var along_z: bool = st.get("along_z", true)
		var v_lo: float = a[0] if along_z else a[2]
		var v_hi: float = a[3] if along_z else a[5]
		if absf(v_lo - float(st.v0)) > 0.02 or absf(v_hi - float(st.v1)) > 0.02 or absf(float(a[1]) - float(st.y0)) > 0.02:
			continue
		var far: float = (a[5] if along_z else a[3]) if float(st.dir) > 0.0 else (a[2] if along_z else a[0])
		if absf(far - _stair_end(st)) > 0.02:
			continue
		var k := roundi((float(a[4]) - float(st.y0)) / float(st.rise)) - 1
		if k >= 0 and k < int(st.n):
			return [st, k]
	return []

static func _stair_end(st: Dictionary) -> float:
	return float(st.u0) + float(st.dir) * float(st.run) * float(st.n)

## a step's box cut down to its own tread: one run deep, one rise (and a little) tall
static func open_step(b: Dictionary, stairs: Array) -> Dictionary:
	var hit := stair_step(b, stairs)
	if hit.is_empty():
		return b
	var st: Dictionary = hit[0]
	var k: int = hit[1]
	var a: Array = b.b
	var top: float = a[4]
	var f0: float = float(st.u0) + float(st.dir) * float(st.run) * k
	var f1: float = f0 + float(st.dir) * float(st.run)
	var bot: float = top - float(st.rise) - STEP_UNDER
	var out := b.duplicate()
	if st.get("along_z", true):
		out.b = [a[0], bot, minf(f0, f1), a[3], top, maxf(f0, f1)]
	else:
		out.b = [minf(f0, f1), bot, a[2], maxf(f0, f1), top, a[5]]
	return out

## the look: tub moved and scaled, telescope on a pivot (CollectionGame-free: level only)
## the master bedroom's rug, centred under the bed (Pete, 1 Dec): the export has it 2.9 m to the bed's west
const RUG_FROM := Vector3(-31.0, 5.83, -17.5)   # its centre in the export (5 × 4 m, flat)
const BED_AT := Vector3(-28.14, 5.83, -17.04)   # the bed's centre (layout box), at the rug's height

static func _centre_rug(meshes: Array) -> bool:
	for n in meshes:
		var mi := n as MeshInstance3D
		var ab: AABB = mi.global_transform * mi.get_aabb()
		if ab.get_center().distance_to(RUG_FROM) < 0.3 and ab.size.y < 0.01 and absf(ab.size.x - 5.0) < 0.2:
			mi.global_position += BED_AT - RUG_FROM
			return true
	return false

## the gym (Pete, 3 Dec): the blue and red bouncy trampolines go; the yellow launch one up to the trophy room stays.
## Each is a ring and a mat lying on the floor, with no collider (their bounce was mansion_features.gd TRAMPS).
const GONE_TRAMPS := [Vector2(27.5, -5.5), Vector2(36.5, 5.5)]

static func _take_out_tramps(level: Node3D, meshes: Array) -> int:
	var n := 0
	for m in meshes:
		var mi := m as MeshInstance3D
		var p := mi.global_position
		if p.y > 0.1 or p.y < -0.05:
			continue
		for g in GONE_TRAMPS:
			if Vector2(p.x, p.z).distance_to(g) < 0.2:
				mi.reparent(level._removed, true)
				n += 1
				break
	return n

static func apply(level: Node3D) -> Dictionary:
	var out := {"scope": null, "hidden": 0, "tub_meshes": 0, "ladders": []}
	_tub_steps(level)
	if not level.dressed:
		return out

	var meshes: Array = level.dressing.find_children("*", "MeshInstance3D", true, false)
	_cinema_step(level, meshes)
	out.ladders = _take_out_ladders(level, meshes)
	out["rug_moved"] = _centre_rug(meshes)
	out["hedges_moved"] = _move_hedges(level, meshes)
	out["tramps_out"] = _take_out_tramps(level, meshes)
	out["floor_glass_looks"] = _hide_floor_glass(meshes)
	out["loungers_turned"] = _turn_loungers(level)
	out["fm_screens"] = _rename_fm(meshes)
	var tub := Node3D.new()
	tub.name = "TerraceTub"
	level.add_child(tub)
	tub.global_position = TUB_FROM
	for n in meshes:
		var mi := n as MeshInstance3D
		var ab: AABB = mi.global_transform * mi.get_aabb()
		var c := ab.get_center()
		if TUB_AREA.has_point(c) and ab.size.x < 7.5 and ab.size.z < 7.5:
			mi.reparent(tub, true)
			out.tub_meshes += 1
	tub.global_position = TUB_TO
	tub.scale = Vector3(TUB_SCALE, 1.0, TUB_SCALE)
	# the telescope: its box node (its look) goes on a pivot at its foot
	for i in level.box_nodes:
		var node: Node3D = level.box_nodes[i]
		if not String(node.name).ends_with("_crate"):
			continue
		var c := box_centre(level.layout.boxes[i])
		if Vector2(c.x - SCOPE_FROM.x, c.z - SCOPE_FROM.z).length() < 0.3 and c.y > UF:
			var pivot := Node3D.new()
			pivot.name = "Telescope"
			level.add_child(pivot)
			pivot.global_position = SCOPE_FROM
			node.reparent(pivot, true)
			pivot.global_position = SCOPE_TO
			out.scope = pivot
			break
	return out

## the grounds' hedges (1 Dec): the export draws all of them as one mesh of boxes (the boundary, 1.6 m thick and
## 2.6 m tall outside its collider line, and the four 3 m hedges across the side yards) plus one mesh of the clipped
## bumps along those four. The boundary boxes move in to GROUNDS (shortened to fit, keeping their own texture and
## lightmap UVs), the side yards' boxes shrink to nothing, and their bumps are parked with the other things taken out.
## Returns how many boundary boxes moved (4 when it worked).
static func _move_hedges(level: Node3D, meshes: Array) -> int:
	var gx: float = GROUNDS.x1
	var gz: float = GROUNDS.z1
	var moved := 0
	for n in meshes:
		var mi := n as MeshInstance3D
		var ab: AABB = mi.global_transform * mi.get_aabb()
		if ab.size.x > 100.0 and ab.position.y > 2.4 and ab.size.y < 1.2 and absf(ab.end.z - 27.9) < 0.3:   # the bumps
			mi.reparent(level._removed, true)
			continue
		if not (ab.size.x > 120.0 and ab.size.z > 90.0 and ab.size.y < 3.5 and mi.mesh.get_surface_count() == 1):
			continue
		var arrays: Array = mi.mesh.surface_get_arrays(0)
		var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		if v.size() % 24 != 0:
			continue
		var to_w := mi.global_transform
		var to_l := to_w.affine_inverse()
		var front := -1   # the front boundary's box
		for k in v.size() / 24:
			var box := AABB(to_w * v[k * 24], Vector3.ZERO)
			for j in 24:
				box = box.expand(to_w * v[k * 24 + j])
			var c := box.get_center()
			for j in 24:
				var w := to_w * v[k * 24 + j]
				if box.size.x > 100.0:     # front or back: shortened to the new sides, in by the lawns' lost depth
					w = Vector3(w.x * (gx + 0.8) / (OLD_EDGE.x + 0.8), w.y, w.z + signf(c.z) * (gz - OLD_EDGE.y))
				elif box.size.z > 80.0:    # a side
					w = Vector3(w.x + signf(c.x) * (gx - OLD_EDGE.x), w.y, w.z * (gz + 0.8) / (OLD_EDGE.y + 0.8))
				else:                      # across a side yard: gone
					w = Vector3(c.x, -20.0, c.z)
				v[k * 24 + j] = to_l * w
			if box.size.x > 100.0 or box.size.z > 80.0:
				moved += 1
			if box.size.x > 100.0 and c.z < 0.0:
				front = k
		arrays[Mesh.ARRAY_VERTEX] = v
		if front >= 0:
			_open_front(arrays, front, to_w, to_l)
		var mat := mi.mesh.surface_get_material(0)
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		am.surface_set_material(0, mat)
		mi.mesh = am
	return moved

## the front hedge opens over the white paving in front of the house (Pete, 4 Dec: "At the front of mansion the bush
## should open so there is a clear walkway (even though you can't go out there), the opening should match the width
## of the white flooring"): the paving runs 28 m wide from the porch out past the hedge to the fountain. Only the look
## opens; the hedge's collider stays across the gap, so the grounds still end there.
const FRONT_OPEN := 14.0   # half the gap: the paving's half width (the export's Mesh1838, x -14..14)

## splits box k (24 points, four to a face) of the hedge mesh's arrays in two at x ±FRONT_OPEN: the box keeps the left
## part and a copy of it, appended, makes the right. Points move only along x, and on the long faces the texture and
## lightmap coordinates are cut to match, so the hedge's pattern and its baked light stay where they were.
static func _open_front(arrays: Array, k: int, to_w: Transform3D, to_l: Transform3D) -> void:
	var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var base := k * 24
	var nb := v.size()
	var xs: Array[float] = []
	for j in 24:
		xs.append((to_w * v[base + j]).x)
	var x0: float = xs.min()
	var x1: float = xs.max()
	for ch in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TANGENT, Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2]:
		if arrays[ch] == null:
			continue
		var per := 4 if ch == Mesh.ARRAY_TANGENT else 1
		var a: Variant = arrays[ch]   # (a packed array of its own kind)
		var part: Variant = a.slice(base * per, (base + 24) * per)
		a.append_array(part)
		arrays[ch] = a
	v = arrays[Mesh.ARRAY_VERTEX]
	for side in 2:   # 0: the left part (its +x end comes in to -FRONT_OPEN), 1: the copy (its -x end out to +FRONT_OPEN)
		var at := base if side == 0 else nb
		var cut := -FRONT_OPEN if side == 0 else FRONT_OPEN
		for f in 6:
			var q := at + f * 4
			for j in 4:
				var x: float = xs[f * 4 + j]
				if (side == 0 and x < x1 - 0.01) or (side == 1 and x > x0 + 0.01):
					continue   # the end that stays
				var w := to_w * v[q + j]
				v[q + j] = to_l * Vector3(cut, w.y, w.z)
				# on a long face, its partner at the other end (same height and depth) gives the texture to cut along
				for p in 4:
					var pw := to_w * v[q + p]
					if absf(xs[f * 4 + p] - x) > 1.0 and absf(pw.y - w.y) < 0.01 and absf(pw.z - w.z) < 0.01:
						var t := (cut - xs[f * 4 + p]) / (x - xs[f * 4 + p])
						for ch in [Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2]:
							if arrays[ch] != null:
								var uv: PackedVector2Array = arrays[ch]
								uv[q + j] = uv[q + p].lerp(uv[q + j], t)
								arrays[ch] = uv
						break
	arrays[Mesh.ARRAY_VERTEX] = v
	if arrays[Mesh.ARRAY_INDEX] != null:
		var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var add := PackedInt32Array()
		for i in range(0, idx.size(), 3):
			if idx[i] >= base and idx[i] < base + 24:
				add.append_array([idx[i] - base + nb, idx[i + 1] - base + nb, idx[i + 2] - base + nb])
		idx.append_array(add)
		arrays[Mesh.ARRAY_INDEX] = idx

## the white ladders up to the roof (29 Nov): vertical zips replace them (ziplines.gd), so their look is parked with
## the other things taken out. A mesh goes only if every one of its points lies on a roof ladder (a little round it,
## and up to the hoops above the roof), so nothing else in the export can be caught. Returns the names taken out.
static func _take_out_ladders(level: Node3D, meshes: Array) -> Array:
	var zones: Array[AABB] = []
	for z in level.roof_zips:
		var b: AABB = z.box
		zones.append(AABB(b.position - Vector3(0.15, 0.1, 0.15), b.size + Vector3(0.3, 1.4, 0.3)))
	var gone := []
	for n in meshes:
		var mi := n as MeshInstance3D
		if mi.mesh == null:
			continue
		var ab: AABB = mi.global_transform * mi.get_aabb()
		var near := false
		for z in zones:
			near = near or z.intersects(ab)
		if not near:
			continue
		var all_in := true
		for si in mi.mesh.get_surface_count():
			for v in (mi.mesh.surface_get_arrays(si)[Mesh.ARRAY_VERTEX] as PackedVector3Array):
				var w: Vector3 = mi.global_transform * v
				var inside := false
				for z in zones:
					if z.has_point(w):
						inside = true
						break
				if not inside:
					all_in = false
					break
			if not all_in:
				break
		if all_in:
			gone.append(String(mi.name))
			mi.reparent(level._removed, true)
	return gone

## the tubs' step, rim and seat (see the top): the web's rim blocks stop colliding and three rings take over
static func _tub_steps(level: Node3D) -> void:
	for t in TUBS:
		var c: Vector3 = t[0]
		var sc: float = t[1]
		for i in level.bodies:
			var body: CollisionObject3D = level.bodies[i]
			var p := body.global_position
			if absf(p.y - (c.y + TUB_DECK + 0.275)) < 0.05 and Vector2(p.x - c.x, p.z - c.z).length() < 2.0 * sc:
				body.collision_layer = 0   # a rim block
		var holder := StaticBody3D.new()
		holder.name = "TubSteps"
		level.add_child(holder)
		holder.global_position = c + Vector3.UP * TUB_DECK
		var stone := StandardMaterial3D.new()
		stone.albedo_color = Color(0.93, 0.93, 0.94)
		stone.roughness = 0.55
		var tile := StandardMaterial3D.new()
		tile.albedo_color = Color(0.31, 0.7, 0.78)
		tile.roughness = 0.3
		for ring in [[TUB_STEP, stone], [TUB_SEAT, tile], [TUB_RIM, null]]:
			var r: Array = ring[0]
			var mesh := _annulus(float(r[0]) * sc, float(r[1]) * sc, float(r[2]), 48)
			var cs := CollisionShape3D.new()
			var shape := mesh.create_trimesh_shape()
			shape.backface_collision = true
			cs.shape = shape
			holder.add_child(cs)
			if ring[1] != null:   # (the rim is already drawn by the Mansion)
				var mi := MeshInstance3D.new()
				mi.mesh = mesh
				mi.material_override = ring[1]
				holder.add_child(mi)

## the step up behind the cinema's back row, in the riser's own carpet when the dressing has it
static func _cinema_step(level: Node3D, meshes: Array) -> void:
	var mat: Material = null
	for n in meshes:
		var mi := n as MeshInstance3D
		var ab: AABB = mi.global_transform * mi.get_aabb()
		if ab.get_center().distance_to(CINEMA_RISER) < 0.1 and absf(ab.size.x - 8.6) < 0.1:
			mat = mi.get_active_material(0)
			break
	if mat == null:
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.12, 0.06, 0.07)
		m.roughness = 0.95
		mat = m
	var body := StaticBody3D.new()
	body.name = "CinemaStep"
	level.add_child(body)
	body.global_position = CINEMA_STEP.get_center()
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = CINEMA_STEP.size
	cs.shape = shape
	body.add_child(cs)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = CINEMA_STEP.size
	mi.mesh = bm
	mi.material_override = mat
	body.add_child(mi)

## a flat ring from r0 to r1, h tall, standing on y = 0: its top and both upright faces
static func _annulus(r0: float, r1: float, h: float, n: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var up := Vector3.UP * h
	for i in n:
		var a0 := float(i) / n * TAU
		var a1 := float(i + 1) / n * TAU
		var d0 := Vector3(cos(a0), 0, sin(a0))
		var d1 := Vector3(cos(a1), 0, sin(a1))
		st.set_normal(Vector3.UP)   # top
		for v in [d0 * r0 + up, d0 * r1 + up, d1 * r1 + up, d0 * r0 + up, d1 * r1 + up, d1 * r0 + up]:
			st.add_vertex(v)
		for v in [d0 * r1, d1 * r1 + up, d0 * r1 + up, d0 * r1, d1 * r1, d1 * r1 + up]:   # outside face
			st.set_normal(Vector3(v.x, 0, v.z).normalized())
			st.add_vertex(v)
		for v in [d0 * r0, d0 * r0 + up, d1 * r0 + up, d0 * r0, d1 * r0 + up, d1 * r0]:   # inside face
			st.set_normal(-Vector3(v.x, 0, v.z).normalized())
			st.add_vertex(v)
	return st.commit()
