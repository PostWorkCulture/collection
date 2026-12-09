extends Node3D
## The Valley's wooden buildings, opened up (Pete, 4 Dec: "There are still too many small windows in the wooden
## buildings, remove them and if there is a window, make them large enough to jump in/out of - remove any other
## boxes/random things from inside the buildings for the moment").
## 1v1 gave the three huts, the barn, the mill and the boathouse 15 small glass windows (2 × 1.2 m on a 1 m sill). Now
## seven are left, one per hut, the mill and the boathouse and one each side of the barn, each an open frame as the
## Mansion's windows are sized: 4.4 m wide on a 0.45 m sill, 3.3 m tall, so you run, jump or drop in and out; the other
## eight are walled up. Inside, the barn's stalls and hay bales, the mill's sacks and millstone and the boathouse's
## crates are gone (the barn's loft stays).
## The export merges each building's walls into one mesh, so as the map loads the changed walls' faces are cut out of
## the look (their colliders are left out by valley.gd, drops()) and built again here as plain boxes in the walls' own
## material, with a cream frame round each window.

const S := 1.3
## the walls rebuilt (1v1's units): [along x (1) or z (0), where across, thickness, from, to, floor, height, openings
## [from, to, bottom, top] along the wall and above the floor (windows get a frame; a door or the boat bay doesn't)]
const W := 3.4                # window width (× 1.3 = 4.4 m)
const SILL := 0.35            # × 1.3 = 0.45 m
const TOP := 2.9              # × 1.3 = 3.8 m
const WALLS := [
	[0, 13.125, 0.25, -43.75, -36.25, 1.6, 3.2, []],                                # hut 1, west end: walled up
	[0, 22.875, 0.25, -43.75, -36.25, 1.6, 3.2, [[-41.7, -38.3, SILL, TOP, 1]]],    # hut 1, east end, facing the village
	[1, -41.875, 0.25, 37.0, 47.0, 1.6, 3.2, []],                                   # hut 2, north
	[1, -34.125, 0.25, 37.0, 47.0, 1.6, 3.2, [[40.3, 43.7, SILL, TOP, 1]]],         # hut 2, south
	[1, -28.875, 0.25, 46.5, 56.5, 1.6, 3.2, [[49.8, 53.2, SILL, TOP, 1]]],         # hut 3, north, facing hut 2
	[1, -21.125, 0.25, 46.5, 56.5, 1.6, 3.2, []],                                   # hut 3, south
	[1, 2.175, 0.35, -56.0, -40.0, 3.2, 7.0, [[-54.2, -50.8, SILL, TOP, 1]]],       # the barn, north
	[1, 13.825, 0.35, -56.0, -40.0, 3.2, 7.0, [[-54.2, -50.8, SILL, TOP, 1]]],      # the barn, south
	[1, -40.625, 0.25, -43.0, -37.0, 0.0, 3.2, []],                                 # the mill, north
	[1, -35.375, 0.25, -43.0, -37.0, 0.0, 3.2, [[-41.7, -38.3, SILL, TOP, 1]]],     # the mill, south
	[1, 19.25, 0.3, 44.5, 55.5, 0.6, 4.4, [[48.4, 51.6, 0.0, 3.0, 0]]],             # the boathouse, land side: its door
	[0, 55.35, 0.3, 9.8, 19.1, 0.6, 4.4, [[9.8, 13.4, 0.0, 2.6, 0], [14.8, 18.2, SILL, TOP, 1]]],   # the boathouse, east: the bay and a window
]
## taken out (1v1's units, min and max): the barn's stalls and hay, the mill's sacks and millstone, the boathouse's crates
const ITEMS := [
	[-54.59, 3.2, 2.2, -54.41, 4.5, 5.0], [-51.59, 3.2, 2.2, -51.41, 4.5, 5.0],
	[-55.575, 3.2, 12.0, -54.425, 4.0, 12.8], [-54.375, 3.2, 12.0, -53.225, 4.0, 12.8], [-55.575, 4.02, 12.0, -54.425, 4.82, 12.8],
	[-51.075, 3.2, 3.6, -49.925, 4.0, 4.4], [-44.575, 6.65, 3.8, -43.425, 7.45, 4.6], [-43.175, 6.65, 3.8, -42.025, 7.45, 4.6],
	[-44.575, 6.65, 11.6, -43.425, 7.45, 12.4], [-43.975, 7.47, 11.6, -42.825, 8.27, 12.4],
	[-41.7, 0.0, -39.85, -41.0, 0.6, -39.35], [-41.7, 0.0, -39.15, -41.0, 0.6, -38.65], [-41.7, 0.6, -39.5, -41.0, 1.1, -39.0],
	[-42.7, 0.0, -36.95, -41.1, 0.7, -35.35],
	[45.7, 0.6, 17.6, 47.3, 1.6, 18.8], [45.95, 1.6, 17.65, 47.05, 2.4, 18.75], [52.0, 0.6, 15.6, 54.0, 1.5, 16.4], [47.0, 0.6, 13.9, 48.2, 1.45, 14.5],
	[45.3, 1.3, -22.95, 52.2, 3.0, -22.25],   # (9 Dec) the rail fence that ran in through hut 3's west wall and half way across its floor
]
## (9 Dec, Pete: "any other graphical/visual imperfections we can fix") the huts' and the mill's stone chimneys (1v1's
## units, min and max) went 0.4 down past the eaves, so the bottom of each hung in the room under the ceiling, a grey
## block in mid air. Each is cut out of the look and built again from the roof up: its foot follows the roof's slope.
const CHIMNEYS := [
	[21.75, 4.4, -43.65, 22.65, 7.7, -42.75], [45.75, 4.4, -41.65, 46.65, 7.7, -40.75],
	[55.25, 4.4, -28.65, 56.15, 7.7, -27.75], [-42.65, 2.8, -40.4, -41.75, 6.1, -39.5],
]
const FRAME := 0.12
const LIP := 0.03           # how far the frame reaches into the opening, past the wall's edge (× 1.3 = 4 cm)

var valley: Node3D
var faces := 0          # (the checks) faces cut out of the look
var windows := 0        # big windows built
var walled := 0         # walls rebuilt without a window
var taken := 0          # things taken out
var rehung := 0         # walls given their building's other wall's boards
var chimneys := 0       # chimneys built again from the roof up
var _frame_mat: StandardMaterial3D

## a wall's slab (1v1's units), grown a little across so the old frames and glass go with it
static func _slab(w: Array, across: float) -> AABB:
	var t := float(w[2]) * 0.5 + across
	if int(w[0]) == 1:
		return AABB(Vector3(float(w[3]) - 0.05, float(w[5]) - 0.05, float(w[1]) - t), Vector3(float(w[4]) - float(w[3]) + 0.1, float(w[6]) + 0.1, t * 2.0))
	return AABB(Vector3(float(w[1]) - t, float(w[5]) - 0.05, float(w[3]) - 0.05), Vector3(t * 2.0, float(w[6]) + 0.1, float(w[4]) - float(w[3]) + 0.1))

static func _item(a: Array) -> AABB:
	return AABB(Vector3(a[0], a[1], a[2]), Vector3(a[3], a[4], a[5]) - Vector3(a[0], a[1], a[2])).grow(0.05)

## whether one of 1v1's collider boxes (scaled) goes: part of a rebuilt wall, or a thing taken out
static func drops(box: AABB) -> bool:
	var b := AABB(box.position / S, box.size / S)
	for w in WALLS:
		if _slab(w, 0.05).encloses(b):
			return true
	for a in ITEMS:
		if _item(a).encloses(b):
			return true
	return false

func build(v: Node3D, look: Node3D) -> void:
	valley = v
	name = "Buildings"
	_frame_mat = StandardMaterial3D.new()
	_frame_mat.albedo_color = Color("#eceae4")
	_frame_mat.roughness = 0.8
	var cuts: Array[AABB] = []
	for w in WALLS:
		cuts.append(_slab(w, 0.3))
	for a in CHIMNEYS:   # (straight after the walls: _cut finds these a material too)
		cuts.append(_item(a))
	for a in ITEMS:
		cuts.append(_item(a))
	var roofs: Array = []   # each chimney's roof, read before anything is cut: [height at its middle, the slope's normal]
	for a in CHIMNEYS:
		roofs.append(_roof_at(look, _item(a)))
	var wall_mats := _cut(look, cuts)
	for i in CHIMNEYS.size():
		_chimney(CHIMNEYS[i], roofs[i], wall_mats.get(WALLS.size() + i, null))
	for i in WALLS.size():
		var m: Material = wall_mats.get(i, null)
		# (9 Dec) a wall whose cut faces were mostly its plain dark trim (the second hut's south wall came out flat dark
		# grey inside and out) takes the boards of the building's other rebuilt wall: WALLS lists them in pairs
		if not (m is BaseMaterial3D and (m as BaseMaterial3D).albedo_texture != null):
			var other: Material = wall_mats.get(i ^ 1, null)
			if other is BaseMaterial3D and (other as BaseMaterial3D).albedo_texture != null:
				m = other
				rehung += 1
		_wall(WALLS[i], m)
	taken = ITEMS.size()

## cuts every face that lies wholly in one of `cuts` (1v1's units) out of the look; returns, for each wall (its place in
## WALLS), the material most of its cut faces had (the wall's own, to build it again in)
func _cut(look: Node3D, cuts: Array[AABB]) -> Dictionary:
	var all := cuts[0]
	for c in cuts:
		all = all.merge(c)
	var votes := {}   # wall index -> {material: faces}
	for n in look.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		var nm := String(mi.name)
		if nm == "valley_ground" or nm.begins_with("rock_") or not mi.mesh is ArrayMesh or not mi.visible:
			continue
		var xf := _xf_to(mi, look)   # to the look's space: 1v1's units
		var src := mi.mesh as ArrayMesh
		if not (xf * src.get_aabb()).intersects(all):
			continue
		var out := ArrayMesh.new()
		var cut := false
		for si in src.get_surface_count():
			var arr := src.surface_get_arrays(si)
			var mat := mi.get_active_material(si)
			if src.surface_get_primitive_type(si) != Mesh.PRIMITIVE_TRIANGLES:
				out.add_surface_from_arrays(src.surface_get_primitive_type(si), arr)
				out.surface_set_material(si, src.surface_get_material(si))
				continue
			var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(vs.size()))
			var keep := PackedInt32Array()
			var dropped := 0
			for t in range(0, idx.size(), 3):
				var p0 := xf * vs[idx[t]]
				var which := -1
				if all.has_point(p0):
					var p1 := xf * vs[idx[t + 1]]
					var p2 := xf * vs[idx[t + 2]]
					for ci in cuts.size():
						var c: AABB = cuts[ci]
						if c.has_point(p0) and c.has_point(p1) and c.has_point(p2):
							which = ci
							break
				if which < 0:
					keep.append_array(PackedInt32Array([idx[t], idx[t + 1], idx[t + 2]]))
					continue
				dropped += 1
				if which < WALLS.size() + CHIMNEYS.size() and mat and not _is_frame_or_glass(mat):
					var vt: Dictionary = votes.get(which, {})
					vt[mat] = int(vt.get(mat, 0)) + 1
					votes[which] = vt
			if dropped > 0:
				cut = true
				faces += dropped
				if keep.is_empty():
					keep = PackedInt32Array([0, 0, 0])   # (keeps the surface, so its index and override material stay put)
				arr[Mesh.ARRAY_INDEX] = keep
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			out.surface_set_material(si, src.surface_get_material(si))
		if cut:
			mi.mesh = out
	var best := {}
	for wi: int in votes:
		var top := 0
		for m: Material in votes[wi]:
			if int(votes[wi][m]) > top:
				top = int(votes[wi][m])
				best[wi] = m
	return best

## the roof over the middle of `box` (1v1's units): its top surface's height there and that slope's normal, from the
## look's own faces (the sloping ones that pass over the middle; the highest is the roof's top). [NAN, UP] if none.
func _roof_at(look: Node3D, box: AABB) -> Array:
	var c := box.get_center()
	var best := NAN
	var nrm := Vector3.UP
	for n in look.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		var nm := String(mi.name)
		if nm == "valley_ground" or nm.begins_with("rock_") or not mi.mesh is ArrayMesh or not mi.visible:
			continue
		var xf := _xf_to(mi, look)
		var src := mi.mesh as ArrayMesh
		var ab := xf * src.get_aabb()
		if c.x < ab.position.x or c.x > ab.end.x or c.z < ab.position.z or c.z > ab.end.z:
			continue
		for si in src.get_surface_count():
			if src.surface_get_primitive_type(si) != Mesh.PRIMITIVE_TRIANGLES:
				continue
			var arr := src.surface_get_arrays(si)
			var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(vs.size()))
			for t in range(0, idx.size(), 3):
				var p0 := xf * vs[idx[t]]
				var p1 := xf * vs[idx[t + 1]]
				var p2 := xf * vs[idx[t + 2]]
				var fn := (p1 - p0).cross(p2 - p0)
				if fn.length() < 1e-6:
					continue
				fn = fn.normalized()
				if absf(fn.y) < 0.5 or absf(fn.y) > 0.98:   # a slope: not a wall, not a floor
					continue
				if box.has_point(p0) and box.has_point(p1) and box.has_point(p2):
					continue   # (the chimney's own)
				# over the middle?
				var d0 := Vector2(p1.x - p0.x, p1.z - p0.z)
				var d1 := Vector2(p2.x - p0.x, p2.z - p0.z)
				var q := Vector2(c.x - p0.x, c.z - p0.z)
				var den := d0.x * d1.y - d1.x * d0.y
				if absf(den) < 1e-9:
					continue
				var u := (q.x * d1.y - d1.x * q.y) / den
				var w := (d0.x * q.y - q.x * d0.y) / den
				if u < 0.0 or w < 0.0 or u + w > 1.0:
					continue
				var y := p0.y + (p1.y - p0.y) * u + (p2.y - p0.y) * w
				if y < box.position.y - 0.5 or y > box.end.y:
					continue
				if is_nan(best) or y > best:
					best = y
					nrm = fn if fn.y > 0.0 else -fn
	return [best, nrm]

## a chimney again, from the roof up: a stone stack whose foot is cut to the roof's slope, 6 cm into it
func _chimney(a: Array, roof: Array, src: Material) -> void:
	var y_mid: float = roof[0]
	var n: Vector3 = roof[1]
	if is_nan(y_mid):
		return
	var mat: Material = _frame_mat
	if src is BaseMaterial3D:
		var m := (src as BaseMaterial3D).duplicate() as BaseMaterial3D
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.uv1_scale = Vector3.ONE * 0.5
		m.cull_mode = BaseMaterial3D.CULL_DISABLED   # (drawn whichever way a face was wound)
		mat = m
	var x0 := float(a[0])
	var x1 := float(a[3])
	var z0 := float(a[2])
	var z1 := float(a[5])
	var top := float(a[4])
	var c := Vector3((x0 + x1) * 0.5, 0, (z0 + z1) * 0.5)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var foot := func(x: float, z: float) -> Vector3:   # on the roof's plane, a little in
		return Vector3(x, y_mid - (n.x * (x - c.x) + n.z * (z - c.z)) / n.y - 0.06, z) * S
	var ring: Array[Vector2] = [Vector2(x0, z0), Vector2(x1, z0), Vector2(x1, z1), Vector2(x0, z1)]
	for k in 4:
		var p: Vector2 = ring[k]
		var q: Vector2 = ring[(k + 1) % 4]
		var b0: Vector3 = foot.call(p.x, p.y)
		var b1: Vector3 = foot.call(q.x, q.y)
		var t0 := Vector3(p.x, top, p.y) * S
		var t1 := Vector3(q.x, top, q.y) * S
		for v: Vector3 in [b0, t0, t1, b0, t1, b1]:
			st.add_vertex(v)
	for v: Vector3 in [Vector3(x0, top, z0), Vector3(x0, top, z1), Vector3(x1, top, z1), Vector3(x0, top, z0), Vector3(x1, top, z1), Vector3(x1, top, z0)]:
		st.add_vertex(v * S)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(mi)
	chimneys += 1

func _is_frame_or_glass(m: Material) -> bool:
	var bm := m as BaseMaterial3D
	if bm == null:
		return false
	if bm.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
		return true
	var c := bm.albedo_color
	return c.r > 0.8 and c.g > 0.8 and c.b > 0.8 and bm.albedo_texture == null

## a wall again, as boxes round its openings, in its own material (on every face by where it is, so the boards run on)
func _wall(w: Array, src: Material) -> void:
	var mat: Material = _frame_mat
	if src is BaseMaterial3D:
		var m := (src as BaseMaterial3D).duplicate() as BaseMaterial3D
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.uv1_scale = Vector3.ONE * 0.5
		mat = m
	var along_x := int(w[0]) == 1
	var at := float(w[1])
	var t := float(w[2])
	var a0 := float(w[3])
	var a1 := float(w[4])
	var y0 := float(w[5])
	var h := float(w[6])
	var holes: Array = (w[7] as Array).duplicate()
	holes.sort_custom(func(p: Array, q: Array) -> bool: return float(p[0]) < float(q[0]))
	var a := a0
	for o in holes:
		var h0 := float(o[0])
		var h1 := float(o[1])
		_piece(along_x, at, t, a, h0, y0, y0 + h, mat)          # the full-height piece before it
		_piece(along_x, at, t, h0, h1, y0, y0 + float(o[2]), mat)   # under it
		_piece(along_x, at, t, h0, h1, y0 + float(o[3]), y0 + h, mat)   # over it
		if int(o[4]) == 1:
			_frame(along_x, at, t, h0, h1, y0 + float(o[2]), y0 + float(o[3]))
			windows += 1
		a = h1
	_piece(along_x, at, t, a, a1, y0, y0 + h, mat)
	if holes.is_empty():
		walled += 1

## one box of wall (1v1's units in, scaled here), drawn and solid, and known to valley.gd's collider list
func _piece(along_x: bool, at: float, t: float, a0: float, a1: float, y0: float, y1: float, mat: Material) -> void:
	if a1 - a0 < 0.01 or y1 - y0 < 0.01:
		return
	var c := Vector3((a0 + a1) * 0.5, (y0 + y1) * 0.5, at) if along_x else Vector3(at, (y0 + y1) * 0.5, (a0 + a1) * 0.5)
	var size := Vector3(a1 - a0, y1 - y0, t) if along_x else Vector3(t, y1 - y0, a1 - a0)
	_solid_box(c * S, size * S, mat)

func _solid_box(c: Vector3, size: Vector3, mat: Material, solid: bool = true) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = c
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(mi)
	if not solid:
		return
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	body.add_child(cs)
	mi.add_child(body)
	valley.boxes.append(AABB(c - size * 0.5, size))

## a cream frame round a window, standing a little proud of both faces, and a sill board. Each bar reaches LIP into the
## opening, so the wall's own edge faces sit inside the frame: they used to share the frame's inner faces exactly, and
## the two flickered over which was in front (Pete, 6 Dec: "some window frames are flickering")
func _frame(along_x: bool, at: float, t: float, h0: float, h1: float, y0: float, y1: float) -> void:
	var d := t + 0.08
	var f := FRAME
	var l := LIP
	for e in [[h0 - f, h0 + l, y0 + l, y1 - l], [h1 - l, h1 + f, y0 + l, y1 - l], [h0 - f, h1 + f, y1 - l, y1 + f], [h0 - f, h1 + f, y0 - f, y0 + l]]:
		var c := Vector3((e[0] + e[1]) * 0.5, (e[2] + e[3]) * 0.5, at) if along_x else Vector3(at, (e[2] + e[3]) * 0.5, (e[0] + e[1]) * 0.5)
		var size := Vector3(e[1] - e[0], e[3] - e[2], d) if along_x else Vector3(d, e[3] - e[2], e[1] - e[0])
		_solid_box(c * S, size * S, _frame_mat, false)

## a node's transform in `top`'s space
func _xf_to(n: Node3D, top: Node) -> Transform3D:
	var t := Transform3D.IDENTITY
	var c: Node = n
	while c != null and c != top:
		if c is Node3D:
			t = (c as Node3D).transform * t
		c = c.get_parent()
	return t
