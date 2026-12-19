extends Control
## Kill Race's callouts (plan_killrace.md §2 B and C, phase 2, 19 Dec): your own big moments slammed across the screen,
## between the HUD's centre message and the crosshair: DOUBLE, TRIPLE, QUAD, CHAOS!, ON FIRE, GOLDEN GUN, RAMPAGE,
## SHUTDOWN, BOUNTY, FRENZY. The word flies in from the left leaning forward, slams to size, holds, and flies off right;
## a line under it says what it was worth. Several at once (a TRIPLE that's also a SHUTDOWN) queue, each a little
## quicker while others wait; a multi-kill showing or waiting is upgraded in place (DOUBLE punches up to TRIPLE).
## In the mode's own Bungee (ui/mode_marks.gd's KILL RACE).

const UI := preload("res://ui/ui_style.gd")
const BUNGEE := "res://ui/fonts/bungee.ttf"
const SHOW := 1.15            # s each, alone
const SHOW_QUEUED := 0.75     # ... with more waiting
const IN := 0.16
const OUT := 0.2
const Y := 0.38                # its middle, of the screen's height: under the HUD's centre message (GO, FRENZY, MATCH POINT), over the crosshair
const MULTI := ["DOUBLE", "TRIPLE", "QUAD", "CHAOS!"]

var shown := 0                # (the checks) callouts shown
var last_word := ""
var _queue: Array = []        # [word, sub, col, level]
var _t := -1.0
var _pop := 0.0               # the punch when a multi-kill is upgraded in place
var _len := SHOW
var _word: Label
var _sub: Label
var _box: VBoxContainer

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box = VBoxContainer.new()
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_box.add_theme_constant_override("separation", -6)
	add_child(_box)
	_word = Label.new()
	_word.add_theme_font_override("font", load(BUNGEE) as Font)
	_word.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_word.add_theme_color_override("font_outline_color", Color(0.12, 0.02, 0.0))
	_word.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.5))
	_box.add_child(_word)
	_sub = Label.new()
	_sub.add_theme_font_override("font", UI.spaced(UI.text(800), 3))
	_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sub.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	_box.add_child(_sub)
	visible = false

func push(word: String, sub: String, col: Color, level: int) -> void:
	var e := [word, sub, col, level]
	if MULTI.has(word):
		if _t >= 0.0 and _t < _len - OUT and MULTI.has(_word.text):   # showing now: punch it up
			_show(e)
			shown += 1
			_t = minf(_t, IN)
			_len = maxf(_len, _t + SHOW_QUEUED)
			_pop = 1.0
			return
		for i in _queue.size():   # waiting: the bigger one takes its place
			if MULTI.has(String(_queue[i][0])):
				_queue[i] = e
				return
	_queue.append(e)
	if _t < 0.0:
		_next()

func clear() -> void:
	_queue.clear()
	_t = -1.0
	visible = false

func _next() -> void:
	if _queue.is_empty():
		_t = -1.0
		visible = false
		return
	var e: Array = _queue.pop_front()
	shown += 1
	_show(e)
	_t = 0.0
	_len = SHOW_QUEUED if not _queue.is_empty() else SHOW
	visible = true

func _show(e: Array) -> void:
	last_word = String(e[0])
	var h: float = get_viewport_rect().size.y
	var big := int(h * (0.074 + 0.007 * clampi(int(e[3]), 0, 5)))   # (the bigger the moment, the bigger the word)
	_word.text = String(e[0])
	_word.add_theme_font_size_override("font_size", big)
	_word.add_theme_constant_override("outline_size", maxi(6, int(big * 0.12)))
	_word.add_theme_constant_override("shadow_offset_y", maxi(3, int(big * 0.06)))
	_word.add_theme_color_override("font_color", e[2])
	_sub.text = String(e[1])
	_sub.visible = _sub.text != ""
	_sub.add_theme_font_size_override("font_size", maxi(15, int(h * 0.022)))
	_sub.add_theme_constant_override("outline_size", 8)
	_sub.add_theme_color_override("font_color", Color.WHITE)

func _process(dt: float) -> void:
	if _t < 0.0:
		return
	_t += dt
	if _t >= _len:
		_next()
		if _t < 0.0:
			return
	var vw: Vector2 = get_viewport_rect().size
	_box.size = Vector2(vw.x, 0)
	_box.reset_size()
	var bw := vw.x
	var y := vw.y * Y - _box.size.y * 0.5
	var x0 := (vw.x - _box.size.x) * 0.5
	var x := 0.0
	var a := 1.0
	var s := 1.0
	if _t < IN:   # flies in from the left, a little big, and slams
		var k := _t / IN
		x = lerpf(-bw * 0.6, 0.0, 1.0 - pow(1.0 - k, 3.0))
		s = lerpf(1.35, 1.0, k)
		a = k
	elif _t > _len - OUT:   # and off to the right
		var k2 := (_t - (_len - OUT)) / OUT
		x = lerpf(0.0, bw * 0.45, k2 * k2)
		a = 1.0 - k2
	else:   # a small settle after the slam
		var k3 := minf(1.0, (_t - IN) / 0.12)
		s = 1.0 + 0.06 * sin(k3 * PI) * (1.0 - k3)
	_box.position = Vector2(x0 + x, y)
	_box.pivot_offset = _box.size * 0.5
	_pop = maxf(0.0, _pop - dt / 0.18)
	_box.scale = Vector2.ONE * (s + 0.28 * _pop * _pop)
	_box.rotation = deg_to_rad(-4.0)
	modulate.a = a
