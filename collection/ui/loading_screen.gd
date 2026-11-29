extends CanvasLayer
## The loading screen (AAA phase 6): black, the title bottom left with DESIGN §8's loading lines, and a thin gold line
## across the bottom that fills as main.gd builds the house, the players and the match; then it fades into the menu.

const UI := preload("res://ui/ui_style.gd")

var _root: Control
var _fill: ColorRect
var _track: ColorRect
var _status: Label
var _p := 0.0
var times: PackedStringArray = []   # when each step started (ms since the game started), for the checks' log

func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0, 1)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(bg)
	var m := MarginContainer.new()
	m.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right"]:
		m.add_theme_constant_override("margin_" + side, 96)
	m.add_theme_constant_override("margin_top", 64)
	m.add_theme_constant_override("margin_bottom", 72)
	_root.add_child(m)
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_END
	v.add_theme_constant_override("separation", 0)
	m.add_child(v)
	_label(v, "IMOK", 13, UI.GOLD, UI.spaced(UI.text(600), 3))
	_label(v, "COLLECTION", 120, UI.WHITE, UI.tight(UI.title(), -22, -12))
	_gap(v, 8)
	var r := ColorRect.new()
	r.color = UI.GOLD
	r.custom_minimum_size = Vector2(64, 3)
	r.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	v.add_child(r)
	_gap(v, 16)
	_label(v, "8 PLAYERS · THE MANSION", 15, UI.GREY, UI.spaced(UI.text(500), 2))
	_gap(v, 8)
	_label(v, "Start with a bat · find 10 hidden stars · cash them in at the shop outside · first to cash in wins", 16, Color(1, 1, 1, 0.72), UI.text(400))
	_gap(v, 44)
	var row := HBoxContainer.new()
	v.add_child(row)
	_status = _label(row, "", 13, UI.DIM, UI.spaced(UI.text(500), 1))
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_gap(v, 10)
	_track = ColorRect.new()
	_track.color = Color(1, 1, 1, 0.1)
	_track.custom_minimum_size.y = 2
	v.add_child(_track)
	_fill = ColorRect.new()
	_fill.color = UI.GOLD
	_fill.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	_fill.anchor_right = 0.0
	_track.add_child(_fill)

func _label(parent: Node, text: String, size: int, col: Color, font: Font) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	parent.add_child(l)
	return l

func _gap(parent: Node, h: int) -> void:
	var c := Control.new()
	c.custom_minimum_size.y = h
	parent.add_child(c)

## wait until the screen has been drawn (call before the heavy building starts)
func shown() -> void:
	await get_tree().process_frame
	await _drawn()

## the next frame on screen (headless runs draw nothing, so there it's just the next frame)
func _drawn() -> void:
	if DisplayServer.get_name() == "headless":
		await get_tree().process_frame
	else:
		await RenderingServer.frame_post_draw

## how far along (0-1) and what's happening; waits a frame so it's drawn before the next step blocks
func step(p: float, what: String) -> void:
	times.append("%s %d ms" % [what, Time.get_ticks_msec()])
	_p = maxf(_p, p)
	_status.text = what.to_upper()
	_fill.anchor_right = _p
	_fill.offset_right = 0.0
	await _drawn()

## fill the line, fade out, and go
func finish() -> void:
	await step(1.0, "Ready")
	var tw := create_tween()
	tw.tween_property(_root, "modulate:a", 0.0, 0.6).set_trans(Tween.TRANS_SINE)
	await tw.finished
	queue_free()
