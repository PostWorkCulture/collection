extends CanvasLayer
## Menus (Pete, 27 Nov: "professional menus with all the options you'd typically find in an FPS shooting game, 1v1's
## menus as the foundation"; AAA phase 6, Pete 29 Nov: full screen with no card, and a premium typeface). 1v1's screens
## and options, in Collection's monochrome look with gold as the one accent: Barlow Condensed for titles and items,
## Inter for the rest (ui/ui_style.gd).
## - Start: over a slow camera through the Mansion (ui/menu_backdrop.gd, run by main.gd): the title and blurb, PLAY,
##   map, bot difficulty, Settings, Controls, Quit, in one big column in the middle (Pete, 3 Dec).
## - Pause (Esc / Start, and again to resume): the match blurred behind; what's going on (time, your stars, the bots),
##   Resume, Reset position (9 Dec: out of wherever you're stuck), Settings, Controls, Quit to menu; on the right the standings and what you're carrying.
## - Settings: tabs down the left (Graphics, Display, Sound, Mouse & controller, Crosshair & hits, Gameplay), Controls
##   and Reset all settings under them, the options on the right, Back / Resume at the bottom.
## - Controls: every action with its key or mouse button in groups; click one and press the new key (Esc cancels); a
##   key already in use swaps over; Reset keys. The controller's buttons are listed beside them.
## Along the bottom, the keys for Select and Back (the controller's buttons when one is plugged in). Works with mouse,
## keyboard or a controller, and runs while the game is paused. Every option is saved at once (autoload/settings.gd)
## and applied by main.gd (settings_changed).

signal play
signal resume
signal quit_to_menu
signal reset_position         # (9 Dec) pause → Reset position: out of wherever you're stuck
signal settings_changed(what: String)
signal select_shown(i: int)   # character select opened on cast[i] (main.gd shows the line-up)
signal select_pick(i: int)    # moved to cast[i]
signal select_back            # back to the start screen
signal select_drag(at: float) # dragging the row: the camera at this (fractional) character; INF when let go

const Crosshair := preload("res://ui/crosshair.gd")
const Weapons := preload("res://weapons/weapons.gd")
const UI := preload("res://ui/ui_style.gd")
const BLUR := preload("res://ui/menu_blur.gdshader")
const LevelBuilder := preload("res://level/level_builder.gd")
const Sfx := preload("res://audio/sfx.gd")
const Marks := preload("res://ui/mode_marks.gd")
const PlayButton := preload("res://ui/play_button.gd")
const StartTile := preload("res://ui/start_tile.gd")
const CogButton := preload("res://ui/cog_button.gd")
const Version := preload("res://ui/version.gd")
const MODE_TILE := Vector2(292, 156)   # the Mode row's cards (Pete, 11 Dec: the modes' marks on the mode selector)

const WHITE := UI.WHITE
const GREY := UI.GREY
const DIM := UI.DIM
const EDGE := UI.EDGE
const GOLD := UI.GOLD
const BLUE := UI.BLUE
const BLACK := UI.BLACK
const ITEM_DIM := 0.55   # menu items not in focus

## actions you can rebind, by group, with their names
const GROUPS := [
	["Move", [["move_forward", "Forward"], ["move_back", "Back"], ["move_left", "Left"], ["move_right", "Right"], ["jump", "Jump (twice to double jump)"], ["crouch", "Crouch"]]],
	["Fight", [["fire", "Attack (guns aim as they fire)"], ["aim", "Aim, or use your item"], ["weapon_melee", "Bat"], ["weapon_gun", "Gun"], ["interact", "Swap gun"]]],
	["Items and view", [["use_mine", "Lay mine"], ["use_stun", "Throw stun"], ["camera_toggle", "First / third person"], ["scoreboard", "Scores (hold)"], ["emote", "Dance"]]],
]
const PAD := [["Left stick", "Move"], ["Right stick", "Look"], ["RT", "Attack"], ["LT", "Aim, or use your item"], ["A", "Jump"], ["B", "Crouch"],
	["X", "Swap gun"], ["RB", "Bat / gun"], ["D-pad left", "Lay mine; binoculars"], ["D-pad right", "Throw stun"], ["D-pad down", "Scores (hold)"], ["D-pad up", "Dance"], ["Back", "Camera"], ["Start", "Pause"],
	["Hold B", "Lie flat (Hide & Seek)"], ["LT, seeking", "Throw your bat"], ["D-pad up / down", "Zoom a scope or binoculars"]]
const TABS := [["gfx", "Graphics"], ["display", "Display"], ["sound", "Sound"], ["input", "Mouse & controller"], ["xh", "Crosshair & hits"], ["game", "Gameplay"]]

var defaults := {}        # action -> its first keyboard/mouse event as set up by main.gd (for Reset keys)
var game: Node = null     # for the pause screen's cards
var player: Node = null
var screen := ""
var in_game := false      # pause menu vs start screen
var tab := "gfx"
var _blur: ColorRect      # the match (or the start camera) blurred behind pause and settings
var _blur_mat: ShaderMaterial
var _scrim: TextureRect   # dark on the left, where the text is
var _floor: TextureRect   # dark along the bottom, under the key hints
var _margin: MarginContainer
var _holder: MarginContainer   # holds the current screen
var _footer: HBoxContainer     # Select / Back hints
var _root: Control        # the current screen
var _tw: Tween
var _waiting := ""        # action waiting for a new key
var _wait_btn: Button
var _back_to := ""
var _first: Control       # what gets focus when a screen opens
var _preview: Control     # the crosshair preview (Crosshair & hits)
var _key_msg: Label
var _keys_from_settings := false
var _grab: Texture2D
var _grab_hi: Texture2D
var cast: Array = []      # [name, colour] for each character (main.gd's CAST), for character select
var build_first: Callable # (main.gd) Play on the start screen: true when it's building another map first (the Map row)
var _sel := 0
var _sel_name: Label
var _sel_count: Label
var _sel_bars: Array = []
## dragging the row (Pete, 1 Dec: "we should be able to drag the characters left and right to choose"): press anywhere
## that isn't a button and drag; the row follows, choosing as it passes each one, and settles on the nearest when you let
## go (a quick flick moves one along). A tap on someone in the row chooses them. Touch works the same (it arrives as the
## mouse). Big arrows either side of the chosen one on phones and tablets only (Pete: "big arrows on mobile").
const DRAG_PX := 260.0        # screen pixels (at 1080 high) per character
const DRAG_START := 12.0      # pixels before a press counts as a drag rather than a tap
const FLICK := 900.0          # pixels a second: a release this fast moves one along
var pick_at: Callable         # main.gd: screen point → the character there in the row, or -1
var big_arrows := false       # show the big arrows on desktop too (the checks, previews only)
var _drag_on := false
var _drag_moved := false
var _drag_from := Vector2.ZERO
var _drag_sel := 0
var _drag_at := 0.0
var _drag_v := 0.0
## Random (Pete, 4 Dec: "a random option in character select which spins the characters quickly and then slows down to
## stop on one, selected for you"): the row runs past fast, to its end and back, slows and stops on someone picked for
## you. Play or Random again lands it at once; Back leaves; nothing else answers until it stops. Its button hangs above
## the row, over the one you're on (Pete, 4 Dec: "move random to above the players"; it was an item under Play).
const RANDOM_UP := 2.5        # metres above the floor the button's middle sits (the tallest hair and ears end about 2.3)
var above_at: Callable        # main.gd: metres up → the screen point that far above the chosen one, or (-1, -1)
var _sel_random: Button
const SPIN_RATE := 9.0        # characters a second on average (it starts at twice that and slows to a stop)
const SPIN_SWEEPS := 1.5      # at least this many lengths of the row before it stops
const SPIN_MAX := 4.2         # seconds at most
const SPIN_STEP_OUT := 4.0    # below this many a second, each one it passes steps out of the row as if chosen
var _spin_on := false
var _spin_t := 0.0
var _spin_secs := 0.0
var _spin_from := 0.0
var _spin_dist := 0.0
var _spin_to := 0
## once it lands it holds on who it picked for a moment, then starts the match (Pete, 6 Dec: "it should select, show you
## what it landed on briefly then enter the game"). In the hold Play starts it now, Random spins again, Back leaves.
const LAND_HOLD := 1.6        # seconds on who it landed on before the match starts
var _land_on := false
var _land_t := 0.0

func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_viewport().gui_focus_changed.connect(_on_focus)
	_blur = ColorRect.new()
	_blur.set_anchors_preset(Control.PRESET_FULL_RECT)
	_blur_mat = ShaderMaterial.new()
	_blur_mat.shader = BLUR
	_blur.material = _blur_mat
	add_child(_blur)
	_scrim = TextureRect.new()
	_scrim.texture = UI.gradient([[0.0, Color(0, 0, 0, 0.86)], [0.38, Color(0, 0, 0, 0.6)], [0.72, Color(0, 0, 0, 0.12)], [1.0, Color(0, 0, 0, 0.28)]])
	_full(_scrim)
	add_child(_scrim)
	_floor = TextureRect.new()
	_floor.texture = UI.gradient([[0.0, Color(0, 0, 0, 0)], [0.78, Color(0, 0, 0, 0)], [1.0, Color(0, 0, 0, 0.7)]], false)
	_full(_floor)
	add_child(_floor)
	_margin = MarginContainer.new()
	_margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	_margin.add_theme_constant_override("margin_left", 96)
	_margin.add_theme_constant_override("margin_right", 96)
	_margin.add_theme_constant_override("margin_top", 64)
	_margin.add_theme_constant_override("margin_bottom", 34)
	add_child(_margin)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 22)
	_margin.add_child(col)
	_holder = MarginContainer.new()
	_holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(_holder)
	_footer = HBoxContainer.new()
	_footer.add_theme_constant_override("separation", 30)
	col.add_child(_footer)
	_grab = UI.dot(16, WHITE)
	_grab_hi = UI.dot(16, GOLD)
	Input.joy_connection_changed.connect(func(_d: int, _c: bool):
		if visible:
			_hints())
	hide_menu()

func _full(t: TextureRect) -> void:
	t.set_anchors_preset(Control.PRESET_FULL_RECT)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_SCALE
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE

func hide_menu() -> void:
	screen = ""
	visible = false

## show the menu as `kind` and set what's behind it: the start screen sees the camera clearly; pause blurs the match a
## little; settings and controls blur and darken more, so the options read cleanly
func _open(kind: String) -> void:
	visible = true
	screen = kind
	match kind:
		"start", "select":
			_blur.visible = false
			_scrim.visible = true
		"pause":
			_blur.visible = true
			_blur_mat.set_shader_parameter("lod", 2.2)
			_blur_mat.set_shader_parameter("darken", 0.2)
			_scrim.visible = true
		_:
			_blur.visible = true
			_blur_mat.set_shader_parameter("lod", 3.0)
			_blur_mat.set_shader_parameter("darken", 0.62)
			_scrim.visible = false

# ---------------------------------------------------------------- building blocks

func _box(bg: Color, edge: Color, pad: float, radius := 3) -> StyleBoxFlat:
	var st := StyleBoxFlat.new()
	st.bg_color = bg
	st.border_color = edge
	st.set_border_width_all(1)
	st.set_corner_radius_all(radius)
	st.set_content_margin_all(pad)
	st.anti_aliasing = true
	return st

## a new screen: the old one goes, the new one fades in and slides a little from the left (when it's a different screen)
func _set_screen(root: Control, animate := true) -> void:
	_quiet_until = Time.get_ticks_msec() + 250   # (its first item takes the focus: no tick for that)
	for c in _holder.get_children():
		_holder.remove_child(c)
		c.queue_free()
	_root = root
	_first = null
	_holder.add_child(root)
	if _tw:
		_tw.kill()
	if not animate:
		root.modulate.a = 1.0
		_margin.add_theme_constant_override("margin_left", 96)
		return
	root.modulate.a = 0.0
	_tw = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tw.tween_property(root, "modulate:a", 1.0, 0.24)
	_tw.tween_method(func(v: float): _margin.add_theme_constant_override("margin_left", int(v)), 74.0, 96.0, 0.3)

func _label(parent: Node, text: String, size: int, col: Color, font: Font = null, wraps := false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font if font else UI.text(400))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if wraps else TextServer.AUTOWRAP_OFF
	if parent:
		parent.add_child(l)
	return l

func _eyebrow(parent: Node, text: String, col := GREY) -> Label:
	return _label(parent, text.to_upper(), 13, col, UI.spaced(UI.text(600), 3))

func _title(parent: Node, text: String, size := 112) -> Label:
	return _label(parent, text.to_upper(), size, WHITE, UI.tight(UI.title(), -roundi(size * 0.18), -roundi(size * 0.14)))

## a short gold line under a title (1v1's rule)
func _rule(parent: Node) -> void:
	var r := ColorRect.new()
	r.color = GOLD
	r.custom_minimum_size = Vector2(64, 3)
	r.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	parent.add_child(r)

func _gap(parent: Node, h: int) -> void:
	var c := Control.new()
	c.custom_minimum_size.y = h
	parent.add_child(c)

func _ink(b: Button, col: Color) -> void:
	for k in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(k, col)

## a menu item: big condensed capitals, dimmed until it has focus (the mouse over it gives it focus), when it turns
## white, steps right and shows a gold bar on its left
func _item(parent: Node, text: String, cb: Callable, size := 34) -> Button:
	var b := Button.new()
	b.text = text.to_upper()
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.focus_mode = Control.FOCUS_ALL
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	b.add_theme_font_override("font", UI.tight(UI.title(), -roundi(size * 0.1), -roundi(size * 0.08)))
	b.add_theme_font_size_override("font_size", size)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0)
	sb.border_color = Color(GOLD, 0.0)
	sb.border_width_left = 4
	sb.content_margin_left = 0
	sb.content_margin_right = 26
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	for st in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		b.add_theme_stylebox_override(st, sb)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.set_meta("k", 0.0)
	b.set_meta("base", ITEM_DIM)
	_ink(b, Color(1, 1, 1, ITEM_DIM))
	b.mouse_entered.connect(b.grab_focus)
	b.focus_entered.connect(func(): _glide(b, sb, 1.0))
	b.focus_exited.connect(func(): _glide(b, sb, 0.0))
	b.pressed.connect(func(): _ui_press(b, text))   # (first: the item's own job may open another screen)
	b.pressed.connect(cb)
	parent.add_child(b)
	if _first == null:
		_first = b
	return b

## PLAY, the big gold button (ui/play_button.gd; Pete, 11 Dec: "a lot more special and enticing", no gold bar)
func _play_button(parent: Node, cb: Callable) -> Button:
	var b: Button = PlayButton.new()
	b.mouse_entered.connect(b.grab_focus)
	b.pressed.connect(func(): _ui_press(b, "Play"))
	b.pressed.connect(cb)
	parent.add_child(b)
	if _first == null:
		_first = b
	return b

## the menus' sounds (Pete, 7 Dec: "sound effects missing"): a soft tick as the highlight moves (ui_move), a click as
## you choose (ui_ok), a lower one going back (ui_back). Not the tick a new screen makes putting its first item in focus.
var _quiet_until := 0
func _ui_sound(n: String) -> void:
	if n == "ui_move" and Time.get_ticks_msec() < _quiet_until:
		return
	Sfx.play_ui(self, n, -4.0 if n == "ui_move" else -2.0)

func _ui_press(b: Button, text: String) -> void:
	if b.has_meta("cycle"):   # (a Mode / Map / Bots row: its own step ticks)
		return
	_ui_sound("ui_back" if text.to_lower() in ["back", "resume", "quit to menu"] else "ui_ok")

func _on_focus(c: Control) -> void:
	if visible and c and is_ancestor_of(c):
		_ui_sound("ui_move")

## an item that stays white when it isn't in focus (the open settings tab)
func _keep_lit(b: Button) -> void:
	b.set_meta("base", 1.0)
	_ink(b, WHITE)

func _glide(b: Button, sb: StyleBoxFlat, to: float) -> void:
	if not is_instance_valid(b) or not b.is_inside_tree():
		return
	var from: float = b.get_meta("k", 0.0)
	var tw := b.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_method(func(k: float):
		if not is_instance_valid(b):
			return
		b.set_meta("k", k)
		sb.content_margin_left = 22.0 * k
		sb.border_color = Color(GOLD, k)
		var base: float = b.get_meta("base", ITEM_DIM)
		_ink(b, Color(1, 1, 1, lerpf(base, 1.0, k)))
		b.update_minimum_size(), from, to, 0.16)

## a chip for choices and key bindings: outlined, white when chosen, gold edge when it has focus
func _chip(b: Button, on_fill := true) -> void:
	b.add_theme_font_override("font", UI.text(500))
	b.add_theme_font_size_override("font_size", 14)
	for state in ["normal", "hover", "pressed", "focus", "hover_pressed"]:
		var on: bool = on_fill and state in ["pressed", "hover_pressed"]
		var bg := WHITE if on else (Color(1, 1, 1, 0.09) if state == "hover" else Color(0, 0, 0, 0))
		var edge := GOLD if state == "focus" else (WHITE if on else EDGE)
		var s := _box(bg, edge, 7)
		if state == "focus":
			s.bg_color = Color(0, 0, 0, 0)
			s.set_border_width_all(2)
			s.draw_center = false
		s.content_margin_left = 14
		s.content_margin_right = 14
		b.add_theme_stylebox_override(state, s)
	for k in ["font_color", "font_hover_color", "font_focus_color"]:
		b.add_theme_color_override(k, Color(1, 1, 1, 0.82))
	b.add_theme_color_override("font_hover_color", WHITE)
	b.add_theme_color_override("font_pressed_color", BLACK if on_fill else WHITE)
	b.add_theme_color_override("font_hover_pressed_color", BLACK if on_fill else WHITE)

## a segmented choice (1v1's .seg): the chosen one is filled white
func _seg(options: Array, current: Variant, cb: Callable) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	var group := ButtonGroup.new()
	for o in options:
		var b := Button.new()
		b.text = String(o[1])
		b.toggle_mode = true
		b.button_group = group
		b.button_pressed = str(o[0]) == str(current)
		_chip(b)
		var v: Variant = o[0]
		b.pressed.connect(func():
			_ui_sound("ui_ok")
			cb.call(v))
		h.add_child(b)
		if _first == null:
			_first = b
	return h

## an options row: the name (and a short grey note under it) on the left, the control on the right
func _row(parent: Node, title: String, note: String, ctrl: Control) -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 24)
	h.custom_minimum_size.y = 60
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 2)
	left.alignment = BoxContainer.ALIGNMENT_CENTER
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_label(left, title, 16, WHITE, UI.text(500))
	if note != "":
		_label(left, note, 13, DIM, UI.text(400), true)
	h.add_child(left)
	ctrl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(ctrl)
	parent.add_child(h)
	var line := ColorRect.new()
	line.color = UI.LINE
	line.custom_minimum_size.y = 1
	parent.add_child(line)

func _changed(prop: String, v: Variant, what: String) -> void:
	Settings.set(prop, v)
	if prop == "tips":   # (one row for every mode's first-run tips: plan_modes.md phase 5)
		Settings.tips_king = bool(v)
		Settings.tips_splat = bool(v)
	Settings.save()
	if what != "":
		settings_changed.emit(what)
	if _preview:
		_preview.queue_redraw()

## every setting back to how it came (Reset all settings); in a match the bots' level stays as it began (Pete, 18 Dec)
func reset_settings() -> void:
	var bots_was: String = Settings.bots
	Settings.reset_all()
	if in_game and Settings.bots != bots_was:
		Settings.bots = bots_was
		Settings.save()

## a choice bound to a setting
func _opt(parent: Node, title: String, note: String, prop: String, options: Array, what := "") -> void:
	_row(parent, title, note, _seg(options, Settings.get(prop), func(v): _changed(prop, v, what)))

func _onoff(parent: Node, title: String, note: String, prop: String, what := "") -> void:
	_opt(parent, title, note, prop, [[true, "On"], [false, "Off"]], what)

## a slider bound to a setting, its value shown beside it (shown = how to write it)
func _slide(parent: Node, title: String, note: String, prop: String, lo: float, hi: float, step: float, shown: Callable, what := "") -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 16)
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.value = float(Settings.get(prop))
	s.custom_minimum_size = Vector2(250, 24)
	var track := StyleBoxFlat.new()
	track.bg_color = Color(1, 1, 1, 0.16)
	track.content_margin_top = 1.5
	track.content_margin_bottom = 1.5
	var filled := track.duplicate() as StyleBoxFlat
	filled.bg_color = WHITE
	var filled_hi := track.duplicate() as StyleBoxFlat
	filled_hi.bg_color = GOLD
	s.add_theme_stylebox_override("slider", track)
	s.add_theme_stylebox_override("grabber_area", filled)
	s.add_theme_stylebox_override("grabber_area_highlight", filled_hi)
	s.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	s.add_theme_icon_override("grabber", _grab)
	s.add_theme_icon_override("grabber_highlight", _grab_hi)
	var val := _label(null, shown.call(s.value), 15, WHITE, UI.text(500))
	val.custom_minimum_size.x = 56
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var whole := step >= 1.0
	s.value_changed.connect(func(v):
		val.text = shown.call(v)
		_changed(prop, int(v) if whole and typeof(Settings.get(prop)) == TYPE_INT else v, what))
	h.add_child(s)
	h.add_child(val)
	if _first == null:
		_first = s
	_row(parent, title, note, h)

## a slider in ten notches shown 1 to 10 (Pete, 12 Dec: "options should also have notches of 1-10 so for e.g.
## sensitivity maxes at 10 and you can scroll up 1,2,3,4"): notch n is lo + (n - 1) × each in the setting's own units,
## a value saved between notches shows the nearest
func _notches(parent: Node, title: String, note: String, prop: String, lo: float, each: float, what := "") -> void:
	_slide(parent, title, note, prop, lo, lo + 9.0 * each, each, func(v): return "%d" % (roundi((float(v) - lo) / each) + 1), what)

func _focus() -> void:
	if _first:
		var id := _first.get_instance_id()
		(func() -> void:   # (gone by then if another screen opened the same frame: Play with another map built)
			var b := instance_from_id(id) as Control
			if b and b.is_inside_tree():
				b.grab_focus()).call_deferred()

func _vbox(sep := 10) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	return v

## a dark glass panel for the side cards (how it plays, keys, standings, what you carry)
func _panel(parent: Node, title: String, width := 470) -> VBoxContainer:
	var pc := PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.015, 0.015, 0.02, 0.66)
	st.border_color = Color(1, 1, 1, 0.08)
	st.border_width_top = 1
	st.set_corner_radius_all(3)
	st.set_content_margin_all(24)
	pc.add_theme_stylebox_override("panel", st)
	pc.custom_minimum_size.x = width
	pc.size_flags_horizontal = Control.SIZE_SHRINK_END
	parent.add_child(pc)
	var v := _vbox(12)
	pc.add_child(v)
	_eyebrow(v, title)
	return v

## two-column lines: a grey key on the left, the text on the right
func _pairs(parent: Node, pairs: Array, key_w := 110) -> void:
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 16)
	g.add_theme_constant_override("v_separation", 7)
	for p in pairs:
		var k := _label(g, String(p[0]), 14, GREY, UI.text(600))
		k.custom_minimum_size.x = key_w
		_label(g, String(p[1]), 14, Color(1, 1, 1, 0.88), UI.text(400), true).custom_minimum_size.x = 290
	parent.add_child(g)

## a key or button as a small outlined cap
func _cap(parent: Node, text: String, round_cap := false) -> void:
	var pc := PanelContainer.new()
	var st := _box(Color(1, 1, 1, 0.06), Color(1, 1, 1, 0.5), 0, 11 if round_cap else 4)
	st.content_margin_left = 6 if round_cap else 8
	st.content_margin_right = 6 if round_cap else 8
	st.content_margin_top = 2
	st.content_margin_bottom = 2
	pc.add_theme_stylebox_override("panel", st)
	pc.custom_minimum_size = Vector2(22, 22)
	var l := _label(pc, text, 12, WHITE, UI.text(600))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	parent.add_child(pc)

## the key hints along the bottom, for the keyboard or (when one is plugged in) the controller
var version_label: Label   # (the checks)
var log_opens := 0         # (the checks) Log folder pressed
var bots_locked := false   # (the checks) Settings → Gameplay drew Bots as words only (in a match)

func _hints() -> void:
	for c in _footer.get_children():
		_footer.remove_child(c)
		c.queue_free()
	var pad := not Input.get_connected_joypads().is_empty()
	var list: Array = []
	if screen == "select":
		list = [["◀ ▶", "Choose", false], ["A", "Select", true], ["B", "Back", true]] if pad else \
				[["← →", "Choose", false], ["Enter", "Select", false], ["Esc", "Back", false]]
	elif pad:
		list = [["D-pad", "Navigate", false], ["A", "Select", true]]
		if screen == "pause":
			list.append(["B", "Resume", true])
		elif screen != "start":
			list.append(["B", "Back", true])
	else:
		list = [["↑ ↓ ← →" if screen == "start" else "↑ ↓", "Navigate", false], ["Enter", "Select", false]]   # (the start screen's rows go across, 15 Dec)
		if screen == "pause":
			list.append(["Esc", "Resume", false])
		elif screen in ["settings", "keys", "quit"]:
			list.append(["Esc", "Back", false])
		if screen == "settings":
			list.append(["← →", "Change", false])
	for h in list:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 9)
		_cap(row, String(h[0]), bool(h[2]))
		var l := _label(row, String(h[1]).to_upper(), 12, Color(1, 1, 1, 0.62), UI.spaced(UI.text(600), 2))
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_footer.add_child(row)
	if screen in ["start", "pause"]:   # (18 Dec, the review's T7) which build this is, small at the line's far end
		var fill := Control.new()
		fill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_footer.add_child(fill)
		version_label = _label(_footer, Version.text(), 12, Color(1, 1, 1, 0.4), UI.spaced(UI.text(500), 1))
		version_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER

# ---------------------------------------------------------------- start

## the map's own words (level_builder.gd text())
func _map_text(what: String) -> String:
	if game and game.level and game.level.has_method("text"):
		return game.level.text(what)
	return ""

## the start screen (Pete, 15 Dec: "the initial menu needs a rejig"): FunTazeeYah at the top and nothing under it but
## the choices, each a row of cards with all of its choices at once (no arrows). Only Mode to begin with; once a mode is
## chosen (or Random) the maps come in under it, once a map is chosen the Bots row, and once that's chosen Start as if
## it's Hide & Seek. The settings cog top right (Controls are inside Settings); at the bottom PLAY, and QUIT, a smaller
## grey PLAY. PLAY waits, dimmed, till every row is chosen. Each row's room is kept from the start, so nothing moves as
## the next comes in. The choices made are kept till the game closes: back from a match or from Settings, all the rows
## are out with what you chose. Mode answers at once (the rules swapped in this world); Map is built when you press Play.
const MODE_CHOICES := [["collection", "Star Hunt"], ["hide", "Hide & Seek"], ["king", "King of the Hill"], ["splat", "Sniper Splat!"], ["race", "Kill Race"], ["random", "Random"]]
const BOTS_CHOICES := [["easy", "Easy"], ["normal", "Normal"], ["hard", "Hard"], ["random", "Random"]]
const ROLE_CHOICES := [["hider", "Hider"], ["seeker", "Seeker"], ["random", "Random"]]
const TILE_GAP := 16
const ROW_W := 1640.0             # the widest a row may be
const MAP_TILE := Vector2(292, 164)
const WORD_TILE := Vector2(196, 60)
const MAP_PIC := "res://ui/map_preview/%s_1.jpg"

## the map on the start screen: the one chosen on its Map row (built when you press Play, if it isn't the one here)
var map_picked := ""
func _start_map() -> String:
	if map_picked != "":
		return map_picked
	return String(game.level.map) if game and game.level else "mansion"

var _rows := {}          # setting -> [its row (faded in when it's its turn), [its cards]]
var _play_btn: Button
var _quit_btn: Button
var _cog: Button

## a mode's rules (Pete, 16 Dec: "add clear game rules for each game mode that appear when you hover over each mode"):
## a card of dark glass just under the mode's card, over the rows below it (it takes no room and no clicks), with the
## mode's mark and its rules one to a line, the same lines the countdown shows (collection_game.gd rules_for). It comes
## with the mouse on a mode's card or the keys' focus on it, and goes when neither is.
const RULES_W := 680.0
const RULES_SIZE := 25
var _rules_card: PanelContainer
var _rules_for: Control      # the mode card it's showing for
var _rules_tw: Tween
var _keys_last := false      # the last thing used was the keys or a pad (not the mouse)

func _rules_show(tile: Control, v: String) -> void:
	if not is_instance_valid(_root) or not game or not game.has_method("rules_for"):
		return
	if _rules_for == tile and is_instance_valid(_rules_card):
		return
	if is_instance_valid(_rules_card):
		_rules_card.queue_free()
	_rules_for = tile
	var pc := PanelContainer.new()
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pc.z_index = 5
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.03, 0.03, 0.045, 0.95)
	st.border_color = Color(1, 1, 1, 0.14)
	st.set_border_width_all(1)
	st.set_corner_radius_all(16)
	st.shadow_color = Color(0, 0, 0, 0.45)
	st.shadow_size = 18
	st.content_margin_left = 30
	st.content_margin_right = 30
	st.content_margin_top = 22
	st.content_margin_bottom = 26
	st.anti_aliasing = true
	pc.add_theme_stylebox_override("panel", st)
	var v_box := _vbox(10)
	v_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pc.add_child(v_box)
	var head := CenterContainer.new()
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mark: Control = Marks.make(v, 128.0)
	head.add_child(mark if mark else _word(v, 40))
	v_box.add_child(head)
	_gap(v_box, 4)
	for line in game.rules_for(v):
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var dot := Control.new()   # a gold dot by each rule
		dot.custom_minimum_size = Vector2(8, 8)
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dot.draw.connect(func(): dot.draw_circle(Vector2(4, 4), 4.0, GOLD, true, -1.0, true))
		row.add_child(dot)
		var l := _label(row, String(line), RULES_SIZE, Color(1, 1, 1, 0.92), UI.text(500), true)
		l.custom_minimum_size.x = RULES_W - 22.0
		l.set_meta("rule", true)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v_box.add_child(row)
	_root.add_child(pc)
	_rules_card = pc
	pc.modulate.a = 0.0
	_rules_place.call_deferred(pc, tile)

## under the mode's card, centred on it, kept on the screen; then it fades in and drops into place
func _rules_place(pc: PanelContainer, tile: Control) -> void:
	if not is_instance_valid(pc) or not is_instance_valid(tile) or pc != _rules_card:
		return
	pc.reset_size()
	var k: float = (_start_col.scale.x if is_instance_valid(_start_col) else 1.0)
	pc.scale = Vector2(k, k)
	var r := tile.get_global_rect()   # (in the root's own room from here: the start column may be drawn smaller, _fit_start)
	var inv := _root.get_global_transform().affine_inverse()
	var mid: Vector2 = inv * Vector2(r.get_center().x, r.end.y)
	var w := pc.size.x * k
	var to := Vector2(clampf(mid.x - w * 0.5, 0.0, maxf(0.0, _root.size.x - w)), mid.y + 20.0 * k)
	pc.position = to + Vector2(0, -10)
	if _rules_tw:
		_rules_tw.kill()
	_rules_tw = pc.create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_rules_tw.tween_property(pc, "modulate:a", 1.0, 0.16)
	_rules_tw.tween_property(pc, "position", to, 0.2)

func _rules_hide(tile: Control) -> void:
	if tile != _rules_for:
		return
	# (kept while the mouse is still on it, or while it has the focus the keys gave it: the mouse puts the focus on a
	# card it passes over, and that focus stays when it moves off)
	if tile.get_global_rect().has_point(tile.get_global_mouse_position()) or ((tile as Button).has_focus() and _keys_last):
		return
	_rules_for = null
	if is_instance_valid(_rules_card):
		var pc := _rules_card
		_rules_card = null
		var tw := pc.create_tween()
		tw.tween_property(pc, "modulate:a", 0.0, 0.1)
		tw.tween_callback(pc.queue_free)

## the rows chosen (kept on Settings, so a map built at Play doesn't forget them), and between launches too (Pete, 16 Dec:
## "Yes, remember them"): the game opens with your last choices chosen and PLAY ready (not for the checks, which share
## Pete's settings file and walk the rows from the start)
func _done() -> Dictionary:
	if not Settings.has_meta("start_done"):
		var d := {}
		if not bool(Settings.get_meta("checks", false)):
			for p in Settings.start_done:
				d[String(p)] = true
		Settings.set_meta("start_done", d)
	return Settings.get_meta("start_done")

func _remember_done() -> void:
	if bool(Settings.get_meta("checks", false)):
		return
	var rows: Array = _done().keys()
	if rows != Settings.start_done:
		Settings.start_done = rows
		Settings.save_one("start_done")

## the rows this mode asks for, in order (Start as only for Hide & Seek, Pete 13 Dec)
func _needed() -> Array:
	var need := ["mode", "map", "bots"]
	if String(Settings.mode) == "hide":
		need.append("hide_role")
	return need

## the next row still to choose, or "" when they all are (PLAY is ready)
func _next_step() -> String:
	for p in _needed():
		if not _done().has(p):
			return p
	return ""

## whether a row is out: one this mode asks for, with every row above it chosen
func row_shown(prop: String) -> bool:
	for p in _needed():
		if p == prop:
			return true
		if not _done().has(p):
			return false
	return false

## (the checks) the value of the card chosen on a row, "" while none is
func tile_on(prop: String) -> String:
	return String(Settings.get(prop)) if _done().has(prop) else ""

## (the checks) choose the next card along on a row, as a click on it would
func pick_next(prop: String) -> void:
	var opts: Array = _choices(prop)
	var at := 0
	for i in opts.size():
		if str(opts[i][0]) == String(Settings.get(prop)):
			at = i
	_pick(prop, str(opts[(at + 1) % opts.size()][0]), _what(prop))

## (the checks) say every row has been chosen
func choose_all() -> void:
	for p in ["mode", "map", "bots", "hide_role"]:
		_done()[p] = true
	refresh_start()

func _choices(prop: String) -> Array:
	match prop:
		"mode": return MODE_CHOICES
		"map": return LevelBuilder.Maps.choices()
		"bots": return BOTS_CHOICES
	return ROLE_CHOICES

func _what(prop: String) -> String:
	return "" if prop == "hide_role" else prop

## (main.gd) after the Mode or Map changed: the rows out and the cards chosen again
func refresh_start() -> void:
	_show_rows(true)

func _show_rows(animate: bool) -> void:
	for p in _rows:
		var row: Control = _rows[p][0]
		if not is_instance_valid(row):
			continue
		var on := row_shown(p)
		for t in _rows[p][1]:
			var tile := t as StartTile
			tile.chosen = _done().has(p) and tile.value == String(Settings.get(p))
			tile.focus_mode = Control.FOCUS_ALL if on else Control.FOCUS_NONE
			tile.mouse_filter = Control.MOUSE_FILTER_STOP if on else Control.MOUSE_FILTER_IGNORE
		var to := 1.0 if on else 0.0
		if row.has_meta("tw"):
			var old: Tween = row.get_meta("tw")
			if old and old.is_valid():
				old.kill()
		if not animate or not row.is_inside_tree():
			row.modulate.a = to
			continue
		if is_equal_approx(row.modulate.a, to):
			continue
		var tw := row.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(row, "modulate:a", to, 0.3 if on else 0.15)
		row.set_meta("tw", tw)
	if _play_btn and is_instance_valid(_play_btn):
		_play_btn.modulate.a = 1.0 if _next_step() == "" else 0.32

## a card chosen: saved (and answered at once by main.gd), and the next row comes out with the focus on it
func _pick(prop: String, v: String, what: String) -> void:
	var was := _next_step()
	_done()[prop] = true
	_remember_done()
	if String(Settings.get(prop)) != v:
		_changed(prop, v, what)   # (main.gd swaps the mode in, or puts the map's pictures behind)
	_ui_sound("ui_ok")
	_show_rows(true)
	var nxt := _next_step()
	if nxt == "":
		if was != "":   # (the last row chosen: on to PLAY; changing one with all chosen, the focus stays put)
			_play_btn.grab_focus()
	elif nxt != prop:
		_row_focus(nxt).grab_focus()

## the card on a row to put the focus on: the one saved, or its first
func _row_focus(prop: String) -> Control:
	var tiles: Array = _rows[prop][1]
	for t in tiles:
		if (t as StartTile).value == String(Settings.get(prop)):
			return t
	return tiles[0]

## a row of cards under a small spaced name
func _step_row(parent: Node, prop: String, title: String, tile: Vector2, inside: Callable) -> void:
	var box := _vbox(10)
	box.modulate.a = 0.0
	parent.add_child(box)
	var head := _label(box, title.to_upper(), 19, Color(1, 1, 1, 0.82), UI.spaced(UI.text(700), 5))
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", TILE_GAP)
	box.add_child(row)
	var tiles: Array = []
	for o in _choices(prop):
		var v := str(o[0])
		var t := StartTile.new()
		t.value = v
		if prop != "mode":   # (the modes have their rules card instead)
			t.tooltip_text = String(o[1])
		t.custom_minimum_size = tile
		t.hold(inside.call(v, String(o[1])))
		t.pressed.connect(func(): _pick(prop, v, _what(prop)))
		if prop == "mode":   # (Pete, 16 Dec) its rules on a card under it, while the mouse is on it or it has the keys' focus
			t.focus_entered.connect(func():
				if _keys_last:   # (not the focus the screen puts on its first card as it opens)
					_rules_show(t, v))
			t.mouse_entered.connect(func(): _rules_show(t, v))
			t.focus_exited.connect(func(): _rules_hide(t))
			t.mouse_exited.connect(func(): _rules_hide(t))
		row.add_child(t)
		tiles.append(t)
	_rows[prop] = [box, tiles]

## a word on a card: Random's, the bots' levels, hider and seeker
func _word(text: String, size := 30) -> Control:
	var c := CenterContainer.new()
	var l := _label(c, text.to_upper(), size, WHITE, UI.tight(UI.title(), -roundi(size * 0.1), -roundi(size * 0.08)))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return c

## a mode's card: its mark (ui/mode_marks.gd), Random its name
func _mode_inside(v: String, h: float) -> Control:
	var c := CenterContainer.new()
	var m: Control = Marks.make(v, h)
	if m:
		c.add_child(m)
		return c
	c.queue_free()
	return _word(v, roundi(minf(h * 0.36, 52.0)))

## a picture filling its card, cut to fit (the map previews are wider than the cards)
func _pic(path: String) -> TextureRect:
	var r := TextureRect.new()
	r.texture = load(path) if ResourceLoader.exists(path) else null
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	r.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS   # (smooth, much smaller than the picture)
	r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r.size_flags_vertical = Control.SIZE_EXPAND_FILL
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r

## a map's card: its picture with its name along the bottom; Random, the three maps side by side, dimmed, under its name
func _map_inside(v: String, label: String) -> Control:
	var c := Control.new()
	if v == "random":
		var strip := HBoxContainer.new()
		strip.add_theme_constant_override("separation", 0)
		strip.set_anchors_preset(Control.PRESET_FULL_RECT)
		strip.modulate = Color(0.42, 0.42, 0.46)
		c.add_child(strip)
		for m in LevelBuilder.Maps.ORDER:
			strip.add_child(_pic(MAP_PIC % m))
		var w := _word("Random", 40)
		w.set_anchors_preset(Control.PRESET_FULL_RECT)
		c.add_child(w)
		return c
	var pic := _pic(MAP_PIC % v)
	pic.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.add_child(pic)
	var shade := TextureRect.new()   # dark along the bottom, under the name
	shade.texture = UI.gradient([[0.0, Color(0, 0, 0, 0)], [0.5, Color(0, 0, 0, 0)], [1.0, Color(0, 0, 0, 0.78)]], false)
	_full(shade)
	c.add_child(shade)
	var name_l := _label(c, label.to_upper(), 28, WHITE, UI.tight(UI.title(), -3, -2))
	name_l.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	name_l.offset_left = 16
	name_l.offset_top = -44
	name_l.offset_bottom = -10
	name_l.offset_right = MAP_TILE.x - 16
	name_l.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	return c

func show_start() -> void:
	in_game = false
	var animate := screen != "start"
	_open("start")
	var root := Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_set_screen(root, animate)
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.set_anchors_preset(Control.PRESET_FULL_RECT)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(h)
	var col := _vbox(0)
	# (15 Dec) the column sits in a plain holder, so it can be drawn smaller when it's taller than the screen (_fit_start)
	var wrap := Control.new()
	wrap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(wrap)
	wrap.add_child(col)
	_start_wrap = wrap
	_start_col = col
	# the game's own title, FunTazeeYah, with its three colour bars (Pete, 11 Dec: B3; "remove imok completely")
	col.add_child(Marks.title(136))
	_gap(col, 34)
	var steps := _vbox(30)
	col.add_child(steps)
	_rows.clear()
	_rules_for = null   # (its card went with the old screen)
	_rules_card = null
	_first = null
	# a card a mode across (six with Kill Race, 18 Dec), the modes' marks as big as fits inside them (each mark's own shape:
	# some wide, some tall)
	var nm: int = MODE_CHOICES.size()
	var mode_tile := Vector2(minf(MODE_TILE.x, floorf((ROW_W - TILE_GAP * (nm - 1)) / float(nm))), MODE_TILE.y)
	var most := Vector2.ONE
	for o in MODE_CHOICES:
		var m: Control = Marks.make(str(o[0]), 100.0)
		if m:
			most = most.max(m.get_combined_minimum_size())
			m.free()
	var mark_h := minf((mode_tile.x - 48.0) * 100.0 / most.x, (mode_tile.y - 36.0) * 100.0 / most.y)
	_step_row(steps, "mode", "Mode", mode_tile, func(v: String, _l: String) -> Control: return _mode_inside(v, mark_h))
	_step_row(steps, "map", "Map", MAP_TILE, _map_inside)
	_step_row(steps, "bots", "Bots", WORD_TILE, func(_v: String, l: String) -> Control: return _word(l))
	_step_row(steps, "hide_role", "Start as", WORD_TILE, func(_v: String, l: String) -> Control: return _word(l))
	_gap(col, 40)
	var foot := _vbox(16)
	col.add_child(foot)
	_play_btn = _play_button(foot, _start_play)
	var quit := PlayButton.new()
	quit.as_quit()
	_quit_btn = quit
	_quit_btn.mouse_entered.connect(_quit_btn.grab_focus)
	_quit_btn.pressed.connect(func(): _ui_press(_quit_btn, "Quit"))
	_quit_btn.pressed.connect(show_quit)
	foot.add_child(_quit_btn)
	# the settings cog, top right of the screen (Pete, 15 Dec); Controls are inside Settings
	_cog = CogButton.new()
	_cog.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_cog.offset_left = -CogButton.D + 44.0
	_cog.offset_right = 44.0
	_cog.offset_top = -30.0
	_cog.offset_bottom = -30.0 + CogButton.D
	_cog.pressed.connect(func(): _ui_press(_cog, "Settings"))
	_cog.pressed.connect(func(): show_settings("start"))
	root.add_child(_cog)
	_show_rows(false)
	var nxt := _next_step()
	_first = _play_btn if nxt == "" else _row_focus(nxt)
	_hints()
	_focus()
	col.minimum_size_changed.connect(_fit_start, CONNECT_DEFERRED)
	if not get_viewport().size_changed.is_connected(_fit_start):
		get_viewport().size_changed.connect(_fit_start)
	_fit_start()

## PLAY: on to character select once every row is chosen; before that, it takes you to the next row to choose
func _start_play() -> void:
	var nxt := _next_step()
	if nxt != "":
		_row_focus(nxt).grab_focus()
		return
	if build_first.is_valid() and build_first.call():
		return   # (another map chosen: main.gd builds it, then opens character select)
	if cast.is_empty():
		hide_menu()
		play.emit()
	else:
		show_select()

## (15 Dec) the start column can be taller than the screen has room for, so it's drawn as much smaller as it takes to
## fit, inside a holder of that size
const START_FRAME := 142.0   # the top margin, the key hints and their gap, the bottom margin
var _start_wrap: Control
var _start_col: Control

func _fit_start() -> void:
	if not is_instance_valid(_start_wrap) or not is_instance_valid(_start_col) or not _start_col.is_inside_tree():
		return
	var need := _start_col.get_combined_minimum_size()
	var room: float = get_viewport().get_visible_rect().size.y - START_FRAME
	var k := clampf(room / maxf(1.0, need.y), 0.6, 1.0)
	_start_col.position = Vector2.ZERO
	_start_col.size = need
	_start_col.scale = Vector2(k, k)
	_start_wrap.custom_minimum_size = need * k

# ---------------------------------------------------------------- character select

func _cid(i: int) -> String:
	return String(cast[i][0]).to_lower().replace(" ", "")

## character select (AAA phase 6): PLAY on the start screen comes here. The cast stand in a row behind (main.gd's
## line-up); left and right (or the arrows, the bars, the wheel) choose; Play starts the match as them. Your choice is
## remembered for next time and left out of the bots.
func show_select() -> void:
	in_game = false
	var animate := screen != "select"
	_sel = 0
	for i in cast.size():
		if _cid(i) == String(Settings.character):
			_sel = i
	_open("select")
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 40)
	_set_screen(h, animate)
	var left := _vbox(0)
	left.custom_minimum_size.x = 560
	h.add_child(left)
	_eyebrow(left, "Choose your character", GOLD)
	_gap(left, 10)
	_sel_name = _title(left, "", 124)
	_gap(left, 6)
	_rule(left)
	_gap(left, 22)
	var nav := HBoxContainer.new()
	nav.add_theme_constant_override("separation", 14)
	left.add_child(nav)
	nav.add_child(_arrow("‹", -1))
	_sel_count = _label(nav, "", 15, GREY, UI.spaced(UI.text(500), 2))
	_sel_count.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_sel_count.custom_minimum_size.x = 74
	_sel_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nav.add_child(_arrow("›", 1))
	_gap(left, 12)
	var bars := HBoxContainer.new()
	bars.add_theme_constant_override("separation", 6)
	left.add_child(bars)
	_sel_bars.clear()
	for i in cast.size():
		var b := Button.new()
		b.flat = true
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(30, 14)
		b.tooltip_text = String(cast[i][0])
		for st in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
			b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
		var bar := ColorRect.new()
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.anchor_left = 0.0
		bar.anchor_right = 1.0
		bar.anchor_top = 0.5
		bar.anchor_bottom = 0.5
		bar.offset_top = -1.5
		bar.offset_bottom = 1.5
		b.add_child(bar)
		var at := i
		b.pressed.connect(func(): _select_to(at))
		b.mouse_entered.connect(func(): bar.color = WHITE if at != _sel else GOLD)
		b.mouse_exited.connect(func(): _select_show(false))
		bars.add_child(b)
		_sel_bars.append(bar)
	var fill := Control.new()
	fill.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(fill)
	var items := _vbox(4)
	left.add_child(items)
	_first = null
	var p := _play_button(items, _select_play)   # (the same gold PLAY as the start screen's)
	p.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_gap(items, 14)
	_item(items, "Back", _select_back)
	_first = p
	var spare := Control.new()
	spare.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spare.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(spare)
	_sel_random = _random_button()
	spare.add_child(_sel_random)
	p.focus_neighbor_top = p.get_path_to(_sel_random)   # Up from Play reaches it, Down comes back
	_sel_random.focus_neighbor_bottom = _sel_random.get_path_to(p)
	spare.item_rect_changed.connect(_place_random)   # (the screen slides in, and the window can change size)
	if touch_ui():
		spare.add_child(_big_arrow(-1))
		spare.add_child(_big_arrow(1))
	_drag_on = false
	_spin_on = false
	_land_on = false
	_select_show(false)
	_hints()
	_focus()
	select_shown.emit(_sel)
	_place_random.call_deferred()

## Random's button: a dark pill with a thin edge, gold when the mouse or the focus is on it
func _random_button() -> Button:
	var b := Button.new()
	b.name = "RandomButton"
	b.text = "RANDOM"
	b.focus_mode = Control.FOCUS_ALL
	b.add_theme_font_override("font", UI.spaced(UI.title(), 2))
	b.add_theme_font_size_override("font_size", 30)
	b.add_theme_color_override("font_color", WHITE)
	for k in ["font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(k, GOLD)
	var sb := _box(Color(0, 0, 0, 0.42), EDGE, 0, 24)
	var hi := _box(Color(0, 0, 0, 0.6), GOLD, 0, 24)
	for st: StyleBoxFlat in [sb, hi]:
		st.content_margin_left = 30
		st.content_margin_right = 30
		st.content_margin_top = 5
		st.content_margin_bottom = 7
	b.add_theme_stylebox_override("normal", sb)
	for k in ["hover", "pressed", "hover_pressed", "focus"]:
		b.add_theme_stylebox_override(k, hi)
	b.mouse_entered.connect(b.grab_focus)
	b.pressed.connect(_select_random)
	return b

## Random's button goes above the row, over where the one you're on stands (main.gd's line-up says where that is)
func _place_random() -> void:
	if not is_instance_valid(_sel_random) or not _sel_random.is_inside_tree():
		return
	var vs: Vector2 = get_viewport().get_visible_rect().size
	var at: Vector2 = above_at.call(RANDOM_UP) if above_at.is_valid() else Vector2(-1, -1)
	if at.x < 0.0:   # no line-up to go by: where it puts them on a 16:9 screen
		at = Vector2(vs.x * 0.5 + vs.y * 0.2, vs.y * 0.065)
	_sel_random.size = _sel_random.get_combined_minimum_size()
	at.y = maxf(at.y, _sel_random.size.y * 0.5 + 12.0)
	_sel_random.global_position = at - _sel_random.size * 0.5

func _arrow(t: String, d: int) -> Button:
	var a := Button.new()
	a.text = t
	a.flat = true
	a.focus_mode = Control.FOCUS_NONE
	a.add_theme_font_override("font", UI.title())
	a.add_theme_font_size_override("font_size", 34)
	for k in ["font_color", "font_focus_color"]:
		a.add_theme_color_override(k, DIM)
	for k in ["font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		a.add_theme_color_override(k, GOLD)
	a.pressed.connect(func(): _select_to(_sel + d))
	return a

## a phone or tablet (or asked for): no mouse to aim at the small arrows, so big ones go either side of the chosen
## character. Never on desktop, touch-screen laptops included (Pete, 1 Dec: "only mobile/tablets")
func touch_ui() -> bool:
	return big_arrows or OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios")

## a big round arrow at the left or right edge of the row's side of the screen, level with the characters' chests
func _big_arrow(d: int) -> Button:
	var a := Button.new()
	a.name = "BigArrowLeft" if d < 0 else "BigArrowRight"
	a.text = "‹" if d < 0 else "›"
	a.focus_mode = Control.FOCUS_NONE
	a.add_theme_font_override("font", UI.title())
	a.add_theme_font_size_override("font_size", 92)
	a.add_theme_color_override("font_color", WHITE)
	for k in ["font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		a.add_theme_color_override(k, GOLD)
	var sb := _box(Color(0, 0, 0, 0.42), EDGE, 0, 64)
	sb.content_margin_bottom = 14   # the chevron sits a little high in the font
	var hi := _box(Color(0, 0, 0, 0.6), GOLD, 0, 64)
	hi.content_margin_bottom = 14
	a.add_theme_stylebox_override("normal", sb)
	a.add_theme_stylebox_override("focus", sb)
	a.add_theme_stylebox_override("hover", hi)
	a.add_theme_stylebox_override("pressed", hi)
	a.add_theme_stylebox_override("hover_pressed", hi)
	a.anchor_left = 0.0 if d < 0 else 1.0
	a.anchor_right = a.anchor_left
	a.anchor_top = 0.52
	a.anchor_bottom = 0.52
	a.offset_left = 0.0 if d < 0 else -128.0
	a.offset_right = a.offset_left + 128.0
	a.offset_top = -64.0
	a.offset_bottom = 64.0
	a.pressed.connect(func(): _select_to(_sel + d))
	return a

## pressing, dragging and letting go on character select (see DRAG_PX); true when the event was used
func _select_drag(e: InputEvent) -> bool:
	if _spin_on or _land_on:
		return false
	var k: float = get_viewport().get_visible_rect().size.y / 1080.0
	if e is InputEventMouseButton and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var mb := e as InputEventMouseButton
		if mb.pressed:
			if _root and _root.find_children("*", "BaseButton", true, false).any(func(b): return (b as Control).is_visible_in_tree() and (b as Control).get_global_rect().has_point(mb.position)):
				return false   # on a button: the buttons work as usual (a touch has no hover to go by)
			_drag_on = true
			_drag_moved = false
			_drag_from = mb.position
			_drag_sel = _sel
			_drag_at = float(_sel)
			_drag_v = 0.0
			return false
		if not _drag_on:
			return false
		_drag_on = false
		if not _drag_moved:   # a tap: on someone in the row, choose them
			var at: int = pick_at.call(mb.position) if pick_at.is_valid() else -1
			if at >= 0:
				_select_to(at)
			return at >= 0
		var to := clampi(roundi(_drag_at), 0, cast.size() - 1)
		if to == _drag_sel and absf(_drag_v) > FLICK * k:
			to = clampi(_drag_sel - int(signf(_drag_v)), 0, cast.size() - 1)
		_select_to(to)
		select_drag.emit(INF)
		return true
	if e is InputEventMouseMotion and _drag_on:
		var mm := e as InputEventMouseMotion
		var dx: float = mm.position.x - _drag_from.x
		if not _drag_moved and absf(dx) > DRAG_START * k:
			_drag_moved = true
		if not _drag_moved:
			return false
		# drag the row left and the camera moves on to the next one, as if you'd pushed the row along
		_drag_at = clampf(float(_drag_sel) - dx / (DRAG_PX * k), -0.35, float(cast.size() - 1) + 0.35)
		_drag_v = mm.velocity.x
		var i := clampi(roundi(_drag_at), 0, cast.size() - 1)
		if i != _sel:
			_select_to(i)
		select_drag.emit(_drag_at)
		return true
	return false

func _select_to(i: int) -> void:
	if cast.is_empty() or _spin_on or _land_on:
		return
	i = wrapi(i, 0, cast.size())
	if i == _sel:
		return
	_sel = i
	_select_show(true)
	select_pick.emit(_sel)

## the name, the count and the bars for the one chosen; the name fades and slides in when it changes
func _select_show(animate: bool) -> void:
	if not is_instance_valid(_sel_name):
		return
	_sel_name.text = String(cast[_sel][0]).to_upper()
	_sel_count.text = "%02d / %02d" % [_sel + 1, cast.size()]
	for i in _sel_bars.size():
		(_sel_bars[i] as ColorRect).color = GOLD if i == _sel else Color(1, 1, 1, 0.22)
	if animate:
		_sel_name.modulate.a = 0.0
		_sel_name.position.x = -18.0
		var tw := _sel_name.create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(_sel_name, "modulate:a", 1.0, 0.22)
		tw.tween_property(_sel_name, "position:x", 0.0, 0.3)

func _select_play() -> void:
	if _spin_on:   # mid-spin: land it (the match starts after the hold, or at once with Play again)
		_spin_stop(true)
		return
	_land_on = false
	Settings.character = _cid(_sel)
	Settings.save()
	hide_menu()
	play.emit()

func _select_back() -> void:
	_spin_stop(false)
	_land_on = false
	show_start()
	select_back.emit()

## Random: spin the row and stop on someone else (the checks say who with `to`)
func _select_random(to := -1) -> void:
	if _spin_on:
		_spin_stop(true)
		return
	if cast.size() < 2:
		return
	_land_on = false   # (in the hold: spin again)
	if to < 0:
		to = randi() % (cast.size() - 1)
		if to >= _sel:
			to += 1   # anyone but the one you're on
	_spin_to = clampi(to, 0, cast.size() - 1)
	var last := float(cast.size() - 1)
	_spin_from = float(_sel)
	# the row is a line, so the spin runs to its end and back. Laid out straight, the places that are `to` come twice
	# every there-and-back: stop at the first one past the least distance
	var least := _spin_from + SPIN_SWEEPS * last
	var stop := INF
	for base: float in [float(_spin_to), -float(_spin_to)]:
		stop = minf(stop, base + ceilf((least - base) / (2.0 * last)) * 2.0 * last)
	_spin_dist = stop - _spin_from
	_spin_secs = minf(_spin_dist / SPIN_RATE, SPIN_MAX)
	_spin_t = 0.0
	_spin_on = true
	_drag_on = false
	set_process(true)

## where on the row a place along the straightened-out spin is (it turns back at each end)
func _spin_fold(x: float) -> float:
	var last := float(cast.size() - 1)
	var m := fposmod(x, 2.0 * last)
	return m if m <= last else 2.0 * last - m

## the spin is over: landed on the one it was heading for, or left where it had got to (Back)
func _spin_stop(landed: bool) -> void:
	if not _spin_on:
		return
	_spin_on = false
	if landed:
		_sel = _spin_to
		_select_show(true)
		_land_pop()
		_land_on = true
		_land_t = 0.0
		set_process(true)
	select_pick.emit(_sel)
	select_drag.emit(INF)

## the name of who it landed on pops in a little bigger, so you see who you got
func _land_pop() -> void:
	if not is_instance_valid(_sel_name):
		return
	_sel_name.pivot_offset = Vector2(0.0, _sel_name.size.y * 0.5)
	_sel_name.scale = Vector2(1.3, 1.3)
	_sel_name.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).tween_property(_sel_name, "scale", Vector2.ONE, 0.45)

func _process(dt: float) -> void:
	if _land_on:
		if screen != "select" or not visible:
			_land_on = false
		else:
			_land_t += dt
			if _land_t >= LAND_HOLD:
				_select_play()
			return
	if not _spin_on:
		set_process(false)
		return
	if screen != "select" or not visible:
		_spin_stop(false)
		return
	_spin_t += dt
	var left: float = 1.0 - clampf(_spin_t / _spin_secs, 0.0, 1.0)
	if left <= 0.0:
		_spin_stop(true)
		return
	var at := _spin_fold(_spin_from + _spin_dist * (1.0 - left * left))
	var i := clampi(roundi(at), 0, cast.size() - 1)
	if i != _sel:
		_sel = i
		_select_show(false)
		if 2.0 * _spin_dist / _spin_secs * left < SPIN_STEP_OUT:
			select_pick.emit(_sel)
	select_drag.emit(at)

# ---------------------------------------------------------------- pause

## (15 Dec) Quit asks first: it's the last row of the start screen, one slip of the stick from closing the game.
## Stay has the focus; Esc (B) goes back too
func show_quit() -> void:
	in_game = false
	_open("quit")
	var v := _vbox(0)
	_set_screen(v)
	_eyebrow(v, "FunTazeeYah", GOLD)
	_gap(v, 10)
	_title(v, "Quit?", 112)
	_gap(v, 6)
	_rule(v)
	_gap(v, 18)
	_label(v, "Close the game and go back to the desktop.", 18, GREY, UI.text(500), true)
	_gap(v, 34)
	var items := _vbox(4)
	v.add_child(items)
	_first = null
	var stay := _item(items, "Stay", func(): show_start(), 60)
	_gap(items, 6)
	_item(items, "Quit game", func(): get_tree().quit())
	_first = stay
	_hints()
	_focus()

func show_pause() -> void:
	in_game = true
	var animate := screen != "pause"
	_open("pause")
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 40)
	_set_screen(h, animate)
	var left := _vbox(0)
	left.custom_minimum_size.x = 520
	h.add_child(left)
	_eyebrow(left, (game.mode_name() if game else "Star Hunt") + " · " + _map_text("name"), GOLD)
	_gap(left, 10)
	_title(left, "Paused", 112)
	_gap(left, 6)
	_rule(left)
	_gap(left, 18)
	_label(left, _pause_meta(), 15, GREY, UI.spaced(UI.text(500), 1), true)
	var fill := Control.new()
	fill.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(fill)
	var items := _vbox(4)
	left.add_child(items)
	_first = null
	var r := _item(items, "Resume", func(): hide_menu(); resume.emit(), 60)
	_gap(items, 6)
	_item(items, "Reset position", func(): hide_menu(); reset_position.emit())
	_item(items, "Settings", func(): show_settings("pause"))
	_item(items, "Controls", func(): show_keys("pause"))
	_item(items, "Quit to menu", func(): hide_menu(); quit_to_menu.emit())
	_first = r
	var right := _vbox(16)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.alignment = BoxContainer.ALIGNMENT_END
	h.add_child(right)
	_score_card(right)
	_loadout_card(right)
	_hints()
	_focus()

func _pause_meta() -> String:
	if game == null or player == null:
		return ""
	var bits: Array[String] = [game.clock_text(), "★ %d / %d" % [player.stars, game.STARS]]
	if game.king:   # King of the Hill: your points and who's king
		var k: Node = game.king.holder
		bits[1] = "Crown %d / %d" % [game.score_of(player), game.score_goal()]
		bits.append("King: " + ("you" if k == player else (String(k.display_name) if k else "nobody")))
	if game.hide_seek:   # Hide & Seek: the round, the clock and your role (plan_modes.md §3)
		var hs: Node = game.hide_seek
		bits[1] = "Round %d · best of %d" % [maxi(1, int(hs.round_i)), int(hs.ROUNDS)]
		bits.append("Seeker" if hs.is_seeker(player) else "Hider")
		var mt: int = hs.team_of(player)
		if mt >= 0:   # (the team's rounds are the score since 15 Dec)
			bits.append("Rounds: you %d, them %d" % [hs.team_wins(mt), hs.team_wins(1 - mt)])
	if game.splat:   # Splat Snipers: your eliminations and the leader's
		var top: Node = game.standings()[0] if not game.standings().is_empty() else null
		bits[1] = "%d eliminations" % game.score_of(player)
		bits.append("Top: " + ("you" if top == player else (String(top.display_name) if top else "nobody")) + " %d" % (game.score_of(top) if top else 0))
	if game.race:   # Kill Race: your points of 20 and the leader's
		var top: Node = game.standings()[0] if not game.standings().is_empty() else null
		bits[1] = "%d / %d points" % [game.score_of(player), game.score_goal()] + ("  ·  FRENZY" if game.race.frenzy else "")
		bits.append("Top: " + ("you" if top == player else (String(top.display_name) if top else "nobody")) + " %d" % (game.score_of(top) if top else 0))
	bits.append("Bots: " + String(Settings.bots).capitalize())
	return "   ·   ".join(bits)

func _score_card(parent: Node) -> void:
	var v := _panel(parent, "Standings")
	if game == null:
		return
	var g := GridContainer.new()
	g.columns = 4
	g.add_theme_constant_override("h_separation", 26)
	g.add_theme_constant_override("v_separation", 5)
	var hs: Node = game.hide_seek   # (Hide & Seek: the team and times caught, names in their team's colour; Pete, 15 Dec)
	var heads := ["Player", "Team", "", "Caught"] if hs else ["Player", "Pts" if game.king else "★", "K", "D"]
	if game.splat:   # (Splat Snipers: the eliminations are the score; K would say it twice, so the paint landed)
		heads = ["Player", "Elims", "Hits", "D"]
	if game.race:   # (Kill Race: the points, then the streak this life)
		heads = ["Player", "Pts", "Streak", "D"]
	for t in heads:
		_label(g, t.to_upper(), 11, DIM, UI.spaced(UI.text(600), 2))
	for f in game.standings():
		var col: Color = UI.col("you") if f == player else (Color(1, 1, 1, 0.4) if not f.alive else Color(1, 1, 1, 0.9))
		var ncol: Color = hs.team_col(f) if hs and hs.team_of(f) >= 0 else col
		var n := _label(g, String(f.display_name), 14, ncol, UI.text(600 if f == player else 400))
		n.custom_minimum_size.x = 250
		if hs:
			_label(g, "BLUE" if hs.team_col(f) == hs.TEAM_BLUE else "RED", 14, ncol, UI.text(600))
			_label(g, "", 14, col, UI.text(400))
		else:
			_label(g, str(game.score_of(f)), 14, GOLD if f.marked else col, UI.text(600))
			_label(g, str(game.splat.hits.get(f, 0)) if game.splat else (str(f.streak) if game.race else str(f.kills)), 14, col, UI.text(400))
		_label(g, str(hs.caught.get(f, 0)) if hs else str(f.deaths), 14, col, UI.text(400))
	v.add_child(g)

func _loadout_card(parent: Node) -> void:
	var v := _panel(parent, "You're carrying")
	if player == null:
		return
	# (16 Dec, review) what you really have: a gun gone empty says it waits for the shop; a Hide & Seek hider has no
	# bat (a bat in jail, Pete 15 Dec); the binoculars are listed (it said everyone had a bat and never listed them)
	var gun := "—"
	if player.gun_id != "":
		gun = "%s %s  ·  %s" % [String(player.gun_skin).capitalize(), Weapons.stat(player.gun_id).name, ("%d left" % player.ammo) if player.ammo > 0 else "empty: refill it at the open shop"]
	elif not player.empty_gun.is_empty():
		gun = "%s %s  ·  empty: refill it at the open shop" % [String(player.empty_gun[1]).capitalize(), Weapons.stat(String(player.empty_gun[0])).name]
	var hs: Node = game.get("hide_seek") if game else null
	var bat := String(player.bat_skin).capitalize() + " bat" + ("  ·  hits double" if player.bat_skin == "gold" else "")
	if hs != null and not hs.is_seeker(player):
		bat = "The jail's bat" if hs.is_jailed(player) else "—  (hiders punch only glass)"
	var items: Array[String] = []
	if is_instance_valid(player.get("binos")):
		items.append("Binoculars")
	if player.has_mine:
		items.append("Mine")
	if player.has_stun:
		items.append("Stun")
	if player.boost_t > 0.0:
		items.append("Boost %d s" % ceili(player.boost_t))
	_pairs(v, [["Bat", bat], ["Gun", gun],
		["Items", ", ".join(items) if not items.is_empty() else "—"]], 70)

# ---------------------------------------------------------------- settings

func show_settings(back: String, which := "") -> void:
	if back != "":
		_back_to = back
	if which != "":
		tab = which
	# (16 Dec, review) the same tab drawn again (a Graphics preset changed the options under it) keeps your place: the
	# option you were on and how far down it was scrolled (it went back to the tab, at the top)
	var keep_i := -1
	var keep_scroll := 0
	if screen == "settings" and (which == "" or which == tab) and is_instance_valid(_set_rows):
		var on := get_viewport().gui_get_focus_owner()
		if on and _set_rows.is_ancestor_of(on):
			keep_i = _focusables(_set_rows).find(on)
			keep_scroll = _set_sc.scroll_vertical
	var animate := screen != "settings"
	_open("settings")
	_preview = null
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 72)
	_set_screen(h, animate)
	# the rail: title, tabs, Controls, Reset all
	var rail := _vbox(2)
	rail.custom_minimum_size.x = 300
	h.add_child(rail)
	_eyebrow(rail, "Paused" if in_game else "FunTazeeYah", GOLD)
	_gap(rail, 10)
	_title(rail, "Settings", 76)
	_gap(rail, 6)
	_rule(rail)
	_gap(rail, 26)
	var tab_btn: Button = null
	for t in TABS:
		var id: String = t[0]
		var b := _item(rail, String(t[1]), func(): show_settings("", id), 27)
		if id == tab:
			_keep_lit(b)
			tab_btn = b
	_gap(rail, 22)
	_item(rail, "Controls  ›", func(): show_keys(_back_to), 22)
	var fill := Control.new()
	fill.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rail.add_child(fill)
	# (16 Dec, review) it asks first: the first press turns it into "SURE? PRESS AGAIN", and only a second press within
	# 4 s resets (it wiped everything, keys too, at once)
	_rst = _item(rail, "Reset all settings", func():
		if not _rst.has_meta("armed") or Time.get_ticks_msec() - int(_rst.get_meta("armed")) > 4000:
			_rst.set_meta("armed", Time.get_ticks_msec())
			_rst.text = "SURE? PRESS AGAIN"
			get_tree().create_timer(4.0).timeout.connect(func():
				if is_instance_valid(_rst) and _rst.has_meta("armed") and Time.get_ticks_msec() - int(_rst.get_meta("armed")) >= 3900:
					_rst.remove_meta("armed")
					_rst.text = "RESET ALL SETTINGS")
			return
		reset_settings()
		for act in defaults:
			_bind(act, defaults[act], false)
		settings_changed.emit("all")
		show_settings("", tab), 20)
	_rst.tooltip_text = "Everything on this menu, and your keys"
	# the body: heading, options, Back / Resume
	var body := _vbox(10)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(body)
	_gap(body, 32)
	for t in TABS:
		if t[0] == tab:
			_eyebrow(body, String(t[1]))
	var line := ColorRect.new()
	line.color = EDGE
	line.custom_minimum_size.y = 1
	body.add_child(line)
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.custom_minimum_size.y = 440
	sc.follow_focus = true   # (16 Dec, review) the keys' and a pad's focus moving down the options scrolls them along
	_thin_scroll(sc)
	body.add_child(sc)
	var gutter := MarginContainer.new()   # room for the scroll bar beside the options
	gutter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gutter.add_theme_constant_override("margin_right", 18)
	sc.add_child(gutter)
	var rows := _vbox(0)
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gutter.add_child(rows)
	_set_rows = rows
	_set_sc = sc
	_first = null
	match tab:
		"gfx": _tab_graphics(rows)
		"display": _tab_display(rows)
		"sound": _tab_sound(rows)
		"input": _tab_input(rows)
		"xh": _tab_crosshair(rows)
		"game": _tab_game(rows)
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 12)
	foot.alignment = BoxContainer.ALIGNMENT_END
	body.add_child(foot)
	var first := _first
	_item(foot, "‹  Back", _go_back, 26)
	if in_game:
		_item(foot, "Resume", func(): hide_menu(); resume.emit(), 26)
	_first = tab_btn if tab_btn else first
	_hints()
	_focus()
	if keep_i >= 0:
		_keep_place.call_deferred(keep_i, keep_scroll)

var _rst: Button             # Reset all settings (a lambda can't see a local set after it's made)
var _set_rows: Control       # the settings screen's options and their scroll, for _keep_place
var _set_sc: ScrollContainer

func _focusables(n: Node) -> Array:
	var out: Array = []
	for c in n.find_children("*", "Control", true, false):
		if (c as Control).focus_mode == Control.FOCUS_ALL and (c as Control).is_visible_in_tree():
			out.append(c)
	return out

func _keep_place(i: int, scroll: int) -> void:
	if not is_instance_valid(_set_rows):
		return
	var all := _focusables(_set_rows)
	if all.is_empty():
		return
	_set_sc.scroll_vertical = scroll
	(all[mini(i, all.size() - 1)] as Control).grab_focus()
func _thin_scroll(sc: ScrollContainer) -> void:
	var bar := sc.get_v_scroll_bar()
	var track := StyleBoxFlat.new()
	track.bg_color = Color(1, 1, 1, 0.04)
	track.content_margin_left = 2
	track.content_margin_right = 2
	var grab := StyleBoxFlat.new()
	grab.bg_color = Color(1, 1, 1, 0.28)
	grab.set_corner_radius_all(2)
	grab.content_margin_left = 2
	grab.content_margin_right = 2
	var grab_hi := grab.duplicate() as StyleBoxFlat
	grab_hi.bg_color = Color(1, 1, 1, 0.5)
	bar.add_theme_stylebox_override("scroll", track)
	bar.add_theme_stylebox_override("grabber", grab)
	bar.add_theme_stylebox_override("grabber_highlight", grab_hi)
	bar.add_theme_stylebox_override("grabber_pressed", grab_hi)

func _pct(v: float) -> String:
	return "%d%%" % roundi(v)

func _tab_graphics(p: Node) -> void:
	# a preset sets everything down to Glow; changing any of those afterwards makes it Custom (AAA phase 6)
	var presets := [["low", "Low"], ["medium", "Medium"], ["high", "High"], ["ultra", "Ultra"]]
	if Settings.preset == "custom":
		presets.append(["custom", "Custom"])
	_row(p, "Preset", "sets everything below down to Glow: Low is plain and fast, Ultra the sharpest and softest",
		_seg(presets, Settings.preset, func(v):
			if v == "custom":
				return
			Settings.apply_preset(String(v))
			Settings.save()
			settings_changed.emit("quality")
			settings_changed.emit("display")
			show_settings("", "gfx")))
	_gfx(p, "Anti-aliasing", "smooths jagged edges; MSAA is the sharpest, TAA the smoothest, FSR 2 also upscales below 100% resolution", "aa",
		[["off", "Off"], ["fxaa", "FXAA"], ["smaa", "SMAA"], ["msaa2", "MSAA 2×"], ["msaa4", "MSAA 4×"], ["taa", "TAA"], ["fsr2", "FSR 2"]], "display")
	_gfx(p, "Shadows", "how far the sun's shadows reach; Low turns off the room lights' shadows, Ultra softens the edges", "shadows",
		[["low", "Low"], ["medium", "Medium"], ["high", "High"], ["ultra", "Ultra"]])
	_gfx(p, "Ambient occlusion", "soft shade where things meet", "ssao", [[true, "On"], [false, "Off"]])
	_gfx(p, "Indirect light", "light bouncing off nearby surfaces", "ssil", [[true, "On"], [false, "Off"]])
	_gfx(p, "Reflections", "glossy floors and glass reflect the room", "ssr", [[true, "On"], [false, "Off"]])
	_gfx(p, "Light shafts", "a faint haze the sun lights through the windows, smoke in the Fort's cave, mist at the waterfall", "fog", [[true, "On"], [false, "Off"]])
	_gfx(p, "Glow", "round bright lamps and signs", "glow", [[true, "On"], [false, "Off"]])
	_opt(p, "Resolution", "the 3D view drawn at a lower resolution and sharpened back up (FSR): faster", "render_scale",
		[[50, "50%"], [67, "67%"], [77, "77%"], [85, "85%"], [100, "100%"]], "display")
	_notches(p, "Field of view", "how wide you see: 1 is 65°, 10 is 110°", "fov", 65, 5, "view")
	_notches(p, "Brightness", "", "brightness", 60, 10, "display")
	_opt(p, "Camera", "V switches in a match", "camera_mode", [["third", "Third person"], ["first", "First person"]], "view")

## a graphics choice a preset covers: changing it applies at once and the preset becomes Custom (or the one it now matches)
func _gfx(parent: Node, title: String, note: String, prop: String, options: Array, what := "quality") -> void:
	_row(parent, title, note, _seg(options, Settings.get(prop), func(v):
		var was: String = Settings.preset
		Settings.set(prop, v)
		Settings.preset = Settings.matching_preset()
		if Settings.preset != "custom":
			Settings.quality = Settings.PRESETS[Settings.preset].quality
		_changed(prop, v, what)
		if Settings.preset != was:
			show_settings("", "gfx")))

func _tab_display(p: Node) -> void:
	_opt(p, "Window", "borderless fills the screen and switches away quickly", "window_mode",
		[["windowed", "Windowed"], ["borderless", "Borderless"], ["fullscreen", "Full screen"]], "display")
	_onoff(p, "V-sync", "matches the screen's refresh: no tearing, a little more input lag", "vsync", "display")
	_opt(p, "Frame rate limit", "", "max_fps", [[30, "30"], [60, "60"], [120, "120"], [144, "144"], [240, "240"], [0, "None"]], "display")
	_opt(p, "HUD and menu size", "", "ui_scale", [[80, "80%"], [90, "90%"], [100, "100%"], [110, "110%"], [125, "125%"]], "display")
	_onoff(p, "Show FPS", "frames a second, top right", "show_fps")
	_onoff(p, "Controls line", "the keys along the bottom of the screen", "show_help")
	_onoff(p, "Shake and hit pause", "explosions shake the view, and the game holds for a blink when your bat lands or you put someone down", "shake")
	_onoff(p, "Reduce flashing", "a stun grenade's white flash is a soft grey veil instead", "reduce_flash")
	_opt(p, "Colour-blind markers", "the colours for you, other players, marked players through walls, headshots and danger",
		"colour_blind", [["off", "Off"], ["red_green", "Red-green"], ["blue_yellow", "Blue-yellow"]], "colours")

func _tab_sound(p: Node) -> void:
	for vol in [["Master", "vol_master", ""], ["Weapons", "vol_weapons", "shots, swings and hits"], ["Effects", "vol_sfx", "footsteps, glass, water, the Mansion"],
			["Music", "vol_music", ""], ["Voice", "vol_voice", ""]]:
		_slide(p, String(vol[0]) + " volume", String(vol[2]), String(vol[1]), 0, 10, 1, func(v): return "%d" % int(v), "audio")   # (0 to 10, 0 off: Pete, 12 Dec)
	_onoff(p, "Hit sound", "a soft thud when you land a hit (a sharp ding for a headshot)", "hit_sound")
	_onoff(p, "Mute in the background", "quiet while you're in another window", "mute_unfocused")
	_onoff(p, "Subtitles", "there's no speech, so they name the sounds you'd otherwise only hear (gunfire, a star humming, glass, mines, the gong) and which way they are", "subtitles")

func _tab_input(p: Node) -> void:
	_notches(p, "Mouse sensitivity", "", "sensitivity", 3, 4)
	_notches(p, "Aim sensitivity", "how fast you look while aiming down sights, against the hip (5 is the same)", "ads_sensitivity", 20, 20)
	_onoff(p, "Invert mouse", "push the mouse forward to look down", "invert_y")
	_opt(p, "Aim", "hold the aim button, or press it once to aim and again to stop", "aim_toggle", [[false, "Hold"], [true, "Toggle"]])
	_opt(p, "Crouch", "", "crouch_hold", [[false, "Toggle"], [true, "Hold"]])
	_notches(p, "Controller look speed", "the right stick", "pad_sensitivity", 2, 2)
	_onoff(p, "Invert controller", "", "pad_invert_y")
	_opt(p, "Aim assist", "controller only: your aim drifts onto anyone close to it, and the stick slows over them", "aim_assist", [["off", "Off"], ["easy", "Easy bots only"], ["on", "On"]])
	_onoff(p, "Vibration", "the controller rumbles when you fire, land a hit, get hit, go down or are stunned", "vibration")

func _tab_crosshair(p: Node) -> void:
	# a preview of it on a dark and a light patch, with a hit marker
	var pv := Control.new()
	pv.custom_minimum_size = Vector2(0, 96)
	pv.draw.connect(func():
		var w := pv.size.x * 0.5
		pv.draw_rect(Rect2(0, 0, w, pv.size.y), Color(0.12, 0.13, 0.14))
		pv.draw_rect(Rect2(w, 0, w, pv.size.y), Color(0.78, 0.8, 0.82))
		Crosshair.draw(pv, Vector2(w * 0.5, pv.size.y * 0.5), Settings, 6.0, false, false)
		Crosshair.draw(pv, Vector2(w * 1.5, pv.size.y * 0.5), Settings, 6.0, false, false)
		if Settings.hit_marker:
			Crosshair.draw_hit(pv, Vector2(w * 1.5, pv.size.y * 0.5), Settings, 0.8, false, false))
	p.add_child(pv)
	_gap(p, 8)
	_preview = pv
	var cols: Array = []
	for c in Crosshair.COLOURS:
		cols.append([c[0], c[1]])
	_opt(p, "Style", "", "xh_style", Crosshair.STYLES)
	_opt(p, "Colour", "", "xh_color", cols)
	_opt(p, "Size", "", "xh_size", [["s", "Small"], ["m", "Medium"], ["l", "Large"]])
	_opt(p, "Thickness", "", "xh_thick", [["s", "Thin"], ["m", "Normal"], ["l", "Thick"]])
	_notches(p, "Opacity", "", "xh_opacity", 10, 10)
	_onoff(p, "Outline", "a thin dark edge so it shows on bright walls", "xh_outline")
	_onoff(p, "Opens with spread", "the arms move out as your shots spread (moving, jumping, firing)", "xh_dynamic")
	_onoff(p, "Red on target", "turns red when an enemy is under it and in reach", "xh_red")
	_onoff(p, "Hit marker", "an X round it when you land a hit: red for a headshot, bigger when they go down", "hit_marker")
	_onoff(p, "Damage numbers", "how much each hit did, over the player you hit", "dmg_numbers")

func _tab_game(p: Node) -> void:
	if in_game:
		# (Pete, 18 Dec: "You shouldn't be able to change bot level in pause menu in game") in a match it only says the
		# level: it's chosen on the start screen, or here in Settings before a match
		bots_locked = true
		_row(p, "Bots", "chosen before the match: it can't be changed while you play", _label(null, String(Settings.bots).capitalize(), 16, GOLD, UI.text(600)))
	else:
		bots_locked = false
		_opt(p, "Bots", "Easy: slower to react, wider aim, no headshots; Hard: quick and accurate; Random: a mix of all three", "bots",
			[["easy", "Easy"], ["normal", "Normal"], ["hard", "Hard"], ["random", "Random"]], "bots")
	_onoff(p, "Tutorial tips", "step-by-step tips through your next match; they turn off by themselves once it has shown them", "tips")
	# (18 Dec, the review's T7) the log, to send with a bug report: it starts with the build and the graphics card
	var open := Button.new()
	open.text = "Open"
	_chip(open, false)
	open.pressed.connect(func():
		_ui_sound("ui_ok")
		log_opens += 1
		if Settings.path != Settings.CHECKS_PATH:   # (the checks walk the menus: no window opening on the desktop)
			OS.shell_open(Version.log_dir()))
	_row(p, "Log folder", "the game's log, which says this build (%s) and your graphics card: send it with a bug report" % Version.text(), open)

func _keys_back() -> void:
	if _keys_from_settings:
		show_settings("")
	else:
		_go_back()

func _go_back() -> void:
	if _back_to == "pause":
		show_pause()
	else:
		show_start()

# ---------------------------------------------------------------- controls

func show_keys(back := "") -> void:
	if screen == "settings":
		_keys_from_settings = true
	elif back != "":
		_keys_from_settings = false
	if back != "":
		_back_to = back
	var animate := screen != "keys"
	_open("keys")
	var v := _vbox(14)
	_set_screen(v, animate)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 14)
	v.add_child(head)
	var tv := _vbox(0)
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(tv)
	_eyebrow(tv, "Paused" if in_game else "FunTazeeYah", GOLD)
	_gap(tv, 10)
	_title(tv, "Controls", 76)
	_gap(tv, 6)
	_rule(tv)
	_first = null
	var acts := HBoxContainer.new()
	acts.add_theme_constant_override("separation", 8)
	acts.size_flags_vertical = Control.SIZE_SHRINK_END
	head.add_child(acts)
	_item(acts, "Reset keys", func():
		Settings.keys = {}
		Settings.save()
		for act in defaults:
			_bind(act, defaults[act], false)
		show_keys(), 22)
	_item(acts, "‹  Back", _keys_back, 22)
	_gap(v, 4)
	_eyebrow(v, "Click one, then press the new key or mouse button · Esc cancels", DIM)
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 56)
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(cols)
	# two columns of keys: Move with Items and view, then Fight
	var key_cols := [_vbox(6), _vbox(6)]
	for kc in key_cols:
		kc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cols.add_child(kc)
	var first_key: Button = null
	for gi in GROUPS.size():
		var g: Array = GROUPS[gi]
		var keys_col: VBoxContainer = key_cols[1 if gi == 1 else 0]
		_gap(keys_col, 8)
		_eyebrow(keys_col, String(g[0]), GOLD)
		var grid := GridContainer.new()
		grid.columns = 2
		grid.add_theme_constant_override("h_separation", 18)
		grid.add_theme_constant_override("v_separation", 5)
		for a in g[1]:
			var act: String = a[0]
			var l := _label(grid, String(a[1]), 15, WHITE, UI.text(400))
			l.custom_minimum_size.x = 230
			var b := Button.new()
			_chip(b, false)
			b.add_theme_font_override("font", UI.text(600))
			b.alignment = HORIZONTAL_ALIGNMENT_CENTER
			b.custom_minimum_size.x = 150
			b.text = key_name(act)
			b.pressed.connect(func():
				_waiting = act
				_wait_btn = b
				b.text = "Press a key…" if not _keys_last or Input.get_connected_joypads().is_empty() else "Press a key (B: cancel)"
				b.add_theme_color_override("font_color", GOLD)
				b.add_theme_color_override("font_focus_color", GOLD))
			grid.add_child(b)
			if first_key == null:
				first_key = b
		keys_col.add_child(grid)
	# (16 Dec, review: the moves some modes add were nowhere on this screen) what the keys above also do in some modes;
	# they follow your keys, and aren't keys of their own to change
	_gap(key_cols[1], 8)
	_eyebrow(key_cols[1], "In some modes", GOLD)
	_pairs(key_cols[1], [["Hold " + key_name("crouch"), "Lie flat (Hide & Seek)"],
		[key_name("use_mine"), "Binoculars, then " + _short("aim") + " to look, " + _short("fire") + " to tag (Hide & Seek)"],
		[_short("aim"), "Throw your bat (Hide & Seek, seeking)"],
		["Wheel", "Zoom a sniper's scope or the binoculars"]], 110)
	var pad_col := _panel(cols, "Controller", 380)
	pad_col.get_parent().size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_pairs(pad_col, PAD, 110)
	_key_msg = _label(v, "Picking a key that's already used by something else swaps the two.", 13, DIM)
	_first = first_key
	_hints()
	_focus()

## the first keyboard key or mouse button bound to an action, as text
func key_name(action: String) -> String:
	for ev in InputMap.action_get_events(action):
		if ev is InputEventKey:
			return OS.get_keycode_string(ev.physical_keycode)
		if ev is InputEventMouseButton:
			return ["", "Left mouse", "Right mouse", "Middle mouse", "Wheel up", "Wheel down"][clampi(ev.button_index, 0, 5)] if ev.button_index <= 5 else "Mouse %d" % ev.button_index
	return "—"

func _short(action: String) -> String:
	var k := key_name(action)
	return k.replace("Left mouse", "LMB").replace("Right mouse", "RMB")

func _kb_event(action: String) -> InputEvent:
	for ev in InputMap.action_get_events(action):
		if ev is InputEventKey or ev is InputEventMouseButton:
			return ev
	return null

func _same(a: InputEvent, b: InputEvent) -> bool:
	if a is InputEventKey and b is InputEventKey:
		return (a as InputEventKey).physical_keycode == (b as InputEventKey).physical_keycode
	if a is InputEventMouseButton and b is InputEventMouseButton:
		return (a as InputEventMouseButton).button_index == (b as InputEventMouseButton).button_index
	return false

## replace an action's keyboard/mouse binding (controller bindings stay); if another action already uses that key,
## it gets this action's old one (the two swap)
func _bind(action: String, ev: InputEvent, save := true) -> void:
	var old := _kb_event(action)
	if save and old:
		for g in GROUPS:
			for a in g[1]:
				var other: String = a[0]
				var oe := _kb_event(other)
				if other != action and oe and _same(oe, ev):
					_set_event(other, old, true)
	_set_event(action, ev, save)

func _set_event(action: String, ev: InputEvent, save: bool) -> void:
	for o in InputMap.action_get_events(action):
		if o is InputEventKey or o is InputEventMouseButton:
			InputMap.action_erase_event(action, o)
	InputMap.action_add_event(action, ev)
	if save:
		Settings.keys[action] = ("k:%d" % ev.physical_keycode) if ev is InputEventKey else ("m:%d" % ev.button_index)
		Settings.save()

func _input(e: InputEvent) -> void:
	if e is InputEventKey or e is InputEventJoypadButton:
		_keys_last = true
	elif e is InputEventMouseMotion or e is InputEventMouseButton:
		_keys_last = false
	if _waiting == "":
		if not visible:
			return
		if screen == "select":
			if _select_drag(e):
				get_viewport().set_input_as_handled()
				return
			var d := 0
			if e.is_action_pressed("ui_left", true) or e.is_action_pressed("move_left", true):
				d = -1
			elif e.is_action_pressed("ui_right", true) or e.is_action_pressed("move_right", true):
				d = 1
			elif e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
				d = -1 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 1
			if d != 0:
				get_viewport().set_input_as_handled()
				_ui_sound("ui_move")
				_select_to(_sel + d)
			elif e.is_action_pressed("ui_cancel"):
				get_viewport().set_input_as_handled()
				_ui_sound("ui_back")
				_select_back()
			return
		if screen == "pause" and (e.is_action_pressed("pause") or e.is_action_pressed("ui_cancel")):
			get_viewport().set_input_as_handled()   # Esc / Start (or B) again resumes
			_ui_sound("ui_back")
			hide_menu()
			resume.emit()
		elif e.is_action_pressed("ui_cancel") and screen == "quit":
			get_viewport().set_input_as_handled()
			_ui_sound("ui_back")
			show_start()
		elif e.is_action_pressed("ui_cancel") and screen in ["settings", "keys"]:
			get_viewport().set_input_as_handled()
			_ui_sound("ui_back")
			if screen == "keys":
				_keys_back()
			else:
				_go_back()
		return
	var ev: InputEvent = null
	# (16 Dec, review) the keys here are the keyboard's and the mouse's: a pad's button can't be one, so any of them
	# lets go of the key you were changing, as Esc does (it was held till someone pressed Esc on a keyboard)
	if e is InputEventJoypadButton and e.pressed:
		_waiting = ""
		_ui_sound("ui_back")
		get_viewport().set_input_as_handled()
		show_keys.call_deferred()
		return
	if e is InputEventKey and e.pressed and not e.echo:
		if e.physical_keycode == KEY_ESCAPE:
			_waiting = ""
			show_keys()
			get_viewport().set_input_as_handled()
			return
		var k := InputEventKey.new()
		k.physical_keycode = e.physical_keycode
		ev = k
	elif e is InputEventMouseButton and e.pressed:
		var m := InputEventMouseButton.new()
		m.button_index = e.button_index
		ev = m
	if ev:
		_bind(_waiting, ev)
		_waiting = ""
		get_viewport().set_input_as_handled()
		show_keys.call_deferred()
