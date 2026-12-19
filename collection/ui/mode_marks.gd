extends RefCounted
## The game's title and each mode's mark (Pete, 11 Dec 2026: "make some different text brands for each mode ... we can
## use the text for the game mode selector and loadup screen"; he picked from sixteen mode mock-ups and eight titles).
## Built from labels and drawn shapes, so they stay sharp at any size: the Mode row on the start screen, the loading
## screen over the rules, the start screen's title.
##   King of the Hill: K4, a gold crown beside KING over OF THE HILL (Barlow Condensed, the menu's own font)
##   Star Hunt: C4, STAR HUNT over the ten stars to find (Lilita One)
##   Hide & Seek: H1, HIDE peeking over a red ledge, & SEEK under it (Chewy)
##   Sniper Splat!: S3, a scope beside SNIPER (Rubik Wet Paint, S1's) over SPLAT! (Bungee)
##   Kill Race (18 Dec, ours, for Pete to pass): a chequered flag beside KILL over RACE (Bungee), leaning forward
##   FunTazeeYah: B3, FUN · TAZEE · YAH in pink, gold and cyan (Barlow Condensed) over three bars of the same
## The fonts ship with the game in ui/fonts/ with their licences (SIL OFL; Chewy's is Apache 2.0).

const UI := preload("res://ui/ui_style.gd")
const LILITA := "res://ui/fonts/lilita_one.ttf"
const CHEWY := "res://ui/fonts/chewy.ttf"
const BUNGEE := "res://ui/fonts/bungee.ttf"
const WET := "res://ui/fonts/rubik_wet_paint.ttf"

const PINK := Color("#ff3fa4")
const SUN := Color("#ffd23f")
const CYAN := Color("#2ee6f0")
const LIME := Color("#9be23a")
const RED := Color("#ff4d4d")
const SCOPE := Color("#ff3b6b")
const CROWN := Color("#f5c518")
const RACE := Color("#ff5a1f")

## a mode's mark, h px tall (its mock-up was 120): "king", "collection", "hide", "splat" or "race"; anything else, nothing
static func make(mode: String, h := 120.0) -> Control:
	var k := h / 120.0
	var c: Control = null
	match mode:
		"king": c = _king(k)
		"collection": c = _stars(k)
		"hide": c = _hide(k)
		"splat": c = _splat(k)
		"race": c = _race(k)
	if c:
		_quiet(c)
	return c

## the game's title, FunTazeeYah, its letters px tall (the start screen's is 190)
static func title(px := 190.0) -> Control:
	var v := _vbox(px * 0.1)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 0)
	v.add_child(row)
	for part in [["FUN", PINK], ["TAZEE", SUN], ["YAH", CYAN]]:
		row.add_child(_text(part[0], UI.BARLOW, px, part[1], px * 0.013, -0.18, -0.14))
	if px >= 60.0:   # (smaller, the three bars are only dashes: the letters alone)
		var bars := HBoxContainer.new()
		bars.alignment = BoxContainer.ALIGNMENT_CENTER
		bars.add_theme_constant_override("separation", roundi(px * 0.077))
		v.add_child(bars)
		for col in [PINK, SUN, CYAN]:
			bars.add_child(_bar(Vector2(px * 0.23, maxf(2.0, px * 0.038)), col))
	_quiet(v)
	return v

# --- the four marks ---

static func _king(k: float) -> Control:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", roundi(12 * k))
	row.add_child(_shape("crown", Vector2(40, 40) * k, CROWN, k))
	var v := _vbox(0)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(v)
	var a := _text("KING", UI.BARLOW, 50 * k, Color.WHITE, 1 * k, -0.18, -0.12)
	var b := _text("OF THE HILL", UI.BARLOW, 16 * k, CROWN, 5 * k, -0.12, -0.1)
	for l in [a, b]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		v.add_child(l)
	return row

static func _stars(k: float) -> Control:
	var v := _vbox(8 * k)
	v.add_child(_text("STAR HUNT", LILITA, 42 * k, Color.WHITE, 1 * k, -0.08, -0.16))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", roundi(5 * k))
	v.add_child(row)
	for i in 10:
		row.add_child(_shape("star", Vector2(13, 13) * k, SUN, k))
	return v

static func _hide(k: float) -> Control:
	var v := _vbox(0)
	# HIDE, only its top two thirds or so showing over the ledge: peeking (cut below the H's crossbar, so it still reads)
	var big := _text("HIDE", CHEWY, 58 * k, Color.WHITE, 2 * k, -0.06, 0.0)
	var peek := Control.new()
	peek.clip_contents = true
	var w := UI._file(CHEWY).get_string_size("HIDE", HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(58 * k)).x + 4.0 * 2 * k
	peek.custom_minimum_size = Vector2(ceilf(w), roundi(47 * k))
	peek.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	big.position = Vector2.ZERO
	big.size = Vector2(ceilf(w), 70 * k)
	peek.add_child(big)
	v.add_child(peek)
	v.add_child(_bar(Vector2(150, 4) * k, RED))
	var gap := Control.new()
	gap.custom_minimum_size.y = 4 * k
	v.add_child(gap)
	v.add_child(_text("& SEEK", CHEWY, 30 * k, RED, 3 * k, -0.08, -0.12))
	return v

static func _splat(k: float) -> Control:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", roundi(12 * k))
	row.add_child(_shape("scope", Vector2(72, 72) * k, SCOPE, k))
	var v := _vbox(0)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(v)
	var a := _text("SNIPER", WET, 34 * k, Color.WHITE, 0.0, -0.1, -0.12)
	var b := _text("SPLAT!", BUNGEE, 28 * k, LIME, 0.0, -0.1, -0.16)
	for l in [a, b]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		v.add_child(l)
	return row

static func _race(k: float) -> Control:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", roundi(10 * k))
	row.add_child(_shape("flag", Vector2(56, 64) * k, Color.WHITE, k))
	var v := _vbox(0)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(v)
	var a := _text("KILL", BUNGEE, 40 * k, Color.WHITE, 0.0, -0.1, -0.14)
	var b := _text("RACE", BUNGEE, 40 * k, RACE, 0.0, -0.1, -0.16)
	for l in [a, b]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		v.add_child(l)
	return row

# --- pieces ---

## a label in one of the fonts; top and bottom trim the font's line box by those fractions of its size
static func _text(t: String, path: String, px: float, col: Color, glyph := 0.0, top := 0.0, bottom := 0.0) -> Label:
	var l := Label.new()
	l.text = t
	var f := FontVariation.new()
	f.base_font = UI._file(path)
	f.spacing_glyph = roundi(glyph)
	f.spacing_top = roundi(top * px)
	f.spacing_bottom = roundi(bottom * px)
	l.add_theme_font_override("font", f)
	l.add_theme_font_size_override("font_size", maxi(1, roundi(px)))
	l.add_theme_color_override("font_color", col)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l

static func _vbox(sep: float) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", roundi(sep))
	return v

## a short bar with rounded ends
static func _bar(sz: Vector2, col: Color) -> Control:
	var p := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(ceili(sz.y * 0.5))
	sb.anti_aliasing = true
	p.add_theme_stylebox_override("panel", sb)
	p.custom_minimum_size = Vector2(roundf(sz.x), maxf(2.0, roundf(sz.y)))
	p.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	return p

static func _shape(kind: String, sz: Vector2, col: Color, k: float) -> Control:
	var s := Drawn.new()
	s.kind = kind
	s.col = col
	s.k = k
	s.custom_minimum_size = sz
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return s

## nothing in a mark takes the mouse: the row or screen under it does
static func _quiet(c: Control) -> void:
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for n in c.get_children():
		if n is Control:
			_quiet(n)

## the drawn parts: the crown (the outline crown of the mock-up), a star, the scope
class Drawn extends Control:
	var kind := ""
	var col := Color.WHITE
	var k := 1.0

	func _draw() -> void:
		match kind:
			"crown": _crown()
			"star": _star()
			"scope": _scope()
			"flag": _flag()

	func _crown() -> void:
		# the mock-up's crown on its 24-unit grid, drawn as a thick outline with round corners
		var s := size.x / 24.0
		var pts := PackedVector2Array([Vector2(12, 6), Vector2(16, 12), Vector2(21, 8), Vector2(19, 18), Vector2(5, 18), Vector2(3, 8), Vector2(8, 12), Vector2(12, 6)])
		for i in pts.size():
			pts[i] *= s
		var w := 2.0 * s
		draw_polyline(pts, col, w, true)
		for p in pts:
			draw_circle(p, w * 0.5, col, true, -1.0, true)

	func _star() -> void:
		var pts := PackedVector2Array()
		for p in [[50, 0], [61, 35], [98, 35], [68, 57], [79, 91], [50, 70], [21, 91], [32, 57], [2, 35], [39, 35]]:
			pts.append(Vector2(p[0], p[1]) / 100.0 * size)
		draw_colored_polygon(pts, col)
		var edge := pts.duplicate()
		edge.append(pts[0])
		draw_polyline(edge, col, 1.0, true)   # (a soft edge on the points)

	## a chequered flag on its pole, waving: four columns of three squares, each column a little lower than the last
	func _flag() -> void:
		var s := size.x / 56.0
		draw_line(Vector2(6, 2) * s, Vector2(6, 62) * s, col, 3.0 * s, true)
		var cell := 10.0 * s
		for i in 4:
			var dy := sin(float(i) * 1.1) * 3.0 * s
			for j in 3:
				var c: Color = col if (i + j) % 2 == 0 else Color(0.08, 0.08, 0.09)
				draw_rect(Rect2(Vector2(8 * s + i * cell, 4 * s + j * cell + dy), Vector2(cell, cell)), c)

	func _scope() -> void:
		var c := size * 0.5
		var over := 8.0 * k
		var w := 3.0 * k
		var r := c.x - over - w * 0.5
		draw_arc(c, r, 0.0, TAU, 64, col, w, true)
		draw_line(Vector2(c.x, c.y - r - over), Vector2(c.x, c.y + r + over), col, w, true)
		draw_line(Vector2(c.x - r - over, c.y), Vector2(c.x + r + over, c.y), col, w, true)
		draw_circle(c, 7.0 * k, LIME, true, -1.0, true)
