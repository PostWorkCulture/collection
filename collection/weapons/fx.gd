extends Node3D
## The pooled combat effects (15 Dec, the review's tier 2: "muzzle flashes, tracers, explosions and impact bursts in
## place of the small bursts and the box tracer"). One of these sits under the running scene (effects.gd fx()) and
## holds what a fight uses many times a second, made once and used again:
## - tracers: a soft streak with a hot head that flies from the muzzle to where the bullet landed (the hit itself is
##   still at once); still() is a plain line standing and fading, for a bolt's trail and the paint guns' line
## - muzzle flashes: a drawn flame along the barrel and a spiky star across it, with their light
## - rings: a quick widening ring, where a bullet strikes and round a blast
## - a blast: balls of drawn fire that burn away in holes (fx_fire.gdshader), a ring, sparks and thrown bits
## - a stun grenade's burst: a ring and a scatter of four-point glints
## Studio rules (DESIGN §10): every bit has a shape of its own (a streak, a star, a shard, a glint), no square blocks.

const ADD := preload("res://weapons/fx_add.gdshader")
const FIRE := preload("res://weapons/fx_fire.gdshader")
const Materials := preload("res://level/materials.gd")
const TRACERS := 64
const FLASHES := 14
const RINGS := 16
const FIRES := 9
const BURSTS := 3
const TRACER_SPEED := 230.0   # m/s: a 30 m shot's streak takes about 0.13 s
const WIDE := 9.0             # a streak's soft quad against the width asked for (its bright middle is about a fifth)
const OFF := GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

static var _res := {}   # textures, meshes and materials, made once for the whole run

var _tr: Array = []     # tracers: {mi, on, a, d, b, L, head, len, w, still, t, col}
var _tr_i := 0
var _tr_live := 0
var _fl: Array = []     # flashes: {l, mi, tw}
var _fl_i := 0
var _rg: Array = []     # rings: {mi, tw}
var _rg_i := 0
var _fi: Array = []     # balls of fire: {mi, tw}
var _fi_i := 0
var _sparks: Array[GPUParticles3D] = []
var _bits: Array[GPUParticles3D] = []
var _glints: Array[GPUParticles3D] = []
var _motes: Array[GPUParticles3D] = []
var _m_i := 0
var _b_i := 0
var _g_i := 0
var made := {"tracers": 0, "stills": 0, "flashes": 0, "rings": 0, "fires": 0, "blasts": 0, "stuns": 0, "motes": 0}   # (the checks)

# ---------------------------------------------------------------- the drawn shapes

## a smooth three-band fire colour, red-orange through yellow to white-hot
static func _heat(h: float) -> Color:
	var c := Color(1.0, 0.42, 0.06)
	c = c.lerp(Color(1.0, 0.78, 0.25), smoothstep(0.22, 0.3, h))
	c = c.lerp(Color(1.0, 0.98, 0.86), smoothstep(0.55, 0.63, h))
	return c

static func _lattice(rng: RandomNumberGenerator, n: int) -> PackedFloat32Array:
	var a := PackedFloat32Array()
	a.resize(n * n)
	for i in n * n:
		a[i] = rng.randf()
	return a

## smooth noise off a grid of n x n values that wraps round both ways
static func _val(lat: PackedFloat32Array, n: int, u: float, v: float) -> float:
	var x: float = u * n
	var y: float = v * n
	var x0 := int(floor(x)) % n
	var y0 := int(floor(y)) % n
	var x1 := (x0 + 1) % n
	var y1 := (y0 + 1) % n
	var kx: float = x - floorf(x)
	var ky: float = y - floorf(y)
	kx = kx * kx * (3.0 - 2.0 * kx)
	ky = ky * ky * (3.0 - 2.0 * ky)
	return lerpf(lerpf(lat[y0 * n + x0], lat[y0 * n + x1], kx), lerpf(lat[y1 * n + x0], lat[y1 * n + x1], ky), ky)

## one drawn shape, 64 x 64, made at first use: "streak" (a tracer: soft across, a hot head at v = 1 fading to its
## tail), "line" (soft across, even along), "flame" (a muzzle flash from the side: pinched at the muzzle, v = 0, wide,
## then to a point), "star" (the flash from the front: long and short spikes), "ring", "wave" (a thin ring for the big
## ones round a blast, 128 x 128), "glint" (a four-point star) and
## "noise" (grey lumps that wrap, for the fire)
static func tex(kind: String) -> Texture2D:
	var key := "t_" + kind
	if _res.has(key):
		return _res[key]
	var n := 128 if kind == "wave" else 64
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var lats: Array = []
	if kind == "noise":
		var rng := RandomNumberGenerator.new()
		rng.seed = 20261215
		lats = [_lattice(rng, 5), _lattice(rng, 10), _lattice(rng, 20)]
	for y in n:
		for x in n:
			var u := (x + 0.5) / n
			var v := (y + 0.5) / n
			var p := Vector2(u - 0.5, v - 0.5) * 2.0
			var r := p.length()
			var c := Color(1, 1, 1, 0)
			match kind:
				"streak":
					c.a = pow(clampf(1.0 - absf(p.x), 0.0, 1.0), 1.6) * pow(v, 1.2) * smoothstep(1.0, 0.94, v)
				"line":
					c.a = pow(clampf(1.0 - absf(p.x), 0.0, 1.0), 2.0) * smoothstep(0.0, 0.08, v) * smoothstep(1.0, 0.92, v)
				"flame":
					var w := lerpf(0.82, 0.0, pow(v, 0.75)) * (0.86 + 0.14 * sin(v * 21.0)) * smoothstep(0.0, 0.1, v)
					var d := absf(p.x) / maxf(w, 0.001)
					c = _heat(clampf(1.0 - d * 1.25, 0.0, 1.0) * (1.0 - v * 0.55))
					c.a = smoothstep(1.0, 0.72, d)
				"star":
					var th := atan2(p.y, p.x)
					var edge := 0.3 + 0.62 * pow(absf(cos(th * 2.5 + 0.4)), 7.0) + 0.14 * pow(absf(cos(th * 5.0 + 1.3)), 4.0)
					c = _heat(clampf(1.0 - r / (edge * 0.85), 0.0, 1.0))
					c.a = smoothstep(edge, edge * 0.74, r)
				"ring":
					c.a = smoothstep(0.7, 0.87, r) * smoothstep(1.0, 0.91, r) + 0.08 * smoothstep(0.3, 0.86, r) * smoothstep(1.0, 0.86, r)
				"wave":
					c.a = smoothstep(0.84, 0.93, r) * smoothstep(1.0, 0.96, r) + 0.07 * smoothstep(0.4, 0.9, r) * smoothstep(1.0, 0.9, r)
				"glint":
					c.a = maxf(smoothstep(0.0, 0.22, 1.0 - (sqrt(absf(p.x)) + sqrt(absf(p.y)))), pow(clampf(1.0 - r, 0.0, 1.0), 3.0) * 0.45)
				"noise":
					var g := _val(lats[0], 5, u, v) * 0.6 + _val(lats[1], 10, u, v) * 0.3 + _val(lats[2], 20, u, v) * 0.1
					c = Color(g, g, g, 1.0)
			img.set_pixel(x, y, c)
	img.generate_mipmaps()
	var t := ImageTexture.create_from_image(img)
	_res[key] = t
	return t

## the adding material for one shape (fx_add.gdshader); each thing drawn with it has its own tint
static func mat(kind: String, baked := 0.0, hot := 0.6) -> ShaderMaterial:
	var key := "m_" + kind
	if _res.has(key):
		return _res[key]
	var m := ShaderMaterial.new()
	m.shader = ADD
	m.set_shader_parameter("tex", tex(kind))
	m.set_shader_parameter("baked", baked)
	m.set_shader_parameter("hot", hot)
	m.set_shader_parameter("boost", 1.7 + Materials.GLOW_LIFT if kind == "streak" or kind == "line" else 1.0)   # (G1: tracers glow as before)
	_res[key] = m
	return m

static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	var pts := [a, b, c, a, c, d]
	var uvs := [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]
	for i in 6:
		st.set_uv(uvs[i])
		st.add_vertex(pts[i])

## two crossed quads one unit long down -z (tail at the origin, head at -1) and one unit wide: a tracer, seen from any side
static func _streak_mesh() -> ArrayMesh:
	if _res.has("streak_mesh"):
		return _res["streak_mesh"]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_quad(st, Vector3(-0.5, 0, 0), Vector3(0.5, 0, 0), Vector3(0.5, 0, -1), Vector3(-0.5, 0, -1))
	_quad(st, Vector3(0, -0.5, 0), Vector3(0, 0.5, 0), Vector3(0, 0.5, -1), Vector3(0, -0.5, -1))
	var mesh := st.commit()
	_res["streak_mesh"] = mesh
	return mesh

## a spark for particles that turn to the way they fly: two crossed quads up y, its hot head leading
static func spark_mesh() -> ArrayMesh:
	if _res.has("spark_mesh"):
		return _res["spark_mesh"]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var w := 0.022
	var h := 0.16
	_quad(st, Vector3(-w, -h, 0), Vector3(w, -h, 0), Vector3(w, h, 0), Vector3(-w, h, 0))
	_quad(st, Vector3(0, -h, -w), Vector3(0, -h, w), Vector3(0, h, w), Vector3(0, h, -w))
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = tex("streak")
	m.albedo_color = Color(1.0, 0.74, 0.34)
	st.set_material(m)
	var mesh := st.commit()
	_res["spark_mesh"] = mesh
	return mesh

## a muzzle flash: the flame from the side, crossed, down the barrel (-z), and the star across it
static func _flash_mesh() -> ArrayMesh:
	if _res.has("flash_mesh"):
		return _res["flash_mesh"]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var w := 0.11
	var length := 0.36
	_quad(st, Vector3(-w, 0, 0), Vector3(w, 0, 0), Vector3(w, 0, -length), Vector3(-w, 0, -length))
	_quad(st, Vector3(0, -w, 0), Vector3(0, w, 0), Vector3(0, w, -length), Vector3(0, -w, -length))
	st.set_material(mat("flame", 1.0))
	var mesh := st.commit()
	var st2 := SurfaceTool.new()
	st2.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r := 0.15
	_quad(st2, Vector3(-r, -r, -0.04), Vector3(r, -r, -0.04), Vector3(r, r, -0.04), Vector3(-r, r, -0.04))
	st2.set_material(mat("star", 1.0))
	st2.commit(mesh)
	_res["flash_mesh"] = mesh
	return mesh

## a small uneven shard, for thrown bits (never a cube or a ball)
static func shard_mesh(size: float, col: Color) -> ArrayMesh:
	var key := "shard%.3f%s" % [size, col.to_html()]
	if _res.has(key):
		return _res[key]
	var v := [Vector3(1.0, 0.0, 0.1), Vector3(-0.6, 0.35, 0.75), Vector3(-0.55, 0.15, -0.85), Vector3(0.05, 1.1, 0.0)]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for f: Array in [[0, 2, 1], [0, 1, 3], [1, 2, 3], [2, 0, 3]]:
		for i: int in f:
			st.add_vertex((v[i] as Vector3) * size * 0.5)
	st.generate_normals()
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = 0.85
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	st.set_material(m)
	var mesh := st.commit()
	_res[key] = mesh
	return mesh

# ---------------------------------------------------------------- the pools

func _mi(mesh: Mesh) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.cast_shadow = OFF
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	mi.visible = false
	add_child(mi)
	return mi

func _particles(pm: ParticleProcessMaterial, mesh: Mesh, amount: int, life: float) -> GPUParticles3D:
	var q := GPUParticles3D.new()
	q.process_material = pm
	q.draw_pass_1 = mesh
	q.amount = amount
	q.lifetime = life
	q.one_shot = true
	q.explosiveness = 1.0
	q.local_coords = false
	q.cast_shadow = OFF
	q.visibility_aabb = AABB(Vector3(-14, -14, -14), Vector3(28, 28, 28))
	q.emitting = false
	add_child(q)
	return q

static func _ramp(from: Color, to: Color) -> GradientTexture1D:
	var g := Gradient.new()
	g.set_color(0, from)
	g.set_color(1, to)
	var t := GradientTexture1D.new()
	t.gradient = g
	return t

static func _curve(points: Array) -> CurveTexture:
	var c := Curve.new()
	for p: Vector2 in points:
		c.add_point(p)
	var t := CurveTexture.new()
	t.curve = c
	return t

func _ready() -> void:
	var streak := _streak_mesh()
	for i in TRACERS:
		_tr.append({"mi": _mi(streak), "on": false, "a": Vector3.ZERO, "d": Vector3.FORWARD, "b": Basis.IDENTITY, "L": 0.0,
			"head": 0.0, "len": 1.0, "w": 0.05, "still": 0.0, "t": 0.0, "col": Color.WHITE})
	var flash_mesh := _flash_mesh()
	for i in FLASHES:
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.8, 0.52)
		l.omni_range = 4.0
		l.shadow_enabled = false
		l.visible = false
		add_child(l)
		_fl.append({"l": l, "mi": _mi(flash_mesh), "tw": null})
	var quad := QuadMesh.new()
	quad.size = Vector2(2, 2)
	for i in RINGS:
		_rg.append({"mi": _mi(quad), "tw": null})
	var ball := SphereMesh.new()
	ball.radius = 0.5
	ball.height = 1.0
	ball.radial_segments = 28
	ball.rings = 14
	var fm := ShaderMaterial.new()
	fm.shader = FIRE
	fm.set_shader_parameter("noise", tex("noise"))
	ball.material = fm
	for i in FIRES:
		_fi.append({"mi": _mi(ball), "tw": null})
	# a blast's sparks: streaks that turn to the way they fly, and fall
	var sp := ParticleProcessMaterial.new()
	sp.direction = Vector3.UP
	sp.spread = 180.0
	sp.initial_velocity_min = 7.0
	sp.initial_velocity_max = 17.0
	sp.gravity = Vector3(0, -14.0, 0)
	sp.damping_min = 2.0
	sp.damping_max = 5.0
	sp.particle_flag_align_y = true
	sp.scale_min = 0.7
	sp.scale_max = 1.7
	sp.color_ramp = _ramp(Color(1, 1, 1, 1), Color(1, 0.55, 0.3, 0))
	# and its bits: dark shards thrown up and out, tumbling
	var bp := ParticleProcessMaterial.new()
	bp.direction = Vector3.UP
	bp.spread = 80.0
	bp.initial_velocity_min = 4.0
	bp.initial_velocity_max = 11.0
	bp.gravity = Vector3(0, -18.0, 0)
	bp.angular_velocity_min = -540.0
	bp.angular_velocity_max = 540.0
	bp.particle_flag_rotate_y = true
	bp.scale_min = 0.6
	bp.scale_max = 1.6
	bp.scale_curve = _curve([Vector2(0, 1), Vector2(0.75, 1), Vector2(1, 0)])
	# a stun burst's glints: four-point stars that pop out and wink away
	var gp := ParticleProcessMaterial.new()
	gp.direction = Vector3.UP
	gp.spread = 180.0
	gp.initial_velocity_min = 3.0
	gp.initial_velocity_max = 9.0
	gp.gravity = Vector3.ZERO
	gp.damping_min = 4.0
	gp.damping_max = 8.0
	gp.scale_min = 0.5
	gp.scale_max = 1.4
	gp.scale_curve = _curve([Vector2(0, 0.2), Vector2(0.25, 1), Vector2(1, 0)])
	var gq := QuadMesh.new()
	gq.size = Vector2(0.46, 0.46)
	var gm := StandardMaterial3D.new()
	gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	gm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	gm.billboard_keep_scale = true
	gm.vertex_color_use_as_albedo = true
	gm.albedo_texture = tex("glint")
	gq.material = gm
	for i in BURSTS:
		_sparks.append(_particles(sp, spark_mesh(), 22, 0.6))
		_bits.append(_particles(bp, shard_mesh(0.11, Color(0.17, 0.15, 0.14)), 12, 0.95))
	for i in 2:
		_glints.append(_particles(gp, gq, 18, 0.6))
	# (18 Dec, the review's C10) a body sinking away before its respawn: small warm glints rising off it
	var mp := ParticleProcessMaterial.new()
	mp.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	mp.emission_sphere_radius = 0.5
	mp.direction = Vector3.UP
	mp.spread = 30.0
	mp.initial_velocity_min = 0.6
	mp.initial_velocity_max = 1.8
	mp.gravity = Vector3(0, 0.9, 0)
	mp.damping_min = 0.5
	mp.damping_max = 1.2
	mp.scale_min = 0.22
	mp.scale_max = 0.55
	mp.scale_curve = _curve([Vector2(0, 0.2), Vector2(0.3, 1), Vector2(1, 0)])
	mp.color_ramp = _ramp(Color(1.0, 0.96, 0.82, 1), Color(1.0, 0.82, 0.45, 0))
	for i in 3:
		var q := _particles(mp, gq, 16, 0.9)
		q.explosiveness = 0.55   # (they rise off her over the sink, not in one pop)
		_motes.append(q)
	set_process(false)

# ---------------------------------------------------------------- tracers

func _take(a: Vector3, d: Vector3, L: float, col: Color, width: float, kind: String) -> Dictionary:
	var s: Dictionary = _tr[_tr_i]
	_tr_i = (_tr_i + 1) % TRACERS
	if not s.on:
		_tr_live += 1
	s.on = true
	s.a = a
	s.d = d
	s.L = L
	s.col = col
	s.w = width * WIDE
	s.t = 0.0
	s.b = Basis.looking_at(d, Vector3.UP if absf(d.y) < 0.99 else Vector3.RIGHT)
	var mi: MeshInstance3D = s.mi
	mi.material_override = mat(kind)
	mi.set_instance_shader_parameter("tint", col)
	mi.visible = true
	set_process(true)
	return s

func _place(s: Dictionary) -> void:
	var tail: float = maxf(0.0, float(s.head) - float(s.len))
	var seg: float = maxf(minf(float(s.head), float(s.L)) - tail, 0.01)
	var b: Basis = s.b
	var w: float = s.w
	(s.mi as MeshInstance3D).global_transform = Transform3D(Basis(b.x * w, b.y * w, b.z * seg), (s.a as Vector3) + (s.d as Vector3) * tail)

func _drop(s: Dictionary) -> void:
	s.on = false
	(s.mi as MeshInstance3D).visible = false
	_tr_live -= 1

## a bullet's streak, flying from a to b; `width` is how thick its bright middle reads
func tracer(a: Vector3, b: Vector3, col: Color, width: float) -> void:
	var L := a.distance_to(b)
	if L < 1.5:
		return
	var d := (b - a) / L
	var lead := minf(0.8, L * 0.12)   # it starts just out of the barrel
	var s := _take(a + d * lead, d, L - lead, col, width, "streak")
	s.still = 0.0
	s.len = clampf(L * 0.4, 1.5, 9.0)
	s.head = minf(float(s.len) * 0.6, float(s.L))
	_place(s)
	made.tracers += 1

## a plain soft line from a to b that stands and fades over `secs`
func still(a: Vector3, b: Vector3, col: Color, width: float, secs: float) -> void:
	var L := a.distance_to(b)
	if L < 0.05:
		return
	var s := _take(a, (b - a) / L, L, col, width, "line")
	s.still = secs
	s.len = L
	s.head = L
	_place(s)
	made.stills += 1

func _process(dt: float) -> void:
	for s: Dictionary in _tr:
		if not s.on:
			continue
		if float(s.still) > 0.0:
			s.t = float(s.t) + dt
			if float(s.t) >= float(s.still):
				_drop(s)
				continue
			var c: Color = s.col
			c.a *= 1.0 - float(s.t) / float(s.still)
			(s.mi as MeshInstance3D).set_instance_shader_parameter("tint", c)
			continue
		s.head = float(s.head) + TRACER_SPEED * dt
		if float(s.head) - float(s.len) >= float(s.L):
			_drop(s)
			continue
		_place(s)
	if _tr_live <= 0:
		set_process(false)

## tracers and lines on screen now (the checks)
func live() -> int:
	return _tr_live

# ---------------------------------------------------------------- flashes, rings, fire

func _stop(s: Dictionary) -> void:
	if s.tw and (s.tw as Tween).is_valid():
		(s.tw as Tween).kill()

## a muzzle flash at `pos` down `dir`: full for 0.03 s, then shrinking away in 0.035 s
func flash(pos: Vector3, dir: Vector3, size: float) -> void:
	var s: Dictionary = _fl[_fl_i]
	_fl_i = (_fl_i + 1) % FLASHES
	_stop(s)
	var d := dir.normalized() if dir.length() > 0.1 else Vector3.FORWARD
	var l: OmniLight3D = s.l
	var mi: MeshInstance3D = s.mi
	l.global_position = pos + d * 0.05
	l.light_energy = randf_range(1.8, 2.8) * clampf(size, 0.5, 1.6)
	l.visible = true
	var k := randf_range(0.85, 1.2) * size
	var b := Basis.looking_at(d, Vector3.UP if absf(d.y) < 0.98 else Vector3.RIGHT).rotated(d, randf() * TAU)
	mi.global_transform = Transform3D(b * k, pos)
	mi.set_instance_shader_parameter("tint", Color.WHITE)
	mi.visible = true
	var tw := create_tween()
	s.tw = tw
	tw.tween_interval(0.03)
	tw.tween_method(func(a: float) -> void:
		mi.set_instance_shader_parameter("tint", Color(1, 1, 1, a)), 1.0, 0.0, 0.035)
	tw.parallel().tween_property(mi, "scale", Vector3.ONE * k * 0.55, 0.035)
	tw.tween_callback(func() -> void:
		l.visible = false
		mi.visible = false)
	made.flashes += 1

## a ring lying on a surface (its `normal`), widening from r0 to r1 and fading over `secs`; `kind` "wave" is the
## thin one for rings metres across
func ring(pos: Vector3, normal: Vector3, col: Color, r0: float, r1: float, secs: float, kind := "ring") -> void:
	var s: Dictionary = _rg[_rg_i]
	_rg_i = (_rg_i + 1) % RINGS
	_stop(s)
	var n := normal.normalized() if normal.length() > 0.1 else Vector3.UP
	var mi: MeshInstance3D = s.mi
	mi.material_override = mat(kind)
	mi.global_transform = Transform3D(Basis.looking_at(-n, Vector3.UP if absf(n.y) < 0.98 else Vector3.RIGHT) * r0, pos + n * 0.02)
	mi.set_instance_shader_parameter("tint", col)
	mi.visible = true
	var tw := create_tween()
	s.tw = tw
	tw.tween_property(mi, "scale", Vector3.ONE * r1, secs).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_method(func(a: float) -> void:
		mi.set_instance_shader_parameter("tint", Color(col.r, col.g, col.b, a)), col.a, 0.0, secs)
	tw.tween_callback(func() -> void:
		mi.visible = false)
	made.rings += 1

## one ball of fire growing to `size` across and burning away over `secs`
func fire(at: Vector3, size: float, secs: float, delay := 0.0) -> void:
	var s: Dictionary = _fi[_fi_i]
	_fi_i = (_fi_i + 1) % FIRES
	_stop(s)
	var mi: MeshInstance3D = s.mi
	mi.global_position = at
	mi.rotation = Vector3(randf() * TAU, randf() * TAU, 0.0)
	mi.scale = Vector3.ONE * size * 0.45
	mi.set_instance_shader_parameter("seed", randf())
	mi.set_instance_shader_parameter("age", 0.0)
	mi.visible = delay <= 0.0
	var tw := create_tween()
	s.tw = tw
	if delay > 0.0:
		tw.tween_interval(delay)
		tw.tween_callback(func() -> void:
			mi.visible = true)
	tw.tween_property(mi, "scale", Vector3.ONE * size, secs).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_method(func(a: float) -> void:
		mi.set_instance_shader_parameter("age", a), 0.0, 1.0, secs)
	tw.tween_callback(func() -> void:
		mi.visible = false)
	made.fires += 1

## a blast of `radius` m: three balls of fire, a ring over the ground, sparks and thrown bits
func blast(at: Vector3, radius: float) -> void:
	fire(at, radius * 0.85, 0.6)
	for i in 2:
		var off := Vector3(randf_range(-1, 1), randf_range(-0.2, 1), randf_range(-1, 1)).normalized() * radius * 0.24
		fire(at + off, radius * randf_range(0.42, 0.58), randf_range(0.42, 0.55), 0.03 + 0.04 * i)
	ring(at, Vector3.UP, Color(1.0, 0.8, 0.5, 0.85), radius * 0.15, radius * 1.1, 0.3, "wave")
	var sp := _sparks[_b_i]
	var bt := _bits[_b_i]
	_b_i = (_b_i + 1) % BURSTS
	sp.global_position = at
	sp.restart()
	bt.global_position = at
	bt.restart()
	made.blasts += 1

## (18 Dec, the review's C10) glints rising off a body as it sinks away before the respawn
func motes(at: Vector3) -> void:
	var g := _motes[_m_i]
	_m_i = (_m_i + 1) % _motes.size()
	g.global_position = at
	g.restart()
	made.motes += 1

## a stun grenade's burst: a white ring and a scatter of glints
func stun(at: Vector3, radius: float) -> void:
	ring(at, Vector3.UP, Color(1, 1, 1, 0.95), 0.3, radius * 0.55, 0.32, "wave")
	var g := _glints[_g_i]
	_g_i = (_g_i + 1) % _glints.size()
	g.global_position = at
	g.restart()
	made.stuns += 1
