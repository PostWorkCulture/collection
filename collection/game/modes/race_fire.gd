extends Node3D
## Kill Race's ON FIRE (plan_killrace.md §2 B, phase 2, 19 Dec): while a fighter is on a streak of 3 or more
## (fighter.race_fire, set by race_mode.gd), flames stream off them and trail behind as they run: drawn tongues of fire
## (the muzzle flash's flame shape, weapons/fx.gd, turned to point up) rising and burning out, with a few embers. One
## pair of emitters per fighter, made the first time they catch fire; the flames are left in the world, so a runner
## leaves a trail. Never square blocks (DESIGN §10).

const Fx := preload("res://weapons/fx.gd")
const AT := Vector3(0, 0.95, 0)   # from the feet: the flames come off the body, hips to shoulders
const BEHIND := 0.9               # m behind you in first person

var game: Node
var made := 0                     # (the checks) fighters given flames
var _on := {}                     # fighter -> [flames, embers]
var _flame_mat: StandardMaterial3D
var _ember_mat: StandardMaterial3D

func setup(g: Node) -> void:
	game = g

func _process(_dt: float) -> void:
	if game == null or game.get("race") == null:
		for f in _on:
			_show(f, false)
		return
	for f in game.fighters:
		var want: bool = bool(f.get("race_fire")) and f.alive
		if want and not _on.has(f):
			_make(f)
		if _on.has(f):
			_show(f, want)
			if want:
				var at: Vector3 = (f.global_position as Vector3) + AT
				if f.first_person():   # (your own: from behind you, so they stream off your back out of your view)
					at += Vector3(-sin(f.yaw), -0.35, -cos(f.yaw)) * BEHIND
				for q: GPUParticles3D in _on[f]:
					q.global_position = at

## how many are burning now (the checks)
func burning() -> int:
	var n := 0
	for f in _on:
		if (_on[f][0] as GPUParticles3D).emitting:
			n += 1
	return n

func _show(f: Node, on: bool) -> void:
	for q: GPUParticles3D in _on[f]:
		if q.emitting != on:
			q.emitting = on

func _make(f: Node) -> void:
	made += 1
	if _flame_mat == null:
		_flame_mat = _mat("flame", Vector2(1, -1), Vector2(0, 1))
		_ember_mat = _mat("glint", Vector2.ONE, Vector2.ZERO)
	# the flames: tongues rising off the body and burning out
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.36
	pm.direction = Vector3.UP
	pm.spread = 22.0
	pm.initial_velocity_min = 0.6
	pm.initial_velocity_max = 1.5
	pm.gravity = Vector3(0, 2.6, 0)
	pm.damping_min = 0.8
	pm.damping_max = 1.6
	pm.scale_min = 0.7
	pm.scale_max = 1.25
	pm.scale_curve = Fx._curve([Vector2(0, 0.45), Vector2(0.22, 1.0), Vector2(1, 0.0)])
	pm.color_ramp = Fx._ramp(Color(1.0, 0.92, 0.6, 1.0), Color(1.0, 0.25, 0.05, 0.0))
	var quad := QuadMesh.new()
	quad.size = Vector2(0.6, 1.0)
	quad.material = _flame_mat
	var flames := _emitter(pm, quad, 46, 0.6)
	# the embers: little sparks thrown up and left behind
	var em := ParticleProcessMaterial.new()
	em.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	em.emission_sphere_radius = 0.4
	em.direction = Vector3.UP
	em.spread = 50.0
	em.initial_velocity_min = 1.0
	em.initial_velocity_max = 2.6
	em.gravity = Vector3(0, 1.2, 0)
	em.damping_min = 1.0
	em.damping_max = 2.0
	em.scale_min = 0.4
	em.scale_max = 0.9
	em.scale_curve = Fx._curve([Vector2(0, 1.0), Vector2(1, 0.0)])
	em.color_ramp = Fx._ramp(Color(1.0, 0.85, 0.45, 1.0), Color(1.0, 0.35, 0.1, 0.0))
	var gq := QuadMesh.new()
	gq.size = Vector2(0.16, 0.16)
	gq.material = _ember_mat
	var embers := _emitter(em, gq, 14, 0.9)
	_on[f] = [flames, embers]

func _emitter(pm: ParticleProcessMaterial, mesh: Mesh, amount: int, life: float) -> GPUParticles3D:
	var q := GPUParticles3D.new()
	q.process_material = pm
	q.draw_pass_1 = mesh
	q.amount = amount
	q.lifetime = life
	q.local_coords = false   # (left where they were made: a trail behind a runner)
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	q.visibility_aabb = AABB(Vector3(-9, -3, -9), Vector3(18, 9, 18))
	q.emitting = false
	add_child(q)
	return q

func _mat(kind: String, scale: Vector2, offset: Vector2) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = Fx.tex(kind)
	m.uv1_scale = Vector3(scale.x, scale.y, 1.0)
	m.uv1_offset = Vector3(offset.x, offset.y, 0.0)
	m.disable_receive_shadows = true
	return m
