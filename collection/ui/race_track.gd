extends Control
## Kill Race's track (docs/collection/plan_killrace.md §2 A, Pete 18 Dec: "Race track + streaks"): across the top of the
## HUD under the clock, every player's face slides along a track towards a chequered flag at 20. The leader's ring is
## gold, yours has the "you" blue; a face jumps forward with a bounce on each elimination. Faces at the same score fan
## out so all eight show. Built by hud.gd while the mode is on; the faces are the HUD's portraits (ui/portrait.gd), one
## made a frame, each kept for the match.

const UI := preload("res://ui/ui_style.gd")
const Portrait := preload("res://ui/portrait.gd")

const W := 560.0
const H := 58.0
const X0 := 30.0              # the start line
const X1 := W - 46.0          # the flag
const Y := 30.0               # the track's line
const FACE := 28.0            # a face across
const FACE_YOU := 34.0
const GAP := 17.0             # faces at one score at least this far apart
const PLATE := Color(0.03, 0.035, 0.045, 0.82)

var game: Node
var player: Node
var face_shader: Shader
var _faces := {}              # fighter -> {"rect": TextureRect, "x": float, "pop": float, "was": int, "pt": Portrait}
var _todo: Array = []         # fighters still to get a portrait
var _font: Font

func setup(g: Node, you: Node, shader: Shader) -> void:
	game = g
	player = you
	face_shader = shader
	custom_minimum_size = Vector2(W, H)
	size = custom_minimum_size
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = UI.text(700)

## every fighter gets a face (once); called as the race shows
func refresh() -> void:
	for f in game.fighters:
		if _faces.has(f):
			continue
		var r := TextureRect.new()
		r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		r.stretch_mode = TextureRect.STRETCH_SCALE
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var m := ShaderMaterial.new()
		m.shader = face_shader
		r.material = m
		var sz: float = FACE_YOU if f == player else FACE
		r.size = Vector2(sz, sz)
		r.pivot_offset = r.size * 0.5
		var init := Label.new()   # (till its portrait is made, or with no model: the initial)
		init.text = String(f.display_name).substr(0, 1).to_upper()
		init.add_theme_font_override("font", _font)
		init.add_theme_font_size_override("font_size", roundi(sz * 0.5))
		init.add_theme_color_override("font_color", Color(1, 1, 1, 0.9))
		init.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		init.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		init.size = r.size
		init.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r.add_child(init)
		r.texture = _blank()
		add_child(r)
		_faces[f] = {"rect": r, "x": X0, "pop": 0.0, "was": 0, "pt": null, "init": init}
		_todo.append(f)

## (a new match) everyone back on the start line
func reset() -> void:
	for f in _faces:
		_faces[f].x = X0
		_faces[f].was = 0
		_faces[f].pop = 0.0

var _blank_tex: ImageTexture
var _build_t := 0.0
func _blank() -> Texture2D:
	if _blank_tex == null:
		var img := Image.create(4, 4, false, Image.FORMAT_RGBA8)
		img.fill(Color(0, 0, 0, 0))
		_blank_tex = ImageTexture.create_from_image(img)
	return _blank_tex

func _process(dt: float) -> void:
	if game == null or not is_visible_in_tree():
		return
	_build_t -= dt
	if not _todo.is_empty() and _build_t <= 0.0:   # one portrait every 0.15 s (not every frame: each asks the drawing thread for its picture, and asking on frame after frame stalls it)
		_build_t = 0.15
		var f: Node = _todo.pop_front()
		if is_instance_valid(f) and f.get("model") != null and f.model != null and String(f.model.get("id")) != "":
			var pt := Portrait.new()
			add_child(pt)
			pt.build(String(f.model.get("id")))
			if pt.ok:
				_faces[f].pt = pt
				(_faces[f].rect as TextureRect).texture = pt.get_texture()
				(_faces[f].init as Label).visible = false
			else:
				pt.queue_free()
	var win: int = int(game.score_goal())
	var order: Array = []
	var lead: Node = null
	var best := 0
	for f in _faces:
		if not is_instance_valid(f):
			continue
		var n: int = int(game.score_of(f))
		if n > best:
			best = n
			lead = f
		var d: Dictionary = _faces[f]
		if n > int(d.was):
			d.pop = 1.0   # the jump forward
		d.was = n
		order.append([X0 + (X1 - X0) * clampf(float(n) / float(maxi(1, win)), 0.0, 1.0), f])
	# fan out faces too close together: left to right, each at least GAP past the last, then back inside the flag
	order.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0] or (a[0] == b[0] and a[1] != player and b[1] == player))
	var xs: Array[float] = []
	for i in order.size():
		var x: float = order[i][0]
		if i > 0:
			x = maxf(x, xs[i - 1] + GAP)
		xs.append(x)
	var over: float = (xs[xs.size() - 1] - X1) if not xs.is_empty() else 0.0
	if over > 0.0:
		for i in range(xs.size() - 1, -1, -1):
			var lim: float = X1 - GAP * float(xs.size() - 1 - i)
			xs[i] = minf(xs[i], lim)
	for i in order.size():
		var f: Node = order[i][1]
		var d: Dictionary = _faces[f]
		d.x = lerpf(float(d.x), xs[i], 1.0 - exp(-dt * 9.0))
		d.pop = maxf(0.0, float(d.pop) - dt * 2.4)
		var r: TextureRect = d.rect
		var hop: float = sin(float(d.pop) * PI) * 12.0
		r.position = Vector2(float(d.x) - r.size.x * 0.5, Y - r.size.y * 0.5 - hop)
		r.scale = Vector2.ONE * (1.0 + float(d.pop) * 0.25)
		r.modulate.a = 1.0 if f.alive else 0.5
		var ring: Color = UI.GOLD if (f == lead and best > 0) else (UI.col("you") if f == player else Color(1, 1, 1, 0.75))
		(r.material as ShaderMaterial).set_shader_parameter("ring", ring)
		move_child(r, get_child_count() - 1)   # later ones on top: you last
	if _faces.has(player):
		move_child(_faces[player].rect, get_child_count() - 1)
	queue_redraw()

func _draw() -> void:
	# the plate, the track, a tick every 5, the chequered flag
	draw_style_box(_plate(), Rect2(Vector2.ZERO, size))
	draw_line(Vector2(X0, Y), Vector2(X1, Y), Color(1, 1, 1, 0.22), 4.0, true)
	var win: int = int(game.score_goal()) if game else 20
	for k in range(5, win, 5):
		var x: float = X0 + (X1 - X0) * float(k) / float(win)
		draw_line(Vector2(x, Y - 6), Vector2(x, Y + 6), Color(1, 1, 1, 0.3), 2.0)
		draw_string(_font, Vector2(x - 8, H - 3), str(k), HORIZONTAL_ALIGNMENT_CENTER, 16, 11, Color(1, 1, 1, 0.45))
	var fx: float = X1 + 8.0
	draw_line(Vector2(fx, 8), Vector2(fx, H - 8), Color(1, 1, 1, 0.85), 2.0)
	var cell := 5.0
	for i in 4:
		for j in 3:
			var c: Color = Color.WHITE if (i + j) % 2 == 0 else Color(0.08, 0.08, 0.09)
			draw_rect(Rect2(fx + 1.0 + i * cell, 9.0 + j * cell, cell, cell), c)
	draw_string(_font, Vector2(fx - 4, H - 3), str(win), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, UI.GOLD)

var _sb: StyleBoxFlat
func _plate() -> StyleBoxFlat:
	if _sb == null:
		_sb = StyleBoxFlat.new()
		_sb.bg_color = PLATE
		_sb.set_corner_radius_all(4)
		_sb.anti_aliasing = true
	return _sb
