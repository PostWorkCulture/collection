extends Node3D
## A speed boost running on a fighter (6 Dec, Pete: "speed boost needs making much more fun"): three thin electric-blue
## streaks trail behind them at hip, chest and shoulder height (seen by everyone; not your own in first person, where
## the HUD's speed lines do it), a light crackly hum goes with them, and a power-down plays when it runs out.
## Made once per fighter by fighter.start_boost(); idle (nothing drawn, no sound) between boosts.
## Streaks, not particles (studio rule: no coloured particle bursts).

const Sfx := preload("res://audio/sfx.gd")
const LIFE := 0.4            # how long a streak lingers behind you (s)
const STEP := 0.03           # a new point this often while moving
const HEIGHTS := [0.6, 1.05, 1.5]
const HALF := 0.065         # each streak's half height (m)
const TINT := Color(0.5, 0.88, 1.0)
const LOOK := """shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
// a boost streak: bright along its middle, soft at its edges, fading with age (vertex alpha)
void fragment() {
	float edge = 1.0 - abs(UV.y * 2.0 - 1.0);
	ALBEDO = COLOR.rgb * (0.6 + 0.8 * edge * edge);
	ALPHA = COLOR.a * edge;
}"""

var f: Node3D
var _pts: Array = []         # [position, age]
var _mesh: ImmediateMesh
var _mi: MeshInstance3D
var _hum: AudioStreamPlayer3D
var _on := false
var _gap := 0.0

func setup(fighter: Node3D) -> void:
	f = fighter
	_mesh = ImmediateMesh.new()
	_mi = MeshInstance3D.new()
	_mi.mesh = _mesh
	_mi.top_level = true     # drawn in world space, left behind as you move
	_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_mi.material_override = look()
	add_child(_mi)
	_mi.global_transform = Transform3D.IDENTITY
	_hum = AudioStreamPlayer3D.new()
	var s: AudioStream = Sfx._stream("boost_hum")
	if s is AudioStreamMP3:
		s = (s as AudioStreamMP3).duplicate()
		(s as AudioStreamMP3).loop = true
	_hum.stream = s
	_hum.bus = "SFX"
	_hum.max_distance = 16.0
	_hum.unit_size = 3.0
	_hum.position = Vector3.UP * 1.0
	add_child(_hum)

## (8 Dec) the streaks' material, one for everybody: each fighter's own copy of the shader was built on their first
## boost (50-60 ms a time). collection_game.warm_up draws it once with warm_streak.
static var _look: ShaderMaterial
static func look() -> ShaderMaterial:
	if _look == null:
		_look = ShaderMaterial.new()
		var sh := Shader.new()
		sh.code = LOOK
		_look.shader = sh
	return _look

## a scrap of streak (the same kind of mesh the trails are), for the warm-up to draw
static func warm_streak() -> MeshInstance3D:
	var m := ImmediateMesh.new()
	m.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for v in [Vector3.ZERO, Vector3(0.2, 0, 0), Vector3(0, 0.2, 0)]:
		m.surface_set_color(Color(TINT, 0.5))
		m.surface_set_uv(Vector2(0.0, v.y * 5.0))
		m.surface_add_vertex(v)
	m.surface_end()
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = look()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

## a boost was just taken
func started() -> void:
	_on = true
	set_process(true)
	if _hum.stream and not _hum.playing:
		_hum.play()

func trail_points() -> int:
	return _pts.size()

func humming() -> bool:
	return _hum.playing

func _process(dt: float) -> void:
	if f == null:
		return
	var running: bool = float(f.boost_t) > 0.0 and bool(f.alive)
	if _on and not running:   # ran out (or they were taken out): power down
		_on = false
		_hum.stop()
		if bool(f.alive):
			Sfx.play(f.get_parent(), "boost_end", f.global_position + Vector3.UP, -3.0 if f.is_player else 0.0, 1.0, 14.0)
	if _hum.playing:
		var k: float = f.boost_k()
		_hum.volume_db = (-14.0 if f.is_player else -8.0) + linear_to_db(maxf(0.05, k))
	# the streaks: points left behind as you move, ageing away
	for p in _pts:
		p[1] += dt
	while not _pts.is_empty() and float(_pts[0][1]) > LIFE:
		_pts.pop_front()
	var at: Vector3 = f.get_global_transform_interpolated().origin
	if not _pts.is_empty() and (_pts[-1][0] as Vector3).distance_to(at) > 3.0:
		_pts.clear()   # moved somewhere else at once (a portal, a respawn): no streak across the map
	_gap -= dt
	if _on and _gap <= 0.0 and (_pts.is_empty() or (_pts[-1][0] as Vector3).distance_to(at) > 0.08):
		_pts.append([at, 0.0])
		_gap = STEP
	_draw(at)
	# (19 Dec, the fps review) the boost over and its streaks gone: asleep till the next one (started()). Awake, it
	# cleared its empty mesh every frame, an order to the drawing thread for every fighter that had ever boosted
	if not _on and _pts.is_empty() and not _hum.playing:
		set_process(false)

func _draw(at: Vector3) -> void:
	_mesh.clear_surfaces()
	var own_fp: bool = f.is_player and f.has_method("first_person") and f.first_person()
	if _pts.size() < 1 or own_fp:
		return
	var line: Array = _pts.duplicate()
	if _on:
		line.append([at, 0.0])   # joined on to where they are now
	if line.size() < 2:
		return
	var k: float = f.boost_k() if _on else 1.0
	_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for h in HEIGHTS:
		for i in line.size() - 1:
			var a: Vector3 = line[i][0]
			var b: Vector3 = line[i + 1][0]
			var aa := pow(1.0 - clampf(float(line[i][1]) / LIFE, 0.0, 1.0), 1.5) * 0.95 * k
			var ab := pow(1.0 - clampf(float(line[i + 1][1]) / LIFE, 0.0, 1.0), 1.5) * 0.95 * k
			var ca := Color(TINT, aa)
			var cb := Color(TINT, ab)
			var y := Vector3.UP * float(h)
			var d := Vector3.UP * HALF
			for v in [[a + y - d, ca, 0.0], [b + y - d, cb, 0.0], [b + y + d, cb, 1.0], [a + y - d, ca, 0.0], [b + y + d, cb, 1.0], [a + y + d, ca, 1.0]]:
				_mesh.surface_set_color(v[1])
				_mesh.surface_set_uv(Vector2(0.0, v[2]))
				_mesh.surface_add_vertex(v[0])
	_mesh.surface_end()
