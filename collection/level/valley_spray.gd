extends Node3D
## The Valley's water thrown about (Pete, 4 Dec: "Add realistic splash effects when you jump in, walk in the water. Add
## some shore spray as the water hits the edges."). valley_features.gd makes it once valley_water.gd's surface is in.
## - Jump or fall in: a crown of water thrown up round you (taller the harder you land), drops flung out on their arcs,
##   a jet coming back up through the middle after a hard landing, rings spreading over the surface from a torn white
##   patch, a little mist, and 1v1's splash sound. Step in off the bank and it's a small one.
## - Wade: every stride kicks drops forward and leaves a ring behind you, with the wading sounds; stand still and slow
##   rings spread from your legs.
## - Shore spray: where a rolling crest runs onto a bank, spray flicks up there as it arrives: more on the fast
##   river and where the flow runs into the bank, a few drops on the lake. Only near the camera.
## How: all the drops are one particle system and all the mist puffs another, each drop put in from here
## (emit_particle), so a splash anywhere costs no new nodes; the crowns and rings are small pools of meshes with their
## age as an instance value. The bank's spots and when each crest reaches them come from the flow map and the water's
## own clock (valley_water.gd `cells`, `clock`, bend()), so the spray lands on the crest you see.
## A look only: the water doesn't slow or push anyone.

const Sfx := preload("res://audio/sfx.gd")
const ValleyWater := preload("res://level/valley_water.gd")

const DROPS := 900
const PUFFS := 90
const LUMPS := 140
const RINGS := 30
const CROWNS := 8
const NEAR := 46.0            # shore spray only this near the camera
const TILE := 16.0            # the bank's spots are kept in squares this size
const SLOTS := 24             # and by when in the crests' round they're reached
const FLAGS := GPUParticles3D.EMIT_FLAG_POSITION | GPUParticles3D.EMIT_FLAG_ROTATION_SCALE | GPUParticles3D.EMIT_FLAG_VELOCITY | GPUParticles3D.EMIT_FLAG_COLOR | GPUParticles3D.EMIT_FLAG_CUSTOM

## every drop and puff is put in from the script with its place, speed, size (the transform's scale) and how long it
## lasts (custom.w, seconds); this only moves it. custom: x a random number, y its age 0..1, z its speed
const PROCESS := """shader_type particles;
uniform float gravity = 9.8;
uniform float drag = 0.5;
uniform float floor_y = -0.5;   // a falling drop ends at the water
void start() {
	if (RESTART_CUSTOM) {
		CUSTOM = vec4(0.0, 0.0, 0.0, 1.0);
	}
}
void process() {
	CUSTOM.y += DELTA / max(CUSTOM.w, 0.05);
	VELOCITY.y -= gravity * DELTA;
	VELOCITY -= VELOCITY * min(drag * DELTA, 1.0);
	CUSTOM.z = length(VELOCITY);
	if (CUSTOM.y >= 1.0 || (VELOCITY.y < 0.0 && TRANSFORM[3].y < floor_y)) {
		ACTIVE = false;
	}
}
"""

## a drop: a soft bright bead, drawn out along the way it's flying the faster it goes
const DROP := """shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded, shadows_disabled;
uniform float stretch = 0.32;
varying float age;
varying float fade;
void vertex() {
	age = INSTANCE_CUSTOM.y;
	fade = COLOR.a;
	VERTEX.y *= 1.0 + min(INSTANCE_CUSTOM.z * stretch, 3.5);
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float a = 1.0 - smoothstep(0.2, 1.0, dot(p, p));
	ALBEDO = mix(vec3(0.66, 0.86, 1.0), vec3(1.0), smoothstep(0.15, 0.7, a));
	ALPHA = a * fade * (1.0 - smoothstep(0.6, 1.0, age));
}
"""

## a puff of mist or thrown white water: a soft torn blob that swells, turns a little and thins away; soft where it
## meets the rocks and the ground
const PUFF := """shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded, shadows_disabled;
uniform float grow = 1.7;
uniform float strength = 1.0;
uniform float keep = 0.45;      // the share of its life it stays whole before thinning away
uniform float edge = 0.15;      // how far out from its middle it starts to thin: low for mist, high for thrown water
uniform vec3 tint : source_color = vec3(0.86, 0.93, 0.99);
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
varying float age;
varying float seed;
varying float fade;
float h1(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}
float vn(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(h1(i), h1(i + vec2(1.0, 0.0)), u.x), mix(h1(i + vec2(0.0, 1.0)), h1(i + vec2(1.0, 1.0)), u.x), u.y);
}
void vertex() {
	age = INSTANCE_CUSTOM.y;
	seed = INSTANCE_CUSTOM.x;
	fade = COLOR.a;
	float turn = seed * 6.2832 + age * (fract(seed * 7.3) - 0.5) * 1.6;
	VERTEX.xy = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * VERTEX.xy * mix(1.0, grow, sqrt(age));
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float n = vn(UV * 3.2 + seed * 17.0) * 0.6 + vn(UV * 7.0 - seed * 9.0) * 0.4;
	float a = 1.0 - smoothstep(edge, 1.0, length(p) + (n - 0.5) * 0.6);
	a *= smoothstep(0.0, 0.1, age) * (1.0 - smoothstep(keep, 1.0, age));
	vec4 sv = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(depth_tex, SCREEN_UV).r, 1.0);
	a *= smoothstep(0.0, 0.5, VERTEX.z - sv.z / sv.w);
	ALBEDO = mix(tint, vec3(1.0), n);
	ALPHA = a * fade * strength;
}
"""

## rings spreading over the water from where something went in, and the torn white patch it leaves
const RING := """shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled, diffuse_burley;
instance uniform float age = 1.0;
instance uniform float seed = 0.0;
float h1(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}
float vn(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(h1(i), h1(i + vec2(1.0, 0.0)), u.x), mix(h1(i + vec2(0.0, 1.0)), h1(i + vec2(1.0, 1.0)), u.x), u.y);
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p) + (vn(p * 3.0 + seed) - 0.5) * 0.05;
	float out_ = 1.0 - (1.0 - age) * (1.0 - age);            // fast at first, slowing
	float r1 = mix(0.1, 0.93, out_);
	float w = mix(0.06, 0.022, out_);
	float gone = (1.0 - age) * (1.0 - age);
	float rings = (1.0 - smoothstep(0.0, w, abs(r - r1)))
			+ (1.0 - smoothstep(0.0, w * 0.8, abs(r - r1 * 0.64))) * 0.6 * smoothstep(0.08, 0.2, age)
			+ (1.0 - smoothstep(0.0, w * 0.7, abs(r - r1 * 0.34))) * 0.35 * smoothstep(0.2, 0.35, age);
	float torn = vn(p * 6.0 + seed * 3.0) * 0.6 + vn(p * 13.0 - seed) * 0.4;
	float patch = (1.0 - smoothstep(0.05, 0.2 + 0.3 * out_, length(p) + (torn - 0.5) * 0.35)) * (1.0 - smoothstep(0.05, 0.6, age)) * smoothstep(0.25, 0.6, torn + 0.3 - age * 0.5);
	ALBEDO = vec3(0.96, 0.99, 1.0);
	ROUGHNESS = 0.5;
	ALPHA = clamp(max(rings * gone, patch), 0.0, 1.0) * (1.0 - smoothstep(0.9, 1.0, length(p)));
}
"""

## the crown: a ragged wall of water thrown up in a ring, widening as it rises and falls back
const CROWN := """shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled, unshaded;
instance uniform float age = 1.0;
instance uniform float seed = 0.0;
varying float up;
varying float ang;
void vertex() {
	up = VERTEX.y + 0.5;                                     // 0 at the water, 1 at its top
	ang = atan(VERTEX.z, VERTEX.x);
	float rise = sin(min(age * 1.12, 1.0) * 3.1416);
	float fingers = 0.72 + 0.28 * sin(ang * 7.0 + seed * 9.0) * sin(ang * 3.0 + seed * 4.0);
	float r = mix(0.28, 1.0, sqrt(age)) * (1.0 + up * up * 0.6);
	VERTEX = vec3(cos(ang) * r, up * rise * fingers, sin(ang) * r);
}
void fragment() {
	float top = 0.5 + 0.48 * (0.5 + 0.5 * sin(ang * 9.0 + seed * 13.0)) * (0.6 + 0.4 * sin(ang * 4.0 + seed));
	float a = 1.0 - smoothstep(top - 0.28, top, up);         // a ragged top, in tongues
	a *= mix(0.5, 0.9, smoothstep(0.0, 0.7, up)) * (1.0 - smoothstep(0.5, 1.0, age));
	ALBEDO = mix(vec3(0.5, 0.82, 0.97), vec3(1.0), smoothstep(0.1, 0.75, up));
	ALPHA = a * 0.85;
}
"""

var valley: Node3D
var water: Node3D
var drops: GPUParticles3D
var puffs: GPUParticles3D
var lumps: GPUParticles3D     # thrown white water: puffs with an edge to them, that fall back
var splashes := 0             # (the checks)
var last_size := 0.0
var wades := 0
var shore_bursts := 0
var bank_spots := 0
var _rings: Array = []        # [the mesh, its age 0..1, how long it lasts]
var _crowns: Array = []
var _ri := 0
var _ci := 0
var _st := {}                 # each fighter: {wet, vy, next, n}
var _later: Array = []        # [when, where, size]: the jet that comes up after a hard landing
var _bank := PackedFloat32Array()   # each spot: x, z, the way to the land (x, z), how hard the water meets it
var _tiles := {}              # square -> SLOTS lists of spots
var _period := 2.4
var _shore_t := 0.0
var _warm := 2

func build(v: Node3D, w: Node3D) -> void:
	valley = v
	water = w
	name = "Spray"
	if water == null or water.surface == null:
		return
	var quad := QuadMesh.new()
	quad.material = _mat(DROP)
	# (drops and thrown water fall twice as fast as real ones, as everything in the game does: a splash is quick)
	drops = _system(DROPS, quad, 20.0, 0.5, water.level_y - 0.02, 2.0, GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD_Y_TO_VELOCITY)
	lumps = _system(LUMPS, puff_mesh(1.35, 1.0, 0.45, 0.74, Color(0.72, 0.87, 0.98)), 20.0, 0.6, water.level_y - 0.3, 1.5, GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD)
	puffs = _system(PUFFS, puff_mesh(1.7, 1.0, 0.4), -0.25, 1.4, -100.0, 3.0, GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD)
	var plane := PlaneMesh.new()
	plane.size = Vector2(2, 2)
	var rm := _mat(RING)
	for i in RINGS:
		_rings.append([_pooled(plane, rm), 0.9, 1.0])
	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.0
	cyl.bottom_radius = 1.0
	cyl.height = 1.0
	cyl.radial_segments = 28
	cyl.rings = 5
	cyl.cap_top = false
	cyl.cap_bottom = false
	var cm := _mat(CROWN)
	for i in CROWNS:
		_crowns.append([_pooled(cyl, cm), 0.9, 1.0])
	_find_banks()

func _mat(code: String) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = code
	var m := ShaderMaterial.new()
	m.shader = sh
	return m

## a mist puff's mesh (valley_fall.gd's mist and thrown white water use it too)
func puff_mesh(grow: float, strength: float, keep: float, edge := 0.15, tint := Color(0.86, 0.93, 0.99)) -> QuadMesh:
	var q := QuadMesh.new()
	var m := _mat(PUFF)
	m.set_shader_parameter("edge", edge)
	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("grow", grow)
	m.set_shader_parameter("strength", strength)
	m.set_shader_parameter("keep", keep)
	q.material = m
	return q

## a drop's mesh, for a particle system that isn't fed from here (so its drops come ready drawn out: `long` times)
func drop_mesh(width: float, long: float) -> QuadMesh:
	var q := QuadMesh.new()
	q.size = Vector2(width, width * long)
	var m := _mat(DROP)
	m.set_shader_parameter("stretch", 0.0)
	q.material = m
	return q

func _system(amount: int, mesh: Mesh, grav: float, drag: float, floor_y: float, life: float, align: int) -> GPUParticles3D:
	var g := GPUParticles3D.new()
	var pm := _mat(PROCESS)
	pm.set_shader_parameter("gravity", grav)
	pm.set_shader_parameter("drag", drag)
	pm.set_shader_parameter("floor_y", floor_y)
	g.process_material = pm
	g.draw_pass_1 = mesh
	g.amount = amount
	g.lifetime = life
	g.emitting = false
	g.local_coords = false
	g.fixed_fps = 60
	g.transform_align = align
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.visibility_aabb = AABB(Vector3(-160, -6, -160), Vector3(320, 60, 320))
	add_child(g)
	return g

func _pooled(mesh: Mesh, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = Vector3(0, -40, 0)   # (drawn once, out of sight, so its shader is ready before the first splash)
	mi.set_instance_shader_parameter("age", 0.9)
	add_child(mi)
	return mi

# ---------------------------------------------------------------- drops, puffs, rings, crowns

func _drop(at: Vector3, vel: Vector3, size: float, life: float, a := 1.0) -> void:
	drops.emit_particle(Transform3D(Basis().scaled(Vector3.ONE * size), at), vel, Color(1, 1, 1, a), Color(randf(), 0.0, 0.0, life), FLAGS)

func _puff(at: Vector3, vel: Vector3, size: float, life: float, a: float) -> void:
	puffs.emit_particle(Transform3D(Basis().scaled(Vector3.ONE * size), at), vel, Color(1, 1, 1, a), Color(randf(), 0.0, 0.0, life), FLAGS)

func _lump(at: Vector3, vel: Vector3, size: float, life: float) -> void:
	lumps.emit_particle(Transform3D(Basis().scaled(Vector3.ONE * size), at), vel, Color(1, 1, 1, 1), Color(randf(), 0.0, 0.0, life), FLAGS)

func _ring(at: Vector3, radius: float, life: float) -> void:
	var r: Array = _rings[_ri]
	_ri = (_ri + 1) % RINGS
	var mi: MeshInstance3D = r[0]
	mi.position = at
	mi.scale = Vector3(radius, 1, radius)
	mi.rotation.y = randf() * TAU
	mi.set_instance_shader_parameter("seed", randf() * 20.0)
	mi.set_instance_shader_parameter("age", 0.0)
	mi.visible = true
	r[1] = 0.0
	r[2] = life

func _crown(at: Vector3, size: float) -> void:
	var c: Array = _crowns[_ci]
	_ci = (_ci + 1) % CROWNS
	var mi: MeshInstance3D = c[0]
	mi.position = at
	mi.scale = Vector3(0.62 * size, 0.95 * size, 0.62 * size)
	mi.set_instance_shader_parameter("seed", randf() * 20.0)
	mi.set_instance_shader_parameter("age", 0.0)
	mi.visible = true
	c[1] = 0.0
	c[2] = 0.42 + size * 0.22

## a splash on the water at a spot: size 0.3 (a foot going in) to 1.6 (a long fall); `push` is which way what made
## it was going
func splash(at: Vector3, size: float, push := Vector3.ZERO) -> void:
	if drops == null:
		return
	var p := Vector3(at.x, water.level_y + 0.035, at.z)
	var k := sqrt(size)
	_ring(p, 0.9 + size * 1.35, 1.0 + size * 0.8)
	if size >= 0.5:
		_crown(p, size)
	for i in int(14.0 + size * 70.0):
		var a := randf() * TAU
		var out := randf_range(0.5, 3.0) * k
		var v := Vector3(cos(a) * out, randf_range(2.4, 6.6) * k, sin(a) * out) + push * 0.3
		_drop(p + Vector3(cos(a), 0.0, sin(a)) * randf_range(0.05, 0.4) * size, v, randf_range(0.016, 0.042) * (0.8 + 0.25 * size), randf_range(0.4, 0.95), 0.9)
	for i in int(4.0 + size * 14.0):   # the white water itself, thrown up in lumps round where you went in
		var a := randf() * TAU
		var out := randf_range(0.4, 2.0) * k
		_lump(p + Vector3(cos(a), 0.1, sin(a)) * randf_range(0.1, 0.45) * size, Vector3(cos(a) * out, randf_range(2.2, 5.4) * k, sin(a) * out) + push * 0.25,
				randf_range(0.13, 0.3) * (0.45 + 0.55 * size), randf_range(0.3, 0.55))
	for i in int(1.0 + size * 3.0):
		_puff(p + Vector3(randf_range(-0.3, 0.3) * size, 0.15 + randf() * 0.3 * size, randf_range(-0.3, 0.3) * size),
				Vector3(randf_range(-0.6, 0.6), randf_range(0.7, 1.6) * k, randf_range(-0.6, 0.6)), randf_range(0.35, 0.6) * (0.4 + size * 0.6), randf_range(0.7, 1.2), 0.2)
	if size >= 0.85:
		_later.append([water.clock + 0.14, p, size])
	splashes += 1
	last_size = size

## the jet: water coming back up through the middle of a hard landing
func _jet(p: Vector3, size: float) -> void:
	var k := sqrt(size)
	for i in int(10.0 + size * 16.0):
		_drop(p + Vector3(randf_range(-0.07, 0.07), 0.0, randf_range(-0.07, 0.07)),
				Vector3(randf_range(-0.5, 0.5), randf_range(4.0, 7.6) * k, randf_range(-0.5, 0.5)), randf_range(0.02, 0.045) * (0.8 + 0.3 * size), randf_range(0.6, 1.0))
	for i in int(2.0 + size * 4.0):
		_lump(p + Vector3(0, 0.1, 0), Vector3(randf_range(-0.3, 0.3), randf_range(3.2, 6.0) * k, randf_range(-0.3, 0.3)), randf_range(0.12, 0.22) * (0.5 + 0.5 * size), randf_range(0.35, 0.55))
	_ring(p, 0.7 + size * 0.6, 1.1)

## a stride through the water: drops kicked the way you're going, a ring left behind
func _wade(p: Vector3, hv: Vector3) -> void:
	var sp := hv.length()
	var q := Vector3(p.x, water.level_y + 0.035, p.z) + hv * 0.07
	_ring(q, 0.55 + sp * 0.09, 0.85 + sp * 0.04)
	var side := Vector3(-hv.z, 0, hv.x) / maxf(sp, 0.01)
	for i in mini(22, 6 + int(sp * 2.6)):
		_drop(q + side * randf_range(-0.22, 0.22), hv * randf_range(0.3, 0.8) + side * randf_range(-1.3, 1.3) + Vector3.UP * (randf_range(1.8, 4.2) + sp * 0.2),
				randf_range(0.014, 0.034), randf_range(0.3, 0.6), 0.9)
	for i in 1 + int(sp * 0.3):
		_lump(q + side * randf_range(-0.15, 0.15) + Vector3.UP * 0.05, hv * randf_range(0.25, 0.5) + Vector3.UP * randf_range(1.6, 2.8), randf_range(0.08, 0.15), randf_range(0.22, 0.36))
	wades += 1

# ---------------------------------------------------------------- the fighters in the water

func tick(_dt: float, fighters: Array) -> void:
	if drops == null:
		return
	var y: float = water.level_y
	var t: float = water.clock
	for f in fighters:
		if not is_instance_valid(f):
			continue
		var id: int = f.get_instance_id()
		if not _st.has(id):
			_st[id] = {"wet": false, "vy": 0.0, "next": 0.0, "n": 0, "new": true, "still": false}
		var s: Dictionary = _st[id]
		var p: Vector3 = f.global_position
		var wet: bool = f.alive and p.y < y - 0.02 and water.at(p.x, p.z).z > 0.04
		var hv := Vector3(f.velocity.x, 0, f.velocity.z)
		if wet and not bool(s.wet) and not bool(s.new):
			# in it goes: as big as the fall was (the speed just before, as the bed may have stopped it already):
			# stepping in off the bank 0.4, a jump about 1, a 3 m drop 1.4
			var size := clampf(0.3 + maxf(0.0, -minf(f.velocity.y, float(s.vy))) / 14.0, 0.3, 1.6)
			splash(p, size, hv)
			Sfx.play(self, "splash", p, linear_to_db(clampf(0.2 + size * 0.5, 0.0, 1.0)), randf_range(0.92, 1.08), 20.0)
			s.next = t + 0.3
			s.still = false
		elif wet:
			var sp := hv.length()
			if sp > 1.2 and (t >= float(s.next) or bool(s.still)):
				s.next = t + clampf(1.5 / sp, 0.16, 0.34)
				s.still = false
				_wade(p, hv)
				s.n = int(s.n) + 1
				if int(s.n) % 2 == 0:
					Sfx.play(self, "wade1" if randf() < 0.5 else "wade2", p, linear_to_db(0.3), 1.0, 12.0, 0.1)
			elif sp <= 1.2 and t >= float(s.next):
				s.next = t + 1.3
				s.still = true
				_ring(Vector3(p.x, y + 0.035, p.z), 0.75, 1.7)   # standing in it: slow rings from your legs
		s.wet = wet
		s.vy = f.velocity.y
		s.new = false

func _process(dt: float) -> void:
	if drops == null:
		return
	if _warm > 0:   # (one drop and one puff under the ground, so the first splash doesn't wait for their shaders)
		_warm -= 1
		_drop(Vector3(0, -30, 0), Vector3.ZERO, 0.05, 0.1)
		_lump(Vector3(0, -30, 0), Vector3.ZERO, 0.05, 0.1)
		_puff(Vector3(0, -30, 0), Vector3.ZERO, 0.05, 0.1, 0.1)
	for pool: Array in [_rings, _crowns]:
		for r: Array in pool:
			var mi: MeshInstance3D = r[0]
			if not mi.visible:
				continue
			r[1] = float(r[1]) + dt / float(r[2])
			if float(r[1]) >= 1.0:
				mi.visible = false
			else:
				mi.set_instance_shader_parameter("age", float(r[1]))
	var k := 0
	while k < _later.size():
		if water.clock >= float(_later[k][0]):
			_jet(_later[k][1], float(_later[k][2]))
			_later.remove_at(k)
		else:
			k += 1
	_shore()

# ---------------------------------------------------------------- shore spray

## the bank's spots: each water cell of the flow map with land next to it, with when in the crests' round the rolling
## crest gets there (the shader's roll(): its white front is where way + bend - time x speed is a quarter wave on)
func _find_banks() -> void:
	var c: PackedFloat32Array = water.cells
	var nx: int = water.nx
	var nz: int = water.nz
	if c.is_empty():
		return
	var wl := float(ValleyWater.WAVE_LEN)
	var ws := float(ValleyWater.WAVE_SPEED)
	_period = wl / ws
	var cs: float = water.cell
	for j in range(1, nz - 1):
		for i in range(1, nx - 1):
			var k := (j * nx + i) * 4
			var d := c[k + 2]
			if d <= 0.03 or d > 0.7:
				continue
			var dl := c[k - 2]
			var dr := c[k + 6]
			var du := c[k - nx * 4 + 2]
			var dd := c[k + nx * 4 + 2]
			if minf(minf(dl, dr), minf(du, dd)) > 0.0:
				continue
			var n := Vector2(dl - dr, du - dd)
			if n.length_squared() < 0.0001:
				continue
			n = n.normalized()
			var flow := Vector2(c[k], c[k + 1])
			var hard := clampf(0.2 + 0.6 * smoothstep(0.25, 1.1, flow.length()) + 0.5 * maxf(0.0, flow.dot(n)), 0.0, 1.2)
			var x: float = water.x0 + i * cs + n.x * cs * 0.35
			var z: float = water.z0 + j * cs + n.y * cs * 0.35
			var t0 := fposmod((c[k + 3] + ValleyWater.bend(x, z) - 0.25 * wl) / ws, _period)
			var idx := _bank.size() / 5
			_bank.append_array(PackedFloat32Array([x, z, n.x, n.y, hard]))
			var key := Vector2i(int(floorf(x / TILE)), int(floorf(z / TILE)))
			if not _tiles.has(key):
				var lists: Array = []
				for q in SLOTS:
					lists.append([])
				_tiles[key] = lists
			(_tiles[key][mini(SLOTS - 1, int(t0 / _period * SLOTS))] as Array).append(idx)
	bank_spots = _bank.size() / 5

func _shore() -> void:
	var t: float = water.clock
	var s0 := int(floorf(_shore_t / _period * SLOTS))
	var s1 := int(floorf(t / _period * SLOTS))
	_shore_t = t
	if s1 <= s0 or _tiles.is_empty():
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var c := cam.global_position
	var fwd := -cam.global_transform.basis.z
	var tx := int(floorf(c.x / TILE))
	var tz := int(floorf(c.z / TILE))
	var y: float = water.level_y + 0.03
	for sl in range(s0 + 1, mini(s1, s0 + SLOTS) + 1):
		var slot := posmod(sl, SLOTS)
		for dz in range(-3, 4):
			for dx in range(-3, 4):
				var lists: Variant = _tiles.get(Vector2i(tx + dx, tz + dz))
				if lists == null:
					continue
				for idx: int in (lists[slot] as Array):
					var b := idx * 5
					var p := Vector3(_bank[b], y, _bank[b + 1])
					var to := p - c
					var d2 := to.length_squared()
					if d2 > NEAR * NEAR or (d2 > 49.0 and to.dot(fwd) < 0.0):
						continue
					var hard := _bank[b + 4]
					if randf() > 0.45 + hard * 0.7:
						continue
					_shore_burst(p, Vector3(_bank[b + 2], 0, _bank[b + 3]), hard)

## a crest meeting the bank at a spot: drops flicked up and on to the land
func _shore_burst(p: Vector3, n: Vector3, hard: float) -> void:
	var side := Vector3(-n.z, 0, n.x)
	for i in 7 + int(hard * 18.0 * randf_range(0.5, 1.2)):
		_drop(p + side * randf_range(-0.35, 0.35), n * randf_range(0.1, 1.3) * (0.4 + hard) + side * randf_range(-0.7, 0.7) + Vector3.UP * randf_range(1.8, 4.8) * (0.45 + hard * 0.6),
				randf_range(0.015, 0.034) * (0.8 + hard * 0.3), randf_range(0.3, 0.65), 0.92)
	if hard > 0.4 and randf() < 0.7:
		_lump(p + side * randf_range(-0.2, 0.2) + Vector3.UP * 0.04, n * randf_range(0.2, 0.8) + Vector3.UP * randf_range(1.4, 2.6) * (0.5 + hard * 0.5), randf_range(0.14, 0.27), randf_range(0.25, 0.42))
	if hard > 0.55 and randf() < 0.3:
		_puff(p + Vector3.UP * 0.12, n * 0.3 + Vector3.UP * randf_range(0.3, 0.7), randf_range(0.3, 0.55), randf_range(0.6, 1.0), 0.22)
	shore_bursts += 1
