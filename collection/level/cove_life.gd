extends Node3D
## Lighthouse Cove's small life (plan_lighthouse_cove.md, phase 6): crabs on the beach and round the rock pools. They
## pick their way sideways from one spot to the next near their home, stop, wave a claw, and scuttle off fast to the
## side when anyone comes near. A look only: nothing solid, nothing to shoot, the bots don't see them. One MultiMesh
## (one draw call for all of them); the script moves about a dozen transforms a frame.
## (The gulls over the bay are level/wildlife.gd's birds in gull colours; the bell buoy rings from cove.gd.)

const N := 12
const WALK := 0.9          # m/s picking their way
const RUN := 3.4           # m/s off out of the way
const SHY := 3.6           # metres: closer than this and a crab runs
const SIZE := 1.25         # cartoon big (the mesh is 0.42 m across the shell)

var site: Node3D
var crabs: Array = []      # [{home, p, to, wait, yaw, run, t}]
var runs := 0              # (the checks) how many times one ran off
var _mm: MultiMesh
var _rng := RandomNumberGenerator.new()
var _t := 0.0

func build(s: Node3D, homes: Array) -> void:
	site = s
	name = "CoveLife"
	_rng.seed = 41
	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.mesh = _crab_mesh()
	_mm.instance_count = N
	var mi := MultiMeshInstance3D.new()
	mi.name = "Crabs"
	mi.multimesh = _mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(mi)
	for i in N:
		var h: Vector3 = homes[i % homes.size()]
		var p := h + Vector3(_rng.randf_range(-2.5, 2.5), 0, _rng.randf_range(-2.0, 2.0))
		crabs.append({"home": h, "p": _ground(p), "to": _ground(p), "wait": _rng.randf_range(0.0, 3.0), "yaw": _rng.randf() * TAU,
				"run": false, "t": _rng.randf() * 10.0})
	_place_all()

func _ground(p: Vector3) -> Vector3:
	return Vector3(p.x, float(site.call("height", p.x, p.z)) + 0.02, p.z)

## (cove.gd tick) who's about: a crab runs from anyone close
func tick(dt: float, fighters: Array) -> void:
	_t += dt
	for c in crabs:
		var p: Vector3 = c.p
		if not c.run:
			for f in fighters:
				var fp: Vector3 = (f as Node3D).global_position
				if absf(fp.y - p.y) < 2.0 and Vector2(fp.x - p.x, fp.z - p.z).length() < SHY:
					var away := Vector3(p.x - fp.x, 0, p.z - fp.z).normalized()
					var side := Vector3(-away.z, 0, away.x) * (1.0 if _rng.randf() < 0.5 else -1.0)
					c.to = _ground(p + (away * 3.0 + side * 1.5))
					c.run = true
					c.wait = 0.0
					runs += 1
					break
		if c.wait > 0.0:
			c.wait -= dt
			continue
		var to: Vector3 = c.to
		var d := Vector3(to.x - p.x, 0, to.z - p.z)
		var step := (RUN if c.run else WALK) * dt
		if d.length() <= step:
			c.p = to
			c.run = false
			c.wait = _rng.randf_range(1.0, 4.5)
			var h: Vector3 = c.home
			c.to = _ground(h + Vector3(_rng.randf_range(-3.0, 3.0), 0, _rng.randf_range(-2.5, 2.5)))
			continue
		var dir := d.normalized()
		c.p = _ground(p + dir * step)
		# crabs go sideways: the shell's side (local x) turns to face the way it's going
		var want := atan2(dir.x, dir.z) - PI / 2.0
		c.yaw = lerp_angle(float(c.yaw), want, minf(1.0, dt * 8.0))
		c.t = float(c.t) + dt * (3.0 if c.run else 1.0)
	_place_all()

func _place_all() -> void:
	for i in crabs.size():
		var c: Dictionary = crabs[i]
		var moving := float(c.wait) <= 0.0
		var t: float = c.t
		var bob := (absf(sin(t * 14.0)) * 0.03 if moving else 0.0)
		var roll := sin(t * 14.0) * 0.08 if moving else 0.0
		var b := Basis(Vector3.UP, float(c.yaw)) * Basis(Vector3.FORWARD, roll)
		_mm.set_instance_transform(i, Transform3D(b.scaled(Vector3.ONE * SIZE), (c.p as Vector3) + Vector3.UP * bob))

## the crab: a rounded shell (a squashed box with its corners cut in), two big claws held up in front, four legs a
## side, two eyes on stalks; coral red shell, darker legs, black eyes
func _crab_mesh() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var parts := {
		"#e5553f": [[Vector3(0, 0.1, 0), Vector3(0.42, 0.13, 0.32)], [Vector3(0, 0.15, 0), Vector3(0.34, 0.08, 0.26)],
				[Vector3(-0.2, 0.15, -0.24), Vector3(0.12, 0.1, 0.14)], [Vector3(0.2, 0.15, -0.24), Vector3(0.12, 0.1, 0.14)],
				[Vector3(-0.17, 0.13, -0.16), Vector3(0.05, 0.05, 0.12)], [Vector3(0.17, 0.13, -0.16), Vector3(0.05, 0.05, 0.12)]],
		"#b03a2e": [],
		"#16181c": [[Vector3(-0.07, 0.24, -0.13), Vector3(0.05, 0.05, 0.05)], [Vector3(0.07, 0.24, -0.13), Vector3(0.05, 0.05, 0.05)]],
	}
	for s in [-1.0, 1.0]:
		for k in 4:
			var z := -0.09 + k * 0.07
			(parts["#b03a2e"] as Array).append([Vector3(s * 0.26, 0.06, z), Vector3(0.14, 0.03, 0.03)])
			(parts["#b03a2e"] as Array).append([Vector3(s * 0.34, 0.03, z), Vector3(0.03, 0.07, 0.03)])
		(parts["#b03a2e"] as Array).append([Vector3(s * 0.07, 0.19, -0.13), Vector3(0.02, 0.08, 0.02)])
	for col in parts:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for b in parts[col]:
			# (rounded: each part a squashed ball, the legs thin rods; no square blocks)
			var sz: Vector3 = b[1]
			var bm: Mesh
			if col == "#b03a2e":
				var cy := CylinderMesh.new()
				cy.top_radius = 0.5
				cy.bottom_radius = 0.5
				cy.height = 1.0
				cy.radial_segments = 6
				cy.rings = 1
				bm = cy
				# (a rod along its longest side)
				var bs := Basis().scaled(Vector3(minf(sz.y, sz.z), maxf(sz.x, maxf(sz.y, sz.z)), minf(sz.x, sz.z)))
				if sz.x > sz.y and sz.x > sz.z:
					bs = Basis(Vector3.FORWARD, PI / 2.0) * Basis().scaled(Vector3(sz.y, sz.x, sz.z))
				st.append_from(bm, 0, Transform3D(bs, b[0]))
				continue
			var sp := SphereMesh.new()
			sp.radius = 0.5
			sp.height = 1.0
			sp.radial_segments = 12
			sp.rings = 6
			st.append_from(sp, 0, Transform3D(Basis().scaled(sz), b[0]))
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(String(col))
		m.roughness = 0.45 if col == "#16181c" else 0.6
		st.set_material(m)
		st.commit(mesh)
	return mesh
