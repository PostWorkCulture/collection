extends Node3D
## Hide & Seek's thrown bats (Pete, 11 Dec: "right click should throw the bat so easier to get people running away but
## then it should glow for you to automatically picking it up again before people able to use it again (ensure it's not
## too easy to hit someone throwing it)"). hide_mode.gd makes one of these and ticks it.
## - A seeker's right click (a bot's, at a hider in sight): the bat leaves the hand along the aim at SPEED, end over end,
##   dropping under GRAV, so a long throw has to go high and lead a runner. It catches only with the bat itself (a thin
##   line, no wider hit box, no help with the aim): the first hider it strikes before it touches anything else.
## - Then it drops where it hit, lies there glowing gold, and only its thrower can have it back, by walking over it;
##   till then they have nothing to swing or throw. Left BACK_T (or lost off the map) it comes back to their hands.

const WeaponModel := preload("res://weapons/weapon_model.gd")
const Sfx := preload("res://audio/sfx.gd")

const SPEED := 20.0          # m/s off the hand
const GRAV := 9.0            # it drops 1.1 m over 10 m (0.5 s), 2.5 m over 15 m
const SPIN := 14.0           # end over end, radians a second
const TAKE_R := 1.3          # its thrower walks this close and has it back
const BACK_T := 15.0         # not picked up by then, it comes back by itself
const GLOW := Color(1.0, 0.78, 0.3)
const WORLD := 1
const BODIES := 2 | 4        # fighter.gd LAYER_BODY | LAYER_DOWNED

var hs: Node                 # hide_mode.gd
var bats: Array = []         # {f, pos, vel, t, state ("fly", "drop", "rest"), mesh, light, glow}
# (the checks)
var thrown := 0
var throw_catches := 0
var taken_back := 0
var came_back := 0

func _space() -> PhysicsDirectSpaceState3D:
	return get_world_3d().direct_space_state

## whether f can throw now: a seeker in the hunt, bat in hand, on their feet and free to swing
func can_throw(f: Node) -> bool:
	return hs.can_swing(f) and f.has_bat and f.can_attack() and f.fire_t <= 0.0

## the bat f threw, still out (or null)
func bat_of(f: Node) -> Variant:
	for b in bats:
		if b.f == f:
			return b
	return null

## where f's bat lies, once it's come down (Vector3.INF while it's in their hands or still flying): for the bots to fetch
func bat_down(f: Node) -> Vector3:
	var b: Variant = bat_of(f)
	if b == null or String((b as Dictionary).state) == "fly":
		return Vector3.INF
	return (b as Dictionary).pos

## f throws their bat along dir (their aim if not given): the hand's whoosh, the swing, and it's off
func throw(f: Node, dir := Vector3.ZERO) -> bool:
	if not can_throw(f):
		return false
	if dir == Vector3.ZERO:
		dir = f.aim_direction()
	dir = dir.normalized()
	var eye: Vector3 = f.eye_pos()
	# from the throwing hand, a little right of and under the eye, sent to cross the line of the aim 12 m out
	var from: Vector3 = eye + dir * 0.55 + f.right() * 0.25 + Vector3.DOWN * 0.12
	if not _space().intersect_ray(PhysicsRayQueryParameters3D.create(eye, from, WORLD)).is_empty():
		from = eye + dir * 0.3
	dir = (eye + dir * 12.0 - from).normalized()
	var skin: String = f.bat_skin
	f.has_bat = false
	f.fire_t = 0.5
	f.swing_t = f.SWING
	if f.model:
		f.model.attack("bat", false)
	f._refresh_weapon_models()
	var root := Node3D.new()
	root.name = "ThrownBat"
	var m := WeaponModel.make("bat", skin)
	var inner: Node3D = m.get_node_or_null("Bat")
	if inner:   # (straight along the root's +Y, its middle on the root, so it turns about its middle)
		inner.rotation = Vector3.ZERO
		inner.position = Vector3(0, -0.38 * WeaponModel.BAT_LEN, 0)
	root.add_child(m)
	add_child(root)
	root.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	root.global_position = from
	# pointing along the throw, tipped back, as it leaves the hand
	root.global_basis = Basis.looking_at(dir, Vector3.UP) * Basis(Vector3.RIGHT, -0.6)
	root.reset_physics_interpolation()
	bats.append({"f": f, "pos": from, "vel": dir * SPEED, "t": 0.0, "state": "fly", "mesh": root, "light": null, "glow": null})
	thrown += 1
	Sfx.play(self, "batswing", from, -2.0, 0.8, 16.0, 0.05)
	if hs.game:
		hs.game.make_noise(f.global_position, 12.0, f)
	return true

## every tick of the hunt (hide_mode.gd tick)
func tick(dt: float) -> void:
	for b in bats.duplicate():
		b.t = float(b.t) + dt
		var f: Node = b.f
		if not is_instance_valid(f) or not hs.is_seeker(f):
			_drop(b)
			continue
		match String(b.state):
			"fly":
				_fly(b, dt)
			"drop":
				_fall(b, dt)
			"rest":
				_glow_tick(b)
		var p: Vector3 = b.pos
		if f.alive and not f.downed and String(b.state) != "fly" and _near(f, p):
			_give_back(b, true)
		elif float(b.t) > BACK_T or p.y < -40.0:
			_give_back(b, false)

func _near(f: Node, p: Vector3) -> bool:
	var d: Vector3 = p - f.global_position
	return Vector2(d.x, d.z).length() < TAKE_R and d.y > -0.8 and d.y < 2.0

## in the air: it turns end over end and drops; the first thing it meets ends the throw (a hider it meets is caught)
func _fly(b: Dictionary, dt: float) -> void:
	var vel: Vector3 = b.vel
	vel.y -= GRAV * dt
	var p: Vector3 = b.pos
	var nxt := p + vel * dt
	var f: Node = b.f
	var q := PhysicsRayQueryParameters3D.create(p, nxt, WORLD | BODIES, [f.get_rid()])
	var hit := _space().intersect_ray(q)
	var root: Node3D = b.mesh
	if hit:
		var col: Object = hit.collider
		var at: Vector3 = hit.position
		if col != null and col.has_method("take_damage"):
			if hs.catchable(f, col):
				throw_catches += 1
				hs.catch(col, f)
			Sfx.play(self, "fisthit", at, -6.0, 1.2, 14.0)
			# off them and down at their feet
			b.vel = Vector3(-vel.x, 0.0, -vel.z).normalized() * 1.2 + Vector3.UP * 1.5
		else:
			var n: Vector3 = hit.normal
			Sfx.play(self, "dry", at, -4.0, 0.7, 12.0)
			b.vel = (vel - n * 2.0 * vel.dot(n)) * 0.18
			at += n * 0.06
		b.pos = at
		b.state = "drop"
		root.global_position = at
		return
	b.vel = vel
	b.pos = nxt
	root.global_position = nxt
	var ax := vel.cross(Vector3.UP)
	if ax.length() > 0.01:
		root.global_rotate(ax.normalized(), -SPIN * dt)

## falling to the floor after a hit, then lying flat, glowing
func _fall(b: Dictionary, dt: float) -> void:
	var vel: Vector3 = b.vel
	vel.y -= 18.0 * dt
	var p: Vector3 = b.pos
	var nxt := p + vel * dt
	var hit := _space().intersect_ray(PhysicsRayQueryParameters3D.create(p, nxt, WORLD))
	var root: Node3D = b.mesh
	if hit:
		var n: Vector3 = hit.normal
		if n.y > 0.55:   # the floor: down flat, turned the way it was going
			var at: Vector3 = hit.position
			var yaw := atan2(vel.x, vel.z) if Vector2(vel.x, vel.z).length() > 0.05 else randf() * TAU
			b.pos = at
			b.state = "rest"
			root.global_basis = Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, PI * 0.5)
			root.global_position = at + Vector3.UP * 0.045
			_light_up(b)
			Sfx.play(self, "dry", at, -8.0, 0.6, 10.0)
			return
		vel = (vel - n * 2.0 * vel.dot(n)) * 0.3
		nxt = hit.position + n * 0.05
	b.vel = vel
	b.pos = nxt
	root.global_position = nxt
	root.global_rotate(Vector3.RIGHT.rotated(Vector3.UP, randf()), 6.0 * dt)

## lying down: a gold glow over it (a second, brighter skin drawn on top) and a small warm light round it, pulsing
func _light_up(b: Dictionary) -> void:
	var root: Node3D = b.mesh
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(GLOW, 0.5)
	mat.grow = true
	mat.grow_amount = 0.012
	mat.cull_mode = BaseMaterial3D.CULL_FRONT   # (the grown shell's inside: a halo round it, not a coat over it)
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).material_overlay = mat
	var l := OmniLight3D.new()
	l.light_color = GLOW
	l.omni_range = 2.4
	l.light_energy = 0.9
	l.shadow_enabled = false
	add_child(l)
	l.global_position = (b.pos as Vector3) + Vector3.UP * 0.35
	b.glow = mat
	b.light = l

func _glow_tick(b: Dictionary) -> void:
	var k := 0.5 + 0.5 * sin(float(b.t) * 5.0)
	if b.glow:
		(b.glow as StandardMaterial3D).albedo_color = Color(GLOW, 0.3 + 0.45 * k)
	if b.light:
		(b.light as OmniLight3D).light_energy = 0.6 + 0.7 * k

## back in the thrower's hands: walked over (picked) or left too long (it just comes back)
func _give_back(b: Dictionary, picked: bool) -> void:
	var f: Node = b.f
	_drop(b)
	if not is_instance_valid(f):
		return
	if picked:
		taken_back += 1
	else:
		came_back += 1
	if hs.is_seeker(f):
		f.has_bat = true
		f.slot = "melee"
		f._refresh_weapon_models()
		Sfx.play(self, "pick_bat", f.global_position + Vector3.UP, -4.0, 1.0, 10.0)

func _drop(b: Dictionary) -> void:
	bats.erase(b)
	if is_instance_valid(b.mesh):
		(b.mesh as Node).queue_free()
	if b.light and is_instance_valid(b.light):
		(b.light as Node).queue_free()

## a new round (or the match's end): every bat out goes, its thrower's back in hand by _next_round's kit
func clear() -> void:
	for b in bats.duplicate():
		_drop(b)
