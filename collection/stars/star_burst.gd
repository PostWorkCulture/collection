extends Node3D
## A star taken breaks into tiny sparkly stars (Pete, 9 Dec: "When you collect a star it should break into tiny
## sparkly stars to show its collected"; and "Sparks and effects are fine - what I want to avoid is square blocks
## appearing only"). Each spark is a little five-point star drawn with a soft glow, gold and some white, facing you:
## they fly out from where the star was, slow, drift down, spin and twinkle, and fade within a second. Nothing square.
## One MultiMesh, moved in script (no GPU particles: Godot warns its drawing thread has bugs with them). Frees itself.

const N := 36              # sparks for a star (the first is the flash: the star itself, bursting)
const N_LAST := 54         # for the 10th (it's brighter, like its sound)
const LIFE := Vector2(0.6, 1.1)
const SPEED := Vector2(1.4, 3.4)
const SIZE := Vector2(0.09, 0.2)
const FLASH_T := 0.16      # the flash: the star's size, swelling and gone in this
const DRAG := 3.0          # per second
const FALL := 2.2          # m/s² down
const GOLD := Color(1.0, 0.82, 0.3)
const WHITE := Color(1.0, 0.97, 0.85)

static var _tex: ImageTexture
static var _mat: ShaderMaterial
static var made := 0       # (the checks) bursts so far

var _mm: MultiMesh
var _pos: PackedVector3Array
var _vel: PackedVector3Array
var _life: PackedFloat32Array
var _size: PackedFloat32Array
var _spin: PackedFloat32Array
var _col: PackedColorArray
var _t := 0.0

## a burst at `at` (the star's middle); `last`: the 10th star, more and brighter sparks
static func spawn(parent: Node, at: Vector3, last := false) -> Node3D:
	var b: Node3D = (load("res://stars/star_burst.gd") as GDScript).new()
	b.setup(at, N_LAST if last else N, 1.25 if last else 1.0)
	parent.add_child(b)
	made += 1
	return b

func setup(at: Vector3, n: int, big: float) -> void:
	position = at
	top_level = true
	_pos.resize(n)
	_vel.resize(n)
	_life.resize(n)
	_size.resize(n)
	_spin.resize(n)
	_col.resize(n)
	for i in n:
		# out every way, more up than down, from a little ball the star's size
		var d := Vector3(randf_range(-1, 1), randf_range(-0.4, 1.0), randf_range(-1, 1)).normalized()
		_pos[i] = d * randf_range(0.05, 0.3)
		_vel[i] = d * randf_range(SPEED.x, SPEED.y) * big + Vector3.UP * 0.6
		_life[i] = randf_range(LIFE.x, LIFE.y) * big
		_size[i] = randf_range(SIZE.x, SIZE.y) * big
		_spin[i] = randf_range(-6.0, 6.0)
		_col[i] = WHITE if i % 4 == 0 else GOLD
	# the flash: one big star where it was, swelling and fading as it breaks
	_pos[0] = Vector3.ZERO
	_vel[0] = Vector3.ZERO
	_life[0] = FLASH_T
	_size[0] = 0.85 * big
	_spin[0] = 0.0
	_col[0] = WHITE
	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.use_colors = true
	_mm.use_custom_data = true
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	_mm.mesh = q
	_mm.instance_count = n
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = _mm
	mi.material_override = _material()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-5, -5, -5), Vector3(10, 10, 10))
	add_child(mi)
	_draw()

func _process(dt: float) -> void:
	_t += dt
	var alive := false
	var k := exp(-DRAG * dt)
	for i in _pos.size():
		_vel[i] = _vel[i] * k + Vector3.DOWN * FALL * dt
		_pos[i] += _vel[i] * dt
		if _t < _life[i]:
			alive = true
	if not alive:
		queue_free()
		return
	_draw()

func _draw() -> void:
	for i in _pos.size():
		var f := clampf(_t / _life[i], 0.0, 1.0)
		# grows in over the first tenth, shrinks away over the last half; twinkles as it goes
		var s := _size[i] * minf(1.0, f * 10.0 + 0.3) * (1.0 - smoothstep(0.5, 1.0, f))
		var tw := 0.6 + 0.4 * absf(sin(_t * 30.0 + i * 2.3))
		if i == 0:   # the flash
			s = _size[0] * (1.0 + f * 0.6)
			tw = 1.0 - f
		_mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * maxf(s, 0.001)), _pos[i]))
		var c := _col[i]
		c.a = tw * (1.0 - smoothstep(0.6, 1.0, f))
		_mm.set_instance_color(i, c)
		_mm.set_instance_custom_data(i, Color(_spin[i] * _t, 0, 0, 0))

static func _material() -> ShaderMaterial:
	if _mat:
		return _mat
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform sampler2D tex : source_color, filter_linear_mipmap;
varying vec4 col;
void vertex() {
	float a = INSTANCE_CUSTOM.x;
	VERTEX.xy = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * VERTEX.xy;
	float s = length(MODEL_MATRIX[0].xyz);
	// faces the camera, the instance's size kept
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * s, INV_VIEW_MATRIX[1] * s, INV_VIEW_MATRIX[2] * s, MODEL_MATRIX[3]);
	col = COLOR;
}
void fragment() {
	vec4 t = texture(tex, UV);
	ALBEDO = t.rgb * col.rgb * 1.6;
	ALPHA = t.a * col.a;
}
"""
	_mat = ShaderMaterial.new()
	_mat.shader = sh
	_mat.set_shader_parameter("tex", _star_tex())
	return _mat

## a little five-point star with a soft glow round it, white (each spark's colour tints it), on clear
static func _star_tex() -> ImageTexture:
	if _tex:
		return _tex
	var n := 64
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var h := n * 0.5
	for y in n:
		for x in n:
			var p := Vector2(x + 0.5 - h, h - (y + 0.5)) / h   # -1..1, y up
			var r := p.length()
			var a := atan2(p.y, p.x) - PI * 0.5
			# the star's edge at this angle: between the points' 0.95 and the notches' 0.4
			var w := absf(fposmod(a, TAU / 5.0) - TAU / 10.0) / (TAU / 10.0)   # 1 at a point, 0 at a notch
			var edge := lerpf(0.4, 0.95, pow(w, 1.6))
			var body := 1.0 - smoothstep(edge - 0.08, edge, r)
			var core := 1.0 - smoothstep(0.0, 0.35, r)
			var glow := 0.25 * (1.0 - smoothstep(0.2, 1.0, r))
			var al := clampf(maxf(body, glow), 0.0, 1.0)
			var v := clampf(0.75 + core * 0.25, 0.0, 1.0)
			img.set_pixel(x, y, Color(v, v, v, al))
	img.generate_mipmaps()
	_tex = ImageTexture.create_from_image(img)
	return _tex
