extends Node3D
## The Mansion's rooms come alive (Pete, 8 Dec: "make maps feel alive"; "Continue with the rest" of the review):
## - the six ceiling fans turn slowly (the web's six: none under a skylight or a glass floor);
## - the library's fireplace has a fire: logs on a stone hearth, cartoon flames licking up in front of its dark firebox,
##   a warm flickering light on the room and a soft crackle;
## - steam drifts up off both hot tubs (the spa's and the roof terrace's);
## - the front fountain flows: water in its basin, sheets of water spilling over its two bowls, the jet's drops arcing
##   out into the basin, with its splashing; the conservatory's little fountain bubbles up and runs down its column;
## - the hall's grandfather clock ticks, softly, only close by (its model has no pendulum to swing);
## - a robot vacuum potters round the ground floor (level/robot_vacuum.gd).
## All a look (and sound) only: nothing here is solid or can be shot, and bots don't see any of it.

const Sfx := preload("res://audio/sfx.gd")
const Materials := preload("res://level/materials.gd")
const Ambient := preload("res://level/ambient.gd")
const RobotVacuum := preload("res://level/robot_vacuum.gd")
const WATER_SHADER := preload("res://level/water.gdshader")

const UF := 5.8
## the web's ceiling fans: x, z, floor (0 ground, 1 upstairs)
const FANS := [[32.0, -13.5, 0], [16.0, -12.5, 1], [-31.0, -12.2, 1], [10.6, -1.5, 1], [-31.0, 13.2, 0], [-16.0, -5.7, 1]]
const FAN_SPIN := 3.2        # rad/s (the web's)
## the library's fireplace: its dark firebox's face is at x 22.89, 2 m wide (z -12..-10), 1.2 m high, facing -x
const FIRE := Vector3(22.6, 0.0, -11.0)
## the hot tubs' middles, their water's radius, and the water's height (mansion_features.gd TUBS: deck 0.3, water 0.42)
const TUBS := [[Vector2(-16.0, 4.0), 1.5], [Vector2(28.45, 22.45), 1.875]]
const TUB_WATER := UF + 0.3 + 0.42
## the front fountain (the web's: basin 3 m across at 0.7 high, water at 0.72; a bowl 1.2 m round at 2.3-2.55, a top
## bowl 0.7 m round at 3.4-3.58, the jet's top at 5.45)
const FOUNTAIN := Vector3(0.0, 0.0, -40.5)
const CONSERVATORY := Vector3(32.0, 0.0, -18.0)   # its small fountain: a column 1.8 high in a pool 1.1 m round at 0.62
const CLOCK := Vector3(-7.35, 1.6, 4.2)

## water spilling over a rim: streaks running down a see-through shell (u round it, v down it), thin at the lip
const VEIL := """shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, diffuse_burley, specular_schlick_ggx, shadows_disabled;
uniform vec4 col : source_color = vec4(0.8, 0.92, 0.98, 0.45);
uniform float speed = 1.4;
uniform float bands = 28.0;
uniform float len = 3.0;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float pnoise(vec2 p, float per) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash(vec2(mod(i.x, per), i.y));
	float b = hash(vec2(mod(i.x + 1.0, per), i.y));
	float c = hash(vec2(mod(i.x, per), i.y + 1.0));
	float d = hash(vec2(mod(i.x + 1.0, per), i.y + 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}
void fragment() {
	float y = UV.y * len - TIME * speed;
	float s = pnoise(vec2(UV.x * bands, y), bands) * 0.6 + pnoise(vec2(UV.x * bands * 2.0, y * 1.7 + 3.0), bands * 2.0) * 0.4;
	float streak = smoothstep(0.42, 0.78, s);
	ALBEDO = mix(col.rgb, vec3(1.0), streak * 0.75);
	ALPHA = col.a * (0.5 + 0.5 * streak) * smoothstep(0.0, 0.06, UV.y) * (1.0 - smoothstep(0.9, 1.0, UV.y) * 0.5);
	ROUGHNESS = 0.12;
	SPECULAR = 0.6;
}
"""

## a cartoon flame on an upright quad that turns to face you: a round foot, a licking tip, three bands of colour
## (yellow core, orange, red-orange edge), brighter than white so it glows
const FLAME := """shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, shadows_disabled;
instance uniform float ph = 0.0;
uniform vec4 core : source_color = vec4(1.0, 0.93, 0.55, 1.0);
uniform vec4 mid : source_color = vec4(1.0, 0.6, 0.16, 1.0);
uniform vec4 edge : source_color = vec4(0.92, 0.28, 0.08, 1.0);
uniform float hot = 2.0;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(normalize(cross(vec3(0.0, 1.0, 0.0), INV_VIEW_MATRIX[2].xyz)), 0.0), vec4(0.0, 1.0, 0.0, 0.0), vec4(normalize(cross(INV_VIEW_MATRIX[0].xyz, vec3(0.0, 1.0, 0.0))), 0.0), MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0), vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0), vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0), vec4(0.0, 0.0, 0.0, 1.0));
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}
void fragment() {
	float t = 1.0 - UV.y;
	float x = (UV.x - 0.5) * 2.0;
	float tm = TIME + ph * 10.0;
	x += (vnoise(vec2(t * 2.5 - tm * 3.0, ph * 7.0)) - 0.5) * 0.9 * t * t;
	float tip = 0.8 + 0.2 * vnoise(vec2(tm * 4.0, ph * 3.0));
	float h = t / tip;
	float w = sqrt(clamp(h * 5.0, 0.0, 1.0)) * pow(clamp(1.0 - h, 0.0, 1.0), 0.75);
	w *= 0.8 + 0.35 * vnoise(vec2(x * 3.0 + ph * 5.0, t * 6.0 - tm * 5.0));
	float d = abs(x) / max(w, 0.001);
	float aa = fwidth(d) * 1.5 + 0.01;
	float body = 1.0 - smoothstep(1.0 - aa, 1.0 + aa, d);
	if (body <= 0.001) {
		discard;
	}
	float c1 = 1.0 - smoothstep(0.42 - aa, 0.42 + aa, d + h * 0.45);
	float c2 = 1.0 - smoothstep(0.78 - aa, 0.78 + aa, d + h * 0.25);
	vec3 c = mix(edge.rgb, mid.rgb, c2);
	c = mix(c, core.rgb, c1);
	ALBEDO = c * hot;
	ALPHA = body;
}
"""

var level: Node3D
var vacuum: Node3D
var fans: Array = []          # [{c (its axis), parts: [[MeshInstance3D, its transform at rest]]}]
var fan_parts := 0            # (the checks) meshes found turning
var _fan_a := 0.0
var _fire_light: OmniLight3D
var _embers: StandardMaterial3D
var _t := 0.0
var sounds := []              # (the checks) the loops playing

func build(lv: Node3D) -> void:
	level = lv
	name = "MansionLife"
	_find_fans()
	_make_fire()
	for tb in TUBS:
		var c: Vector2 = tb[0]
		var w := Ambient.wisps(22, float(tb[1]) * 0.85, 1.5, 0.8, 4.5, Color(0.97, 0.99, 1.0, 0.27))
		w.name = "TubSteam"
		add_child(w)
		w.position = Vector3(c.x, TUB_WATER + 0.04, c.y)
	_make_fountain()
	_make_little_fountain()
	_loop("clock_tick", CLOCK, -15.0, 7.0)
	vacuum = RobotVacuum.new()
	add_child(vacuum)
	vacuum.build()

func _loop(nm: String, at: Vector3, db: float, rng: float, pitch := 1.0) -> void:
	var p := Sfx.looping(self, nm, db, rng)
	if p == null:
		return
	p.position = at
	p.pitch_scale = pitch
	p.play()
	sounds.append(nm)

# ---------------------------------------------------------------- the ceiling fans

## each fan's blades: the thin, wide pieces of the house's look hanging round its axis just under its ceiling
func _find_fans() -> void:
	if level.dressing == null:
		return
	var meshes: Array = (level.dressing as Node).find_children("*", "MeshInstance3D", true, false)
	for f in FANS:
		var c := Vector2(float(f[0]), float(f[1]))
		var lo := 3.5 if int(f[2]) == 0 else 9.3
		var hi := 5.8 if int(f[2]) == 0 else 11.6
		var parts: Array = []
		var y := 0.0
		for n in meshes:
			var mi := n as MeshInstance3D
			if mi.mesh == null:
				continue
			var ab := mi.global_transform * mi.get_aabb()
			var ctr := ab.get_center()
			var wide := maxf(ab.size.x, ab.size.z)
			if Vector2(ctr.x, ctr.z).distance_to(c) < 1.3 and ctr.y > lo and ctr.y < hi and ab.size.y < 0.15 and wide > 0.5 and wide < 2.6:
				parts.append([mi, mi.global_transform])
				y += ctr.y
		if parts.is_empty():
			continue
		fans.append({"c": Vector3(c.x, y / parts.size(), c.y), "parts": parts})
		fan_parts += parts.size()

func _tick_fans(dt: float) -> void:
	_fan_a = wrapf(_fan_a + dt * FAN_SPIN, 0.0, TAU)
	var b := Basis(Vector3.UP, _fan_a)
	for fan in fans:
		var c: Vector3 = fan.c
		var turn := Transform3D(b, c - b * c)
		for p in fan.parts:
			var mi: MeshInstance3D = p[0]
			if is_instance_valid(mi) and mi.is_visible_in_tree():
				mi.global_transform = turn * (p[1] as Transform3D)

# ---------------------------------------------------------------- the library's fire

func _make_fire() -> void:
	var root := Node3D.new()
	root.name = "Fire"
	add_child(root)
	root.position = FIRE
	# the hearth: a low stone slab out in front of the firebox
	var hearth := _box(Vector3(0.62, 0.1, 2.3), Materials.kit("stone"))
	hearth.position = Vector3(-0.02, 0.05, 0)
	root.add_child(hearth)
	# the embers: a glowing bed the logs lie on, breathing brighter and dimmer
	_embers = StandardMaterial3D.new()
	_embers.albedo_color = Color("#3a1408")
	_embers.emission_enabled = true
	_embers.emission = Color("#ff5a14")
	_embers.emission_energy_multiplier = 2.0 + Materials.glow_lift(_embers.emission)   # (G1)
	var bed := _box(Vector3(0.36, 0.035, 1.1), _embers)
	bed.position = Vector3(0.08, 0.115, 0)
	root.add_child(bed)
	# the logs: two side by side along the hearth, a third across them
	var bark := StandardMaterial3D.new()
	bark.albedo_color = Color("#4a2c1a")
	bark.roughness = 0.9
	for lg in [[Vector3(0.0, 0.2, -0.05), Vector3(0, 0.12, 0), 1.0], [Vector3(0.16, 0.2, 0.06), Vector3(0, -0.1, 0), 0.95], [Vector3(0.08, 0.33, 0.0), Vector3(0, 0.9, 0), 0.7]]:
		var c := CylinderMesh.new()
		c.top_radius = 0.075
		c.bottom_radius = 0.085
		c.height = float(lg[2])
		c.radial_segments = 10
		c.rings = 1
		var mi := MeshInstance3D.new()
		mi.mesh = c
		mi.material_override = bark
		mi.position = lg[0]
		mi.rotation = Vector3(PI * 0.5, (lg[1] as Vector3).y, 0)
		mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		root.add_child(mi)
	# the flames
	var sh := Shader.new()
	sh.code = FLAME
	var fm := ShaderMaterial.new()
	fm.shader = sh
	for fl in [[0.0, 0.62, 0.92, 0.0], [-0.3, 0.44, 0.66, 0.37], [0.3, 0.46, 0.7, 0.71], [-0.55, 0.3, 0.44, 0.19], [0.56, 0.32, 0.46, 0.53], [0.12, 0.34, 0.5, 0.88]]:
		var q := QuadMesh.new()
		q.size = Vector2(float(fl[1]), float(fl[2]))
		var mi := MeshInstance3D.new()
		mi.name = "Flame"
		mi.mesh = q
		mi.material_override = fm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		mi.position = Vector3(0.06, 0.17 + float(fl[2]) * 0.5, float(fl[0]))
		mi.set_instance_shader_parameter("ph", float(fl[3]))
		root.add_child(mi)
	# its light on the room
	_fire_light = OmniLight3D.new()
	_fire_light.light_color = Color("#ff8a3a")
	_fire_light.light_energy = 2.0
	_fire_light.omni_range = 7.5
	_fire_light.omni_attenuation = 1.4
	_fire_light.shadow_enabled = false
	_fire_light.light_bake_mode = Light3D.BAKE_DISABLED
	_fire_light.position = Vector3(-0.45, 0.6, 0)
	root.add_child(_fire_light)
	_loop("fire_crackle", FIRE + Vector3(-0.2, 0.4, 0), -10.0, 13.0)

func _box(size: Vector3, mat: Material) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = b
	mi.material_override = mat
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	return mi

func _tick_fire() -> void:
	var flick := sin(_t * 13.0) * 0.25 + sin(_t * 7.3 + 1.0) * 0.2 + sin(_t * 23.0) * 0.1
	_fire_light.light_energy = 2.0 + flick
	_embers.emission_energy_multiplier = 2.0 + Materials.glow_lift(_embers.emission) + sin(_t * 1.7) * 0.5 + flick * 0.6
	var cam := get_viewport().get_camera_3d()
	if cam:   # (only when you're on the ground floor near the library: as the house's own lights, mansion_lights.gd)
		var p := cam.global_position
		_fire_light.visible = p.y < UF - 0.2 and p.distance_to(FIRE) < 24.0

# ---------------------------------------------------------------- the fountains

func _make_fountain() -> void:
	var root := Node3D.new()
	root.name = "Fountain"
	add_child(root)
	root.position = FOUNTAIN
	root.add_child(_water_disc(2.86, 0.73))
	root.add_child(_veil(0.72, 0.8, 3.46, 2.56, 18.0))   # over the top bowl's rim, down onto the bowl below
	root.add_child(_veil(1.21, 1.42, 2.42, 0.74, 30.0))  # over the big bowl's rim, down into the basin
	root.add_child(_drops(Vector3(0, 5.42, 0), 110, 1.15, 40.0, 1.3, 2.1))
	_loop("fountain", FOUNTAIN + Vector3(0, 1.0, 0), -7.0, 26.0)

func _make_little_fountain() -> void:
	var root := Node3D.new()
	root.name = "LittleFountain"
	add_child(root)
	root.position = CONSERVATORY
	root.add_child(_water_disc(1.07, 0.628))
	root.add_child(_veil(0.31, 0.37, 1.8, 0.64, 14.0))
	root.add_child(_drops(Vector3(0, 1.84, 0), 36, 0.8, 22.0, 1.9, 2.4))
	_loop("fountain", CONSERVATORY + Vector3(0, 1.0, 0), -17.0, 10.0, 1.3)

## the moving water's top (level/water.gdshader, as the tubs')
func _water_disc(r: float, y: float) -> MeshInstance3D:
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r
	c.height = 0.002
	c.radial_segments = 40
	c.rings = 1
	c.cap_bottom = false
	var m := ShaderMaterial.new()
	m.shader = WATER_SHADER
	m.set_shader_parameter("wave_scale", 1.6)
	m.set_shader_parameter("speed", 2.2)
	m.set_shader_parameter("chop", 0.35)
	m.set_shader_parameter("tint", Color(0.45, 0.82, 0.9))
	m.set_shader_parameter("deep", Color(0.05, 0.32, 0.4))
	m.set_shader_parameter("absorb", 1.2)
	var mi := MeshInstance3D.new()
	mi.name = "Water"
	mi.mesh = c
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	mi.position.y = y
	return mi

## water falling off a rim `r0` round at `y0` and landing `r1` round at `y1`
func _veil(r0: float, r1: float, y0: float, y1: float, bands: float) -> MeshInstance3D:
	var c := CylinderMesh.new()
	c.top_radius = r0
	c.bottom_radius = r1
	c.height = y0 - y1
	c.radial_segments = 36
	c.rings = 2
	c.cap_top = false
	c.cap_bottom = false
	var sh := Shader.new()
	sh.code = VEIL
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("bands", bands)
	m.set_shader_parameter("len", (y0 - y1) * 2.0)
	var mi := MeshInstance3D.new()
	mi.name = "Veil"
	mi.mesh = c
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	mi.position.y = (y0 + y1) * 0.5
	return mi

## drops thrown up and out from `at`, falling back under gravity
func _drops(at: Vector3, n: int, life: float, spread: float, v0: float, v1: float) -> GPUParticles3D:
	var drop := SphereMesh.new()
	drop.radius = 0.03
	drop.height = 0.06
	drop.radial_segments = 6
	drop.rings = 3
	var dm := StandardMaterial3D.new()
	dm.albedo_color = Color(0.9, 0.97, 1.0, 0.8)
	dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	drop.material = dm
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3.UP
	pm.spread = spread
	pm.initial_velocity_min = v0
	pm.initial_velocity_max = v1
	pm.gravity = Vector3(0, -9.0, 0)
	pm.scale_min = 0.7
	pm.scale_max = 1.3
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.06
	var g := GPUParticles3D.new()
	g.name = "Drops"
	g.process_material = pm
	g.draw_pass_1 = drop
	g.amount = n
	g.lifetime = life
	g.local_coords = false
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.visibility_aabb = AABB(Vector3(-3.5, -6, -3.5), Vector3(7, 8, 7))
	g.position = at
	return g

# ---------------------------------------------------------------- every frame

func _process(dt: float) -> void:
	dt = minf(dt, 0.05)
	_t += dt
	_tick_fans(dt)
	_tick_fire()
