extends RefCounted
## Footsteps by surface (Pete, 8 Dec: "Footsteps yes", to steps that sound different on wood, grass or stone).
## Five kinds, each with four takes made by tools/sfx_synth/make_sfx.py (step_<kind>1-4): wood, carpet, tile, stone,
## grass. What's underfoot, in order:
## - a "surface" meta on what you stand on or its parent (the Valley's walkways, crates, hay, tyres, the rope bridges'
##   planks, its ground);
## - the Mansion: its floors map (level_builder.step_floors, made on the first step, from mansion.glb's own surface names: wood_floor, carpet,
##   marble, pool_tile, ...), the highest flat floor piece under you within a step's height, so a rug beats the
##   boards under it (the big pieces, paths and the lawn, are tested by their own triangles, not their boxes); with no
##   piece found it's wood in the house, the lawn outside on the ground, stone outside higher up;
## - the Valley: its ground is grass (a "surface" meta on its ground colliders), inside its five buildings (huts, barn, mill) it's wood, anything else (rocks, the
##   Fort's stone) is stone.

const Valley := preload("res://level/valley.gd")

const KINDS := ["wood", "carpet", "tile", "stone", "grass", "sand", "card", "brick", "soft"]   # (sand: Lighthouse Cove's beach, 10 Dec;
		# card, brick and soft: Toybox's cardboard, plastic building bricks and bedding, 19 Dec, set by toybox_look.gd surfaces())

## mansion.glb's surface names (its materials' extras) → the step kind
const FROM_SURFACE := {
	"wood_floor": "wood", "wood": "wood", "panelling": "wood", "stage": "wood",
	"carpet": "carpet", "fabric": "carpet", "rubber": "carpet",
	"marble": "tile", "terrazzo": "tile", "checker": "tile", "stone_tile": "stone", "glazed_tile": "tile",
	"pool_tile": "tile", "brushed_metal": "tile", "painted_metal": "tile",
	"granite": "stone", "brick": "stone", "brick_dark": "stone", "roof": "stone",
	"grass": "grass", "foliage": "grass",
}

## each kind's level against 1v1's old steps (the takes are made at a similar loudness; stone and wood ring a little more)
const VOL := {"wood": -1.0, "carpet": 0.0, "tile": -1.0, "stone": -2.0, "grass": 0.0, "sand": -1.0, "card": -1.0, "brick": -1.5, "soft": 1.0}

const FLOOR_MAX_THICK := 0.4    # a floor piece is flat (a floor, a rug, a terrace slab): thinner than this
const FLOOR_MIN_AREA := 0.5     # and bigger than this (m²)
const EXACT_AREA := 40.0        # a piece bigger than this (paths, the lawn) is tested by its own triangles, not its box
const EXACT_MAX_TRIS := 6000

## the Mansion's floor pieces: [{"rect": Rect2 (x, z), "y": top, "kind", "area", "tris": PackedVector2Array (x, z of
## each triangle's corners, the big pieces only, else empty)}], from its look's materials
static func mansion_floors(look: Node) -> Array:
	var out: Array = []
	_collect(look, out)
	return out

static func _collect(n: Node, out: Array) -> void:
	for c in n.get_children():
		var mi := c as MeshInstance3D
		if mi and mi.mesh and mi.mesh.get_surface_count() == 1:
			var m := mi.mesh.surface_get_material(0)
			if m and m.has_meta("extras"):
				var ex = m.get_meta("extras")
				var kind: String = String(FROM_SURFACE.get(String(ex.get("surface", "")), "")) if ex is Dictionary else ""
				if kind != "":
					var ab: AABB = mi.global_transform * mi.mesh.get_aabb()
					var area := ab.size.x * ab.size.z
					if ab.size.y < FLOOR_MAX_THICK and area > FLOOR_MIN_AREA:
						out.append({"rect": Rect2(ab.position.x, ab.position.z, ab.size.x, ab.size.z), "y": ab.end.y, "kind": kind,
								"area": area, "tris": _tris(mi) if area > EXACT_AREA else PackedVector2Array()})
		_collect(c, out)

## a mesh's triangles seen from above (x, z), the upward-facing ones only
static func _tris(mi: MeshInstance3D) -> PackedVector2Array:
	var out := PackedVector2Array()
	var faces := mi.mesh.get_faces()
	if faces.size() / 3 > EXACT_MAX_TRIS:
		return out
	var xf := mi.global_transform
	for i in range(0, faces.size(), 3):
		var a := xf * faces[i]
		var b := xf * faces[i + 1]
		var c := xf * faces[i + 2]
		if absf((b - a).cross(c - a).normalized().y) < 0.7:
			continue
		out.append_array([Vector2(a.x, a.z), Vector2(b.x, b.z), Vector2(c.x, c.z)])
	return out

static func _covers(f: Dictionary, xz: Vector2) -> bool:
	if not (f.rect as Rect2).has_point(xz):
		return false
	var t: PackedVector2Array = f.tris
	if t.is_empty():
		return true
	for i in range(0, t.size(), 3):
		if _in_tri(xz, t[i], t[i + 1], t[i + 2]):
			return true
	return false

## inside a triangle or on its edges (Geometry2D's test misses a point on the diagonal shared by a quad's two halves)
static func _in_tri(p: Vector2, a: Vector2, b: Vector2, c: Vector2) -> bool:
	var d1 := (b - a).cross(p - a)
	var d2 := (c - b).cross(p - b)
	var d3 := (a - c).cross(p - c)
	const E := 0.0001
	return not ((d1 < -E or d2 < -E or d3 < -E) and (d1 > E or d2 > E or d3 > E))

## the step kind at feet p, standing on `on` (the floor's collider, or null)
static func at(level: Node, p: Vector3, on: Object) -> String:
	var vm: Node = level.get("valley_map") if level else null
	var n := on as Node
	for i in 3:   # a surface set on what you stand on, or on its parent or grandparent
		if n == null:
			break
		if n.has_meta("surface"):
			var s := String(n.get_meta("surface"))
			# the Valley's ground runs on under its buildings' floors (the mill's): inside one it's the boards
			return "wood" if s == "grass" and vm != null and _in_building(p) else s
		n = n.get_parent()
	if level == null:
		return "wood"
	if vm != null:
		return "wood" if _in_building(p) else "stone"
	var st: Node = level.get("site")   # (another map with its own builder: Lighthouse Cove's open ground)
	if st != null and st.has_method("step_at"):
		return st.step_at(p)
	return _mansion(level, p)

static func _mansion(level: Node, p: Vector3) -> String:
	if not bool(level.get("step_floors_built")):
		var look: Node = level.get("dressing")
		level.set("step_floors", mansion_floors(look) if look else [])
		level.set("step_floors_built", true)
	# the highest piece under you within a step's height; two at the same height (a room's floor inside a path's box):
	# the smaller one, the more particular
	var best: Dictionary = {}
	var xz := Vector2(p.x, p.z)
	for f in level.get("step_floors"):
		var y: float = f.y
		if y > p.y + 0.2 or y < p.y - 0.4:
			continue
		if not best.is_empty():
			var by: float = best.y
			if y < by - 0.02 or (absf(y - by) <= 0.02 and float(f.area) >= float(best.area)):
				continue
		if _covers(f, xz):
			best = f
	if not best.is_empty():
		return String(best.kind)
	var h: Dictionary = level.get("house")
	var inside := not h.is_empty() and absf(p.x) < float(h.x) and absf(p.z) < float(h.z)
	if inside:
		return "wood"
	return "grass" if p.y < 0.6 else "stone"

## inside one of the Valley's five buildings (huts, barn, mill)
static func _in_building(p: Vector3) -> bool:
	var s: float = Valley.S
	for hd in Valley.HUTS:
		var c := Vector2(float(hd[0]), float(hd[1])) * s
		if absf(p.x - c.x) < float(hd[2]) * s * 0.5 and absf(p.z - c.y) < float(hd[3]) * s * 0.5:
			return true
	return false
