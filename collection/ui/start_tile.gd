extends Button
## One choice on the start screen's rows (Pete, 15 Dec: "List all modes all at one on single row (remove arrows from
## all options)"): a rounded card of dark glass holding a mode's mark, a map's picture or a word. With focus (the mouse
## over it, or the keys) it grows a little and gets a white rim; once chosen it keeps a gold rim and a gold bar under it.
## Drawn in code; what's inside is any Control (put in with hold()).

const UI := preload("res://ui/ui_style.gd")
const RADIUS := 14
const BG := Color(0.04, 0.04, 0.06, 0.84)
const BG_ON := Color(0.1, 0.1, 0.13, 0.94)

var value := ""            # the setting's value this card stands for
var chosen := false
var _k := 0.0              # 0 → 1 with focus
var _c := 0.0              # 0 → 1 chosen
var _inner: Control        # what's inside, clipped to the card's rounded corners
var _rim_node: Control

func _init() -> void:
	text = ""
	focus_mode = Control.FOCUS_ALL
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for st in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		add_theme_stylebox_override(st, StyleBoxEmpty.new())
	_inner = Control.new()
	_inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_inner.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW   # (a picture inside keeps the card's round corners)
	_inner.set_anchors_preset(Control.PRESET_FULL_RECT)
	_inner.draw.connect(func():
		var sb := StyleBoxFlat.new()
		sb.bg_color = BG.lerp(BG_ON, _k)
		sb.set_corner_radius_all(RADIUS)
		sb.anti_aliasing = true
		_inner.draw_style_box(sb, Rect2(Vector2.ZERO, _inner.size)))
	add_child(_inner)
	_rim_node = Control.new()   # (after _inner: drawn over what's inside)
	_rim_node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rim_node.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rim_node.draw.connect(_draw_rim)
	add_child(_rim_node)
	mouse_entered.connect(grab_focus)

## put c in the card, filling it
func hold(c: Control) -> void:
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	_inner.add_child(c)

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	var k := move_toward(_k, 1.0 if has_focus() else 0.0, delta * 8.0)
	var c := move_toward(_c, 1.0 if chosen else 0.0, delta * 8.0)
	var held := get_draw_mode() == DRAW_PRESSED or get_draw_mode() == DRAW_HOVER_PRESSED
	pivot_offset = size * 0.5
	scale = Vector2.ONE * (1.0 + 0.045 * k - (0.025 if held else 0.0))
	if k != _k or c != _c:
		_k = k
		_c = c
		queue_redraw()
		_inner.queue_redraw()
		_rim_node.queue_redraw()

func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	if _c > 0.01:   # the chosen one's soft gold glow
		var glow := StyleBoxFlat.new()
		glow.bg_color = Color(UI.GOLD, 0.0)
		glow.set_corner_radius_all(RADIUS)
		glow.shadow_color = Color(UI.GOLD, 0.28 * _c)
		glow.shadow_size = 14
		glow.anti_aliasing = true
		draw_style_box(glow, r)

## the rim, over what's inside
func _draw_rim() -> void:
	var r := Rect2(Vector2.ZERO, _rim_node.size)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0)
	sb.set_corner_radius_all(RADIUS)
	sb.anti_aliasing = true
	var w := lerpf(1.5, 3.0, maxf(_k, _c))
	sb.set_border_width_all(roundi(w))
	var edge := Color(1, 1, 1, 0.16).lerp(Color(UI.GOLD, 1.0), _c)
	sb.border_color = edge.lerp(Color(1, 1, 1, 0.95), _k * (1.0 - 0.5 * _c))
	_rim_node.draw_style_box(sb, r)
	if _c > 0.01:   # a short gold bar under the chosen one
		var bw := 46.0 * _c
		var bar := StyleBoxFlat.new()
		bar.bg_color = UI.GOLD
		bar.set_corner_radius_all(2)
		bar.anti_aliasing = true
		_rim_node.draw_style_box(bar, Rect2(Vector2((r.size.x - bw) * 0.5, r.size.y + 5.0), Vector2(bw, 4)))
