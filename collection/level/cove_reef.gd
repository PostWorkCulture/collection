extends Node3D
## Lighthouse Cove's reef and buoys (phase 4 of docs/collection/plan_lighthouse_cove.md), past the playable ground:
## - the reef: low rocks across the harbour mouth's approach and tall sea stacks further out and round the headlands,
##   with grass on their tops (the ground's own look, cove_look.gd turf), so the bay reads as a cove in a coast, not a
##   plate in an empty sea; the water's foam rings them by itself (cove_sea.gdshader, from the picture's depth)
## - the buoys marking the channel in: red to port, green to starboard, and a bell buoy, bobbing and rocking on the
##   water as the tide lifts them (update(), from cove.gd _tide)
## All look only: no colliders (they stand beyond the edge walls), one mesh for every rock, one for every buoy.

const CoveLook := preload("res://level/cove_look.gd")
const Materials := preload("res://level/materials.gd")

## the rocks: [x, z, radius, height]; low reef rocks are wide and flat, the stacks tall
const ROCKS := [
	# the reef across the approach, beyond the harbour mouth
	[-6.0, 78.0, 3.2, 1.6], [2.0, 82.0, 2.4, 1.2], [12.0, 76.0, 2.8, 2.0], [26.0, 80.0, 3.6, 1.4],
	[38.0, 74.0, 2.2, 1.8], [-18.0, 84.0, 2.6, 1.0], [48.0, 84.0, 3.0, 1.3], [19.0, 88.0, 2.0, 0.9],
	# sea stacks: out to sea and round the headlands
	[-62.0, 92.0, 6.5, 17.0], [-52.0, 102.0, 3.5, 9.0], [74.0, 98.0, 7.0, 21.0], [86.0, 90.0, 3.8, 8.5],
	[-96.0, 68.0, 5.0, 13.0], [104.0, 70.0, 5.5, 15.0], [30.0, 128.0, 8.0, 19.0], [-28.0, 136.0, 5.5, 12.0],
	[-84.0, 120.0, 4.0, 7.0], [96.0, 124.0, 4.5, 10.0],
	[-67.0, 97.0, 3.0, 11.0], [80.0, 105.0, 3.2, 13.0], [36.0, 133.0, 3.5, 10.0],   # (twins beside three of them)
]
## (the third review, 11 Dec) twin stacks and arches: [x0, z0, x1, z1, height, thickness]
const ARCHES := [[90.0, 78.0, 101.0, 66.0, 15.0, 2.6], [-70.0, 104.0, -58.0, 112.0, 11.0, 2.0]]
## the buoys: [x, z, kind] ("port" red, "starboard" green, "bell")
const BUOYS := [[4.0, 70.0, "port"], [30.0, 70.0, "starboard"], [-4.0, 92.0, "port"], [40.0, 92.0, "starboard"], [18.0, 104.0, "bell"]]

var _strata := false      # (the sea stacks: layered rock)
var _buoys: Array = []   # [node, base phase]
var bell: Node3D = null  # (phase 6: its bell's sound)

func build(sea_y: float) -> void:
	name = "Reef"
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	var noise := FastNoiseLite.new()
	noise.seed = 7
	noise.frequency = 0.35
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_strata = true
	for r in ROCKS:
		_rock(st, Vector3(float(r[0]), sea_y - 3.0, float(r[1])), float(r[2]), float(r[3]) + 3.0, rng, noise)
	for a in ARCHES:
		_arch(st, Vector3(a[0], sea_y - 3.0, a[1]), Vector3(a[2], sea_y - 3.0, a[3]), float(a[4]), float(a[5]), noise)
	_strata = false
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "ReefRocks"
	mi.mesh = st.commit()
	mi.material_override = CoveLook.turf()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF   # (far out: the sun's shadows don't reach them)
	add_child(mi)
	for b in BUOYS:
		var n := _buoy(String(b[2]))
		n.position = Vector3(float(b[0]), sea_y, float(b[1]))
		add_child(n)
		_buoys.append([n, rng.randf() * TAU])
		if String(b[2]) == "bell":
			bell = n

## one rock: a lumpy, tapering column (a ring of points at each height, pushed in and out by noise), its top rounded
func _rock(st: SurfaceTool, base: Vector3, rad: float, h: float, rng: RandomNumberGenerator, noise: FastNoiseLite) -> PackedVector3Array:
	var seg := 14
	var rings := maxi(4, int(h / (0.9 if _strata else 1.6)) + 2)
	var off := Vector3(rng.randf() * 100.0, rng.randf() * 100.0, rng.randf() * 100.0)
	var lean := Vector2(rng.randf_range(-0.12, 0.12), rng.randf_range(-0.12, 0.12)) * (1.7 if _strata and h > 8.0 else 1.0)
	var pts: Array = []
	for k in rings + 1:
		var t := float(k) / rings
		var y := h * t
		# (wide at the foot, narrowing up a stack; the last ring pulled in for a rounded, grassy top)
		var r := rad * lerpf(1.0, 0.72, t) * (0.55 if k == rings else 1.0)
		if _strata and k < rings:   # (the third review, 11 Dec: every stack the same thumb) its rock in layers, ledges between
			r *= 1.0 + 0.045 * clampf(sin(y * 1.3 + off.x) * 3.0, -1.0, 1.0) + 0.03 * sin(y * 3.7 + off.y)
		var ring: Array = []
		for s in seg:
			var a := TAU * s / seg
			var d := Vector3(cos(a), 0, sin(a))
			var q := off + d * 2.0 + Vector3(0, y * 0.35, 0)
			var rr := r * (1.0 + 0.32 * noise.get_noise_3dv(q))
			ring.append(base + d * rr + Vector3(lean.x * y, y + (0.35 * noise.get_noise_3dv(q + Vector3(9, 0, 0)) if k == rings else 0.0), lean.y * y))
		pts.append(ring)
	for k in rings:
		for s in seg:
			var s2 := (s + 1) % seg
			var a: Vector3 = pts[k][s]
			var b: Vector3 = pts[k][s2]
			var c: Vector3 = pts[k + 1][s]
			var d: Vector3 = pts[k + 1][s2]
			for v in [a, b, c, b, d, c]:   # (clockwise from outside: Godot's front)
				st.add_vertex(v)
	# the top: a fan to its middle, a little domed
	var top: Array = pts[rings]
	var mid := Vector3.ZERO
	for p in top:
		mid += p
	mid = mid / top.size() + Vector3.UP * rad * 0.18
	for s in seg:
		st.add_vertex(top[s])
		st.add_vertex(top[(s + 1) % seg])
		st.add_vertex(mid)
	var all := PackedVector3Array([mid])   # (every point of it: a solid one's collider)
	for ring in pts:
		for p in ring:
			all.append(p)
	return all

static func _mat(c: String, rough := 0.6) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(c)
	m.roughness = rough
	return m

## a buoy: a round float, a cage of four legs up to a top mark, a band of white (the bell buoy has its bell inside
## the cage); 2.6 m tall, cartoon-chunky
func _buoy(kind: String) -> Node3D:
	var n := Node3D.new()
	n.name = "Buoy_" + kind
	var col := "#e2523f" if kind == "port" else ("#3fae66" if kind == "starboard" else "#e2523f")
	var paint := _mat(col, 0.45)
	var white := _mat("#f4efe4", 0.5)
	var dark := _mat("#3a3f47", 0.4)
	var add := func(mesh: Mesh, at: Vector3, m: Material, rot := Vector3.ZERO) -> void:
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = m
		mi.position = at
		mi.rotation = rot
		n.add_child(mi)
	var flt := CylinderMesh.new()
	flt.top_radius = 0.75
	flt.bottom_radius = 0.6
	flt.height = 0.8
	add.call(flt, Vector3(0, 0.05, 0), paint)
	var band := CylinderMesh.new()
	band.top_radius = 0.77
	band.bottom_radius = 0.76
	band.height = 0.18
	add.call(band, Vector3(0, 0.3, 0), white)
	var deck := CylinderMesh.new()
	deck.top_radius = 0.55
	deck.bottom_radius = 0.75
	deck.height = 0.14
	add.call(deck, Vector3(0, 0.52, 0), paint)
	for k in 4:
		var a := TAU * k / 4.0 + PI * 0.25
		var leg := CylinderMesh.new()
		leg.top_radius = 0.05
		leg.bottom_radius = 0.07
		leg.height = 1.5
		var foot := Vector3(cos(a), 0, sin(a)) * 0.45
		add.call(leg, foot * 0.7 + Vector3(0, 1.3, 0), paint)
	if kind == "bell":
		var b := CylinderMesh.new()
		b.top_radius = 0.12
		b.bottom_radius = 0.24
		b.height = 0.32
		add.call(b, Vector3(0, 1.2, 0), _mat("#d8a548", 0.3))
	var top := SphereMesh.new()
	top.radius = 0.24
	top.height = 0.48
	var mark := CylinderMesh.new()
	mark.top_radius = 0.0 if kind == "starboard" else 0.26
	mark.bottom_radius = 0.26
	mark.height = 0.42
	add.call(mark if kind != "bell" else top, Vector3(0, 2.2, 0), paint)
	var lamp := SphereMesh.new()
	lamp.radius = 0.09
	lamp.height = 0.18
	var lm := _mat("#fff3c4", 0.3)
	lm.emission_enabled = true
	lm.emission = Color("#ffe39a")
	lm.emission_energy_multiplier = 1.5
	Materials.lift(lm)   # (G1)
	add.call(lamp, Vector3(0, 2.5, 0), lm)
	add.call(deck, Vector3(0, -0.36, 0), dark, Vector3(PI, 0, 0))   # (its dark underside, seen at the waterline)
	return n

## each tick (cove.gd _tide): the buoys ride the water, bobbing and rocking
var _pools: Array = []   # [its disc, its material, its height]

func update(water_y: float, now: float) -> void:
	for pl in _pools:   # (a pool's still water fades out as the tide rises over it: no pale disc under the sea)
		var a := clampf((float(pl[2]) - water_y) / 0.2 + 1.0, 0.0, 1.0)
		(pl[1] as StandardMaterial3D).albedo_color.a = 0.72 * a
		(pl[0] as MeshInstance3D).visible = a > 0.01
	for e in _buoys:
		var n: Node3D = e[0]
		var ph: float = e[1]
		n.position.y = water_y + 0.08 * sin(now * 1.4 + ph) - 0.15
		n.rotation = Vector3(0.09 * sin(now * 0.9 + ph), ph, 0.08 * sin(now * 1.1 + ph * 1.7))

## rock pools on the beach (cove.gd, once the ground is made): each a ring of low, round rocks round a still pool that
## the tide fills and leaves; the rocks are solid (low enough to step on), the water's look only
func rock_pools(spots: Array) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var noise := FastNoiseLite.new()
	noise.seed = 3
	noise.frequency = 0.6
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var body := StaticBody3D.new()
	body.name = "RockPools"
	body.set_meta("surface", "stone")
	add_child(body)
	for c in spots:
		var ctr: Vector3 = c
		var r := rng.randf_range(1.5, 2.2)
		var n := rng.randi_range(7, 9)
		for k in n:
			var a := TAU * k / n + rng.randf_range(-0.2, 0.2)
			var p := ctr + Vector3(cos(a), 0, sin(a)) * r * rng.randf_range(0.9, 1.15)
			var rr := rng.randf_range(0.45, 0.8)
			var hh := rng.randf_range(0.3, 0.5)
			_rock(st, p - Vector3(0, 0.25, 0), rr, hh + 0.25, rng, noise)
			var cs := CollisionShape3D.new()
			var cyl := CylinderShape3D.new()
			cyl.radius = rr * 0.85
			cyl.height = hh + 0.25
			cs.shape = cyl
			cs.position = p + Vector3(0, (hh + 0.25) * 0.5 - 0.25, 0)
			body.add_child(cs)
		# the pool: a still disc of water, a little sunk (its own, so it fades as the tide covers it: update)
		var water_st := SurfaceTool.new()
		water_st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var seg := 18
		for k in seg:
			var a0 := TAU * k / seg
			var a1 := TAU * (k + 1) / seg
			for q in [ctr, ctr + Vector3(cos(a0), 0, sin(a0)) * r * 0.95, ctr + Vector3(cos(a1), 0, sin(a1)) * r * 0.95]:   # (clockwise from above)
				water_st.set_normal(Vector3.UP)
				water_st.add_vertex((q as Vector3) + Vector3(0, 0.06, 0))
		var wm := StandardMaterial3D.new()
		wm.albedo_color = Color(0.36, 0.72, 0.74, 0.72)
		wm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		wm.roughness = 0.12
		wm.metallic_specular = 0.4
		var wi := MeshInstance3D.new()
		wi.name = "RockPoolWater"
		wi.mesh = water_st.commit()
		wi.material_override = wm
		wi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(wi)
		_pools.append([wi, wm, ctr.y + 0.06])
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "RockPoolRocks"
	mi.mesh = st.commit()
	mi.material_override = CoveLook.beach_rock()
	add_child(mi)

## (the second review, 10 Dec) solid rocks on land and in the shallows, in place of plain blocks: [foot, radius,
## height] each, lumpy and rounded like the reef's, each with a convex collider
## round it; returns each one's box (cove.gd counts them as cover and keeps the grass off them)
func boulders(spots: Array, seed_ := 91) -> Array[AABB]:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var noise := FastNoiseLite.new()
	noise.seed = seed_
	noise.frequency = 0.45
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var body := StaticBody3D.new()
	body.name = "Boulders%d" % seed_
	body.set_meta("surface", "stone")
	add_child(body)
	var out: Array[AABB] = []
	for b in spots:
		var foot: Vector3 = b[0]
		var pts := _rock(st, foot - Vector3(0, 0.5, 0), float(b[1]), float(b[2]) + 0.5, rng, noise)
		var cs := CollisionShape3D.new()
		var cv := ConvexPolygonShape3D.new()
		cv.points = pts
		cs.shape = cv
		body.add_child(cs)
		var ab := AABB(pts[0], Vector3.ZERO)
		for p in pts:
			ab = ab.expand(p)
		out.append(ab)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "BoulderRocks%d" % seed_
	mi.mesh = st.commit()
	mi.material_override = CoveLook.beach_rock()
	add_child(mi)
	return out

## a sea arch: a thick, lumpy tube of rock from a (its foot) up over and down to b, the sea through it
func _arch(st: SurfaceTool, a: Vector3, b: Vector3, h: float, thick: float, noise: FastNoiseLite) -> void:
	var seg := 12
	var n := 16
	var rings: Array = []
	var across := (b - a).cross(Vector3.UP).normalized()
	for i in n + 1:
		var t := float(i) / n
		var c := a.lerp(b, t) + Vector3.UP * h * sin(PI * t)
		var tan_ := (b - a) + Vector3.UP * h * PI * cos(PI * t)
		var fw := tan_.normalized()
		var up := fw.cross(across).normalized()
		var r := thick * (1.0 + 0.9 * pow(absf(cos(PI * t)), 3.0))   # (thicker at its feet)
		var ring: Array = []
		for s in seg:
			var an := TAU * s / seg
			var d := across * cos(an) + up * sin(an)
			var rr := r * (1.0 + 0.3 * noise.get_noise_3dv(c * 0.5 + d * 2.0)) * (1.0 + 0.4 * absf(sin(an)))
			ring.append(c + d * rr)
		rings.append(ring)
	for i in n:
		for s in seg:
			var s2 := (s + 1) % seg
			var p0: Vector3 = rings[i][s]
			var p1: Vector3 = rings[i][s2]
			var p2: Vector3 = rings[i + 1][s]
			var p3: Vector3 = rings[i + 1][s2]
			for v in [p0, p2, p1, p1, p2, p3]:
				st.add_vertex(v)