extends Node3D
## The cave dragon in the Valley fort's cave (level/valley_fort.gd). Pete, 4 Dec: "sometimes a dragon that breaths fire
## that attacks you", then "Use this as the dragon" (his Tripo red dragon, baked to props/valley/red_dragon.glb by
## tools/tripo/) and "The dragon should always be there but occasionally awake all of a sudden and blast flames
## everywhere that also come out of the door".
## - Always there, standing on its rock shelf at the back of the cave facing the crack, asleep: breathing slowly, snoring
##   (dragon_snore) with a puff of grey smoke from its nose each time. You can sneak in past it for the goodies.
## - Every WAKE_EVERY seconds or so (at random, whoever is about) it wakes all of a sudden: a roar (dragon_roar), it rears
##   up with its mouth glowing (WAKE_T: the time to get behind a pillar or out), then blasts fire (dragon_fire) for
##   FIRE_T, sweeping its head from one side of the cave to the other and back twice, so the flames reach everywhere in there
##   but behind the pillars and the dais. The blast also roars out of the crack: a jet of flame JET_LEN out over the step
##   and the pond in front of it (the two boulders either side are cover). Then it settles and sleeps again.
## - It can't be hurt: the fire is the cave's price. A burn counts as the dragon's ("The dragon eliminated you").
## The model is a still mesh (no rig), so it moves as a whole: breathing, rearing up, the sweep. The fire is a mesh with
## its own shader (no particles, studio rule): cones of rolling flame, white-yellow at the mouth to orange and red at the
## end, with an orange light that flickers over the cave (and another outside the crack for the jet).

const Sfx := preload("res://audio/sfx.gd")
const MODEL := preload("res://props/valley/red_dragon.glb")

const SIZE := 3.4             # the model is 1 unit long and wide: 3.4 m, about 3.3 m to the top of its horns
const FORWARD := 0.45         # the model stands this far in front of the shelf's middle (its tail clears the wall)
const MOUTH := Vector3(-0.26, 0.66, 0.40)   # its mouth in the model's own units (+Z is its front)
## (Pete, 9 Dec: "Increase frequency & length the dragon flames everyone in there") it wakes about twice as often, blasts
## for 6 s (was 3.4: two sweeps, was one) and turns its head further, so the flames reach every corner of the cave but
## behind the pillars and the dais (was 22-45 s apart and a 43 degree turn, which left the walls either side of it safe)
const WAKE_EVERY := Vector2(10.0, 20.0)     # seconds asleep before it wakes again (at random in this range)
const WAKE_T := 1.2
const FIRE_T := 6.0
const SWEEP_T := 3.0          # one sweep, one side to the other and back
const SETTLE_T := 1.8
const REACH := 10.0
const CONE := 0.36            # the flame's half angle (radians, about 21°)
const SWEEP := 1.15           # how far it turns its head either way blasting (radians, about 66°)
const ROAR_EVERY := 2.4       # the fire's roar again this often while it blasts (the sound is 2.7 s)
const FIRE_PITCH := 0.2       # the flame aims this far down (radians)
const DPS := 45.0
const TICK := 0.2             # the fire hurts in steps this long
const JET_DELAY := 0.45       # the blast reaches the crack this long after it starts
const JET_LEN := 6.5
const JET_CONE := 0.32

const FIRE_SHADER := "shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform float power = 1.0;
uniform vec3 hot : source_color = vec3(1.0, 0.92, 0.6);
uniform vec3 warm : source_color = vec3(1.0, 0.5, 0.12);
uniform vec3 cool : source_color = vec3(0.75, 0.12, 0.04);
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
void fragment() {
	float d = 1.0 - UV.y;   // 0 at the mouth, 1 at the far end
	vec2 q = vec2(UV.x * 9.0, UV.y * 5.0 + TIME * 6.5);
	float n = noise(q) * 0.6 + noise(q * 2.3 + vec2(0.0, TIME * 3.0)) * 0.4;
	float edge = pow(clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 1.3);
	vec3 col = mix(hot, warm, smoothstep(0.05, 0.45, d + n * 0.25));
	col = mix(col, cool, smoothstep(0.55, 1.0, d + n * 0.2));
	float a = edge * smoothstep(0.0, 0.06, d) * (1.0 - smoothstep(0.7, 1.0, d + (n - 0.5) * 0.35)) * (0.55 + n * 0.7);
	ALBEDO = col * 1.6;
	ALPHA = clamp(a * power, 0.0, 1.0);
}"

var display_name := "The dragon"   # (the kill feed and the HUD read these off whoever did the damage)
var is_player := false
var present := false
var awake := false
var phase := "sleep"         # sleep, wake, fire, settle
var next_wake := 30.0        # seconds until it wakes
var wakes := 0               # (the checks)
var fires := 0               # (the checks) blasts of fire
var burns := 0               # (the checks) fire hits dealt in the cave
var jet_burns := 0           # (the checks) fire hits dealt out of the crack
var _t := 0.0
var _clock := 0.0
var _dmg_t := 0.0
var _snore_t := 1.5
var _rng := RandomNumberGenerator.new()
var _pivot: Node3D
var _model: Node3D
var _mouth: Node3D
var _fire: Node3D
var _fire_light: OmniLight3D
var _mouth_light: OmniLight3D
var _jet: Node3D
var _jet_light: OmniLight3D
var _jet_sound := false
var _roar_at := 0.0           # when the fire's roar plays again in this blast
var _fire_mats: Array = []
var _jet_mats: Array = []
var _body: StaticBody3D
var _col: CollisionShape3D
var _smoke: StandardMaterial3D
var _puffs: Array = []       # [mesh, age, velocity]
var _pitch := 0.0

# ---------------------------------------------------------------- the model

func build(_lair: Vector3, layer: int) -> void:
	_rng.seed = 2412
	_pivot = Node3D.new()
	add_child(_pivot)
	_pivot.position = Vector3(0, 0, -FORWARD)
	_model = MODEL.instantiate() as Node3D
	_pivot.add_child(_model)
	_model.scale = Vector3.ONE * SIZE
	_model.rotation.y = PI   # its +Z front along this node's -Z (the fort turns this node to face the crack)
	# no sky light in the cave: only its fire, the crystals and the glow of its hoard light it; a soft rim so it reads
	for n in _model.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		mi.layers = layer
		mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		for si in mi.get_surface_override_material_count():
			var m := mi.get_active_material(si)
			if m is StandardMaterial3D:
				var d := (m as StandardMaterial3D).duplicate() as StandardMaterial3D
				d.disable_ambient_light = true
				d.rim_enabled = true
				d.rim = 0.3
				d.rim_tint = 0.6
				mi.set_surface_override_material(si, d)
	_mouth = Node3D.new()
	_pivot.add_child(_mouth)
	_mouth.position = Vector3(-MOUTH.x, MOUTH.y, -MOUTH.z) * SIZE
	_mouth_light = OmniLight3D.new()
	_mouth_light.light_color = Color(1.0, 0.55, 0.2)
	_mouth_light.light_energy = 0.0
	_mouth_light.omni_range = 4.0
	_mouth.add_child(_mouth_light)
	_mouth_light.position = Vector3(0, 0, -0.4)
	_fire = Node3D.new()
	_mouth.add_child(_fire)
	_fire.rotation.x = -FIRE_PITCH
	_fire_mats = _flames(_fire, REACH, CONE, 0.25)
	_fire.visible = false
	_fire_light = OmniLight3D.new()
	_fire_light.light_color = Color(1.0, 0.55, 0.22)
	_fire_light.light_energy = 0.0
	_fire_light.omni_range = 14.0
	_fire_light.omni_attenuation = 1.2
	_fire.add_child(_fire_light)
	_fire_light.position = Vector3(0, 0.3, -3.5)
	# its hoard's warm glow on its face and chest, so it reads in the dark
	var hoard := OmniLight3D.new()
	hoard.light_color = Color(1.0, 0.75, 0.4)
	hoard.light_energy = 1.0
	hoard.omni_range = 6.0
	hoard.light_cull_mask = layer
	add_child(hoard)
	hoard.position = Vector3(0.6, 1.4, -3.4)
	# solid: shots stop on it (it takes no harm). On this node, not on the pivot that turns its head: a solid box swung
	# 43° each way as it blasts swallowed whoever stood beside it, and they couldn't move again (Pete, 8 Dec: "I also
	# just got stuck in the lair and couldn't move on Valley"). The box stays still; the head sweeps past its ends.
	_body = StaticBody3D.new()
	_col = CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(1.6, 2.4, 2.8)
	_col.shape = bx
	_body.add_child(_col)
	add_child(_body)
	_body.position = _pivot.position + Vector3(0, 1.2, 0.1)
	_smoke = StandardMaterial3D.new()
	_smoke.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_smoke.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_smoke.albedo_color = Color(0.5, 0.5, 0.5, 0.22)
	_pose(0.0)

## the jet of flame out of the crack: from `at` (in the parent's space, just inside the crack) along `dir`
func set_door(at: Vector3, dir: Vector3) -> void:
	_jet = Node3D.new()
	_jet.name = "DoorJet"
	get_parent().add_child(_jet)
	_jet.position = at
	_jet.basis = Basis.looking_at(dir, Vector3.UP)
	_jet_mats = _flames(_jet, JET_LEN, JET_CONE, 0.75, true)
	_jet.visible = false
	_jet_light = OmniLight3D.new()
	_jet_light.light_color = Color(1.0, 0.55, 0.22)
	_jet_light.light_energy = 0.0
	_jet_light.omni_range = 10.0
	_jet_light.omni_attenuation = 1.3
	_jet.add_child(_jet_light)
	_jet_light.position = Vector3(0, 0.6, -3.0)

## two cones of flame out along -Z of `parent`: `reach` long, `cone` half angle, `r0` wide at the start. In daylight
## (`day`: the jet out of the crack) the flame is painted over what's behind rather than added to it, or the sunlit
## stone and water wash it out
func _flames(parent: Node3D, reach: float, cone: float, r0: float, day := false) -> Array:
	var mats: Array = []
	var sh := Shader.new()
	sh.code = FIRE_SHADER
	if day:
		sh.code = FIRE_SHADER.replace("blend_add", "blend_mix").replace("ALPHA = clamp(a * power", "ALPHA = clamp(a * 2.4 * power") \
				.replace("float edge = pow(", "float edge = 0.45 + 0.55 * pow(")
	for k in 2:
		var cm := CylinderMesh.new()
		cm.height = reach if k == 0 else reach * 0.75
		cm.top_radius = reach * tan(cone) + 0.3 if k == 0 else (reach * 0.75) * tan(cone) * 0.55
		cm.bottom_radius = r0 if k == 0 else r0 * 0.6
		cm.radial_segments = 18
		cm.rings = 6
		cm.cap_top = false
		cm.cap_bottom = false
		var m := ShaderMaterial.new()
		m.shader = sh
		if day:   # (painted over daylight: no pink where thin red meets white stone)
			m.set_shader_parameter("cool", Color(1.0, 0.36, 0.06))
		if k == 1:
			m.set_shader_parameter("warm", Color(1.0, 0.78, 0.3))
			m.set_shader_parameter("cool", Color(1.0, 0.45, 0.1))
		var mi := MeshInstance3D.new()
		mi.mesh = cm
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(mi)
		mi.rotation_degrees = Vector3(-90, 0, 0)   # its top (the wide end) out along -Z
		mi.position = Vector3(0, 0, -cm.height * 0.5)
		mats.append(m)
	return mats

# ---------------------------------------------------------------- in play

func set_present(on: bool) -> void:
	present = on
	visible = on
	awake = false
	phase = "sleep"
	_t = 0.0
	next_wake = _rng.randf_range(WAKE_EVERY.x, WAKE_EVERY.y)
	if _col:
		_col.disabled = not on
	_fire.visible = false
	_fire_light.light_energy = 0.0
	_mouth_light.light_energy = 0.0
	if _jet:
		_jet.visible = false
		_jet_light.light_energy = 0.0
	set_process(on or not _puffs.is_empty())

## awake, blasting or settling back (the cave doesn't roll while it's busy)
func busy() -> bool:
	return present and phase != "sleep"

## wake it now (the checks; otherwise it wakes on its own timer)
func wake_now() -> void:
	if present and phase == "sleep":
		next_wake = 0.0

func _set_phase(p: String) -> void:
	phase = p
	_t = 0.0

## (valley_fort.gd, every tick) inside: who is in the cave (it doesn't care: it wakes when it wakes)
func tick(dt: float, _inside: Array, fighters: Array, _game: Node) -> void:
	if not present:
		return
	_t += dt
	match phase:
		"sleep":
			_snore_t -= dt
			if _snore_t <= 0.0:
				_snore_t = 3.2
				Sfx.play(get_parent(), "dragon_snore", _mouth.global_position, -6.0, 1.0, 16.0)
				for s in [-1.0, 1.0]:
					smoke_puff(_mouth.to_global(Vector3(0.12 * s, 0.22, -0.1)), _mouth.global_basis * Vector3(0.15 * s, 0.35, -0.5), get_parent())
			next_wake -= dt
			if next_wake <= 0.0:
				awake = true
				wakes += 1
				_set_phase("wake")
				Sfx.play(get_parent(), "dragon_roar", _mouth.global_position, 3.0, 1.0, 50.0)
		"wake":
			if _t > WAKE_T:
				_set_phase("fire")
				fires += 1
				_dmg_t = 0.0
				_jet_sound = false
				_roar_at = ROAR_EVERY
				Sfx.play(get_parent(), "dragon_fire", _mouth.global_position, 3.0, 1.0, 50.0)
		"fire":
			if not _jet_sound and _t > JET_DELAY and _jet:
				_jet_sound = true
				Sfx.play(get_parent(), "dragon_fire", _jet.global_position + _jet.global_basis * Vector3(0, 0, -2.0), 1.0, 0.9, 40.0)
			if _t >= _roar_at and _t < FIRE_T - 1.0:   # (the blast outlasts one roar)
				_roar_at += ROAR_EVERY
				Sfx.play(get_parent(), "dragon_fire", _mouth.global_position, 3.0, 0.97, 50.0)
				if _jet:
					Sfx.play(get_parent(), "dragon_fire", _jet.global_position + _jet.global_basis * Vector3(0, 0, -2.0), 1.0, 0.88, 40.0)
			_dmg_t -= dt
			if _dmg_t <= 0.0 and _t > 0.15:
				_dmg_t = TICK
				_burn(fighters)
			if _t > FIRE_T:
				awake = false
				_set_phase("settle")
		"settle":
			if _t > SETTLE_T:
				_set_phase("sleep")
				_snore_t = 2.0
				next_wake = _rng.randf_range(WAKE_EVERY.x, WAKE_EVERY.y)

## whether the jet out of the crack is going now
func jet_on() -> bool:
	return _jet != null and phase == "fire" and _t > JET_DELAY and _t < FIRE_T - 0.1

## everyone in the flames it can see (or in the jet out of the crack) takes a step of its burn
func _burn(fighters: Array) -> void:
	var dmg := DPS * TICK
	for f in fighters:
		if not f.alive:
			continue
		var c: Vector3 = (f.global_position as Vector3) + Vector3.UP * 1.0
		var hit := _in_flame(c, _fire, REACH, CONE, 0.35)
		var jet := false
		if not hit and jet_on():
			jet = _in_flame(c, _jet, JET_LEN, JET_CONE, 0.8)
			hit = jet
		if not hit:
			continue
		if not f.invulnerable and f.shield_t <= 0.0:
			if jet:
				jet_burns += 1
			else:
				burns += 1
		f.take_damage(dmg, self)

## c is in the cone along -Z of `from`, `reach` long, and nothing solid is between (the pillars, the dais, a wall)
func _in_flame(c: Vector3, from: Node3D, reach: float, cone: float, r0: float) -> bool:
	var m := from.global_position
	var fwd := -from.global_basis.z.normalized()
	var v := c - m
	var along := v.dot(fwd)
	if along < -0.3 or along > reach:
		return false
	var perp := (v - fwd * along).length()
	if perp > r0 + maxf(along, 0.0) * tan(cone) + 0.4:
		return false
	var q := PhysicsRayQueryParameters3D.create(m, c, 1)
	q.exclude = [_body.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return hit.is_empty() or (hit.position as Vector3).distance_to(c) <= 0.6

## a puff of grey smoke at p drifting with vel, under parent (its nose asleep, the crack outside)
func smoke_puff(p: Vector3, vel: Vector3, parent: Node) -> void:
	var sm := SphereMesh.new()
	sm.radius = 0.18
	sm.height = 0.36
	sm.radial_segments = 8
	sm.rings = 4
	var mi := MeshInstance3D.new()
	mi.mesh = sm
	mi.material_override = _smoke.duplicate()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	mi.global_position = p
	_puffs.append([mi, 0.0, vel])
	set_process(true)

func _process(dt: float) -> void:
	_clock += dt
	for i in range(_puffs.size() - 1, -1, -1):
		var pf: Array = _puffs[i]
		var mi: MeshInstance3D = pf[0]
		pf[1] = float(pf[1]) + dt
		var age: float = pf[1]
		if age > 2.4 or not is_instance_valid(mi):
			if is_instance_valid(mi):
				mi.queue_free()
			_puffs.remove_at(i)
			continue
		mi.global_position += (pf[2] as Vector3) * dt + Vector3.UP * 0.25 * dt
		mi.scale = Vector3.ONE * (1.0 + age * 1.6)
		(mi.material_override as StandardMaterial3D).albedo_color.a = 0.22 * (1.0 - age / 2.4)
	if present:
		_pose(dt)
	elif _puffs.is_empty():
		set_process(false)

## the pose for this frame: breathing, rearing up, the sweep of its head, the glow in its mouth, the fire
func _pose(dt: float) -> void:
	var k := clampf(dt * 5.0, 0.0, 1.0) if dt > 0.0 else 1.0
	var want_pitch := 0.0
	var yaw := 0.0
	var shake := 0.0
	match phase:
		"wake":
			want_pitch = 0.16
			shake = 0.012 * clampf(_t / WAKE_T, 0.0, 1.0)
		"fire":
			want_pitch = -0.03
			yaw = SWEEP * sin(clampf(_t / FIRE_T, 0.0, 1.0) * TAU * FIRE_T / SWEEP_T)
			shake = 0.006
	_pitch = lerpf(_pitch, want_pitch, k)
	_pivot.rotation = Vector3(_pitch + sin(_clock * 37.0) * shake, yaw, sin(_clock * 29.0) * shake)
	var br := sin(_clock * (2.4 if awake else 1.0))
	_model.scale = Vector3.ONE * SIZE * Vector3(1.0, 1.0 + br * (0.012 if awake else 0.018), 1.0 + br * 0.008)
	# the glow in its mouth and the fire
	var glow := 0.0
	if phase == "wake":
		glow = clampf((_t - 0.3) / (WAKE_T - 0.3), 0.0, 1.0)
	elif phase == "fire":
		glow = 1.0
	_mouth_light.light_energy = glow * 2.4
	var firing := phase == "fire"
	_fire.visible = firing
	if firing:
		var grow := clampf(_t / 0.25, 0.0, 1.0) * (1.0 - clampf((_t - FIRE_T + 0.2) / 0.2, 0.0, 1.0))
		_fire.scale = Vector3(lerpf(0.4, 1.0, grow), lerpf(0.4, 1.0, grow), maxf(grow, 0.02))
		for m in _fire_mats:
			(m as ShaderMaterial).set_shader_parameter("power", grow)
		_fire_light.light_energy = (6.0 + sin(_clock * 31.0) * 1.2 + sin(_clock * 17.0) * 0.8) * grow
	else:
		_fire_light.light_energy = 0.0
	if _jet:
		var jt := _t - JET_DELAY
		var jg := 0.0
		if firing and jt > 0.0:
			jg = clampf(jt / 0.3, 0.0, 1.0) * (1.0 - clampf((_t - FIRE_T + 0.2) / 0.2, 0.0, 1.0))
		_jet.visible = jg > 0.01
		if _jet.visible:
			_jet.scale = Vector3(lerpf(0.5, 1.0, jg), lerpf(0.5, 1.0, jg), maxf(jg, 0.02))
			for m in _jet_mats:
				(m as ShaderMaterial).set_shader_parameter("power", jg)
		_jet_light.light_energy = (5.0 + sin(_clock * 27.0) * 1.0) * jg
