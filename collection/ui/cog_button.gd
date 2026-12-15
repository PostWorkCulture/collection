extends Button
## The start screen's settings button, top right (Pete, 15 Dec: "Settings cog should be top right of the screen which has
## controls inside too"): a round button of dark glass with a cog drawn in code. With focus (the mouse over it, or the
## keys) it turns a little, its cog goes from grey to white and it gets a white rim.

const UI := preload("res://ui/ui_style.gd")
const D := 64.0     # across
const TEETH := 8

var _k := 0.0       # 0 → 1 with focus
var _turn := 0.0

func _init() -> void:
	text = ""
	tooltip_text = "Settings and controls"
	focus_mode = Control.FOCUS_ALL
	custom_minimum_size = Vector2(D, D)
	for st in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		add_theme_stylebox_override(st, StyleBoxEmpty.new())
	mouse_entered.connect(grab_focus)

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	var k := move_toward(_k, 1.0 if has_focus() else 0.0, delta * 7.0)
	var turn := lerpf(_turn, 0.5 * k, minf(1.0, delta * 10.0))   # (an eighth of a turn with focus)
	if k != _k or absf(turn - _turn) > 0.0005:
		_k = k
		_turn = turn
		queue_redraw()

func _draw() -> void:
	var c := size * 0.5
	var r := minf(size.x, size.y) * 0.5
	var held := get_draw_mode() == DRAW_PRESSED or get_draw_mode() == DRAW_HOVER_PRESSED
	draw_circle(c, r - 1.0, Color(0.05, 0.05, 0.07, 0.72).lerp(Color(0.11, 0.11, 0.14, 0.88), _k), true, -1.0, true)
	draw_arc(c, r - 1.5, 0.0, TAU, 64, Color(1, 1, 1, 0.16).lerp(Color(1, 1, 1, 0.95), _k), lerpf(1.5, 3.0, _k), true)
	# the cog: a ring of square-ish teeth round a body, a hole in the middle
	var ink := Color(1, 1, 1, 0.62).lerp(Color.WHITE, _k)
	if held:
		ink = UI.GOLD
	var out := r * 0.52
	var body := r * 0.38
	var pts := PackedVector2Array()
	var n := TEETH * 4
	for i in n:
		var a := _turn + TAU * (float(i) + 0.5) / float(n) - PI * 0.5
		var on := (i % 4) < 2   # two points out on each tooth, two back on the body between
		pts.append(c + Vector2.from_angle(a) * (out if on else body))
	draw_colored_polygon(pts, ink)
	var edge := pts.duplicate()
	edge.append(pts[0])
	draw_polyline(edge, ink, 1.2, true)
	draw_circle(c, body * 0.98, ink, true, -1.0, true)
	draw_circle(c, r * 0.16, Color(0.05, 0.05, 0.07, 1.0).lerp(Color(0.11, 0.11, 0.14, 1.0), _k), true, -1.0, true)
