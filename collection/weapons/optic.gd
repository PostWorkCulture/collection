extends RefCounted
## The SMGs' optic (Pete, 3 Dec: "a simple ADS scope for SMGs", the mini reflex picked from four; 6 Dec: "a simple
## clean scope for smgs"): a small open reflex sight, one thin rounded frame round a clear glass at the back of a low
## body, on a slim mount, merged into one mesh per gun (a few draw calls). Nothing of it stands behind the window or
## wider than the frame from the eye, so aimed you see the frame, the world through it and the dot. Its red dot is
## drawn by the HUD at the centre of the screen (ui/hud.gd _draw_reflex_dot), so it sits on the aim like a real red
## dot, wherever the window sways to. The optic is built with its base at y 0 and -Z forward; "wc" is the height of
## the middle of its window, "rear" the z of its back face, "eye" the z of the frame you look through.

static var _meshes := {}   # gun id -> {"mesh": ArrayMesh, "sight": Vector3, "gun": ArrayMesh}

static func _mat(kind: String) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	match kind:
		"body":   # matt graphite (no shine: the muzzle flash lit a satin rim up white on every shot, 7 Dec)
			m.albedo_color = Color(0.085, 0.09, 0.1)
			m.roughness = 1.0
			m.metallic_specular = 0.0
		"mount":
			m.albedo_color = Color(0.11, 0.115, 0.125)
			m.roughness = 1.0
			m.metallic_specular = 0.0
		"glass":   # clear, with the faintest cool coat (unshaded: no haze from the sky; thinner and darker from 7 Dec:
			# against a dark wall the old coat read as a milky pane)
			m.albedo_color = Color(0.45, 0.6, 0.75, 0.03)
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED   # (thin parts, seen from every side)
	m.resource_name = "optic_" + kind
	return m

static func _box(parts: Array, kind: String, size: Vector3, pos: Vector3, rot := Vector3.ZERO) -> void:
	var b := BoxMesh.new()
	b.size = size
	parts.append([b, Transform3D(Basis.from_euler(rot), pos), kind])

static func _pane(parts: Array, kind: String, w: float, h: float, pos: Vector3) -> void:
	var q := QuadMesh.new()
	q.size = Vector2(w, h)
	parts.append([q, Transform3D(Basis(), pos), kind])

## the outline of a rectangle w x h with its corners rounded to r, anticlockwise from the right
static func _round_rect(w: float, h: float, r: float, seg := 6) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var cx := w * 0.5 - r
	var cy := h * 0.5 - r
	for c in 4:
		var mid := Vector2(cx if (c == 0 or c == 3) else -cx, cy if c < 2 else -cy)
		for s in seg + 1:
			var a := (c + float(s) / seg) * PI * 0.5
			pts.append(mid + Vector2(cos(a), sin(a)) * r)
	return pts

## a rounded frame: w x h outside, t thick, d deep (along z), its corners rounded to r
static func _frame(parts: Array, kind: String, w: float, h: float, r: float, t: float, d: float, pos: Vector3) -> void:
	var outer := _round_rect(w, h, r)
	var inner := _round_rect(w - t * 2.0, h - t * 2.0, maxf(r - t, 0.0006))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var quad := func(a: Vector3, b: Vector3, c: Vector3, e: Vector3, n: Vector3) -> void:
		for q in [a, b, c, a, c, e]:
			st.set_normal(n)
			st.add_vertex(q)
	var n := outer.size()
	var zf := -d * 0.5
	var zb := d * 0.5
	for i in n:
		var j := (i + 1) % n
		var o0 := outer[i]
		var o1 := outer[j]
		var i0 := inner[i]
		var i1 := inner[j]
		quad.call(Vector3(o0.x, o0.y, zf), Vector3(o1.x, o1.y, zf), Vector3(i1.x, i1.y, zf), Vector3(i0.x, i0.y, zf), Vector3(0, 0, -1))
		quad.call(Vector3(o0.x, o0.y, zb), Vector3(i0.x, i0.y, zb), Vector3(i1.x, i1.y, zb), Vector3(o1.x, o1.y, zb), Vector3(0, 0, 1))
		var eo := (o1 - o0).normalized()
		var no := Vector3(eo.y, -eo.x, 0.0)
		quad.call(Vector3(o0.x, o0.y, zb), Vector3(o1.x, o1.y, zb), Vector3(o1.x, o1.y, zf), Vector3(o0.x, o0.y, zf), no)
		var ei := (i1 - i0).normalized()
		var ni := Vector3(-ei.y, ei.x, 0.0)
		quad.call(Vector3(i0.x, i0.y, zf), Vector3(i1.x, i1.y, zf), Vector3(i1.x, i1.y, zb), Vector3(i0.x, i0.y, zb), ni)
	st.index()   # (the boxes it's merged with are indexed)
	parts.append([st.commit(), Transform3D(Basis(), pos), kind])

const WIN := Vector2(0.032, 0.024)   # the window you look through
const RIM := 0.0021                  # the frame round it
const BASE_H := 0.007                # the low body under it
const BASE_W := 0.03
const BASE_LEN := 0.03

## the reflex sight's parts in its own frame; returns {"parts", "wc", "rear", "eye"}
static func _build() -> Dictionary:
	var p: Array = []
	var wc := BASE_H - 0.0004 + RIM + WIN.y * 0.5
	var fz := -0.001   # the frame, at the back of the body (the body runs forward from it, out of sight behind it)
	_box(p, "body", Vector3(BASE_W, BASE_H, BASE_LEN), Vector3(0, BASE_H * 0.5, 0.004 - BASE_LEN * 0.5))
	_frame(p, "body", WIN.x + RIM * 2.0, WIN.y + RIM * 2.0, 0.0055, RIM, 0.007, Vector3(0, wc, fz))
	_pane(p, "glass", WIN.x + 0.0006, WIN.y + 0.0006, Vector3(0, wc, fz))
	return {"parts": p, "wc": wc, "rear": 0.004, "eye": fz}

## the highest point of the gun's mesh within dz of z and dx of the middle
static func _top(gun_mesh: ArrayMesh, z: float, dz: float, dx: float) -> float:
	var top := -INF
	for si in gun_mesh.get_surface_count():
		var v: PackedVector3Array = gun_mesh.surface_get_arrays(si)[Mesh.ARRAY_VERTEX]
		for q in v:
			if absf(q.z - z) < dz and absf(q.x) < dx:
				top = maxf(top, q.y)
	return top

## the shotgun in first person without its ghost ring (the HUD draws its one thin ring: ui/hud.gd _draw_pellet_ring)
static var _plain := {}
static func no_ring(id: String, gun_mesh: ArrayMesh, sight: Vector3) -> ArrayMesh:
	if not _plain.has(id):
		_plain[id] = _no_rear_sight(gun_mesh, sight, _top(gun_mesh, sight.z - 0.06, 0.02, 0.02), false)
	return _plain[id]

## the gun without its iron sights (taken off for the optic: they'd fill the bottom of the window): every
## triangle within 3.5 cm of the rear sight that stands on the top of the gun and reaches above it goes
## (and the front sight: the same more than 15 cm ahead of the rear sight; not on the P90, whose own sight housing is
## part of its body)
static func _no_rear_sight(gun_mesh: ArrayMesh, sight: Vector3, gun_top: float, front := true, reach := 0.035) -> ArrayMesh:
	var out := ArrayMesh.new()
	var cut := func(p0: Vector3, p1: Vector3, p2: Vector3) -> bool:
		var m := (p0 + p1 + p2) / 3.0
		if absf(m.x) > 0.04 or maxf(p0.y, maxf(p1.y, p2.y)) <= gun_top + 0.006 or minf(p0.y, minf(p1.y, p2.y)) < gun_top - 0.004:
			return false
		return absf(m.z - sight.z) < reach or (front and m.z < sight.z - 0.15)
	for si in gun_mesh.get_surface_count():
		var a := gun_mesh.surface_get_arrays(si)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(v.size()))
		var keep := PackedInt32Array()   # (unindexed surfaces get an index of the triangles that stay)
		for i in range(0, ix.size(), 3):
			if not cut.call(v[ix[i]], v[ix[i + 1]], v[ix[i + 2]]):
				keep.append_array([ix[i], ix[i + 1], ix[i + 2]])
		a[Mesh.ARRAY_INDEX] = keep
		if (a[Mesh.ARRAY_INDEX] as PackedInt32Array).is_empty():   # (a surface that was all rear sight: one empty triangle keeps the count)
			a[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 0, 0])
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		out.surface_set_material(si, gun_mesh.surface_get_material(si))
	return out

## the optic for one gun: placed where its rear sight was, its window on the old sight line, a mount down to the top
## of the gun; returns the merged mesh (in the gun's frame), the gun without its iron sights ("gun") and the new
## "Sight": the middle of the hood you look through, SIGHT_EYE (fighter.gd) in front of the eye
## how much higher than the others a gun wears it, so less of the gun stands under the window (the AUG most: its
## long stock runs back under your eye at nearly the height of its sight line)
const RAISE := {"p90": 0.006, "uzi": 0.006, "sting": 0.006, "vector": 0.011, "ump": 0.004, "aug": 0.025}
## how far either side of the rear sight its parts are taken off, if not 3.5 cm: the M4's own sight housing runs 6 cm
## ahead of its rear sight, and its ring showed inside the window with a second dot (10 Dec)
const SIGHT_REACH := {"m4": 0.065}

## (key: what to remember it under, when a gun has more than one mesh: weapon_model.gd's first-person ones)
static func for_gun(id: String, gun_mesh: ArrayMesh, sight: Vector3, key := "") -> Dictionary:
	if key == "":
		key = id
	if _meshes.has(key):
		return _meshes[key]
	var o := _build()
	var wc: float = o.wc
	var rear: float = o.rear
	var y := sight.y + 0.006 + float(RAISE.get(id, 0.0))   # the window's middle, just over the old sight line
	var oz := sight.z - 0.005 - rear   # its back face where the rear sight was
	var base := Vector3(0.0, y - wc, oz)
	var parts: Array = []
	for it in o.parts:
		parts.append([it[0], Transform3D(it[1].basis, it[1].origin + base), it[2]])
	# a mount from the gun's top (just ahead of the rear sight) up to the optic's base (a riser on the MP5, whose sights
	# stand tall, a clamp on the others)
	# (the AUG: straight under it; ahead of its receiver the barrel block stands higher)
	# (the M4: past its own sight housing, which ends 4.5 cm ahead of its rear sight, onto the rail)
	var gun_top := _top(gun_mesh, sight.z - (0.0 if id == "aug" else 0.11 if id == "m4" else 0.06), 0.02, 0.02)
	var rise := base.y - gun_top
	var mz := oz + 0.004 - BASE_LEN * 0.5   # under the middle of the body
	if rise > 0.002:
		var long := 0.044 if rise > 0.02 else 0.024   # (a tall one is a bridge, not a post: the AUG's)
		_box(parts, "mount", Vector3(0.018, rise + 0.004, long), Vector3(0, gun_top + rise * 0.5 - 0.002, mz))
		_box(parts, "mount", Vector3(0.024, 0.004, long + 0.004), Vector3(0, gun_top + 0.001, mz))
	var mesh := ArrayMesh.new()
	for kind in ["body", "mount", "glass"]:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var any := false
		for it in parts:
			if it[2] == kind:
				st.append_from(it[0], 0, it[1])
				any = true
		if not any:
			continue
		st.set_material(_mat(kind))
		st.commit(mesh)
	_meshes[key] = {"mesh": mesh, "sight": Vector3(sight.x, y, oz + float(o.eye)),
		"gun": _no_rear_sight(gun_mesh, sight, gun_top, not (id in ["p90", "aug"]), float(SIGHT_REACH.get(id, 0.035)))}   # (the AUG has no iron sights)
	return _meshes[key]
