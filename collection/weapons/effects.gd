extends RefCounted
## Hit and gun effects (studio rules: no confetti, no coloured squares; every bit has a shape of its own).
## Hits: a red spray of droplets with a soft red mist puff. Guns: a drawn muzzle flash and a streak that flies to
## where the shot lands. Impacts: shards of the surface, its dust, a quick ring, sparks off metal and stone.
## Glass: tiny clear shards. Downed players: a faint dark-red wisp. What is used many times a second (streaks,
## flashes, rings, a blast's fire) is kept and used again by weapons/fx.gd: fx() is the one under the running scene.

const Fx := preload("res://weapons/fx.gd")

static var _cache := {}
static var _fx: Node3D

## the pooled effects, one under the running scene (so a new match starts with a new one)
static func fx(world: Node) -> Node3D:
	if is_instance_valid(_fx) and _fx.is_inside_tree():
		return _fx
	var root: Node = world
	if world.is_inside_tree() and world.get_tree().current_scene:
		root = world.get_tree().current_scene
	_fx = Fx.new()
	_fx.name = "Fx"
	root.add_child(_fx)
	return _fx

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
		dir := Vector3.UP, spread_deg := 70.0, scale := Vector2(1, 1), ramp: Gradient = null, spin := 0.0, align := false) -> void:
	var p := CPUParticles3D.new()
	# a new emitter is already emitting: it would go off where it is added, at the map's middle, before it is put in
	# its place, and a burst that comes out all at once is then spent. Off till it is placed (_burst, glass_shards, shell).
	p.emitting = false
	# (19 Dec, the fps review) no shadow: a few drops or specks a few cm across cast none you could see, and each burst
	# was drawn into the sun's two shadow maps as well, on every hit of every gunfight
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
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
	if spin > 0.0:   # shards tumble
		p.particle_flag_rotate_y = true
		p.angular_velocity_min = -spin
		p.angular_velocity_max = spin
		p.angle_min = -180.0
		p.angle_max = 180.0
	if align:   # sparks point the way they fly
		p.particle_flag_align_y = true
	p.local_coords = false
	world.add_child(p)
	p.global_position = pos
	p.emitting = true
	p.finished.connect(p.queue_free)

## red spray with a mist puff; `big` for going down. (18 Dec, the review's G3: past about 15 m a hit was hard to see,
## the drops 2 px across and lit, so dark in shade) past 12 m from the camera the drops, their spread and the puff grow
## with the distance (up to 3.5 times), keeping their size on screen, and the drops are unlit: red in sun or shade
const SPRAY_NEAR := 12.0
static func hit_spray(world: Node, pos: Vector3, dir: Vector3, big := false) -> void:
	var back := -dir if dir.length() > 0.01 else Vector3.UP
	back = (back + Vector3.UP * 0.6).normalized()
	var k := 1.0
	var cam: Camera3D = world.get_viewport().get_camera_3d() if world.is_inside_tree() else null
	if cam:
		k = clampf(cam.global_position.distance_to(pos) / SPRAY_NEAR, 1.0, 3.5)
	_burst(world, pos, _drop_mesh(0.022, Color(0.66, 0.05, 0.07), true), 16 if big else 7, 0.4, Vector2(1.5, 3.6) * sqrt(k), 14.0, back, 55.0, Vector2(0.6, 1.3) * k)
	_burst(world, pos, _puff_mesh(Color(0.77, 0.09, 0.12)), 3 if big else 2, 0.35, Vector2(0.2, 0.6) * sqrt(k), -0.5, back, 40.0, Vector2(0.22, 0.5) * (1.6 if big else 1.0) * k, _fade_ramp())

## a bullet hitting a wall or floor: a few grey dust specks
static func impact(world: Node, pos: Vector3, normal: Vector3) -> void:
	if _far(world, pos):
		return
	_burst(world, pos + normal * 0.04, _drop_mesh(0.018, Color(0.7, 0.69, 0.66)), 3, 0.3, Vector2(1.2, 2.6), 9.0, normal, 35.0)

## (19 Dec, the fps review) whether a hit is so far from the camera that its chips, specks and sparks (2-5 cm) would be
## under a pixel at 1080p (about 8 cm a pixel at 60 m): those aren't made there, the puff and the ring still are. Bots'
## fights across the map made every bit of every hit, each a node of its own. Looking through sights or a scope (a
## narrower view) the distance grows with the zoom
const IMPACT_FAR := 60.0
static func _far(world: Node, pos: Vector3) -> bool:
	var cam: Camera3D = world.get_viewport().get_camera_3d() if world.is_inside_tree() else null
	if cam == null:
		return false
	var reach := IMPACT_FAR * clampf(tan(deg_to_rad(35.0)) / tan(deg_to_rad(cam.fov * 0.5)), 1.0, 10.0)
	return cam.global_position.distance_squared_to(pos) > reach * reach

## a soft dust cloud where something heavy lands (the Valley's felled trees)
static func dust_puff(world: Node, pos: Vector3, size: float) -> void:
	_burst(world, pos, _puff_mesh(Color(0.74, 0.68, 0.58)), 7, 1.1, Vector2(0.6, 1.8), -0.3, Vector3.UP, 80.0, Vector2(0.8, 1.6) * size, _fade_ramp())

## one sliver of glass: a flat three-cornered shard, clear, seen from both sides (made once)
static func _glass_mesh() -> Mesh:
	if _cache.has("glass"):
		return _cache["glass"]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	for v: Vector3 in [Vector3(-0.03, 0, -0.012), Vector3(0.032, 0, -0.004), Vector3(-0.006, 0, 0.026)]:
		st.add_vertex(v)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.85, 0.95, 1.0, 0.55)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.05
	m.metallic = 0.3
	st.set_material(m)
	var mesh := st.commit()
	_cache["glass"] = mesh
	return mesh

## tiny clear shards falling from a broken pane
static func glass_shards(world: Node, pos: Vector3, size: Vector3) -> void:
	var p := CPUParticles3D.new()
	p.emitting = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF   # (19 Dec: as _burst)
	p.one_shot = true
	p.explosiveness = 0.9
	p.amount = 60
	p.lifetime = 1.4
	p.mesh = _glass_mesh()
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

## a bullet's streak: a soft line with a hot head that flies from the muzzle to where the shot landed (15 Dec, in
## place of the thin box that stood for 0.05 s; the hit itself is still at once). `width` is its bright middle
static func tracer(world: Node, a: Vector3, b: Vector3, col := Color(1.0, 0.9, 0.7, 0.9), width := 0.016) -> void:
	fx(world).tracer(a, b, col, width)

## a soft line from a to b that stands and fades (a crossbow bolt's trail, a piece each step)
static func streak(world: Node, a: Vector3, b: Vector3, col: Color, width: float, secs: float) -> void:
	if a.distance_to(b) < 1.5:   # (a rocket's short steps leave none)
		return
	fx(world).still(a, b, col, width, secs)

## the muzzle's flash (15 Dec): a drawn flame down the barrel and a spiky star across it, turned and sized at random
## each shot, with a quick warm light: 0.065 s, from a few kept and used again (weapons/fx.gd)
static func muzzle_flash(world: Node, pos: Vector3, dir := Vector3.ZERO, size := 1.0) -> void:
	fx(world).flash(pos, dir, size)

## a spent case flicked out of the right side of the gun (AAA phase 2): brass, tumbling, falling away
static func shell(world: Node, pos: Vector3, right: Vector3) -> void:
	var p := CPUParticles3D.new()
	p.emitting = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF   # (19 Dec: as _burst)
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

## a bullet hitting a surface: shards of it tumbling out, a puff of its dust, a quick ring on it, and sparks off
## metal and stone (15 Dec; round chips and the puff alone from AAA phase 2)
static func impact_on(world: Node, pos: Vector3, normal: Vector3, surf: String) -> void:
	var s: Dictionary = SURF.get(surf, SURF.plaster)
	var at := pos + normal * 0.03
	var heavy := surf == "wood" or surf == "dirt"
	var far := _far(world, pos)
	if not far:
		_burst(world, at, Fx.shard_mesh(0.055 if heavy else 0.045, s.chip), 6 if heavy else 5, 0.5, Vector2(1.6, 3.8), 11.0, normal, 42.0, Vector2(0.5, 1.3),
			null, 720.0)
	_burst(world, at, _puff_mesh(s.dust), 2, 0.5, Vector2(0.3, 0.8), -0.2, normal, 30.0, Vector2(0.18, 0.32) * float(s.puff), _fade_ramp())
	if surf == "leaves":
		return
	fx(world).ring(pos, normal, Color(1.0, 0.94, 0.82, 0.55), 0.03, 0.15 if heavy else 0.19, 0.13)
	if (surf == "metal" or surf == "stone") and not far:
		_burst(world, at, Fx.spark_mesh(), 5 if surf == "metal" else 3, 0.22, Vector2(3.5, 8.0), 12.0, normal, 50.0, Vector2(0.22, 0.5), _spark_ramp(),
			0.0, true)

static func _spark_ramp() -> Gradient:
	if _cache.has("spark_ramp"):
		return _cache["spark_ramp"]
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 0.5, 0.2, 0.0))
	_cache["spark_ramp"] = g
	return g

## a dark soft-edged mark for bullet holes
## (Pete, 18 Dec, the review's G8) a blast's scorch on the ground: a soft dark patch with a ragged edge and darker
## streaks thrown out from the middle, made once (gadgets.gd puts it down and fades it)
static func scorch_texture() -> Texture2D:
	if _cache.has("scorch"):
		return _cache["scorch"]
	var n := 128
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var v := Vector2(x + 0.5 - n * 0.5, y + 0.5 - n * 0.5)
			var d := v.length() / (n * 0.5)
			var an := atan2(v.y, v.x)
			var edge := 0.7 + 0.07 * sin(an * 5.0 + 1.3) + 0.05 * sin(an * 11.0) + 0.03 * sin(an * 23.0 + 0.4)
			var streak := pow(maxf(0.0, sin(an * 9.0 + 2.0 * sin(an * 3.0))), 6.0) * 0.22
			var a := clampf((edge + streak - d) * 4.0, 0.0, 1.0)
			a *= 0.55 + 0.35 * clampf(1.0 - d * 1.4, 0.0, 1.0)   # darkest in the middle
			var c := lerpf(0.06, 0.13, clampf(d, 0.0, 1.0))
			img.set_pixel(x, y, Color(c, c * 0.88, c * 0.78, a))
	img.generate_mipmaps()
	var t := ImageTexture.create_from_image(img)
	_cache["scorch"] = t
	return t

## (Pete, 18 Dec, the review's G8) after a blast in the open: a short puff of dust, three soft clouds rolling out over
## the ground for 1.4 s (the fire and smoke were gone in 0.6 and 1.5 s, leaving nothing)
static func blast_dust(world: Node, pos: Vector3, radius: float) -> void:
	_burst(world, pos + Vector3.UP * 0.3, _puff_mesh(Color(0.72, 0.66, 0.57)), 3, 1.4, Vector2(1.0, 2.4), -0.2, Vector3.UP, 85.0, Vector2(1.0, 1.6) * radius * 0.3, _fade_ramp())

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
