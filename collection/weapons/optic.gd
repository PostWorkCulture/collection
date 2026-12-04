extends RefCounted
## The SMGs' optic (Pete, 3 Dec: "a simple ADS scope for SMGs", the mini reflex picked from four): a small open reflex
## sight (a low body, a thin hood round an angled amber glass) on a mount, built from a few boxes and merged into one
## mesh per gun (a few draw calls). Its red dot is drawn by the HUD at the centre of the screen (ui/hud.gd
## _draw_reflex_dot), so it sits on the aim like a real red dot, wherever the window sways to. The optic is built with
## its base at y 0 and -Z forward; "wc" is the height of the middle of its window, "rear" the z of its back face, "eye"
## the z of the hood you look through.

static var _meshes := {}   # gun id -> {"mesh": ArrayMesh, "sight": Vector3, "gun": ArrayMesh}

static func _mat(kind: String) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	match kind:
		"body":   # black anodised aluminium
			m.albedo_color = Color(0.075, 0.078, 0.085)
			m.metallic = 0.55
			m.roughness = 0.38
		"mount":
			m.albedo_color = Color(0.11, 0.115, 0.12)
			m.metallic = 0.7
			m.roughness = 0.45
		"steel":   # the screw on top
			m.albedo_color = Color(0.36, 0.37, 0.39)
			m.metallic = 1.0
			m.roughness = 0.3
		"rubber":   # the buttons
			m.albedo_color = Color(0.035, 0.035, 0.038)
			m.roughness = 0.85
		"amber":   # the glass: a thin amber coat, the world clear through it
			m.albedo_color = Color(1.0, 0.72, 0.35, 0.12)
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.roughness = 0.03
			m.metallic_specular = 1.0
	m.cull_mode = BaseMaterial3D.CULL_DISABLED   # (thin parts, seen from every side)
	m.resource_name = "optic_" + kind
	return m

static func _box(parts: Array, kind: String, size: Vector3, pos: Vector3, rot := Vector3.ZERO) -> void:
	var b := BoxMesh.new()
	b.size = size
	parts.append([b, Transform3D(Basis.from_euler(rot), pos), kind])

## the screw on top (a short cylinder standing up)
static func _screw(parts: Array, r: float, length: float, pos: Vector3) -> void:
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r
	c.height = length
	c.radial_segments = 16
	c.rings = 1
	parts.append([c, Transform3D(Basis(), pos), "steel"])

static func _pane(parts: Array, kind: String, w: float, h: float, pos: Vector3, tilt := 0.0) -> void:
	var q := QuadMesh.new()
	q.size = Vector2(w, h)
	parts.append([q, Transform3D(Basis(Vector3.RIGHT, tilt), pos), kind])

## the reflex sight's parts in its own frame; returns {"parts", "wc", "rear", "eye"}
static func _build() -> Dictionary:
	var p: Array = []
	var wc := 0.023
	_box(p, "body", Vector3(0.03, 0.011, 0.05), Vector3(0, 0.0055, 0))
	_box(p, "body", Vector3(0.025, 0.007, 0.014), Vector3(0, 0.014, 0.017))
	_box(p, "body", Vector3(0.0045, 0.026, 0.011), Vector3(-0.0148, 0.011 + 0.013, -0.014), Vector3(0, 0, 0.08))
	_box(p, "body", Vector3(0.0045, 0.026, 0.011), Vector3(0.0148, 0.011 + 0.013, -0.014), Vector3(0, 0, -0.08))
	_box(p, "body", Vector3(0.031, 0.0045, 0.011), Vector3(0, 0.0372, -0.014))
	_box(p, "rubber", Vector3(0.004, 0.005, 0.008), Vector3(-0.0165, 0.006, 0.01))
	_box(p, "rubber", Vector3(0.004, 0.005, 0.008), Vector3(0.0165, 0.006, 0.01))
	_screw(p, 0.0022, 0.0015, Vector3(0, 0.0178, 0.017))
	_pane(p, "amber", 0.026, 0.025, Vector3(0, wc + 0.001, -0.014), -0.12)
	return {"parts": p, "wc": wc, "rear": 0.024, "eye": -0.014}
## the highest point of the gun's mesh within dz of z and dx of the middle
static func _top(gun_mesh: ArrayMesh, z: float, dz: float, dx: float) -> float:
	var top := -INF
	for si in gun_mesh.get_surface_count():
		var v: PackedVector3Array = gun_mesh.surface_get_arrays(si)[Mesh.ARRAY_VERTEX]
		for q in v:
			if absf(q.z - z) < dz and absf(q.x) < dx:
				top = maxf(top, q.y)
	return top

## the gun without its iron sights (taken off for the optic: they'd fill the bottom of the window): every
## triangle within 3.5 cm of the rear sight that stands on the top of the gun and reaches above it goes
## (and the front sight: the same more than 15 cm ahead of the rear sight; not on the P90, whose own sight housing is
## part of its body)
static func _no_rear_sight(gun_mesh: ArrayMesh, sight: Vector3, gun_top: float, front := true) -> ArrayMesh:
	var out := ArrayMesh.new()
	var cut := func(p0: Vector3, p1: Vector3, p2: Vector3) -> bool:
		var m := (p0 + p1 + p2) / 3.0
		if absf(m.x) > 0.04 or maxf(p0.y, maxf(p1.y, p2.y)) <= gun_top + 0.006 or minf(p0.y, minf(p1.y, p2.y)) < gun_top - 0.004:
			return false
		return absf(m.z - sight.z) < 0.035 or (front and m.z < sight.z - 0.15)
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
static func for_gun(id: String, gun_mesh: ArrayMesh, sight: Vector3) -> Dictionary:
	if _meshes.has(id):
		return _meshes[id]
	var o := _build()
	var wc: float = o.wc
	var rear: float = o.rear
	var y := sight.y + 0.006   # the window's middle, just over the old sight line
	var oz := sight.z - 0.005 - rear   # its back face where the rear sight was
	var base := Vector3(0.0, y - wc, oz)
	var parts: Array = []
	for it in o.parts:
		parts.append([it[0], Transform3D(it[1].basis, it[1].origin + base), it[2]])
	# a mount from the gun's top (just ahead of the rear sight) up to the optic's base (a riser on the MP5, whose sights
	# stand tall, a clamp on the others)
	# (the AUG: straight under it; ahead of its receiver the barrel block stands higher)
	var gun_top := _top(gun_mesh, sight.z - (0.0 if id == "aug" else 0.06), 0.02, 0.02)
	var rise := base.y - gun_top
	if rise > 0.002:
		_box(parts, "mount", Vector3(0.02, rise + 0.004, 0.032), Vector3(0, gun_top + rise * 0.5 - 0.002, oz))
		_box(parts, "mount", Vector3(0.028, 0.005, 0.036), Vector3(0, gun_top + 0.0015, oz))
	var mesh := ArrayMesh.new()
	for kind in ["body", "mount", "steel", "rubber", "amber"]:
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
	_meshes[id] = {"mesh": mesh, "sight": Vector3(sight.x, y, oz + float(o.eye)),
		"gun": _no_rear_sight(gun_mesh, sight, gun_top, not (id in ["p90", "aug"]))}   # (the AUG has no iron sights)
	return _meshes[id]
