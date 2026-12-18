extends Node3D
## The dark studio behind character select's line-up and the win podium (AAA phase 6): a glossy floor and a wall
## behind, far under the house and on its own render layer, seen only by its own camera (with its own environment)
## and lit only by its own lights, so nothing of the Mansion (or its sun, which leaves this layer out) shows in it.
## ui/line_up.gd and ui/podium.gd build on it.

const CharacterModel := preload("res://characters/character_model.gd")
const LAYER := 1 << 19             # render layer 20: only the studio's camera and lights see it

## what a character model reads from its fighter each frame, for one standing in the studio
class Stand extends Node3D:
	var yaw := 0.0
	var pitch := 0.0
	var velocity := Vector3.ZERO
	var ads := false
	var alive := true
	var downed := false
	var crouching := false
	var on_ladder := false
	var ladder_n := Vector3.ZERO
	var ladder_rungs := 0.0
	var daze_t := 0.0     # (18 Dec: the face reads these, character_model.gd)
	var hp := 100.0
	var hp_max := 100.0
	func is_on_floor() -> bool:
		return true
	func current_weapon() -> String:
		return "fists"
	func get_rid() -> RID:
		return RID()

var cam: Camera3D

## the floor and the wall behind (wall_z), centred on x = mid, a little fill light over it all, and the camera
func _room(mid: float, wall_z: float, fill_energy: float) -> void:
	var floor_mat := StandardMaterial3D.new()
	floor_mat.albedo_color = Color(0.07, 0.07, 0.074)
	floor_mat.roughness = 0.3
	_mesh(_plane(Vector2(80, 40)), floor_mat, Vector3(mid, 0, 0), Vector3.ZERO)
	var wall_mat := StandardMaterial3D.new()
	wall_mat.albedo_color = Color(0.11, 0.105, 0.1)
	wall_mat.roughness = 0.92
	_mesh(_plane(Vector2(80, 16)), wall_mat, Vector3(mid, 8, wall_z), Vector3(PI * 0.5, 0, 0))
	var fill := OmniLight3D.new()
	fill.light_color = Color(0.78, 0.82, 0.9)
	fill.light_energy = fill_energy
	fill.omni_range = 26.0
	fill.omni_attenuation = 0.6
	fill.light_cull_mask = LAYER
	fill.layers = LAYER   # (the camera only draws lights on its layer too)
	fill.position = Vector3(mid, 5.0, 6.0)
	add_child(fill)
	cam = Camera3D.new()
	cam.fov = 36.0
	cam.near = 0.1
	cam.far = 60.0
	cam.cull_mask = LAYER
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.008, 0.008, 0.01)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.6, 0.63, 0.7)
	env.ambient_light_energy = 0.14
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.ssr_enabled = true   # the glossy floor reflects them
	env.ssr_max_steps = 48
	env.ssao_enabled = true
	env.ssao_intensity = 1.4
	env.glow_enabled = true
	env.glow_intensity = 0.1   # (16 Dec, Pete: faces were glowing; 0.35 till then)
	env.glow_bloom = 0.0
	# (Pete, 13 Dec: "tone it down") 1.5 till then: under the key light pale skin and bright hair are far over that, so
	# a whole pale character glowed and its face went soft. At 2.5 the halo round bright hair and clothes is smaller.
	# (The face's black lines no longer depend on this: they soak the glow up, characters/blink.gdshader)
	env.glow_hdr_threshold = 2.5
	env.fog_enabled = true
	env.fog_light_color = Color(0.008, 0.008, 0.01)
	env.fog_density = 0.03
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.06
	env.adjustment_brightness = clampf(float(Settings.brightness) / 100.0, 0.5, 1.5)
	cam.environment = env
	var attr := CameraAttributesPractical.new()
	attr.dof_blur_far_enabled = true
	attr.dof_blur_far_distance = 8.0
	attr.dof_blur_far_transition = 5.0
	attr.dof_blur_amount = 0.05
	cam.attributes = attr
	add_child(cam)

## a character standing at `at`, on the studio's layer: [Stand, CharacterModel], or [] if they aren't built
func _character(cid: String, at: Vector3) -> Array:
	if not CharacterModel.exists(cid):
		return []
	var s := Stand.new()
	s.position = at
	add_child(s)
	var m := CharacterModel.new()
	s.add_child(m)
	m.setup(cid)
	for v in m.find_children("*", "VisualInstance3D", true, false):
		(v as VisualInstance3D).layers = LAYER
	return [s, m]

func _plane(size: Vector2) -> PlaneMesh:
	var p := PlaneMesh.new()
	p.size = size
	return p

func _mesh(mesh: Mesh, mat: Material, at: Vector3, rot: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.layers = LAYER
	mi.position = at
	mi.rotation = rot
	add_child(mi)
	return mi

## (energies are high because the light falls off with the square of the distance)
func _spot(col: Color, energy: float, angle: float, shadow: bool) -> SpotLight3D:
	var l := SpotLight3D.new()
	l.light_color = col
	l.light_energy = energy
	l.spot_angle = angle
	l.spot_angle_attenuation = 1.6
	l.spot_range = 14.0
	l.spot_attenuation = 0.8
	l.shadow_enabled = shadow
	l.shadow_blur = 1.5
	l.light_cull_mask = LAYER
	l.layers = LAYER
	l.light_specular = 0.6
	add_child(l)
	return l

## aim a light or the camera (a child of the studio) from `from` at `to`, both in the studio's own space
func _aim(n: Node3D, from: Vector3, to: Vector3) -> void:
	n.position = from
	var up := Vector3.UP if absf((to - from).normalized().y) < 0.98 else Vector3.FORWARD
	n.look_at(to_global(to), up)
