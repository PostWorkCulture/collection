extends Node3D
## The Valley's waterfall (Pete, 4 Dec: "Improve the waterfall dramatically so it matches the new water we have with
## crashing splash, bubbles and steam as it drops to the bottom"). valley_features.gd finds 1v1's three falling sheets
## and its foam disc in the export and hands them over.
## - The fall itself: 1v1's sheets keep their shape and take valley_fall.gdshader in place of their streak pictures:
##   river-blue water tipping over the lip and tearing into white as it speeds up, white curtains and loose strands
##   in front of it.
## - Where it lands: white water thrown up in bursts along the foot, drops flung out of it on their arcs, and mist
##   boiling up and drifting off down the river, with a thin veil hanging in front of the fall the whole way up.
## - On the water (valley_water.gdshader, told where by set_fall): boiling white under it, torn foam streaming away,
##   bubbles coming up and going beyond that, and the surface heaving. 1v1's flat foam disc is hidden.
## The puffs and drops are valley_spray.gd's (its meshes); these are ordinary particle systems as the fall stays put.
## The fall faces +z (the river runs away from the cliff that way).

const SHADER := preload("res://level/valley_fall.gdshader")
const Sfx := preload("res://audio/sfx.gd")
const FogPocket := preload("res://level/fog_pocket.gd")
const REACH := 9.5            # metres its foam and bubbles reach over the water
const RATES := [1.0, 1.1, 1.22]

var sheets := 0               # (the checks) 1v1's sheets redrawn
var emitters := 0
var foot := Vector3.ZERO      # the middle of the line it lands on
var half := 0.0               # half its width there
var top := 0.0                # the lip's height
var mist: FogVolume           # the mist bank round its foot (fog_pocket.gd)
var roar: AudioStreamPlayer3D # its sound (7 Dec)

func build(water: Node3D, spray: Node3D, meshes: Array, pool_foam: MeshInstance3D) -> void:
	name = "Fall"
	if water == null or water.surface == null or spray == null or spray.drops == null or meshes.is_empty():
		return
	var box := AABB()
	var low := 0.0
	var low_n := 0
	for k in meshes.size():
		var mi: MeshInstance3D = meshes[k]
		var ab: AABB = mi.global_transform * mi.get_aabb()
		box = ab if k == 0 else box.merge(ab)
	for m in meshes:   # where the sheets' bottom edges are
		var mi: MeshInstance3D = m
		for v in mi.mesh.get_faces():
			var p: Vector3 = mi.global_transform * v
			if p.y < box.position.y + 0.4:
				low += p.z
				low_n += 1
	top = box.end.y
	half = box.size.x * 0.5
	foot = Vector3(box.get_center().x, water.level_y, low / low_n if low_n > 0 else box.end.z)
	for k in meshes.size():   # (back to front, as valley_features.gd sorted them)
		var mi: MeshInstance3D = meshes[k]
		var ab: AABB = mi.global_transform * mi.get_aabb()
		var m := ShaderMaterial.new()
		m.shader = SHADER
		m.render_priority = k
		m.set_shader_parameter("top_y", top)
		m.set_shader_parameter("bottom_y", water.level_y)
		m.set_shader_parameter("mid_x", foot.x)
		m.set_shader_parameter("half_w", ab.size.x * 0.5)
		m.set_shader_parameter("layer", float(mini(k, 2)))
		m.set_shader_parameter("rate", RATES[mini(k, 2)])
		mi.material_override = m
		sheets += 1
	if pool_foam:
		pool_foam.visible = false
	water.set_fall(foot.x, foot.z, half - 0.5, REACH)
	# (7 Dec, Pete: "sound effects missing") its roar, from the foot where it lands, heard across the pool and down the river
	roar = Sfx.looping(self, "waterfall", -4.0, 42.0)
	if roar:
		roar.position = foot + Vector3(0, 1.5, 0)
		roar.autoplay = true   # (once it's in the world: this may be built before)
		if roar.is_inside_tree():
			roar.play()

	# white water thrown up where it lands
	var pm := _process_mat(Vector3(half - 0.6, 0.15, 0.7), Vector3(0, 1, 0.45), 36.0, 3.0, 7.4, Vector3(0, -9.8, 0), 0.5, 1.3)
	_emitter(pm, spray.puff_mesh(1.8, 1.0, 0.4, 0.45, Color(0.7, 0.86, 0.98)), 110, 0.95, foot + Vector3(0, 0.15, 0.25), GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD)
	# drops flung out of it
	pm = _process_mat(Vector3(half - 0.4, 0.1, 0.6), Vector3(0, 1, 0.6), 50.0, 3.0, 8.2, Vector3(0, -9.8, 0), 0.7, 1.6)
	_emitter(pm, spray.drop_mesh(0.034, 4.5), 240, 1.25, foot + Vector3(0, 0.1, 0.35), GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD_Y_TO_VELOCITY)
	# mist boiling up and drifting off down the river
	pm = _process_mat(Vector3(half + 0.4, 0.9, 1.6), Vector3(0, 1, 0.55), 32.0, 0.5, 1.6, Vector3(0, 0.14, 0.22), 2.6, 4.8)
	pm.damping_min = 0.25
	pm.damping_max = 0.6
	_emitter(pm, spray.puff_mesh(1.7, 0.14, 0.35), 24, 5.5, foot + Vector3(0, 1.1, 0.9), GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD)
	# and a thin veil of it dragged down in front of the fall
	var tall := (top - foot.y) * 0.5
	pm = _process_mat(Vector3(half - 0.5, tall * 0.8, 0.5), Vector3(0, -1, 0.25), 20.0, 1.0, 2.6, Vector3(0, -0.6, 0.1), 2.6, 4.6)
	_emitter(pm, spray.puff_mesh(1.6, 0.07, 0.3), 16, 3.2, Vector3(foot.x, foot.y + tall, foot.z + 0.7), GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD)
	# (5 Dec) a bank of mist round the foot, low on the water, rising and carried off downstream (fog_pocket.gd), so
	# the puffs above sit in a haze instead of on clear air
	mist = FogPocket.make(self, foot + Vector3(0, 2.0, 2.6), Vector3(half * 2.0 + 5.0, 4.5, 9.0), RenderingServer.FOG_VOLUME_SHAPE_ELLIPSOID,
		{"density": 0.1, "albedo": Color(0.93, 0.97, 1.0), "scale": 0.3, "drift": Vector3(0.0, 0.35, 0.6),
		"low": 0.65, "edge": 1.4, "breakup": 0.7})

func _process_mat(box: Vector3, dir: Vector3, spread: float, v0: float, v1: float, grav: Vector3, s0: float, s1: float) -> ParticleProcessMaterial:
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = box
	pm.direction = dir.normalized()
	pm.spread = spread
	pm.initial_velocity_min = v0
	pm.initial_velocity_max = v1
	pm.gravity = grav
	pm.scale_min = s0
	pm.scale_max = s1
	pm.angle_min = -180.0   # (the puffs' own random number: each a different shape)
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
	g.visibility_aabb = AABB(Vector3(-half - 8.0, -3.0, -6.0), Vector3(half * 2.0 + 16.0, top + 10.0, 22.0))
	add_child(g)
	emitters += 1
	return g
