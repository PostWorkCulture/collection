extends CanvasLayer
## Over the win podium (AAA phase 6), in the menus' look (ui/ui_style.gd): down the left, "Victory" (or who won), the
## gold rule and "cashed in 10 stars", the standings in a dark glass panel, then PLAY AGAIN and MENU, with the Enter /
## Esc hints along the bottom. It comes in through a short dip to black, at the bottom of which main.gd swaps the
## house for the podium.

signal again
signal to_menu

const UI := preload("res://ui/ui_style.gd")
const ITEM_DIM := 0.55

var _black: ColorRect
var _root: Control
var _first: Button

func _ready() -> void:
	layer = 11
	process_mode = Node.PROCESS_MODE_ALWAYS
	_black = ColorRect.new()
	_black.color = Color(0, 0, 0, 0)
	_black.set_anchors_preset(Control.PRESET_FULL_RECT)
	_black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_black)

## dip to black, call at_black there (the swap to the podium), then fade up on the podium with this over it
func play(winner: Node, rows: Array, stars: int, at_black: Callable) -> void:
	var tw := create_tween()
	tw.tween_property(_black, "color:a", 1.0, 0.35)
	tw.tween_callback(func():
		at_black.call()
		_build(winner, rows, stars))
	tw.tween_interval(0.15)
	tw.tween_property(_black, "color:a", 0.0, 0.6)

## Esc (or B) goes back to the menu; Enter (or A) presses the item in focus, Play again unless you moved
func _input(e: InputEvent) -> void:
	if _root and (e.is_action_pressed("ui_cancel") or e.is_action_pressed("pause")):
		get_viewport().set_input_as_handled()
		to_menu.emit()

func _build(winner: Node, rows: Array, stars: int) -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	move_child(_black, -1)   # the dip stays on top
	var scrim := TextureRect.new()
	scrim.texture = UI.gradient([[0.0, Color(0, 0, 0, 0.82)], [0.36, Color(0, 0, 0, 0.5)], [0.6, Color(0, 0, 0, 0.0)], [1.0, Color(0, 0, 0, 0.0)]])
	_full(scrim)
	_root.add_child(scrim)
	var floor_shade := TextureRect.new()
	floor_shade.texture = UI.gradient([[0.0, Color(0, 0, 0, 0)], [0.78, Color(0, 0, 0, 0)], [1.0, Color(0, 0, 0, 0.6)]], false)
	_full(floor_shade)
	_root.add_child(floor_shade)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in [["left", 96], ["right", 96], ["top", 64], ["bottom", 34]]:
		margin.add_theme_constant_override("margin_" + String(side[0]), int(side[1]))
	_root.add_child(margin)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	col.custom_minimum_size.x = 560
	col.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	margin.add_child(col)
	var you_won: bool = winner.is_player
	_label(col, ("You win" if you_won else "Winner").to_upper(), 13, UI.GOLD, UI.spaced(UI.text(600), 3))
	_gap(col, 10)
	var title := "Victory" if you_won else String(winner.display_name) + " wins"
	var size := 124 if title.length() <= 9 else (100 if title.length() <= 13 else 82)
	_label(col, title.to_upper(), size, UI.WHITE, UI.tight(UI.title(), -roundi(size * 0.18), -roundi(size * 0.14)))
	_gap(col, 6)
	var rule := ColorRect.new()
	rule.color = UI.GOLD
	rule.custom_minimum_size = Vector2(64, 3)
	rule.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	col.add_child(rule)
	_gap(col, 18)
	_label(col, ("Cashed in %d stars" % stars).to_upper(), 15, UI.GREY, UI.spaced(UI.text(500), 2))
	var fill := Control.new()
	fill.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(fill)
	col.add_child(_standings(rows))
	_gap(col, 26)
	_first = _item(col, "Play again", func(): again.emit(), 60)
	_gap(col, 4)
	_item(col, "Menu", func(): to_menu.emit(), 34)
	_gap(col, 22)
	col.add_child(_hints())
	_root.modulate.a = 0.0
	var tw := _root.create_tween()
	tw.tween_interval(0.5)
	tw.tween_property(_root, "modulate:a", 1.0, 0.5)
	_first.grab_focus.call_deferred()

## everyone, the winner first then by stars and kills: place, name (you in blue), stars, kills, deaths
func _standings(rows: Array) -> Control:
	var pc := PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.015, 0.015, 0.02, 0.66)
	st.border_color = Color(1, 1, 1, 0.08)
	st.border_width_top = 1
	st.set_corner_radius_all(3)
	st.set_content_margin_all(22)
	pc.add_theme_stylebox_override("panel", st)
	pc.custom_minimum_size.x = 470
	pc.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var g := GridContainer.new()
	g.columns = 5
	g.add_theme_constant_override("h_separation", 22)
	g.add_theme_constant_override("v_separation", 7)
	pc.add_child(g)
	for h in ["", "PLAYER", "★", "K", "D"]:
		var l := _label(g, h, 12, UI.GREY, UI.spaced(UI.text(600), 2))
		if h != "PLAYER" and h != "":
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	for i in rows.size():
		var f: Node = rows[i]
		var top3 := i < 3
		_label(g, str(i + 1), 15, UI.GOLD if i == 0 else Color(1, 1, 1, 0.5), UI.text(600)).custom_minimum_size.x = 18
		var nm := _label(g, ("You" if f.is_player else String(f.display_name)), 15, UI.BLUE if f.is_player else (UI.WHITE if top3 else Color(1, 1, 1, 0.78)), UI.text(600 if top3 else 400))
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for v in [f.stars, f.kills, f.deaths]:
			var c := _label(g, str(v), 15, Color(1, 1, 1, 0.85), UI.text(500))
			c.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			c.custom_minimum_size.x = 28
	return pc

func _hints() -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 30)
	var pad := not Input.get_connected_joypads().is_empty()
	for hint in ([["A", "Play again", true], ["B", "Menu", true]] if pad else [["Enter", "Play again", false], ["Esc", "Menu", false]]):
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 9)
		var cap := PanelContainer.new()
		var st := StyleBoxFlat.new()
		st.bg_color = Color(1, 1, 1, 0.06)
		st.border_color = Color(1, 1, 1, 0.5)
		st.set_border_width_all(1)
		st.set_corner_radius_all(11 if hint[2] else 4)
		st.content_margin_left = 6 if hint[2] else 8
		st.content_margin_right = 6 if hint[2] else 8
		st.content_margin_top = 2
		st.content_margin_bottom = 2
		st.anti_aliasing = true
		cap.add_theme_stylebox_override("panel", st)
		cap.custom_minimum_size = Vector2(22, 22)
		_label(cap, String(hint[0]), 12, UI.WHITE, UI.text(600)).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		row.add_child(cap)
		_label(row, String(hint[1]).to_upper(), 12, Color(1, 1, 1, 0.62), UI.spaced(UI.text(600), 2)).size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(row)
	return h

## a menu item as in ui/menu.gd: big condensed capitals, dim until it has focus, then white with a gold bar
func _item(parent: Node, text: String, cb: Callable, size: int) -> Button:
	var b := Button.new()
	b.text = text.to_upper()
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	b.add_theme_font_override("font", UI.tight(UI.title(), -roundi(size * 0.1), -roundi(size * 0.08)))
	b.add_theme_font_size_override("font_size", size)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0)
	sb.border_color = Color(UI.GOLD, 0.0)
	sb.border_width_left = 4
	sb.content_margin_right = 26
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	for st in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		b.add_theme_stylebox_override(st, sb)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	_ink(b, Color(1, 1, 1, ITEM_DIM))
	b.mouse_entered.connect(b.grab_focus)
	b.focus_entered.connect(func(): _glide(b, sb, 1.0))
	b.focus_exited.connect(func(): _glide(b, sb, 0.0))
	b.pressed.connect(cb)
	parent.add_child(b)
	return b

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
		sb.border_color = Color(UI.GOLD, k)
		_ink(b, Color(1, 1, 1, lerpf(ITEM_DIM, 1.0, k)))
		b.update_minimum_size(), from, to, 0.16)

func _ink(b: Button, col: Color) -> void:
	for k in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(k, col)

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

func _full(t: TextureRect) -> void:
	t.set_anchors_preset(Control.PRESET_FULL_RECT)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_SCALE
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
