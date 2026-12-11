extends RefCounted
## Lighthouse Cove's wreck (phase 4 of docs/collection/plan_lighthouse_cove.md): an old fishing boat lying on its side on
## the sandbar under the headland, its hold open to the beach, its bow whole and its stern stove in. Built in code:
## the hull swept along its length from one rounded section (a boat's U on its side: the lower side is the hold's floor,
## the keel the far wall, the upper side the roof), pinching to a stem at the bow and ragged where the stern broke off;
## clinker strakes in weathered paint and bare wood, ribs inside, a rail along each gunwale, weed and barnacles up to
## the high-tide line, and its broken mast lying in the sand beside it.
## (The review, 10 Dec: it read as a thin half-pipe.) Now the hull has a thickness (an inner skin of bare wood, the
## broken planks' ends showing at the stern), each strake laps over the one below it (clinker, a shadow line between),
## its planks have butt joints and grain (wreck shader), two thwart posts stand across the hold's mouth (cover), and the
## sand round it has what fell out of it: the mast with its yard, the rudder, loose planks, an anchor and a float.
## The collider is the hull's own surface (so what you see is what you stand on), the posts', mast's and rudder's boxes.

const LEN := 14.0       # bow to stern
const RX := 6.5         # the section: from the gunwales (the open side, west) out to the keel (east)
const RY := 2.6         # and half its height (the lower side to the upper)
const CY := 3.35        # the section's middle over the wreck's point (the hold's floor 0.35 m over low water: dry at low tide)
const GX := -3.0        # where the gunwales lie, across from its point
const STEPS := 26       # round the section
const HIGH := 1.4       # the high-tide line (weed below it)
const LAP := 0.07       # how far each strake's lower edge stands out over the one below
const SKIN := 0.12      # the hull's thickness

const SHADER := """
shader_type spatial;
render_mode cull_disabled, diffuse_burley;
// the wreck's wood: UV.x the strake (its whole part) and across it (0 at its lapped lower edge, 1 at the top),
// UV.y along the hull (m); UV.x < 0 for the parts with no planking (ribs, rails, the things in the sand)
float h1(float x) { return fract(sin(x * 12.9898) * 43758.5453); }
void fragment() {
	vec3 c = COLOR.rgb;
	if (UV.x >= 0.0) {
		float k = floor(UV.x);
		float zz = (UV.y + h1(k) * 2.3) / 2.3;
		float seam = smoothstep(0.975, 0.99, fract(zz));
		c *= 1.0 - 0.4 * seam;   // butt joints: each strake's planks end at their own places
		c *= 0.93 + 0.07 * sin(UV.y * 7.0 + k * 3.1 + sin(UV.y * 1.3 + k) * 2.5);   // grain along the plank
		c *= mix(0.72, 1.0, smoothstep(0.0, 0.18, fract(UV.x)));   // the lap's shadow at its lower edge
	} else {
		vec2 g = UV;
		c *= 0.94 + 0.06 * sin(g.y * 11.0 + sin(g.y * 2.1) * 2.0);
	}
	ALBEDO = c;
	ROUGHNESS = 0.88;
}
"""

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

## out from the hull's middle, across it (the way a strake's lap and the skin's thickness go)
static func _out(p: Vector3, w: Vector3) -> Vector3:
	var o := Vector3(p.x - (w.x + GX), p.y - (w.y + CY), 0.0)
	return o.normalized() if o.length() > 0.01 else Vector3.RIGHT

static func _vert(st: SurfaceTool, p: Vector3, c: Color, uv: Vector2) -> void:
	st.set_color(c)
	st.set_uv(uv)
	st.add_vertex(p)

## builds it under `root` at w (the middle of the hull's length, at the sand); ground(x, z) the sand's height
static func make(root: Node3D, w: Vector3, ground: Callable) -> void:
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
	var inside := Color("#6f5236")
	var snapped := Color("#c29a68")   # (fresh wood where the planks broke)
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
			# (the second review, 10 Dec: from the bay it read as a pipe) a boat's paint: a cream sheer strake under each
			# gunwale and red antifouling round the keel, flaked like the rest
			if not bare_here and (k == 1 or k == STEPS - 2):
				c = Color("#e8dcc0")
			elif not bare_here and absi(k - STEPS / 2) <= 3:
				c = Color("#b0473c") if k % 2 == 0 else Color("#9e3f36")
			var quad := [pts[j][k], pts[j + 1][k], pts[j + 1][k + 1], pts[j][k + 1]]
			for qi in [0, 3]:
				var qp: Vector3 = quad[qi]
				if qp.z < zq:
					quad[qi] = Vector3(qp.x, qp.y, zq)
			for idx in [0, 1, 2, 0, 2, 3]:
				faces.append(quad[idx])
			# the outside: its lower edge (0, 1) lapped out over the strake below
			var o0: Vector3 = _out(quad[0], w) * LAP
			var o1: Vector3 = _out(quad[1], w) * LAP
			var outer := [quad[0] + o0, quad[1] + o1, quad[2], quad[3]]
			var across := [0.0, 0.0, 0.99, 0.99]
			for idx in [0, 1, 2, 0, 2, 3]:
				var p: Vector3 = outer[idx]
				_vert(st, p, c.lerp(weed, clampf((HIGH + 0.4 - p.y) / 1.2, 0.0, 0.85)), Vector2(k + float(across[idx]), p.z))
			# the lap's own edge: from the strake below's top up to this one's lapped edge
			if k > 0:
				var lap := [quad[0], quad[1], quad[1] + o1, quad[0] + o0]
				for idx in [0, 1, 2, 0, 2, 3]:
					_vert(st, lap[idx], c.darkened(0.45), Vector2(-1.0, (lap[idx] as Vector3).z))
			# the inside: bare wood, the hull's thickness in
			var inner := []
			for q in quad:
				inner.append((q as Vector3) - _out(q, w) * SKIN)
			for idx in [0, 2, 1, 0, 3, 2]:
				_vert(st, inner[idx], inside.lerp(weed, clampf((HIGH + 0.2 - (inner[idx] as Vector3).y) / 1.4, 0.0, 0.6)), Vector2(k + 0.5, (inner[idx] as Vector3).z))
			# the broken end: the plank's snapped end, outside to inside
			if (pts[j][k] as Vector3).z < zq + 0.05:
				var cap := [quad[0] + o0, quad[3], inner[3], inner[0]]
				for idx in [0, 1, 2, 0, 2, 3]:
					_vert(st, cap[idx], snapped, Vector2(-1.0, (cap[idx] as Vector3).y * 3.0))
	# the bow's stem: close the pinched end
	var last: Array = pts[zs]
	var stem := Vector3(w.x + GX + 0.6, w.y + CY, z0 + LEN + 0.6)
	for k in STEPS:
		for p in [last[k], stem, last[k + 1]]:
			_vert(st, p, Color("#6e5236"), Vector2(-1.0, (p as Vector3).y))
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
			var p0 := section(float(k) / STEPS, s * 0.97)
			var p1 := section(float(k + 1) / STEPS, s * 0.97)
			_bar(st, Vector3(w.x + p0.x, w.y + p0.y, zr), Vector3(w.x + p1.x, w.y + p1.y, zr), 0.16, rib)
		zr += 1.6
	for k in [0, STEPS]:
		for j in zs:
			var a: Vector3 = pts[j][k]
			var b: Vector3 = pts[j + 1][k]
			if a.z - z0 < broke[k]:
				continue
			_bar(st, a, b, 0.22, Color("#c9b48c"))   # (the rail: pale, worn wood)
	# two thwart posts across the hold's mouth, from the lower gunwale to the upper: cover, and they hold the roof up
	for a in [0.36, 0.6]:
		var j := int(round(a * zs))
		var lo: Vector3 = pts[j][0] + Vector3(0.25, 0.08, 0)
		var hi: Vector3 = pts[j][STEPS] + Vector3(0.25, -0.08, 0)
		faces.append_array(_bar(st, lo, hi, 0.26, Color("#7a5a3a")))
		for e in [lo + Vector3.UP * 0.5, hi - Vector3.UP * 0.5]:   # (iron straps at each end)
			_bar(st, e - Vector3.UP * 0.07, e + Vector3.UP * 0.07, 0.3, Color("#4a4440"))
	# (the third review, 11 Dec: from the bay and the beach it still read as a barrel) the stem post standing proud of the
	# bow, raked forward, with its head; and the mast's snapped stump still in its step on the keel, sticking out of
	# the hold's open side and up, so it reads as a ship lying on its side from across the bay
	var keel_bow := Vector3(w.x + GX + RX * 0.2, w.y + CY, w.z + LEN * 0.5 - 0.3)
	var stem_top := Vector3(w.x + GX - 1.1, w.y + CY + 0.4, w.z + LEN * 0.5 + 1.4)
	faces.append_array(_log(st, keel_bow, stem_top, 0.2, 0.17, Color("#6e5236"), 8))
	_log(st, stem_top - (stem_top - keel_bow).normalized() * 0.25, stem_top + (stem_top - keel_bow).normalized() * 0.12, 0.22, 0.22, Color("#e8dcc0"), 8)
	var step := Vector3(w.x + GX + RX - SKIN - 0.3, w.y + CY, w.z + 0.8)
	var stump := Vector3(w.x + GX - 1.5, w.y + CY + 1.7, w.z + 1.2)
	faces.append_array(_log(st, step, stump, 0.23, 0.2, Color("#9a7a52"), 10))
	_log(st, stump - (stump - step).normalized() * 0.05, stump + (stump - step).normalized() * 0.18, 0.12, 0.06, Color("#c29a68"), 6)   # (the snapped end)
	# what fell out of it, in the sand on its open side and off its stern
	var gy := func(x: float, z: float) -> float:
		return float(ground.call(x, z)) if ground.is_valid() else w.y
	# the mast, snapped off, with its yard still lashed across it
	var mbase := Vector3(w.x + GX - 2.0, 0, w.z + 1.5)
	var mdir := Vector3(sin(0.25), 0, cos(0.25))
	var m0 := mbase - mdir * 3.5
	var m1 := mbase + mdir * 3.5
	m0.y = float(gy.call(m0.x, m0.z)) + 0.18
	m1.y = float(gy.call(m1.x, m1.z)) + 0.2
	faces.append_array(_log(st, m0, m1, 0.24, 0.19, Color("#9a7a52"), 10))
	var yc := m0.lerp(m1, 0.7) + Vector3.UP * 0.32
	var ydir := Vector3(cos(0.25), 0.12, -sin(0.25)).normalized()
	_log(st, yc - ydir * 2.2, yc + ydir * 2.2, 0.09, 0.08, Color("#8a6b46"), 8)
	_bar(st, yc - Vector3.UP * 0.2 - mdir * 0.12, yc + Vector3.UP * 0.05 + mdir * 0.12, 0.3, Color("#d8c9a2"))   # (the lashing)
	# the rudder, leaning against the stern
	var rb := Vector3(w.x + 1.0, 0, z0 - 0.9)
	rb.y = float(gy.call(rb.x, rb.z))
	var rbasis := Basis(Vector3.UP, 0.35) * Basis(Vector3.RIGHT, -0.32)
	faces.append_array(_box(st, Transform3D(rbasis, rb + rbasis * Vector3(0, 1.05, 0)), Vector3(0.95, 2.1, 0.12), Color("#7d5c3c")))
	_box(st, Transform3D(rbasis, rb + rbasis * Vector3(-0.42, 1.9, 0)), Vector3(0.1, 0.7, 0.16), Color("#4a4440"))
	# loose planks, one lying on another
	var planks := [[w.x - 4.2, z0 + 1.2, 0.5, 2.6], [w.x - 5.3, z0 + 2.6, -0.3, 2.2], [w.x - 1.8, z0 - 1.6, 1.25, 2.4], [w.x - 4.6, z0 + 1.6, 0.9, 1.7]]
	for pi in planks.size():
		var pl: Array = planks[pi]
		var px: float = pl[0]
		var pz: float = pl[1]
		var py: float = float(gy.call(px, pz)) + 0.04 + (0.06 if pi == 3 else 0.0)
		var pc: Color = bare[0] if rng.randf() < 0.5 else paint[1]
		_box(st, Transform3D(Basis(Vector3.UP, float(pl[2])) * Basis(Vector3.FORWARD, rng.randf_range(-0.04, 0.04)), Vector3(px, py, pz)), Vector3(0.26, 0.05, float(pl[3])), pc)
	# an anchor half sunk in the sand off the bow: shank, crown and flukes, ring; its chain run back to the stem
	var ab := Vector3(w.x - 1.6, 0, z0 + LEN + 2.4)
	ab.y = float(gy.call(ab.x, ab.z))
	var ad := Basis(Vector3.UP, -0.5) * Basis(Vector3.FORWARD, 0.25)
	var iron := Color("#4b4744")
	var at := func(v: Vector3) -> Vector3:
		return ab + ad * v
	var sh0: Vector3 = at.call(Vector3(0, -0.1, 0))
	_bar(st, sh0, at.call(Vector3(0, 1.4, 0)), 0.11, iron)
	for sd in [-1.0, 1.0]:
		_bar(st, at.call(Vector3(0, -0.1, 0)), at.call(Vector3(0.55 * sd, 0.2, 0)), 0.1, iron)
		_bar(st, at.call(Vector3(0.55 * sd, 0.2, 0)), at.call(Vector3(0.62 * sd, 0.55, 0)), 0.1, iron)
		_box(st, Transform3D(ad * Basis(Vector3.FORWARD, -0.5 * sd), at.call(Vector3(0.6 * sd, 0.45, 0))), Vector3(0.24, 0.3, 0.05), iron)
	_bar(st, at.call(Vector3(-0.45, 1.15, 0)), at.call(Vector3(0.45, 1.15, 0)), 0.08, Color("#6b5034"))   # (its stock, wood)
	var ring: Vector3 = at.call(Vector3(0, 1.55, 0))
	for q in 8:
		var a0 := TAU * q / 8.0
		var a1 := TAU * (q + 1) / 8.0
		_bar(st, ring + ad * Vector3(cos(a0) * 0.14, sin(a0) * 0.14, 0), ring + ad * Vector3(cos(a1) * 0.14, sin(a1) * 0.14, 0), 0.04, iron)
	var chain_to := stem + Vector3(-0.2, -1.2, -0.3)
	var prev := ring
	for q in range(1, 13):
		var u := float(q) / 12.0
		var cp := ring.lerp(chain_to, u)
		cp.y = maxf(lerpf(ring.y, chain_to.y, u * u), float(gy.call(cp.x, cp.z)) + 0.04)
		_bar(st, prev, cp, 0.06 if q % 2 == 0 else 0.045, iron)
		prev = cp
	# a fishing float, its paint gone pale, caught under the rail
	var fl: Vector3 = (pts[int(zs * 0.8)][0] as Vector3) + Vector3(-0.35, 0.2, 0)
	_ball(st, fl, 0.28, Color("#e8834f"))
	st.index()   # (smooth along each strake, a crisp lap between them)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "Wreck"
	mi.mesh = st.commit()
	var sh := Shader.new()
	sh.code = SHADER
	var m := ShaderMaterial.new()
	m.shader = sh
	mi.material_override = m
	root.add_child(mi)
	var body := StaticBody3D.new()
	body.name = "Wreck_body"
	body.set_meta("surface", "wood")
	body.set_meta("finish", "wood_dark")
	var cs := CollisionShape3D.new()
	var csh := ConcavePolygonShape3D.new()
	csh.set_faces(faces)
	csh.backface_collision = true
	cs.shape = csh
	body.add_child(cs)
	root.add_child(body)

## a square bar from a to b, t thick (ribs, rails, posts, iron); returns its triangles (for a collider)
static func _bar(st: SurfaceTool, a: Vector3, b: Vector3, t: float, c: Color) -> PackedVector3Array:
	var out := PackedVector3Array()
	var d := (b - a).normalized()
	var side := d.cross(Vector3.FORWARD if absf(d.z) < 0.9 else Vector3.UP).normalized() * t * 0.5
	var up := d.cross(side).normalized() * t * 0.5
	var corners := [side + up, side - up, -side - up, -side + up]
	for i in 4:
		var c0: Vector3 = corners[i]
		var c1: Vector3 = corners[(i + 1) % 4]
		for p in [a + c0, b + c1, b + c0, a + c0, a + c1, b + c1]:   # (wound so its normals face out)
			_vert(st, p, c, Vector2(-1.0, (p as Vector3).distance_to(a)))
			out.append(p)
	for e in [[a, [0, 2, 1, 0, 3, 2]], [b, [0, 1, 2, 0, 2, 3]]]:   # (its ends)
		var q: Vector3 = e[0]
		for idx in e[1]:
			var p: Vector3 = q + (corners[idx] as Vector3)
			_vert(st, p, c.darkened(0.1), Vector2(-1.0, 0.0))
			out.append(p)
	return out

## a round log from a to b, radius ra at a and rb at b, n sides; its ends capped; returns its triangles
static func _log(st: SurfaceTool, a: Vector3, b: Vector3, ra: float, rb: float, c: Color, n: int) -> PackedVector3Array:
	var out := PackedVector3Array()
	var d := (b - a).normalized()
	var s1 := d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized()
	var s2 := d.cross(s1)
	var ring := func(r: float, q: int) -> Vector3:
		var t := TAU * q / n
		return (s1 * cos(t) + s2 * sin(t)) * r
	for q in n:
		var pa0: Vector3 = a + ring.call(ra, q)
		var pa1: Vector3 = a + ring.call(ra, q + 1)
		var pb0: Vector3 = b + ring.call(rb, q)
		var pb1: Vector3 = b + ring.call(rb, q + 1)
		for p in [pa0, pb0, pb1, pa0, pb1, pa1]:
			_vert(st, p, c, Vector2(-1.0, (p as Vector3).distance_to(a)))
			out.append(p)
		for tri in [[a, pa0, pa1], [b, pb1, pb0]]:
			for p in tri:
				_vert(st, p, c.lightened(0.18), Vector2(-1.0, 0.0))   # (the cut ends, paler)
				out.append(p)
	return out

## a box, its transform xf (the box's middle), size sz; returns its triangles
static func _box(st: SurfaceTool, xf: Transform3D, sz: Vector3, c: Color) -> PackedVector3Array:
	var out := PackedVector3Array()
	var h := sz * 0.5
	var fs := [[Vector3.RIGHT, Vector3.UP, Vector3.BACK], [Vector3.LEFT, Vector3.UP, Vector3.FORWARD], [Vector3.UP, Vector3.BACK, Vector3.RIGHT],
			[Vector3.DOWN, Vector3.FORWARD, Vector3.RIGHT], [Vector3.BACK, Vector3.UP, Vector3.LEFT], [Vector3.FORWARD, Vector3.UP, Vector3.RIGHT]]
	for f in fs:
		var nn: Vector3 = f[0]
		var u: Vector3 = f[1]
		var v: Vector3 = f[2]
		var ctr := nn * h
		var hu := u * h
		var hv := v * h
		var q := [ctr - hu - hv, ctr + hu - hv, ctr + hu + hv, ctr - hu + hv]
		for idx in [0, 2, 1, 0, 3, 2]:
			var p: Vector3 = xf * (q[idx] as Vector3)
			_vert(st, p, c, Vector2(-1.0, (q[idx] as Vector3).dot(u.abs()) * 2.0))
			out.append(p)
	return out

## a ball (the float), its middle at c
static func _ball(st: SurfaceTool, ctr: Vector3, r: float, c: Color) -> void:
	var rows := 6
	var cols := 10
	for i in rows:
		for j in cols:
			var q := []
			for e in [[i, j], [i + 1, j], [i + 1, j + 1], [i, j + 1]]:
				var th := PI * float(e[0]) / rows
				var ph := TAU * float(e[1]) / cols
				q.append(ctr + Vector3(sin(th) * cos(ph), cos(th), sin(th) * sin(ph)) * r)
			for idx in [0, 1, 2, 0, 2, 3]:
				_vert(st, q[idx], c if i != 3 else Color("#f3efe4"), Vector2(-1.0, 0.0))
