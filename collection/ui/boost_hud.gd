extends Control
## The speed boost on your screen (6 Dec, Pete: "speed boost needs making much more fun"):
## - speed lines: thin pale-blue streaks rushing out at the screen's edges while you run boosted
## - a flash of electric blue round the edges as you take it
## - a countdown ring with a bolt in it, low in the middle of the screen, emptying as the boost runs out (in place of
##   the old "BOOST 7" in the weapon card's text); it blinks in its last two seconds

const RING_R := 26.0
const RING_W := 4.0
const RING_Y := 95.0         # px up from the bottom: under the cash-in bar (130 up) and Hide & Seek's news cards (150 up),
                             # over the controls line (16 Dec, review: at 150 it sat on both)
const BLUE := Color(0.45, 0.85, 1.0)
const YELLOW := Color(1.0, 0.82, 0.12)
const BOLT := [Vector2(0.16, -0.5), Vector2(-0.22, 0.04), Vector2(0.0, 0.04), Vector2(-0.16, 0.5),
	Vector2(0.24, -0.08), Vector2(0.02, -0.08)]   # (y down here)
const LINES := """shader_type canvas_item;
// the boost's speed lines and its take-flash: streaks rushing out along rays from the middle, only near the edges
uniform float amount = 0.0;
uniform float flash = 0.0;
uniform float aspect = 1.7778;
uniform vec4 tint : source_color = vec4(0.75, 0.93, 1.0, 1.0);
uniform vec4 glow : source_color = vec4(0.3, 0.75, 1.0, 1.0);
float hash(float n) { return fract(sin(n) * 43758.5453); }
void fragment() {
	vec2 p = UV - 0.5;
	p.x *= aspect;
	float r = length(p) / (0.5 * aspect);
	float a = atan(p.y, p.x) / 6.2831853 + 0.5;
	float n = 110.0;
	float cell = floor(a * n);
	float h = hash(cell);
	float spd = 1.6 + h * 1.8;
	float run = TIME * spd + h * 9.0;
	float ph = fract(run);
	float on = step(0.45, hash(cell * 1.7 + floor(run) * 13.1));
	float start = 0.25 + ph * 0.85;
	float len = 0.1 + h * 0.18;
	float along = smoothstep(start, start + 0.04, r) * (1.0 - smoothstep(start + len - 0.06, start + len, r));
	float across = 1.0 - smoothstep(0.0, 0.22, abs(fract(a * n) - 0.5));
	float edge = smoothstep(0.3, 0.75, r);
	float lines = along * across * on * edge * amount;
	float f = flash * smoothstep(0.25, 0.9, r) * 1.4;
	vec3 c = mix(glow.rgb, tint.rgb, lines / max(0.001, lines + f));
	COLOR = vec4(c, clamp(lines * 0.5 + f * 0.55, 0.0, 1.0));
}"""

var player: Node
var _mat: ShaderMaterial
var _lines: ColorRect
var _ring: Control
var _amount := 0.0

func setup(p: Node) -> void:
	player = p

func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)   # (before it's added: set in _ready under a CanvasLayer it stayed 0 by 0)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _ready() -> void:
	_lines = ColorRect.new()
	_lines.set_anchors_preset(Control.PRESET_FULL_RECT)
	_lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mat = ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = LINES
	_mat.shader = sh
	_lines.material = _mat
	add_child(_lines)
	_ring = Control.new()
	_ring.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ring.draw.connect(_draw_ring)
	add_child(_ring)

func _process(dt: float) -> void:
	if player == null or not is_instance_valid(player):
		return
	var on: bool = float(player.boost_t) > 0.0 and bool(player.alive)
	var run: float = Vector2(player.velocity.x, player.velocity.z).length() / float(player.RUN)
	var want: float = (float(player.boost_k()) * clampf((run - 0.3) / 0.7, 0.0, 1.0)) if on else 0.0
	_amount = lerpf(_amount, want, 1.0 - exp(-dt * 6.0))
	var kick: float = float(player.boost_kick)
	_mat.set_shader_parameter("amount", _amount)
	_mat.set_shader_parameter("flash", kick * kick)
	_mat.set_shader_parameter("aspect", size.x / maxf(1.0, size.y))
	_lines.visible = _amount > 0.01 or kick > 0.01
	_ring.visible = on
	if on:
		_ring.queue_redraw()

func _draw_ring() -> void:
	var t: float = player.boost_t
	var left := clampf(t / float(player.BOOST_T), 0.0, 1.0)
	var c := Vector2(size.x * 0.5, size.y - RING_Y)
	var blink := t < 2.0 and fmod(t, 0.4) < 0.2
	var pop := 1.0 + 0.35 * float(player.boost_kick)   # it pops in as you take it
	var r := RING_R * pop
	_ring.draw_circle(c, r + RING_W, Color(0.03, 0.035, 0.045, 0.7))
	_ring.draw_arc(c, r, 0.0, TAU, 48, Color(1, 1, 1, 0.15), RING_W, true)
	var col := BLUE.lerp(Color(1, 1, 1), 0.6) if blink else BLUE
	_ring.draw_arc(c, r, -PI * 0.5, -PI * 0.5 + TAU * left, 48, col, RING_W, true)
	var pts := PackedVector2Array()
	for v in BOLT:
		pts.append(c + (v as Vector2) * r * 1.15)
	_ring.draw_colored_polygon(pts, YELLOW if not blink else Color(1, 1, 1))
