extends Node3D
## The Valley mill's wooden chute, lined up with its wheel (Pete, 9 Dec: "The fountain water wooden track doesn't quite
## line up for water to flow on to the wheel"). 1v1 fed the chute from a trough that turned off the dam's top 1.8 m west
## of the wheel, so the chute ran down at 21 degrees across the wheel and one post of its frames stood in the paddles.
## Now (all in 1v1's units, the look's own space):
## - the chute turns about its lip until it runs straight down the wheel's middle (its lip stays over the wheel's top);
## - its feed turns off the dam's trough right after the sluice, on the wheel's line, and the old feed is taken out
##   (its trough's faces cut from the look, its water moved over, its collider dropped);
## - the two frames that carry it are built again square to it, their posts outside the wheel's rims.
## mill_water.gd draws the water down the new line (its P1 and P2).

const S := 1.3
const X := -33.6                     # the wheel's middle (its axle's x)
const OLD_TOP := Vector2(-35.0, -44.35)   # the chute's high end and lip (x, z), as 1v1 had them
const OLD_LIP := Vector2(-33.65, -40.85)
const TOP_Y := 5.36                  # the chute's middle line: high end and lip
const LIP_Y := 3.45
const TOP_Z := -44.6                 # the high end, now at the dam's face
const FEED := [-33.96, -33.24]       # the new feed trough's sides (x), from the dam trough to the chute
const POST_X := 1.02                 # the frames' posts, either side of the middle (the rims are 0.78 out)
const FRAMES := [-43.55, -41.85]     # (z) the two frames
const UNDER := 0.32                  # a crossbar's top under the chute's middle line (1v1's frames: the side boards' foot)

## faces taken out of the look (1v1's units): the old feed trough, the dam trough's south board (built again with a
## gap for the new feed) and the old frames
const CUTS := [
	[-35.8, 5.25, -47.32, -35.0, 5.6, -44.35],
	[-35.1, 5.25, -47.02, -32.45, 5.6, -46.92],
	[-35.1, -1.3, -43.28, -33.87, 4.56, -42.76],
	[-34.65, -1.3, -42.09, -33.41, 3.91, -41.57],
]
## the old feed's collider (1v1's box [-35.75, 5.0, -46.95] to [-35.05, 5.54, -44.6])
const OLD_FEED_BOX := AABB(Vector3(-35.8, 4.95, -47.0), Vector3(0.8, 0.65, 2.45))

var turned := false     # (the checks) the chute found and turned
var moved := 0          # the feed's water pieces moved over
var faces := 0          # faces cut out of the look
var built := 0          # pieces built

## whether one of 1v1's collider boxes (scaled) goes: the old feed trough's
static func drops(box: AABB) -> bool:
	return OLD_FEED_BOX.encloses(AABB(box.position / S, box.size / S))

static func _xf(n: Node, top: Node) -> Transform3D:
	var t := Transform3D.IDENTITY
	var p := n
	while p and p != top:
		if p is Node3D:
			t = (p as Node3D).transform * t
		p = p.get_parent()
	return t

func build(look: Node3D) -> void:
	name = "MillChute"
	if look == null:
		return
	var mats := _cut(look)
	var d := OLD_LIP - OLD_TOP
	var a := atan2(-d.x, d.y)   # (about +y: the chute's way onto +z)
	var m := Transform3D(Basis.IDENTITY, Vector3(X, 0, OLD_LIP.y)) * Transform3D(Basis(Vector3.UP, a), Vector3.ZERO) * Transform3D(Basis.IDENTITY, Vector3(-OLD_LIP.x, 0, -OLD_LIP.y))
	for n in look.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		var xf := _xf(mi, look)
		var c := (xf * mi.get_aabb()).get_center()
		if not turned and c.distance_to(Vector3(-34.33, 4.41, -42.6)) < 0.2:   # the chute's base board: its group turns
			var g := mi.get_parent() as Node3D
			var gx := _xf(g, look)
			var px := _xf(g.get_parent(), look)
			g.transform = px.affine_inverse() * m * gx
			turned = true
		elif c.y > 5.4 and c.y < 5.5 and c.x > -35.8 and c.x < -35.0 and c.z > -47.4 and c.z < -44.3:   # the old feed's water
			var px := _xf(mi.get_parent(), look)
			mi.transform = px.affine_inverse() * Transform3D(Basis.IDENTITY, Vector3(X + 35.4, 0, 0)) * xf
			moved += 1
	var holder := Node3D.new()
	holder.name = "MillChute"
	look.add_child(holder)
	var feed_mat: Material = _triplanar(mats.get(0, null))
	var frame_mat: Material = _triplanar(mats.get(2, null))
	# the new feed trough, off the dam's trough down to the chute
	_box(holder, Vector3(FEED[0], 5.3, -46.97), Vector3(FEED[1], 5.4, TOP_Z), feed_mat)
	_box(holder, Vector3(FEED[0], 5.3, -46.97), Vector3(FEED[0] + 0.06, 5.54, TOP_Z), feed_mat)
	_box(holder, Vector3(FEED[1] - 0.06, 5.3, -46.97), Vector3(FEED[1], 5.54, TOP_Z), feed_mat)
	# the dam trough's south board, with the gap the feed turns off through
	_box(holder, Vector3(-35.75, 5.3, -47.0), Vector3(FEED[0], 5.54, -46.94), feed_mat)
	_box(holder, Vector3(FEED[1], 5.3, -47.0), Vector3(-32.5, 5.54, -46.94), feed_mat)
	# the frames, square to the chute
	for z: float in FRAMES:
		var top := _middle_y(z) - UNDER
		for sx in [-1.0, 1.0]:
			var px: float = X + sx * POST_X
			_box(holder, Vector3(px - 0.07, -1.25, z - 0.07), Vector3(px + 0.07, top + 0.2, z + 0.07), frame_mat)
			_collider(AABB(Vector3(px - 0.07, -1.25, z - 0.07), Vector3(0.14, top + 1.45, 0.14)))
		_box(holder, Vector3(X - POST_X - 0.09, top - 0.1, z - 0.07), Vector3(X + POST_X + 0.09, top, z + 0.07), frame_mat)
	_collider(AABB(Vector3(FEED[0], 5.0, -46.95), Vector3(FEED[1] - FEED[0], 0.54, -46.95 - TOP_Z).abs()))

## the chute's middle line's height at z (its high end to its lip)
static func _middle_y(z: float) -> float:
	return lerpf(TOP_Y, LIP_Y, (z - TOP_Z) / (OLD_LIP.y - TOP_Z))

func _box(parent: Node3D, lo: Vector3, hi: Vector3, mat: Material) -> void:
	var bm := BoxMesh.new()
	bm.size = (hi - lo).abs()
	var mi := MeshInstance3D.new()
	mi.mesh = bm
	mi.material_override = mat
	mi.position = (lo + hi) * 0.5
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	parent.add_child(mi)
	built += 1

func _collider(box: AABB) -> void:
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = box.size * S
	cs.shape = sh
	body.add_child(cs)
	body.position = box.get_center() * S
	add_child(body)

## the cut faces' own wood, its grain laid on by where it is (the new boards have no UVs of their own worth keeping)
func _triplanar(src: Material) -> Material:
	var m: StandardMaterial3D
	if src is StandardMaterial3D:
		m = (src as StandardMaterial3D).duplicate()
	else:
		m = StandardMaterial3D.new()
		m.albedo_color = Color(0.45, 0.28, 0.17)
	m.uv1_triplanar = true
	m.uv1_scale = Vector3.ONE
	return m

## cuts every face that lies wholly in one of CUTS out of the look's big merged meshes (not the wheel's or the chute's
## own pieces); returns each cut's material (the first face's)
func _cut(look: Node3D) -> Dictionary:
	var boxes: Array[AABB] = []
	for c in CUTS:
		boxes.append(AABB(Vector3(c[0], c[1], c[2]), Vector3(c[3], c[4], c[5]) - Vector3(c[0], c[1], c[2])))
	var all := boxes[0]
	for b in boxes:
		all = all.merge(b)
	var mats := {}
	for n in look.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		var nm := String(mi.name)
		if nm == "valley_ground" or nm.begins_with("rock_") or not mi.mesh is ArrayMesh:
			continue
		var src := mi.mesh as ArrayMesh
		if src.get_aabb().size.length() < 20.0:   # (only the merged meshes that span the map)
			continue
		var xf := _xf(mi, look)
		if not (xf * src.get_aabb()).intersects(all):
			continue
		var out := ArrayMesh.new()
		var cut := false
		for si in src.get_surface_count():
			var arr := src.surface_get_arrays(si)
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
					for ci in boxes.size():
						if boxes[ci].has_point(p0) and boxes[ci].has_point(p1) and boxes[ci].has_point(p2):
							which = ci
							break
				if which < 0:
					keep.append_array(PackedInt32Array([idx[t], idx[t + 1], idx[t + 2]]))
					continue
				dropped += 1
				if not mats.has(which):
					mats[which] = mi.get_active_material(si)
			if dropped > 0:
				cut = true
				faces += dropped
				if keep.is_empty():
					keep = PackedInt32Array([0, 0, 0])
				arr[Mesh.ARRAY_INDEX] = keep
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			out.surface_set_material(si, src.surface_get_material(si))
		if cut:
			var overrides: Array = []
			for si in mi.get_surface_override_material_count():
				overrides.append(mi.get_surface_override_material(si))
			mi.mesh = out
			for si in overrides.size():
				mi.set_surface_override_material(si, overrides[si])
	return mats
