extends Node3D
## Crossbow bolts in flight (Pete, 27 Nov: the crossbow from 1v1). CollectionGame makes one of these. A bolt flies
## at 200 m/s with a little drop (1.5 m/s²), leaves a thin green streak so you can follow it, and is silent (no noise
## for the bots to hear). It hits like the guns do: 83 damage, twice that to the head, no fall-off with range; glass
## breaks and props take the hit. Bolts that hit stick in walls, floors and people for a few seconds.

const Effects := preload("res://weapons/effects.gd")
const Weapons := preload("res://weapons/weapons.gd")

const LIFE := 2.0
const STICK := 6.0

var game: Node = null
var bolts: Array = []      # {f, pos, vel, t, mesh}
var _mat_shaft: StandardMaterial3D
var _mat_tip: StandardMaterial3D
var _mat_nock: StandardMaterial3D

func _ready() -> void:
	_mat_shaft = StandardMaterial3D.new()
	_mat_shaft.albedo_color = Color("#24272c")
	_mat_shaft.metallic = 0.4
	_mat_shaft.roughness = 0.45
	_mat_tip = StandardMaterial3D.new()
	_mat_tip.albedo_color = Color("#d5dae2")
	_mat_tip.metallic = 1.0
	_mat_tip.roughness = 0.2
	_mat_nock = StandardMaterial3D.new()
	_mat_nock.albedo_color = Color("#b8ffd0")
	_mat_nock.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

## 1v1's bolt: a thin carbon shaft, a steel broadhead and a lighted nock (it points along -Z)
func _bolt_mesh() -> Node3D:
	var b := Node3D.new()
	var shaft := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = 0.0045
	c.bottom_radius = 0.0045
	c.height = 0.42
	c.radial_segments = 6
	shaft.mesh = c
	shaft.rotation.x = PI * 0.5
	shaft.material_override = _mat_shaft
	b.add_child(shaft)
	var tip := MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 0.011
	cone.height = 0.045
	cone.radial_segments = 4
	tip.mesh = cone
	tip.rotation.x = -PI * 0.5
	tip.position.z = -0.23
	tip.material_override = _mat_tip
	b.add_child(tip)
	var nock := MeshInstance3D.new()
	var sp := SphereMesh.new()
	sp.radius = 0.007
	sp.height = 0.014
	nock.mesh = sp
	nock.position.z = 0.21
	nock.material_override = _mat_nock
	b.add_child(nock)
	return b

func fire(f: Node, from: Vector3, dir: Vector3) -> void:
	var g := Weapons.stat("crossbow")
	var mesh := _bolt_mesh()
	mesh.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON   # (5 Dec) its flight drawn between ticks
	add_child(mesh)
	mesh.global_position = from
	mesh.look_at(from + dir, Vector3.UP if absf(dir.y) < 0.99 else Vector3.RIGHT)
	mesh.reset_physics_interpolation()
	bolts.append({"f": f, "pos": from, "vel": dir * float(g.speed), "t": 0.0, "mesh": mesh})

# ---------------------------------------------------------------- rockets (Pete, 2 Dec: 1v1's launcher, 2 rockets)
## A rocket leaves at 30 m/s and speeds up to 58 (90 m/s²), flies straight (no drop), trails grey smoke and goes off on
## the first thing it touches, or after 3 s: a direct hit does 125 to that player, then the blast does up to 68 to
## everyone else in 4.5 m that it can see (gadgets.gd explode: fire, smoke, things thrown about, the shooter too).
const ROCKET_LIFE := 3.0
var rockets: Array = []     # {f, pos, vel, t, mesh}

func _rocket_mesh() -> Node3D:
	var r := Node3D.new()
	var body := StandardMaterial3D.new()
	body.albedo_color = Color("#2f3a33")
	body.metallic = 0.5
	body.roughness = 0.4
	var head := StandardMaterial3D.new()
	head.albedo_color = Color("#16171a")
	head.roughness = 0.35
	var band := StandardMaterial3D.new()
	band.albedo_color = Color("#e8b91e")
	band.roughness = 0.5
	var parts := [[0.032, 0.032, 0.34, 0.06, body], [0.0, 0.045, 0.16, -0.2, head], [0.046, 0.046, 0.03, -0.1, band], [0.045, 0.045, 0.08, -0.07, head]]
	for p in parts:
		var mi := MeshInstance3D.new()
		var c := CylinderMesh.new()
		c.top_radius = p[0]
		c.bottom_radius = p[1]
		c.height = p[2]
		c.radial_segments = 10
		mi.mesh = c
		mi.rotation.x = -PI * 0.5   # along -Z, nose first
		mi.position.z = p[3]
		mi.material_override = p[4]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		r.add_child(mi)
	for i in 4:   # tail fins
		var arm := Node3D.new()
		arm.rotation.z = i * PI * 0.5
		r.add_child(arm)
		var fin := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.004, 0.06, 0.07)
		fin.mesh = bm
		fin.material_override = body
		fin.position = Vector3(0, 0.045, 0.2)
		arm.add_child(fin)
	var flame := MeshInstance3D.new()   # the motor: a small hot glow at the tail
	var sp := SphereMesh.new()
	sp.radius = 0.035
	sp.height = 0.12
	flame.mesh = sp
	flame.position.z = 0.26
	var fm := StandardMaterial3D.new()
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.albedo_color = Color(1.0, 0.78, 0.42)
	flame.material_override = fm
	flame.name = "Flame"
	r.add_child(flame)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.7, 0.4)
	l.light_energy = 1.6
	l.omni_range = 3.0
	l.position.z = 0.35
	r.add_child(l)
	# grey smoke behind it, left hanging in the air
	var sm := CPUParticles3D.new()
	sm.local_coords = false
	sm.amount = 70
	sm.lifetime = 0.9
	sm.mesh = Effects._puff_mesh(Color(0.78, 0.78, 0.8))   # (the shared puff keeps each particle's own size: effects.gd)
	sm.direction = Vector3(0, 0, 1)
	sm.spread = 12.0
	sm.initial_velocity_min = 0.4
	sm.initial_velocity_max = 1.2
	sm.gravity = Vector3(0, 0.4, 0)
	sm.scale_amount_min = 0.5
	sm.scale_amount_max = 1.1
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0.35))
	curve.add_point(Vector2(1, 1.6))
	sm.scale_amount_curve = curve
	sm.color_ramp = Effects._fade_ramp()
	sm.position.z = 0.3
	sm.emitting = false   # (it starts once the rocket is clear of the tube: _rockets)
	sm.name = "Smoke"
	r.add_child(sm)
	return r

func fire_rocket(f: Node, from: Vector3, dir: Vector3) -> void:
	var g := Weapons.stat("rocket")
	var mesh := _rocket_mesh()
	mesh.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON   # (5 Dec) its flight drawn between ticks
	add_child(mesh)
	mesh.global_position = from
	mesh.look_at(from + dir, Vector3.UP if absf(dir.y) < 0.99 else Vector3.RIGHT)
	mesh.reset_physics_interpolation()
	rockets.append({"f": f, "pos": from, "vel": dir * float(g.speed), "t": 0.0, "mesh": mesh})

func _rockets(dt: float) -> void:
	var g := Weapons.stat("rocket")
	var space := get_world_3d().direct_space_state
	for r in rockets.duplicate():
		r.t = float(r.t) + dt
		var vel: Vector3 = r.vel
		vel = vel.normalized() * minf(float(g.max_speed), vel.length() + float(g.accel) * dt)
		var p: Vector3 = r.pos
		var nxt := p + vel * dt
		var f: Node = r.f
		var ex: Array[RID] = []
		if is_instance_valid(f) and float(r.t) < 0.25:   # (it can't hit you just as it leaves the tube)
			ex.append(f.get_rid())
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(p, nxt, 1 | 2 | 4, ex))
		var mesh: Node3D = r.mesh
		var fl := mesh.get_node_or_null("Flame") as Node3D
		if fl:
			fl.scale = Vector3(1, 1, randf_range(0.7, 1.3))
		if hit or float(r.t) > ROCKET_LIFE:
			rockets.erase(r)
			_boom(r, hit.position if hit else nxt, hit.collider if hit else null, vel.normalized(), g)
			continue
		# its smoke starts 3 m out (a tenth of a second): started in the tube, the first puffs hung in front of the
		# shooter's eye and filled the launcher's lens (found playing it, 7 Dec)
		var sm0 := mesh.get_node_or_null("Smoke") as CPUParticles3D
		if sm0 and not sm0.emitting and float(r.t) > 0.1:
			sm0.emitting = true
		r.vel = vel
		r.pos = nxt
		mesh.global_position = nxt
		mesh.look_at(nxt + vel, Vector3.UP if absf(vel.normalized().y) < 0.99 else Vector3.RIGHT)

func _boom(r: Dictionary, at: Vector3, col: Object, dir: Vector3, g: Dictionary) -> void:
	var f: Node = r.f
	var src: Node = f if is_instance_valid(f) else null
	var mesh: Node3D = r.mesh
	# the smoke stays behind to fade; the rocket itself goes
	var sm := mesh.get_node_or_null("Smoke") as CPUParticles3D
	if sm:
		sm.emitting = false
		sm.reparent(self, true)
		get_tree().create_timer(sm.lifetime + 0.1).timeout.connect(sm.queue_free)
	mesh.queue_free()
	var mul: float = float(f.shot_mul()) if src else 1.0   # (Kill Race's golden gun too)
	var skip: Node = null
	if col and col.has_method("take_damage") and col != src:
		var foe = col
		var does: bool = not foe.has_method("hurtable") or foe.hurtable()   # (16 Dec: no spray or hit mark where it does nothing)
		if does:
			Effects.hit_spray(get_parent(), at, dir, true)
		var fin: bool = foe.take_damage(float(g.direct) * mul, src, false, "rocket")
		if src and does:
			src.dealt_hit.emit(foe, roundi(float(g.direct) * mul), false, fin)
		foe.velocity += Vector3(dir.x, 0, dir.z).normalized() * 10.0 + Vector3.UP * 6.0
		skip = foe
	elif col and game and src:
		game.hit_world(col, at, -dir, dir, float(g.dmg) * mul)
	if game and game.gadgets:
		game.gadgets.explode(src, at - dir * 0.2, float(g.dmg) * mul, float(g.radius), skip, "rocket")

func _physics_process(dt: float) -> void:
	if not rockets.is_empty():
		_rockets(dt)
	var g := Weapons.stat("crossbow")
	var space := get_world_3d().direct_space_state
	for b in bolts.duplicate():
		b.t = float(b.t) + dt
		var vel: Vector3 = b.vel
		vel.y -= float(g.grav) * dt
		var p: Vector3 = b.pos
		var nxt := p + vel * dt
		var f: Node = b.f
		var ex: Array[RID] = []
		if is_instance_valid(f):
			ex.append(f.get_rid())
		var q := PhysicsRayQueryParameters3D.create(p, nxt, f.SHOT_MASK if is_instance_valid(f) else 1, ex)
		var hit := space.intersect_ray(q)
		Effects.streak(get_parent(), p, hit.position if hit else nxt, Color(0.49, 1.0, 0.6, 0.6), 0.008, 0.14)
		var mesh: Node3D = b.mesh
		if hit:
			bolts.erase(b)
			_hit(b, hit, vel.normalized(), g)
			continue
		b.vel = vel
		b.pos = nxt
		mesh.global_position = nxt
		mesh.look_at(nxt + vel, Vector3.UP if absf(vel.normalized().y) < 0.99 else Vector3.RIGHT)
		if float(b.t) > LIFE:
			bolts.erase(b)
			mesh.queue_free()

func _hit(b: Dictionary, hit: Dictionary, dir: Vector3, g: Dictionary) -> void:
	var f: Node = b.f
	var mesh: Node3D = b.mesh
	var at: Vector3 = hit.position
	var col: Object = hit.collider
	var world := get_parent()
	if col and col.has_method("take_damage") and is_instance_valid(f) and col != f:
		var foe = col
		var head: bool = f.can_headshot and (not foe.downed) and at.y - float(foe.global_position.y) > float(foe.head_from() if foe.has_method("head_from") else f.HEIGHT - f.HEAD_TOP)
		var dmg: float = float(g.dmg) * (float(g.head) if head else 1.0) * float(f.shot_mul())
		var does: bool = not foe.has_method("hurtable") or foe.hurtable()   # (16 Dec: no spray or hit mark where it does nothing)
		if does:
			Effects.hit_spray(world, at, dir)
		var fin: bool = foe.take_damage(dmg, f, head, "crossbow")
		if does:
			f.dealt_hit.emit(foe, roundi(dmg), head, fin)
		if foe.alive:   # stuck in them, moving with them
			mesh.reparent(foe as Node3D, true)
			mesh.global_position = at - dir * 0.12
			mesh.reset_physics_interpolation()
			_free_later(mesh)
		else:
			mesh.queue_free()
		return
	if game and is_instance_valid(f):
		game.hit_world(col, at, hit.normal, dir, float(g.dmg) * float(f.shot_mul()))
	if col is Node and ((col as Node).has_meta("glass") or (col as Node).has_meta("prop")):
		mesh.queue_free()   # (not in glass or a smashable prop: those break or take the hit)
		return
	mesh.global_position = at - dir * 0.12   # stuck in the wall or floor
	_free_later(mesh)

## a stuck bolt goes after STICK s. Held by a weak reference: the timer outlives the match, and a bolt freed with it
## (Quit to menu, Play again) was an error in the log when the timer went off ("Lambda capture at index 0 was freed")
func _free_later(mesh: Node) -> void:
	var w: WeakRef = weakref(mesh)
	get_tree().create_timer(STICK).timeout.connect(func() -> void:
		var m: Node = w.get_ref() as Node
		if m: m.queue_free())

## start of a match: nothing in the air
func clear_all() -> void:
	for b in bolts:
		(b.mesh as Node).queue_free()
	bolts.clear()
	for r in rockets:
		(r.mesh as Node).queue_free()
	rockets.clear()
