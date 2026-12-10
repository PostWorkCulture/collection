extends RefCounted
## Lighthouse Cove's wreck (phase 4 of docs/collection/plan_lighthouse_cove.md): an old fishing boat lying on its side on
## the sandbar under the headland, its hold open to the beach, its bow whole and its stern stove in. Built in code:
## the hull swept along its length from one rounded section (a boat's U on its side: the lower side is the hold's floor,
## the keel the far wall, the upper side the roof), pinching to a stem at the bow and ragged where the stern broke off;
## clinker strakes in weathered paint and bare wood, ribs inside, a rail along each gunwale, weed and barnacles up to
## the high-tide line, and its broken mast lying in the sand beside it.
## The collider is the hull's own surface (so what you see is what you stand on), the mast a low box.

const LEN := 14.0       # bow to stern
const RX := 6.5         # the section: from the gunwales (the open side, west) out to the keel (east)
const RY := 2.6         # and half its height (the lower side to the upper)
const CY := 3.35        # the section's middle over the wreck's point (the hold's floor 0.35 m over low water: dry at low tide)
const GX := -3.0        # where the gunwales lie, across from its point
const STEPS := 26       # round the section
const HIGH := 1.4       # the high-tide line (weed below it)

## a point of the section, t from 0 (the lower gunwale) round the keel to 1 (the upper), scale s (the bow's pinch)
static func section(t: float, s: float) -> Vector2:
	var th := lerpf(-PI * 0.5, PI * 0.5, t)
	var c := cos(th)
	var sn := sin(th)
	# (a squarish curve, a superellipse: a deep, roomy hold with round bilges)
	var u := GX + RX * pow(maxf(c, 0.0), 0.5) * s
	var v := CY + RY * signf(sn) * pow(absf(sn), 0.5) * lerpf(1.0, s, 0.8)
	return Vector2(u, v)

## the hold's floor height (over the wreck's point) at u across it
static func floor_v(u: float) -> float:
	var best := 99.0
	for k in 40:
		var p := section(float(k) / 78.0, 1.0)   # (the lower half)
		if absf(p.x - u) < 0.6:
			best = minf(best, p.y)
	return best if best < 99.0 else CY - RY

## builds it under `root` at w (the middle of the hull's length, at the sand)
static func make(root: Node3D, w: Vector3) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var faces := PackedVector3Array()
	var z0 := w.z - LEN * 0.5
	var rng := RandomNumberGenerator.new()
	rng.seed = 23
	# where the stern broke: each strake ends at its own place (ragged)
	var broke: Array[float] = []
	for k in STEPS + 1:
		broke.append(0.3 + 2.6 * pow(float(k) / STEPS, 1.6) + rng.randf_range(0.0, 0.45))   # (a slanting break, worst up top)
	var zs := 30
	var pts: Array = []   # [k][j] world points
	for j in zs + 1:
		var a := float(j) / zs
		var z := z0 + a * LEN
		var bow := clampf((a - 0.72) / 0.28, 0.0, 1.0)
		var s := 1.0 - 0.82 * bow * bow
		var row: Array = []
		for k in STEPS + 1:
			var p := section(float(k) / STEPS, s)
			row.append(Vector3(w.x + p.x, w.y + p.y, z))
		pts.append(row)
	var paint := [Color("#4a7fa0"), Color("#416f8c")]   # (its old paint: a faded harbour blue)
	var bare := [Color("#a07c55"), Color("#8d6b48")]
	var weed := Color("#4f5a37")
	var flake := FastNoiseLite.new()
	flake.seed = 5
	flake.frequency = 0.09
	for j in zs:
		for k in STEPS:
			# (the broken stern: each strake ends at its own place, a clean break, so the end is a row of snapped planks)
			var zq := z0 + broke[k]
			if (pts[j + 1][k] as Vector3).z <= zq + 0.05:
				continue
			# a strake's colour: its old paint, flaked to bare wood in long patches along it; weed low down
			var bare_here := flake.get_noise_2d(float(k) * 1.1, (pts[j][k] as Vector3).z) > 0.22
			var c: Color = bare[k % 2] if bare_here else paint[k % 2]
			var quad := [pts[j][k], pts[j + 1][k], pts[j + 1][k + 1], pts[j][k + 1]]
			for qi in [0, 3]:
				var qp: Vector3 = quad[qi]
				if qp.z < zq:
					quad[qi] = Vector3(qp.x, qp.y, zq)
			for idx in [0, 1, 2, 0, 2, 3]:
				var p: Vector3 = quad[idx]
				var cc := c.lerp(weed, clampf((HIGH + 0.4 - p.y) / 1.2, 0.0, 0.85))
				st.set_color(cc)
				st.add_vertex(p)
			for idx in [0, 1, 2, 0, 2, 3]:
				faces.append(quad[idx])
	# the bow's stem: close the pinched end
	var last: Array = pts[zs]
	var stem := Vector3(w.x + GX + 0.6, w.y + CY, z0 + LEN + 0.6)
	for k in STEPS:
		for p in [last[k], stem, last[k + 1]]:
			st.set_color(Color("#6e5236"))
			st.add_vertex(p)
			faces.append(p)
	# the ribs inside, every 1.6 m, and a rail along each gunwale (look only)
	var rib := Color("#5a4129")
	var zr := z0 + 2.6
	while zr < z0 + LEN - 2.0:
		var j := int(round((zr - z0) / LEN * zs))
		var s := 1.0 - 0.82 * pow(clampf((float(j) / zs - 0.72) / 0.28, 0.0, 1.0), 2.0)
		for k in STEPS:
			if zr - z0 < broke[k] + 0.4:
				continue
			var p0 := section(float(k) / STEPS, s * 0.985)
			var p1 := section(float(k + 1) / STEPS, s * 0.985)
			_bar(st, Vector3(w.x + p0.x, w.y + p0.y, zr), Vector3(w.x + p1.x, w.y + p1.y, zr), 0.16, rib)
		zr += 1.6
	for k in [0, STEPS]:
		for j in zs:
			var a: Vector3 = pts[j][k]
			var b: Vector3 = pts[j + 1][k]
			if a.z - z0 < broke[k]:
				continue
			_bar(st, a, b, 0.22, Color("#c9b48c"))   # (the rail: pale, worn wood)
	st.index()   # (smooth along each strake, a crisp lap between them)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "Wreck"
	mi.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.88
	m.cull_mode = BaseMaterial3D.CULL_DISABLED   # (seen from inside the hold and out)
	mi.material_override = m
	root.add_child(mi)
	var body := StaticBody3D.new()
	body.name = "Wreck_body"
	body.set_meta("surface", "wood")
	body.set_meta("finish", "wood_dark")
	var cs := CollisionShape3D.new()
	var sh := ConcavePolygonShape3D.new()
	sh.set_faces(faces)
	sh.backface_collision = true
	cs.shape = sh
	body.add_child(cs)
	root.add_child(body)
	# the broken mast, in the sand beside the hold
	var mast := MeshInstance3D.new()
	var cy := CylinderMesh.new()
	cy.top_radius = 0.2
	cy.bottom_radius = 0.24
	cy.height = 7.0
	mast.mesh = cy
	var mm := StandardMaterial3D.new()
	mm.albedo_color = Color("#9a7a52")
	mm.roughness = 0.9
	mast.material_override = mm
	mast.position = Vector3(w.x + GX - 2.0, w.y + 0.15, w.z + 1.5)
	mast.rotation = Vector3(PI * 0.5, 0.25, 0)
	root.add_child(mast)
	var mb := StaticBody3D.new()
	mb.set_meta("surface", "wood")
	var mcs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.4, 0.4, 7.0)
	mcs.shape = bs
	mb.add_child(mcs)
	mb.transform = Transform3D(Basis(Vector3.UP, 0.25), mast.position)
	root.add_child(mb)

## a square bar from a to b, t thick (ribs and rails)
static func _bar(st: SurfaceTool, a: Vector3, b: Vector3, t: float, c: Color) -> void:
	var d := (b - a).normalized()
	var side := d.cross(Vector3.FORWARD if absf(d.z) < 0.9 else Vector3.UP).normalized() * t * 0.5
	var up := d.cross(side).normalized() * t * 0.5
	var corners := [side + up, side - up, -side - up, -side + up]
	st.set_color(c)
	for i in 4:
		var c0: Vector3 = corners[i]
		var c1: Vector3 = corners[(i + 1) % 4]
		for p in [a + c0, b + c0, b + c1, a + c0, b + c1, a + c1]:
			st.set_color(c)
			st.add_vertex(p)
