extends Node3D
## A gold star (DESIGN §3): a chunky 5-point star about 0.85 m across, 0.07 m deep with bevelled edges, gold metal
## (#ffc83a, metalness 0.85, roughness 0.22, emissive #a8700a at 0.55). Floats 1.05 m up, spins 1.6 rad/s, bobs
## ±0.08 m. Nothing under it: no glow disc (Pete, 24 Nov: minimal and clean). It hums quietly in 3D so you can find
## one by ear (approved improvement). Taken, it breaks into tiny sparkly stars (star_burst.gd; Pete, 9 Dec).
## Now and then a glint sweeps across it (star_glint.gdshader, its overlay; Pete, 18 Dec, the review's G7), each star at
## its own moment, so a star doesn't read as more of the Mansion's gold trim.
## A `dropped` star is one a player lost: it lies where they fell for 5 s and is never replaced.
## A `bonus` star is the second of a pair beside a map star in a hard spot (collection_game.gd _maybe_pair): it stays
## until someone takes it and is never replaced.

const OUTER := 0.425
const INNER := 0.18
const DEPTH := 0.07
const BEVEL := 0.025

static var _mesh: ArrayMesh
static var _mat: StandardMaterial3D
static var _hum: AudioStreamWAV
static var _glint: ShaderMaterial
const GLINT := preload("res://stars/star_glint.gdshader")

var dropped := false
var bonus := false
var life := 0.0
var active := true
var _spin: MeshInstance3D
var _player: AudioStreamPlayer3D
var _t := randf() * 10.0

func _ready() -> void:
	_spin = MeshInstance3D.new()
	_spin.mesh = star_mesh()
	_spin.material_override = star_material()
	_spin.material_overlay = glint_material()
	_spin.set_instance_shader_parameter("phase", randf() * 3.4)
	_spin.position.y = 1.05
	add_child(_spin)
	_player = AudioStreamPlayer3D.new()
	_player.stream = hum_stream()
	_player.bus = "SFX"   # (15 Dec: it played on the Master, so the Effects volume didn't reach it)
	_player.volume_db = -16.0
	_player.unit_size = 1.6
	_player.max_distance = 11.0
	_player.position.y = 1.05
	add_child(_player)
	_player.play(randf() * 1.9)

func _process(dt: float) -> void:
	_t += dt
	_spin.rotation.y += dt * 1.6
	_spin.position.y = 1.05 + sin(_t * 2.0) * 0.08

## move a map star to a new spot (map stars are reused rather than freed)
func move_to(p: Vector3) -> void:
	global_position = p
	active = true
	visible = true
	if _player and not _player.playing:
		_player.play(randf() * 1.9)

func hide_star() -> void:
	active = false
	visible = false
	if _player:
		_player.stop()

# ---------------------------------------------------------------- shared resources

static func star_material() -> StandardMaterial3D:
	if _mat:
		return _mat
	_mat = StandardMaterial3D.new()
	_mat.albedo_color = Color("#ffc83a")
	_mat.metallic = 0.85
	_mat.roughness = 0.22
	_mat.emission_enabled = true
	_mat.emission = Color("#a8700a")
	_mat.emission_energy_multiplier = 0.55
	return _mat

## the glint that sweeps across every star (shared; each star sets its own moment, "phase")
static func glint_material() -> ShaderMaterial:
	if _glint == null:
		_glint = ShaderMaterial.new()
		_glint.shader = GLINT
	return _glint

## (18 Dec, the review's G2) gold with nothing to reflect went a dull brown, being mostly metal: indoors in the Mansion
## on Medium and Low, where the room probes are off with screen-space reflections and the sky isn't reflected
## (main.gd _process). There the stars and the crown are less metal and glow more
static func gold_plain(plain: bool) -> void:
	var m := star_material()
	m.metallic = 0.45 if plain else 0.85
	m.roughness = 0.3 if plain else 0.22
	m.emission_energy_multiplier = 0.95 if plain else 0.55

## the star outline at a given scale: 10 points alternating outer and inner radius, point up
static func _ring(scale: float, z: float) -> PackedVector3Array:
	var pts := PackedVector3Array()
	for i in 10:
		var r := (OUTER if i % 2 == 0 else INNER) * scale
		var a := PI * 0.5 + i * PI / 5.0
		pts.append(Vector3(cos(a) * r, sin(a) * r, z))
	return pts

## extruded star with bevelled edges: front and back faces slightly smaller than the rim, joined by sloped bands
static func star_mesh() -> ArrayMesh:
	if _mesh:
		return _mesh
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)   # flat facets catch the light like cut metal
	var face_k := (OUTER - BEVEL) / OUTER
	var rings := [_ring(face_k, DEPTH * 0.5), _ring(1.0, DEPTH * 0.5 - BEVEL * 0.6), _ring(1.0, -DEPTH * 0.5 + BEVEL * 0.6), _ring(face_k, -DEPTH * 0.5)]
	# front and back faces: a fan from the centre
	for side in [0, 3]:
		var ring: PackedVector3Array = rings[side]
		var c := Vector3(0, 0, ring[0].z)
		for i in 10:
			var a: Vector3 = ring[i]
			var b: Vector3 = ring[(i + 1) % 10]
			if side == 0:
				st.add_vertex(c); st.add_vertex(b); st.add_vertex(a)
			else:
				st.add_vertex(c); st.add_vertex(a); st.add_vertex(b)
	# bevel and rim bands between consecutive rings
	for k in 3:
		var r0: PackedVector3Array = rings[k]
		var r1: PackedVector3Array = rings[k + 1]
		for i in 10:
			var j := (i + 1) % 10
			st.add_vertex(r0[i]); st.add_vertex(r0[j]); st.add_vertex(r1[j])
			st.add_vertex(r0[i]); st.add_vertex(r1[j]); st.add_vertex(r1[i])
	st.generate_normals()
	_mesh = st.commit()
	return _mesh

## (18 Dec, the review's S11) four tiny high chimes in each 2 s loop over the hum: [start s, Hz]. The low pure tones
## alone were hard to place by ear; high, short sounds are what ears find a direction from
const SPARKS := [[0.11, 2637.0], [0.57, 3136.0], [0.96, 3520.0], [1.39, 2960.0]]
const SPARK_A := 0.045   # their loudness against the hum's 0.35 (about 15 dB under it)

## a soft two-note hum (G3 + D4) with a slow swell, and a quiet sparkle (SPARKS), made in code: 2 s, looping
static func hum_stream() -> AudioStreamWAV:
	if _hum:
		return _hum
	var rate := 22050
	var n := rate * 2
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		var t := float(i) / rate
		var swell := 0.75 + 0.25 * sin(TAU * 0.5 * t)
		var v := (sin(TAU * 196.0 * t) * 0.55 + sin(TAU * 294.0 * t) * 0.3 + sin(TAU * 392.0 * t) * 0.08) * swell * 0.35
		for sp in SPARKS:
			var d: float = t - float(sp[0])
			if d >= 0.0 and d < 0.5:   # a soft start (4 ms), then gone in about a quarter of a second
				var env := exp(-d / 0.07) * minf(1.0, d / 0.004)
				v += (sin(TAU * float(sp[1]) * d) + 0.4 * sin(TAU * float(sp[1]) * 2.0 * d)) * env * SPARK_A
		data.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 32767.0))
	_hum = AudioStreamWAV.new()
	_hum.format = AudioStreamWAV.FORMAT_16_BITS
	_hum.mix_rate = rate
	_hum.stereo = false
	_hum.data = data
	_hum.loop_mode = AudioStreamWAV.LOOP_FORWARD
	_hum.loop_begin = 0
	_hum.loop_end = n
	return _hum
