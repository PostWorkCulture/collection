extends Node3D
## The Valley mill's water (Pete, 5 Dec: "The water that goes into the funnel on to the wooden wheel doesn't line up so it
## needs improving so it has a realistic flow of what going in, moving then falling down"). 1v1 drew a streak picture
## lying in the chute and one small upright quad off its end that dropped straight through the wheel; those are hidden
## and the water is redrawn here as one flow (valley_features.gd makes it once the look is in):
## - Down the chute: a run of water lying in it, wall to wall, white along the sides.
## - Off the lip: the water carries on the chute's way and curves down under gravity (worked out step by step, as a
##   real jet would fall) until it meets the wheel's buckets, as a round jet so it reads from any side.
## - In the wheel: a clump of water in each bucket, carried round over the top and down the far side at the wheel's
##   own speed (the wheel now turns the way the water pushes it: its top moves away from the chute), into the race.
## - Falling: water spilling out of the buckets on the way down, splashes and a little spray where the jet lands, and
##   white water and rings where the wheel and the spill go into the race.
## All in the game's metres: 1v1's numbers (its units) times S.

const SHADER := preload("res://level/mill_water.gdshader")
const Sfx := preload("res://audio/sfx.gd")
const S := 1.3
const P1 := Vector3(-33.6, 5.36, -44.6)     # the chute (lined up with the wheel by mill_chute.gd, 9 Dec): its high end at the dam...
const P2 := Vector3(-33.6, 3.45, -40.85)    # ...and its lip over the wheel
const AXLE := Vector3(-33.6, 1.12, -40.2)   # the wheel's axle (it turns about x)
const SPIN := 0.8                           # the wheel's turn (rad/s); positive: its top moves +z, away from the chute
const CHUTE_W := 0.98                       # the water's width in the chute (between its sides)
const FLOW := 2.6                           # how fast it runs down the chute and leaves the lip (m/s)
const R := 2.5                              # the buckets' water, this far from the axle (between the paddles and rims)
const BUCKET_W := 1.2                       # across the wheel (the rims are 1.56 apart)
const BUCKETS := 10                         # 1v1's wheel has ten paddles

var hidden := 0               # (the checks) 1v1's pieces hidden
var land := Vector3.ZERO      # where the jet meets the wheel
var land_angle := 0.0         # (rad, from the top of the wheel, + towards +z)
var end_y := 0.0              # where the buckets' water ends (in the race)
var emitters := 0
var sound: AudioStreamPlayer3D   # (7 Dec) the wheel's loop
var _spray: Node3D
var _water: Node3D
var _entry := Vector3.ZERO
var _next := 0.0
var _t := 0.0

func build(look: Node3D, spray: Node3D, water: Node3D) -> void:
	name = "MillWater"
	_spray = spray
	_water = water
	if look:
		_hide_old(look)
	var p1 := P1 * S
	var p2 := P2 * S
	var ax := AXLE * S
	var d := (p2 - p1).normalized()
	var up := (Vector3.UP - d * d.y).normalized()   # the chute floor's up
	var across := up.cross(d).normalized()
	var surf := up * (0.05 * S + 0.05)               # the water's top over the chute's middle line
	# (7 Dec, Pete: "sound effects missing") water slopping out of the buckets and the axle's groan, twice a turn
	sound = Sfx.looping(self, "mill_wheel", -5.0, 24.0)
	if sound:
		sound.position = ax
		sound.autoplay = true   # (once it's in the world: this is built before)
		if sound.is_inside_tree():
			sound.play()

	# down the chute
	var pts: Array[Vector3] = []
	for i in 13:
		pts.append(p1 + (p2 - p1) * (i / 12.0) + surf)
	var chute_len := (p2 - p1).length()
	_mesh(_ribbon(pts, across, CHUTE_W), {"speed": FLOW, "white": 0.18, "walls": 1.0, "run_len": chute_len, "fade_in": 0.25, "opacity": 0.9})

	# off the lip, falling onto the wheel
	var p := p2 + surf + d * 0.02
	var v := d * FLOW
	var jet: Array[Vector3] = [p]
	var dt := 0.01
	for k in 300:
		v.y -= 9.8 * dt
		p += v * dt
		if Vector2(p.z - ax.z, p.y - ax.y).length() <= R + 0.05 or p.y < ax.y:
			break
		if k % 2 == 1:
			jet.append(p)
	jet.append(p)
	land = p
	land_angle = atan2(p.z - ax.z, p.y - ax.y)
	var jw: Array[Vector2] = []
	for i in jet.size():   # wide and flat off the lip, drawing together into a round jet, spreading as it lands
		var f := float(i) / float(jet.size() - 1)
		jw.append(Vector2(lerpf(CHUTE_W * 0.46, 0.26, smoothstep(0.0, 0.6, f)) + smoothstep(0.8, 1.0, f) * 0.12, lerpf(0.05, 0.14, smoothstep(0.0, 0.6, f))))
	var jet_len := _length(jet)
	_mesh(_tube(jet, across, jw, 12), {"speed": FLOW * 1.3, "white": 0.35, "run_len": jet_len, "fade_out": 0.06, "opacity": 0.9})

	# in the buckets, round over the top and down into the race
	var lvl: float = water.level_y if water else ax.y - 1.0
	var a_end := acos(clampf((lvl - 0.15 - ax.y) / R, -1.0, 1.0))
	var arc: Array[Vector3] = []
	var aw: Array[Vector2] = []
	var a := land_angle
	while a < a_end:
		arc.append(Vector3(ax.x, ax.y + R * cos(a), ax.z + R * sin(a)))
		aw.append(Vector2(BUCKET_W * 0.5, 0.13))
		a += 0.06
	arc.append(Vector3(ax.x, ax.y + R * cos(a_end), ax.z + R * sin(a_end)))
	aw.append(Vector2(BUCKET_W * 0.5, 0.13))
	end_y = arc[arc.size() - 1].y
	_mesh(_tube(arc, Vector3.RIGHT, aw, 10), {"speed": SPIN * R, "white": 0.4, "gap": TAU * R / BUCKETS, "run_len": _length(arc), "fade_in": 0.3, "fade_out": 0.4, "opacity": 0.95})
	var a_in := acos(clampf((lvl - ax.y) / R, -1.0, 1.0))
	_entry = Vector3(ax.x, lvl, ax.z + R * sin(a_in))

	if spray == null or spray.drops == null:
		return
	var drop: Mesh = spray.drop_mesh(0.05, 5.0)
	# water spilling out of the buckets on the way down (the wheel's far side)
	var pm := _process_mat(Vector3(BUCKET_W * 0.45, R * 0.55, 0.15), Vector3(0, -0.2, 1), 30.0, 0.3, 1.4, 0.7, 1.3)
	_emitter(pm, drop, 140, 0.7, ax + Vector3(0, 0.3, R * 0.93), GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD_Y_TO_VELOCITY)
	pm = _process_mat(Vector3(BUCKET_W * 0.4, R * 0.5, 0.12), Vector3(0, -0.3, 1), 25.0, 0.2, 0.9, 0.18, 0.32)
	_emitter(pm, spray.puff_mesh(1.35, 1.0, 0.45, 0.74, Color(0.72, 0.87, 0.98)), 26, 0.55, ax + Vector3(0, 0.4, R * 0.95), GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD)
	# where the jet lands: drops thrown on and up, a little spray
	var on := Vector3(0, cos(land_angle + 0.4), sin(land_angle + 0.4))
	pm = _process_mat(Vector3(0.3, 0.05, 0.15), on + Vector3(0, 0.6, 0), 45.0, 1.2, 3.0, 0.7, 1.2)
	_emitter(pm, drop, 70, 0.55, land, GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD_Y_TO_VELOCITY)
	pm = _process_mat(Vector3(0.3, 0.1, 0.2), Vector3(0, 1, 0.4), 40.0, 0.3, 0.9, 0.3, 0.55)
	pm.gravity = Vector3(0, -0.6, 0)
	_emitter(pm, spray.puff_mesh(1.6, 0.35, 0.4), 12, 0.9, land, GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD)
	# white water churned up where the wheel and the spill go into the race
	pm = _process_mat(Vector3(BUCKET_W * 0.5, 0.05, 0.6), Vector3(0, 1, 0.5), 35.0, 0.8, 2.4, 0.22, 0.45)
	_emitter(pm, spray.puff_mesh(1.35, 1.0, 0.45, 0.74, Color(0.72, 0.87, 0.98)), 30, 0.6, _entry + Vector3(0, 0.05, -0.2), GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD)
	pm = _process_mat(Vector3(BUCKET_W * 0.5, 0.05, 0.6), Vector3(0, 1, 0.4), 40.0, 1.2, 3.2, 0.6, 1.1)
	_emitter(pm, drop, 60, 0.6, _entry + Vector3(0, 0.05, -0.2), GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD_Y_TO_VELOCITY)

## rings on the race where the spill comes down
func _process(dt: float) -> void:
	_t += dt
	if _spray == null or _spray.drops == null or _t < _next:
		return
	_next = _t + randf_range(0.25, 0.45)
	_spray.splash(_entry + Vector3(randf_range(-0.5, 0.5), 0, randf_range(-0.5, 0.4)), randf_range(0.22, 0.34), Vector3(0, -1, 0.6))

## 1v1's chute water: its streak picture, the blue under it and the little falling quad off its end
func _hide_old(look: Node3D) -> void:
	for n in look.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null:
			continue
		var m := mi.get_active_material(0) as BaseMaterial3D
		if m == null or m.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED:
			continue
		var c := (mi.global_transform * mi.get_aabb()).get_center() / S
		if c.x > -36.0 and c.x < -33.0 and c.z > -44.0 and c.z < -40.0 and c.y > 2.5 and c.y < 5.5:
			mi.visible = false
			hidden += 1

func _length(pts: Array[Vector3]) -> float:
	var l := 0.0
	for i in range(1, pts.size()):
		l += pts[i].distance_to(pts[i - 1])
	return l

func _mesh(m: ArrayMesh, params: Dictionary) -> MeshInstance3D:
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	for k: String in params:
		mat.set_shader_parameter(k, params[k])
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(mi)
	return mi

## a flat strip along the points, `width` across (UV: x across, y metres along)
func _ribbon(pts: Array[Vector3], across: Vector3, width: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var along := 0.0
	for i in pts.size() - 1:
		var a := pts[i]
		var b := pts[i + 1]
		var t := (b - a).normalized()
		var n := t.cross(across).normalized()
		if n.y < 0.0:
			n = -n
		var l := a.distance_to(b)
		var h := across * width * 0.5
		var q := [[a - h, Vector2(0, along)], [a + h, Vector2(1, along)], [b + h, Vector2(1, along + l)], [b - h, Vector2(0, along + l)]]
		for idx in [0, 1, 2, 0, 2, 3]:
			st.set_normal(n)
			st.set_uv(q[idx][1])
			st.add_vertex(q[idx][0])
		along += l
	return st.commit()

## a tube along the points, its cross-section an ellipse: half widths (x: across, y: the other way) at each point
func _tube(pts: Array[Vector3], across: Vector3, half: Array[Vector2], seg: int) -> ArrayMesh:
	var rings: Array = []
	var along := 0.0
	for i in pts.size():
		var t := (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
		var n := t.cross(across).normalized()
		var a := n.cross(t).normalized()
		if i > 0:
			along += pts[i].distance_to(pts[i - 1])
		var ring: Array = []
		for j in seg + 1:
			var f := TAU * j / seg
			var off := a * cos(f) * half[i].x + n * sin(f) * half[i].y
			var nrm := (a * cos(f) / maxf(half[i].x, 0.01) + n * sin(f) / maxf(half[i].y, 0.01)).normalized()
			ring.append([pts[i] + off, nrm, Vector2(float(j) / seg, along)])
		rings.append(ring)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in rings.size() - 1:
		for j in seg:
			var q := [rings[i][j], rings[i][j + 1], rings[i + 1][j + 1], rings[i + 1][j]]
			for idx in [0, 1, 2, 0, 2, 3]:
				st.set_normal(q[idx][1])
				st.set_uv(q[idx][2])
				st.add_vertex(q[idx][0])
	return st.commit()

func _process_mat(box: Vector3, dir: Vector3, spread: float, v0: float, v1: float, s0: float, s1: float) -> ParticleProcessMaterial:
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = box
	pm.direction = dir.normalized()
	pm.spread = spread
	pm.initial_velocity_min = v0
	pm.initial_velocity_max = v1
	pm.gravity = Vector3(0, -9.8, 0)
	pm.scale_min = s0
	pm.scale_max = s1
	pm.angle_min = -180.0
	pm.angle_max = 180.0
	return pm

func _emitter(pm: ParticleProcessMaterial, mesh: Mesh, amount: int, life: float, at: Vector3, align: int) -> GPUParticles3D:
	var g := GPUParticles3D.new()
	g.process_material = pm
	g.draw_pass_1 = mesh
	g.amount = amount
	g.lifetime = life
	g.preprocess = life
	g.local_coords = false
	g.transform_align = align
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.position = at
	g.visibility_aabb = AABB(Vector3(-6, -6, -6), Vector3(12, 12, 12))
	add_child(g)
	emitters += 1
	return g
