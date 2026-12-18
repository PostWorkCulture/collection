extends Node3D
## Mines and stun grenades in play (Pete, 26 Nov; numbers from the web game's lethals). CollectionGame makes one of
## these. A fighter carries at most one mine and one stun grenade, picked up from the floor.
## - Proximity mine (Q / D-pad left): laid on the floor 1.1 m in front of you, armed after 1 s (its light blinks fast
##   while arming, then once every 2 s), goes off when anyone else comes within 1.7 m (and 1.1 m up or down): 60 damage
##   at the middle, less further out, over 3.4 m, behind cover nothing. A blast nearby sets it off too. Your mines
##   go 3 s after you die.
## - Stun grenade (G / D-pad right): held, an arc shows where it will go (throw_arc.gd, from predict()); let go and it's
##   thrown along your aim, tumbling, skidding and rolling a little; bursts 0.6 s after it first lands (or 1.6 s after the throw):
##   everyone within 11 m who can see the burst is stunned for 2 s at the edge, up to 3 s right by it (a quarter speed,
##   can't attack, jump or use an item, aim knocked out; their body sways under dizzy stars; on their own screen a
##   white flash, the view reeling, ears ringing and the rest of the sound dulled: fighter.gd stun); you get 0.5 s if
##   you're caught in your own.
## Explosions are fire and grey smoke, no coloured particles (studio rules).

const GadgetModel := preload("res://gadgets/gadget_model.gd")
const Sfx := preload("res://audio/sfx.gd")
const Effects := preload("res://weapons/effects.gd")

const MINE_DMG := 60.0
const MINE_R := 3.4
const MINE_TRIGGER := 1.7
const MINE_ARM := 1.0
const MINE_AFTER_DEATH := 3.0   # (Pete, 8 Dec) your mines go this long after you die
const STUN_R := 11.0            # (Pete, 10 Dec: "Let's try 2s and increase the radius"; 8.5 from 8 Dec, the web game's 6.5 before)
const STUN_T := 2.0             # (Pete, 10 Dec; was 1 s) at the edge of its reach; your own still 0.5 s
const STUN_T_CLOSE := 3.0       # (12 Dec, Pete: "Stun still doesn't seem to have much effect?") right by the burst
const STUN_SPEED := 22.0
const STUN_GRAV := 18.0
const STUN_FUSE := 0.6
const STUN_MAX := 1.6

var game: Node = null
var mines: Array = []      # {f, pos, arm, t, mesh, led, gone (s left once its layer died, or absent)}
var stuns: Array = []      # {f, pos, vel, t, landed, rest, fuse, mesh}
var last_burst := Vector3.INF   # (the checks) where the last stun went off

func _space() -> PhysicsDirectSpaceState3D:
	return get_world_3d().direct_space_state

func _floor_under(p: Vector3) -> Variant:
	var hit := _space().intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.4, p + Vector3.DOWN * 4.0, 1))
	return hit.position if hit else null

## lay f's mine: in front of them if there's floor there and nothing in the way, else at their feet
func lay_mine(f: Node) -> bool:
	if not f.has_mine or not f.alive or f.downed:
		return false
	var fw: Vector3 = f.forward()
	var at: Vector3 = f.global_position + Vector3(fw.x, 0, fw.z).normalized() * 1.1
	var fl: Variant = _floor_under(at)
	var blocked := not _space().intersect_ray(PhysicsRayQueryParameters3D.create(f.global_position + Vector3.UP * 0.3, at + Vector3.UP * 0.3, 1)).is_empty()
	if fl == null or blocked or absf((fl as Vector3).y - f.global_position.y) > 0.6:
		fl = _floor_under(f.global_position)
	if fl == null:
		return false
	f.mines -= 1
	var mesh := GadgetModel.make("mine")
	add_child(mesh)
	mesh.global_position = fl
	mines.append({"f": f, "pos": fl, "arm": MINE_ARM, "t": 0.0, "mesh": mesh, "led": mesh.get_node("Led")})
	Sfx.play(self, "dry", fl, -6.0, 1.4, 8.0)
	return true

## where f's stun grenade starts and how fast, thrown now
func _launch(f: Node) -> Array:
	# from the throwing hand: a little right of and under the eye (so the arc shows beside the body in third person,
	# rising from the lower right in first person), unless that's inside a wall
	var dir: Vector3 = f.aim_forward()
	var eye: Vector3 = f.eye_pos()
	var from: Vector3 = eye + dir * 0.5 + f.right() * 0.3 +Vector3.DOWN * 0.15
	if not _space().intersect_ray(PhysicsRayQueryParameters3D.create(eye, from, 1)).is_empty():
		from = eye + dir * 0.3
	return [from, dir * STUN_SPEED + Vector3.UP * 3.0]

## throw f's stun grenade along their aim
func throw_stun(f: Node) -> bool:
	if not f.has_stun or not f.alive or f.downed:
		return false
	f.stuns -= 1
	var l := _launch(f)
	var from: Vector3 = l[0]
	var mesh := GadgetModel.make("stun")
	add_child(mesh)
	# drawn smoothly between physics ticks (main.gd turns interpolation off at the root), from the hand, not slid there
	mesh.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	mesh.global_position = from
	mesh.reset_physics_interpolation()
	stuns.append({"f": f, "pos": from, "vel": l[1], "t": 0.0, "landed": false, "rest": false, "fuse": STUN_FUSE, "mesh": mesh})
	Sfx.play(self, "fistwhoosh", from, -4.0, 0.8, 12.0)
	return true

## one tick of a stun grenade's flight (the throw and its preview share it, so the arc shown is the path it takes):
## gravity, bounces off walls, and on the ground it skids and rolls a little, losing speed at every touch. The fuse
## starts at the first touch of the ground. Returns the speed it hit something at (0: nothing).
func _step_stun(s: Dictionary, dt: float, space: PhysicsDirectSpaceState3D) -> float:
	if s.rest:
		return 0.0
	var vel: Vector3 = s.vel
	vel.y -= STUN_GRAV * dt
	var p: Vector3 = s.pos
	var nxt := p + vel * dt
	var hit_v := 0.0
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(p, nxt, 1))
	if hit:
		var n: Vector3 = hit.normal
		nxt = hit.position + n * 0.05
		var vn := n * vel.dot(n)
		hit_v = vn.length()
		vel = (vel - vn) * (0.42 if n.y > 0.6 else 0.5) - vn * 0.3   # (the ground grips: it lands near where the arc says)
		if n.y > 0.6:
			s.landed = true
			if vel.length() < 1.2:
				s.rest = true
				vel = Vector3.ZERO
	s.vel = vel
	s.pos = nxt
	return hit_v

## the path f's stun grenade would take if thrown now, to where it bursts: {"points": PackedVector3Array, "at": Vector3}
## (the aim arc, throw_arc.gd)
func predict(f: Node) -> Dictionary:
	var l := _launch(f)
	var s := {"pos": l[0], "vel": l[1], "landed": false, "rest": false}
	var dt := Engine.time_scale / float(Engine.physics_ticks_per_second)   # (a step's time, as the grenade will take it)
	var space := _space()
	var pts := PackedVector3Array([s.pos])
	var t := 0.0
	var fuse := STUN_FUSE
	while t < STUN_MAX:
		_step_stun(s, dt, space)
		t += dt
		if s.landed:
			fuse -= dt
			if fuse <= 0.0:
				break
		pts.append(s.pos)
		if s.rest:
			break
	return {"points": pts, "at": s.pos}

func _physics_process(dt: float) -> void:
	if game == null:
		return
	for m in mines.duplicate():
		m.t = float(m.t) + dt
		if m.has("gone"):   # its layer died: it goes after MINE_AFTER_DEATH (it can still go off till then)
			m.gone = float(m.gone) - dt
			if float(m.gone) <= 0.0:
				_fade_mine(m)
				continue
		var led: Node3D = m.led
		if float(m.arm) > 0.0:
			m.arm = float(m.arm) - dt
			led.visible = sin(float(m.t) * 30.0) > 0.0
			continue
		led.visible = fmod(float(m.t), 2.0) < 0.12
		if not game.fighting():
			continue
		for o in game.fighters:
			if o == m.f or not o.alive:
				continue
			var d: Vector3 = o.global_position - (m.pos as Vector3)
			if Vector2(d.x, d.z).length() < MINE_TRIGGER and absf(d.y) < 1.1:
				_boom_mine(m)
				break
	for s in stuns.duplicate():
		s.t = float(s.t) + dt
		var mesh: Node3D = s.mesh
		if not s.rest:
			var hit_v := _step_stun(s, dt, _space())
			if hit_v > 1.5:   # (not every touch while it rolls)
				Sfx.play(self, "dry", s.pos, -16.0 + minf(hit_v, 8.0), 1.8, 8.0)
			mesh.global_position = s.pos
			# it tumbles about the way it's going, and rolls along the ground
			var v: Vector3 = s.vel
			var ax := Vector3.UP.cross(v)
			if ax.length() > 0.05:
				mesh.global_rotate(ax.normalized(), minf(v.length() * 1.6, 16.0) * dt)
		if s.landed:
			s.fuse = float(s.fuse) - dt
		if (s.landed and float(s.fuse) <= 0.0) or float(s.t) >= STUN_MAX:
			_burst_stun(s)

## f died (collection_game._on_died): the mines they laid go MINE_AFTER_DEATH later (Pete, 8 Dec: "Proximity mines
## should disappear 3 seconds after you die"). Ones already counting down keep their time.
func owner_died(f: Node) -> void:
	for m in mines:
		if m.f == f and not m.has("gone"):
			m.gone = MINE_AFTER_DEATH

## a mine taken away quietly: it sinks and shrinks into the floor, no blast
func _fade_mine(m: Dictionary) -> void:
	mines.erase(m)
	var mesh: Node3D = m.mesh
	var tw := mesh.create_tween().set_parallel(true)
	tw.tween_property(mesh, "scale", Vector3.ONE * 0.05, 0.35).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_BACK)
	tw.tween_property(mesh, "position", mesh.position + Vector3.DOWN * 0.05, 0.35)
	tw.chain().tween_callback(mesh.queue_free)

func _boom_mine(m: Dictionary) -> void:
	mines.erase(m)
	(m.mesh as Node).queue_free()
	# ("mine": its layer gets a hit mark and the hit sound for each player it wounds, as a rocket's blast does; 16 Dec)
	explode(m.f, (m.pos as Vector3) + Vector3.UP * 0.35, MINE_DMG, MINE_R, null, "mine")

## a blast: damage to everyone in reach that it can see (full at the middle, 40% at the edge), fire, smoke, a flash;
## other mines in it go off too. skip: someone it leaves alone (a rocket's direct hit already took theirs); gun: what
## did it (a rocket: the shooter gets hit markers for the blast, and the kill card names it)
func explode(src: Node, at: Vector3, dmg: float, radius: float, skip: Node = null, gun := "") -> void:
	Sfx.play(self, "explode", at, 2.0, 1.0, 70.0)
	_fireball(at, radius)
	if game:
		game.noise.emit(at, 40.0, src)
		for o in game.fighters:
			if o.is_player and o.alive:   # your view shakes, out to four times the blast's reach (15 Dec)
				o.shake(clampf(1.15 - (o.global_position + Vector3.UP * 0.9).distance_to(at) / (radius * 4.0), 0.0, 0.9))
			if not o.alive or o == skip:
				continue
			var c: Vector3 = o.global_position + Vector3.UP * 0.9
			var d := c.distance_to(at)
			if d > radius or not _space().intersect_ray(PhysicsRayQueryParameters3D.create(at, c, 1)).is_empty():
				continue
			var amount := dmg * lerpf(1.0, 0.4, d / radius)
			var by: Node = src if is_instance_valid(src) else null
			var does: bool = o.hurtable()   # (16 Dec: no hit mark where it does nothing: a non-king, a spawn's shield)
			o.hit_from = at   # (18 Dec) flinched and thrown away from the blast, not from whoever set it off
			var fin: bool = o.take_damage(amount, by, false, gun)
			o.hit_from = Vector3.INF
			if gun != "" and by and o != by and does:
				by.dealt_hit.emit(o, roundi(amount), false, fin)
		if game.level and game.level.site:   # (the Valley) trees close by fall away from it
			game.level.site.blast(at, radius, game)
		if game.level:   # loose things in reach are thrown about
			for l in game.level.loose:
				var rb: RigidBody3D = l.body
				var off: Vector3 = rb.global_position - at
				var dl := off.length()
				if dl < radius * 1.5:
					var push := (off.normalized() + Vector3.UP * 0.6).normalized() * rb.mass * 7.0 * (1.0 - dl / (radius * 1.5))
					game.knock(rb, push, rb.global_position + Vector3.UP * float(l.h) * 0.3)
	for m in mines.duplicate():
		if (m.pos as Vector3).distance_to(at) < radius and mines.has(m):
			_boom_mine(m)

func _burst_stun(s: Dictionary) -> void:
	stuns.erase(s)
	(s.mesh as Node).queue_free()
	last_burst = s.pos
	var at: Vector3 = (s.pos as Vector3) + Vector3.UP * 0.3
	Sfx.play(self, "stun", at, 0.0, 1.0, 45.0)
	_flash(at, Color(1, 1, 1), 18.0, 0.35, 1.4)
	Effects.fx(self).stun(at, STUN_R)   # (15 Dec) a ring out over the ground and a scatter of glints
	if game == null:
		return
	game.noise.emit(at, 30.0, s.f)
	for o in game.fighters:
		if not o.alive:
			continue
		var c: Vector3 = o.global_position + Vector3.UP * 1.4
		var d := c.distance_to(at)
		if d > STUN_R or not _space().intersect_ray(PhysicsRayQueryParameters3D.create(at, c, 1)).is_empty():
			continue
		var k := 1.0 - d / STUN_R
		o.stun(0.5 if o == s.f else lerpf(STUN_T, STUN_T_CLOSE, k), k)

# ---------------------------------------------------------------- the look of a blast

## (8 Dec) a blast's flashes and smoke come from a few kept for the match and used again: made new for each blast,
## their look was built again every time (50-200 ms a blast)
const FLASHES := 6
const SMOKES := 3
var _flashes: Array = []    # {l: OmniLight3D, ball: MeshInstance3D, m: StandardMaterial3D, tw: Tween}
var _flash_i := 0
var _smokes: Array[GPUParticles3D] = []
var _smoke_i := 0

func _flash(at: Vector3, col: Color, energy: float, secs: float, size: float) -> void:
	if _flashes.is_empty():
		var sm := SphereMesh.new()
		sm.radius = 0.5
		sm.height = 1.0
		for i in FLASHES:
			var l := OmniLight3D.new()
			l.omni_range = 9.0
			l.shadow_enabled = false
			l.visible = false
			add_child(l)
			var ball := MeshInstance3D.new()
			ball.mesh = sm
			var m := StandardMaterial3D.new()
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			ball.material_override = m
			ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			ball.visible = false
			add_child(ball)
			_flashes.append({"l": l, "ball": ball, "m": m, "tw": null})
	var fl: Dictionary = _flashes[_flash_i]   # (the oldest: with 6 kept, it's long done)
	_flash_i = (_flash_i + 1) % FLASHES
	if fl.tw and (fl.tw as Tween).is_valid():
		(fl.tw as Tween).kill()
	var l: OmniLight3D = fl.l
	var ball: MeshInstance3D = fl.ball
	var m: StandardMaterial3D = fl.m
	l.light_color = col
	l.light_energy = energy
	l.global_position = at
	l.visible = true
	m.albedo_color = col
	ball.global_position = at
	ball.scale = Vector3.ONE * size * 0.4
	ball.visible = size > 0.0   # (no size: its light alone)
	var tw := create_tween().set_parallel(true)
	fl.tw = tw
	tw.tween_property(l, "light_energy", 0.0, secs)
	tw.tween_property(ball, "scale", Vector3.ONE * size * 2.0, secs)
	tw.tween_property(m, "albedo_color:a", 0.0, secs)
	tw.chain().tween_callback(func() -> void:
		l.visible = false
		ball.visible = false)

func _fireball(at: Vector3, radius: float) -> void:
	# (15 Dec) the fire is drawn: balls of flat-coloured flame that burn away in holes, a ring over the ground, sparks
	# and thrown bits (weapons/fx.gd blast()); two soft glowing balls before. Its light is still from here.
	_flash(at, Color(1.0, 0.6, 0.2), 8.0, 0.5, 0.0)
	Effects.fx(self).blast(at, radius)
	# grey smoke rolling up and out, a moment after the fire and lighter than it was (15 Dec: the fire is the show)
	if _smokes.is_empty():
		_smoke_look()
		for i in SMOKES:
			var q := GPUParticles3D.new()
			q.process_material = _smoke_pm
			q.draw_pass_1 = _smoke_mesh
			q.amount = 12
			q.lifetime = 1.5
			q.one_shot = true
			q.explosiveness = 0.9
			q.local_coords = false
			q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			q.emitting = false
			add_child(q)
			_smokes.append(q)
	var p := _smokes[_smoke_i]
	_smoke_i = (_smoke_i + 1) % SMOKES
	p.global_position = at
	create_tween().tween_callback(p.restart).set_delay(0.14)
	_after(at, radius)

## (Pete, 18 Dec, the review's G8) what a blast leaves: a scorch on the ground under it, fading after 5 s over 5 more,
## and, in the open only (open sky above), a short puff of dust rolling out. The scorch only on ground within 2 m below
## (a rocket bursting in the air leaves none), on the level, never on people, on floors, not walls (its normal fade)
const SCORCHES := 4
const SCORCH_HOLD := 5.0
const SCORCH_FADE := 5.0
var _scorches: Array[Decal] = []
var _scorch_tw: Array = []
var _scorch_i := 0
var scorches_made := 0   # (the checks)
var dusts_made := 0
func _after(at: Vector3, radius: float) -> void:
	var hit := _space().intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.2, at + Vector3.DOWN * 2.0, 1))
	var ground: Vector3 = hit.position if not hit.is_empty() else at
	if _space().intersect_ray(PhysicsRayQueryParameters3D.create(ground + Vector3.UP * 0.5, ground + Vector3.UP * 40.0, 1)).is_empty():
		Effects.blast_dust(self, ground, radius)
		dusts_made += 1
	if hit.is_empty() or (hit.normal as Vector3).y < 0.6:
		return
	if _scorches.size() < SCORCHES:
		var nd := Decal.new()
		nd.texture_albedo = Effects.scorch_texture()
		nd.cull_mask = 1   # the level only
		nd.normal_fade = 0.5
		nd.upper_fade = 0.3
		nd.lower_fade = 0.3
		add_child(nd)
		_scorches.append(nd)
		_scorch_tw.append(null)
		_scorch_i = _scorches.size() - 1
	else:
		_scorch_i = (_scorch_i + 1) % SCORCHES
	var d: Decal = _scorches[_scorch_i]
	if _scorch_tw[_scorch_i] and (_scorch_tw[_scorch_i] as Tween).is_valid():
		(_scorch_tw[_scorch_i] as Tween).kill()
	var s := radius * randf_range(0.48, 0.56)
	d.size = Vector3(s, 1.2, s)
	d.global_transform = Transform3D(Basis(Vector3.UP, randf() * TAU), hit.position as Vector3)
	d.modulate = Color(1, 1, 1, 1)
	d.visible = true
	var tw := create_tween()
	_scorch_tw[_scorch_i] = tw
	tw.tween_interval(SCORCH_HOLD)
	tw.tween_property(d, "modulate:a", 0.0, SCORCH_FADE)
	tw.tween_callback(d.hide)
	scorches_made += 1

## the smoke's particle and mesh materials, made once and kept
var _smoke_pm: ParticleProcessMaterial
var _smoke_mesh: SphereMesh
func _smoke_look() -> void:
	if _smoke_pm:
		return
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3.UP
	pm.spread = 70.0
	pm.initial_velocity_min = 2.0
	pm.initial_velocity_max = 5.0
	pm.gravity = Vector3(0, 0.8, 0)
	pm.damping_min = 1.5
	pm.damping_max = 2.5
	pm.scale_min = 1.0
	pm.scale_max = 2.4
	var curve := CurveTexture.new()
	var c := Curve.new()
	c.add_point(Vector2(0, 0.4))
	c.add_point(Vector2(1, 1.6))
	curve.curve = c
	pm.scale_curve = curve
	var grad := GradientTexture1D.new()
	var g := Gradient.new()
	g.set_color(0, Color(0.2, 0.19, 0.18, 0.7))
	g.set_color(1, Color(0.5, 0.49, 0.47, 0.0))
	grad.gradient = g
	pm.color_ramp = grad
	_smoke_pm = pm
	var sm := SphereMesh.new()
	sm.radius = 0.45
	sm.height = 0.9
	sm.radial_segments = 14
	sm.rings = 7
	var mm := StandardMaterial3D.new()
	mm.vertex_color_use_as_albedo = true
	mm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mm.roughness = 1.0
	sm.material = mm
	_smoke_mesh = sm


## start of a match: nothing left lying about
func clear_all() -> void:
	for m in mines:
		(m.mesh as Node).queue_free()
	for s in stuns:
		(s.mesh as Node).queue_free()
	mines.clear()
	stuns.clear()
	for i in _scorches.size():   # (18 Dec) no scorch from the last match
		if _scorch_tw[i] and (_scorch_tw[i] as Tween).is_valid():
			(_scorch_tw[i] as Tween).kill()
		_scorches[i].hide()
