extends Button
## The start screen's PLAY (Pete, 11 Dec 2026: "make the PLAY button in capitals and look alot more special and
## enticing to want to play to get started (removing the yellow line)"). A chunky cartoon button in the title's gold:
## a rounded face on a deeper amber lip, a lighter band across its top, a play arrow and PLAY in Lilita One. It
## breathes and glows softly all the time, a shine runs across it every few seconds, and with focus it grows, glows
## brighter and gets a white rim; held down, the face sinks onto its lip. Drawn in code, no picture files.

const UI := preload("res://ui/ui_style.gd")
const LILITA := "res://ui/fonts/lilita_one.ttf"
const SIZE := Vector2(340, 88)
const SHINE_EVERY := 2.8   # seconds between shines
const SHINE_T := 0.55      # one shine's run across
var FACE := Color("#ffd23f")
var TOP := Color("#ffe57a")
var LIP := Color("#d9822b")
var INK := Color("#3a2200")
var GLOW := Color("#ffc83a")
var LIP_H := 9.0
var _breath := 1.0         # how much it breathes and glows on its own (the grey Quit: hardly)
var _arrow: Control

var _t := 0.0
var _k := 0.0              # 0 → 1 with focus
var _press := 0.0          # 0 → 1 held down
var _face: Control
var _shine: Control
var _word: Label

func _init() -> void:
	text = ""   # (the word is a label of its own, on the face)
	focus_mode = Control.FOCUS_ALL
	custom_minimum_size = SIZE + Vector2(0, LIP_H)
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	for st in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		add_theme_stylebox_override(st, StyleBoxEmpty.new())
	_face = Control.new()
	_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_face.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW   # (the shine stays on the face)
	_face.draw.connect(_draw_face)
	add_child(_face)
	_shine = Control.new()
	_shine.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shine.draw.connect(_draw_shine)
	_face.add_child(_shine)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	_face.add_child(row)
	var arrow := Control.new()
	arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	arrow.custom_minimum_size = Vector2(29, 33)
	arrow.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	arrow.draw.connect(func():
		var s := arrow.size
		var pts := PackedVector2Array([Vector2(3, 3), Vector2(s.x - 2, s.y * 0.5), Vector2(3, s.y - 3)])
		arrow.draw_colored_polygon(pts, INK)
		var edge := pts.duplicate()
		edge.append(pts[0])
		arrow.draw_polyline(edge, INK, 5.0, true))   # (its corners rounded off)
	row.add_child(arrow)
	_arrow = arrow
	_word = Label.new()
	_word.text = "PLAY"
	_word.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var f := FontVariation.new()
	f.base_font = UI._file(LILITA)
	f.spacing_glyph = 3
	f.spacing_top = -6
	f.spacing_bottom = -10
	_word.add_theme_font_override("font", f)
	_word.add_theme_font_size_override("font_size", 56)
	_word.add_theme_color_override("font_color", INK)
	_word.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_word)
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)

## the start screen's QUIT (Pete, 15 Dec: "a smaller version of play that is grey"): the same button, smaller, in greys,
## with its word and no arrow; it barely breathes on its own and lights up the same way with focus
func as_quit(word := "QUIT") -> void:
	FACE = Color("#a7a9b0")
	TOP = Color("#c4c6cc")
	LIP = Color("#5c5e66")
	INK = Color("#1d1e22")
	GLOW = Color("#c8cad2")
	LIP_H = 6.0
	_breath = 0.25
	custom_minimum_size = Vector2(200, 54) + Vector2(0, LIP_H)
	_arrow.visible = false
	_word.text = word
	_word.add_theme_font_size_override("font_size", 34)

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_t += delta
	_k = move_toward(_k, 1.0 if has_focus() else 0.0, delta * 6.0)
	var held := get_draw_mode() == DRAW_PRESSED or get_draw_mode() == DRAW_HOVER_PRESSED
	_press = move_toward(_press, 1.0 if held else 0.0, delta * 14.0)
	# the breath, a little bigger with focus; the face sinks onto its lip when held
	pivot_offset = size * 0.5
	var breath := 1.0 + (0.012 * _breath + 0.018 * _k) * sin(_t * TAU / 1.6)
	scale = Vector2.ONE * (breath + 0.05 * _k - 0.03 * _press)
	_face.position = Vector2(0, LIP_H * 0.6 * _press)
	_face.size = Vector2(size.x, size.y - LIP_H)
	_shine.size = _face.size
	queue_redraw()
	_face.queue_redraw()
	_shine.queue_redraw()

func _draw() -> void:
	var r := Rect2(Vector2.ZERO, Vector2(size.x, size.y - LIP_H))
	var rad := int(r.size.y * 0.5)
	# the glow round it, breathing
	var glow := StyleBoxFlat.new()
	glow.bg_color = Color(GLOW, 0.0)
	glow.set_corner_radius_all(rad)
	glow.shadow_color = Color(GLOW, (0.22 + 0.08 * sin(_t * TAU / 1.6)) * _breath + 0.28 * _k)
	glow.shadow_size = int(18 * _breath + 16 * _k)
	glow.anti_aliasing = true
	draw_style_box(glow, Rect2(r.position + Vector2(0, LIP_H * 0.5), r.size))
	# the lip under the face
	var lip := StyleBoxFlat.new()
	lip.bg_color = LIP
	lip.set_corner_radius_all(rad)
	lip.anti_aliasing = true
	draw_style_box(lip, Rect2(r.position + Vector2(0, LIP_H), r.size))

func _draw_face() -> void:
	var r := Rect2(Vector2.ZERO, _face.size)
	var rad := int(r.size.y * 0.5)
	var sb := StyleBoxFlat.new()
	sb.bg_color = FACE.lerp(Color.WHITE, 0.08 * _k)
	sb.set_corner_radius_all(rad)
	sb.anti_aliasing = true
	if _k > 0.01:   # (a white rim with focus)
		sb.set_border_width_all(4)
		sb.border_color = Color(1, 1, 1, 0.9 * _k)
	_face.draw_style_box(sb, r)
	# the lighter band across the top half
	var band := StyleBoxFlat.new()
	band.bg_color = Color(TOP, 0.85)
	band.corner_radius_top_left = rad - 6
	band.corner_radius_top_right = rad - 6
	band.corner_radius_bottom_left = 14
	band.corner_radius_bottom_right = 14
	band.anti_aliasing = true
	_face.draw_style_box(band, Rect2(Vector2(14, 7), Vector2(r.size.x - 28, r.size.y * 0.4)))

func _draw_shine() -> void:
	var p := fmod(_t, SHINE_EVERY) / SHINE_T
	if p > 1.0 or _breath < 0.5:   # (no shine on Quit)
		return
	var w := _shine.size.x
	var h := _shine.size.y
	var x := lerpf(-90.0, w + 60.0, ease(p, 0.8))
	var a := 0.55 * sin(p * PI)
	for band in [[0.0, 34.0, a], [46.0, 12.0, a * 0.8]]:
		var x0: float = x + float(band[0])
		var bw: float = band[1]
		var pts := PackedVector2Array([Vector2(x0 + 28, 0), Vector2(x0 + 28 + bw, 0), Vector2(x0 + bw, h), Vector2(x0, h)])
		_shine.draw_colored_polygon(pts, Color(1, 1, 1, float(band[2])))
