extends RefCounted
## Hit and gun effects, kept small and quick (studio rules: no confetti, no coloured squares, no big sparks).
## Hits: a red spray of droplets with a soft red mist puff. Guns: a brief muzzle flash and a thin warm-white streak.
## Impacts: a few grey dust specks. Glass: tiny clear shards. Downed players: a faint dark-red wisp.

static var _cache := {}

static func _drop_mesh(r: float, col: Color, unshaded := false) -> Mesh:
	var key := "d%.3f%s%s" % [r, col.to_html(), unshaded]
	if _cache.has(key):
		return _cache[key]
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	sm.radial_segments = 6
	sm.rings = 3
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = 0.3
	m.vertex_color_use_as_albedo = true
	if unshaded:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.material = m
	_cache[key] = sm
	return sm

static func _puff_mesh(col: Color) -> Mesh:
	var key := "p" + col.to_html()
	if _cache.has(key):
		return _cache[key]
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true    # without it every puff is drawn 1 m wide, whatever size it was given
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = _soft_dot()
	m.albedo_color = col
	q.material = m
	_cache[key] = q
	return q

static func _soft_dot() -> Texture2D:
	if _cache.has("dot"):
		return _cache["dot"]
	var n := 32
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var d := Vector2(x + 0.5 - n * 0.5, y + 0.5 - n * 0.5).length() / (n * 0.5)
			var a := clampf(1.0 - d, 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, a * a))
	var t := ImageTexture.create_from_image(img)
	_cache["dot"] = t
	return t

static func _fade_ramp() -> Gradient:
	if _cache.has("ramp"):
		return _cache["ramp"]
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 0.55))
	g.set_color(1, Color(1, 1, 1, 0.0))
	_cache["ramp"] = g
	return g

static func _burst(world: Node, pos: Vector3, mesh: Mesh, amount: int, life: float, speed: Vector2, grav: float,
		dir := Vector3.UP, spread_deg := 70.0, scale := Vector2(1, 1), ramp: Gradient = null) -> void:
	var p := CPUParticles3D.new()
	# a new emitter is already emitting: it would go off where it is added, at the map's middle, before it is put in
	# its place, and a burst that comes out all at once is then spent. Off till it is placed (_burst, glass_shards, shell).
	p.emitting = false
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = amount
	p.lifetime = life
	p.mesh = mesh
	p.direction = dir
	p.spread = spread_deg
	p.initial_velocity_min = speed.x
	p.initial_velocity_max = speed.y
	p.gravity = Vector3(0, -grav, 0)
	p.damping_min = 1.0
	p.damping_max = 2.0
	p.scale_amount_min = scale.x
	p.scale_amount_max = scale.y
	if ramp:
		p.color_ramp = ramp
	p.local_coords = false
	world.add_child(p)
	p.global_position = pos
	p.emitting = true
	p.finished.connect(p.queue_free)

## red spray with a mist puff; `big` for going down
static func hit_spray(world: Node, pos: Vector3, dir: Vector3, big := false) -> void:
	var back := -dir if dir.length() > 0.01 else Vector3.UP
	back = (back + Vector3.UP * 0.6).normalized()
	_burst(world, pos, _drop_mesh(0.022, Color(0.62, 0.04, 0.06)), 16 if big else 7, 0.4, Vector2(1.5, 3.6), 14.0, back, 55.0, Vector2(0.6, 1.3))
	_burst(world, pos, _puff_mesh(Color(0.77, 0.09, 0.12)), 3 if big else 2, 0.35, Vector2(0.2, 0.6), -0.5, back, 40.0, Vector2(0.22, 0.5) * (1.6 if big else 1.0), _fade_ramp())

## a bullet hitting a wall or floor: a few grey dust specks
static func impact(world: Node, pos: Vector3, normal: Vector3) -> void:
	_burst(world, pos + normal * 0.04, _drop_mesh(0.018, Color(0.7, 0.69, 0.66)), 3, 0.3, Vector2(1.2, 2.6), 9.0, normal, 35.0)

## a soft dust cloud where something heavy lands (the Valley's felled trees)
static func dust_puff(world: Node, pos: Vector3, size: float) -> void:
	_burst(world, pos, _puff_mesh(Color(0.74, 0.68, 0.58)), 7, 1.1, Vector2(0.6, 1.8), -0.3, Vector3.UP, 80.0, Vector2(0.8, 1.6) * size, _fade_ramp())

## tiny clear shards falling from a broken pane
static func glass_shards(world: Node, pos: Vector3, size: Vector3) -> void:
	var p := CPUParticles3D.new()
	p.emitting = false
	p.one_shot = true
	p.explosiveness = 0.9
	p.amount = 60
	p.lifetime = 1.4
	var bm := BoxMesh.new()
	bm.size = Vector3(0.05, 0.004, 0.035)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.85, 0.95, 1.0, 0.55)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.05
	m.metallic = 0.3
	bm.material = m
	p.mesh = bm
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = size * 0.5
	p.direction = Vector3.UP
	p.spread = 90.0
	p.initial_velocity_min = 0.5
	p.initial_velocity_max = 2.5
	p.gravity = Vector3(0, -20, 0)
	p.angular_velocity_min = -400
	p.angular_velocity_max = 400
	p.local_coords = false
	world.add_child(p)
	p.global_position = pos
	p.emitting = true
	p.finished.connect(p.queue_free)

## a faint wisp of dark red rising off a downed player (never green)
static func downed_wisp(world: Node, pos: Vector3) -> void:
	_burst(world, pos, _puff_mesh(Color(0.45, 0.06, 0.09)), 1, 0.8, Vector2(0.2, 0.4), -0.5, Vector3.UP, 15.0, Vector2(0.25, 0.4), _fade_ramp())

## a short thin warm-white streak leaving the muzzle (not a beam to the target), gone in 0.05 s
static func tracer(world: Node, a: Vector3, b: Vector3, col := Color(1.0, 0.97, 0.9, 0.7), width := 0.013) -> void:
	var L := a.distance_to(b)
	if L < 1.5:
		return
	var d := (b - a) / L
	var start := a + d * minf(1.2, L * 0.15)
	var len := minf(L - minf(1.2, L * 0.15), 7.0)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(width, width, len)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = col
	bm.material = m
	mi.mesh = bm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(mi)
	mi.look_at_from_position(start + d * len * 0.5, b, Vector3.UP if absf(d.y) < 0.99 else Vector3.RIGHT)
	var tw := mi.create_tween()
	tw.tween_property(m, "albedo_color:a", 0.0, 0.05)
	tw.tween_callback(mi.queue_free)

## a brief warm flash at the muzzle: a small light, a bright core and (given the barrel's direction) a short
## four-point flash along it, turned at random each shot, 0.05 s (AAA phase 2)
static func muzzle_flash(world: Node, pos: Vector3, dir := Vector3.ZERO, size := 1.0) -> void:
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.8, 0.52)
	l.light_energy = randf_range(1.8, 2.8)
	l.omni_range = 4.0
	l.shadow_enabled = false
	world.add_child(l)
	l.global_position = pos + dir * 0.05
	var core := MeshInstance3D.new()
	core.mesh = _drop_mesh(0.03, Color(1.0, 0.9, 0.7), true)
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(core)
	core.global_position = pos
	core.scale = Vector3.ONE * size
	var tw := l.create_tween()
	if dir.length() > 0.1:
		var star := MeshInstance3D.new()
		star.mesh = _flash_mesh()
		star.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		world.add_child(star)
		var d := dir.normalized()
		star.global_position = pos
		star.look_at(pos + d, Vector3.UP if absf(d.y) < 0.98 else Vector3.RIGHT)
		star.rotate_object_local(Vector3.FORWARD, randf() * TAU)
		star.scale = Vector3.ONE * randf_range(0.8, 1.25) * size
		tw.tween_interval(0.035)
		tw.tween_callback(star.queue_free)
		tw.tween_interval(0.015)
	else:
		tw.tween_interval(0.05)
	tw.tween_callback(l.queue_free)
	tw.tween_callback(core.queue_free)

## the flash: two crossed soft quads along the barrel (-z) and one facing out of it, warm and additive
static func _flash_mesh() -> Mesh:
	if _cache.has("flash"):
		return _cache["flash"]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_texture = _soft_dot()
	m.albedo_color = Color(1.0, 0.78, 0.45, 0.9)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var quad := func(a: Vector3, b: Vector3, c: Vector3, dd: Vector3) -> void:
		for p in [[a, Vector2(0, 0)], [b, Vector2(1, 0)], [c, Vector2(1, 1)], [a, Vector2(0, 0)], [c, Vector2(1, 1)], [dd, Vector2(0, 1)]]:
			st.set_uv(p[1])
			st.add_vertex(p[0])
	var w := 0.05
	var length := 0.2
	quad.call(Vector3(-w, 0, 0.02), Vector3(w, 0, 0.02), Vector3(w, 0, -length), Vector3(-w, 0, -length))
	quad.call(Vector3(0, -w, 0.02), Vector3(0, w, 0.02), Vector3(0, w, -length), Vector3(0, -w, -length))
	var r := 0.07
	quad.call(Vector3(-r, -r, -0.01), Vector3(r, -r, -0.01), Vector3(r, r, -0.01), Vector3(-r, r, -0.01))
	st.set_material(m)
	var mesh := st.commit()
	_cache["flash"] = mesh
	return mesh

## a spent case flicked out of the right side of the gun (AAA phase 2): brass, tumbling, falling away
static func shell(world: Node, pos: Vector3, right: Vector3) -> void:
	var p := CPUParticles3D.new()
	p.emitting = false
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = 1
	p.lifetime = 0.7
	if not _cache.has("shell"):
		var cm := CylinderMesh.new()
		cm.top_radius = 0.0045
		cm.bottom_radius = 0.0045
		cm.height = 0.019
		cm.radial_segments = 6
		cm.rings = 1
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.86, 0.66, 0.3)
		m.metallic = 0.9
		m.roughness = 0.3
		cm.material = m
		_cache["shell"] = cm
	p.mesh = _cache["shell"]
	p.direction = (right + Vector3.UP * 0.8).normalized()
	p.spread = 18.0
	p.initial_velocity_min = 2.2
	p.initial_velocity_max = 3.2
	p.gravity = Vector3(0, -11.0, 0)
	p.angular_velocity_min = -720.0
	p.angular_velocity_max = 720.0
	p.particle_flag_rotate_y = true
	p.local_coords = false
	world.add_child(p)
	p.global_position = pos
	p.emitting = true
	p.finished.connect(p.queue_free)

## what a bullet hit, for its impact (collection_game.gd surface_of): plaster, stone, wood, dirt, metal, leaves
const SURF := {
	"plaster": {"dust": Color(0.86, 0.84, 0.8), "chip": Color(0.8, 0.78, 0.74), "puff": 1.0, "hole": Color(0.16, 0.15, 0.14, 0.85)},
	"stone": {"dust": Color(0.72, 0.71, 0.68), "chip": Color(0.55, 0.55, 0.53), "puff": 0.8, "hole": Color(0.2, 0.2, 0.2, 0.8)},
	"wood": {"dust": Color(0.7, 0.58, 0.42), "chip": Color(0.62, 0.45, 0.28), "puff": 0.55, "hole": Color(0.14, 0.09, 0.05, 0.9)},
	"dirt": {"dust": Color(0.55, 0.45, 0.32), "chip": Color(0.4, 0.31, 0.2), "puff": 1.2, "hole": Color(0.12, 0.09, 0.06, 0.75)},
	"metal": {"dust": Color(0.45, 0.45, 0.47), "chip": Color(0.3, 0.3, 0.32), "puff": 0.4, "hole": Color(0.1, 0.1, 0.11, 0.9)},
	"leaves": {"dust": Color(0.5, 0.56, 0.38), "chip": Color(0.3, 0.42, 0.2), "puff": 0.5, "hole": Color(0, 0, 0, 0)},
}

## a bullet hitting a surface (AAA phase 2): chips of the surface flying out off it and a puff of its dust
static func impact_on(world: Node, pos: Vector3, normal: Vector3, surf: String) -> void:
	var s: Dictionary = SURF.get(surf, SURF.plaster)
	var at := pos + normal * 0.03
	var heavy := surf == "wood" or surf == "dirt"
	_burst(world, at, _drop_mesh(0.016 if not heavy else 0.02, s.chip), 5 if heavy else 4, 0.45, Vector2(1.5, 3.4), 10.0, normal, 40.0, Vector2(0.6, 1.3))
	_burst(world, at, _puff_mesh(s.dust), 2, 0.5, Vector2(0.3, 0.8), -0.2, normal, 30.0, Vector2(0.18, 0.32) * float(s.puff), _fade_ramp())

## a dark soft-edged mark for bullet holes
static func hole_texture() -> Texture2D:
	if _cache.has("hole"):
		return _cache["hole"]
	var n := 64
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var v := Vector2(x + 0.5 - n * 0.5, y + 0.5 - n * 0.5)
			var d := v.length() / (n * 0.5)
			var rough := 0.08 * sin(atan2(v.y, v.x) * 7.0) + 0.05 * sin(atan2(v.y, v.x) * 13.0)
			var core := clampf((0.32 + rough * 0.5 - d) * 12.0, 0.0, 1.0)
			var ring := clampf(1.0 - d - rough, 0.0, 1.0) * 0.45
			var a := maxf(core, ring * ring)
			var c := lerpf(0.55, 0.0, core)
			img.set_pixel(x, y, Color(c, c, c, a))
	img.generate_mipmaps()
	var t := ImageTexture.create_from_image(img)
	_cache["hole"] = t
	return t
