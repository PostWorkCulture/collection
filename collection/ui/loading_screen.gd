extends CanvasLayer
## The loading screen (AAA phase 6), with the rules (Pete, 2 Dec: "show the rules as the map is loading"; he picked the
## storyboard with the star track from four mock-ups). Black, with a match told as four comic panels made from frames
## of the game (ui/loading/: find the stars, hang on to them, cash in, win), dealt onto the screen one by one with
## their captions and speech bubbles; the title bottom left; and, bottom right, ten stars that fill gold one after
## another as main.gd builds the house, the players and the match (MARKED over the eighth, CASH IN over the tenth).
## The load itself takes a few seconds, so once it's done the screen stays until MIN_SHOW seconds have passed since
## it went up (any key or click goes straight on), then fades into the menu.

const UI := preload("res://ui/ui_style.gd")
const Maps := preload("res://level/maps.gd")
const Marks := preload("res://ui/mode_marks.gd")
const MARK_H := 140.0       # the mode's mark over the first panel, at this size
const MODE_NAMES := {"collection": "STAR HUNT", "king": "KING OF THE HILL", "hide": "HIDE & SEEK", "splat": "SNIPER SPLAT!", "race": "KILL RACE"}
const MIN_SHOW := 7.0       # seconds on screen at least, so the panels can be read (skippable once loaded)
const DEAL_AT := 0.25       # the first panel lands this long after the screen goes up, then one every DEAL_GAP
const DEAL_GAP := 0.6
const ROLL := 0.09          # seconds between one star filling and the next
const PAPER := Color("#f4f1ea")
const INK := Color(0.07, 0.07, 0.07)

var map := "mansion"        # set by main.gd before it's added: which panels and captions
var mode := "collection"    # and the mode: King of the Hill has its own four panels and crowns on the track (plan_modes.md phase 5)
var hold := true            # false for the checks: no waiting after the load
var quick := false          # a map switch from the start screen (Pete, 3 Dec): no panels (the rules were shown at launch), a quick fade
var _root: Control
var _status: Label
var _p := 0.0
var _t := 0.0
var _faces: Array = []      # each panel's moving part
var _dealt := 0
var _track: Control
var _on: Array = []         # each star: seconds since it filled (-1 while empty)
var _shown_n := 0
var _roll_t := 0.0
var _loaded := false
var _skip := false
var _going := false
var _up_ms := 0             # when it went up, by the clock: MIN_SHOW counts real time, the load included
var times: PackedStringArray = []   # when each step started (ms since the game started), for the checks' log

func _ready() -> void:
	_up_ms = Time.get_ticks_msec()
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP   # nothing under it takes a click while it's up
	add_child(_root)
	var bg := ColorRect.new()
	bg.color = Color(0.03, 0.032, 0.04, 1)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(bg)
	var m := MarginContainer.new()
	m.set_anchors_preset(Control.PRESET_FULL_RECT)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_theme_constant_override("margin_left", 64)
	m.add_theme_constant_override("margin_right", 64)
	m.add_theme_constant_override("margin_top", 44)
	m.add_theme_constant_override("margin_bottom", 46)
	_root.add_child(m)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_child(v)
	# the storyboard, a little above the middle of the space over the title
	var top := Control.new()
	top.size_flags_vertical = Control.SIZE_EXPAND_FILL
	top.size_flags_stretch_ratio = 0.6
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(top)
	# (Pete, 11 Dec: "It should say the name of the mode it's talking about above the first card of info in the loadup
	# screen so it's super obvious") the mode's own mark (ui/mode_marks.gd, as on the start screen's Mode row) over the
	# first panel, its left edge on the panels' left edge
	var board := VBoxContainer.new()
	board.add_theme_constant_override("separation", 22)
	board.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	board.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(board)
	if not quick:
		var mark := Marks.make(mode, MARK_H)
		if mark == null:
			mark = Marks.make("collection", MARK_H)
		mark.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		board.add_child(mark)
	var strip := HBoxContainer.new()
	strip.add_theme_constant_override("separation", 26)
	strip.alignment = BoxContainer.ALIGNMENT_CENTER
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	board.add_child(strip)
	var panels := [
		[map + "_1", "Find 10 stars", "You start with a bat. The stars are hidden " + Maps.text(map, "stars_where") + ": they hum, so follow the sound.", "HMMMM…", true, -1.6, 0.0],
		[map + "_2", "Hang on to them", "Go down and you drop 2. Get eliminated and you lose them all: 5 drop for others.", "DROP 'EM!", false, 1.2, 12.0],
		[map + "_3", "Cash in", "Hold 10 in the open shop's cone for 5 seconds. With 8 or more, you're marked.", "10! CASH IN", true, -0.8, 0.0],
		["podium", "Win", "The first to cash in takes the top step. Nobody in 6 minutes? The most stars does.", "", false, 1.8, 8.0]]
	if mode == "king":
		panels = [
			[map + "_king_1", "Grab the crown", "It waits on its stand " + Maps.text(map, "crown_where") + ". Run into it to wear it.", "MINE!", true, -1.6, 0.0],
			[map + "_king_2", "Hold it", "1 point a second, 2 in the gold Hill. After a 2 s shield: double health and 1.25x speed. Everyone sees you.", "DOUBLE!", true, 1.2, 12.0],
			[map + "_king_3", "Knock it off", "Only the king can be hurt. Put them down and the crown flies off to somewhere else. Find it first.", "GOT IT!", false, -0.8, 0.0],
			["podium", "Wear it for 100", "First to 100 points wins, or the most when the 6 minutes run out.", "", false, 1.8, 8.0]]
	if mode == "hide":   # (plan_modes.md §3: Hide · Seek · Caught! · Last one hidden; the pictures are the map's own
		# Collection ones till its frames are taken, phase 5)
		panels = [
			[map + "_hide_1", "Hide", "Two teams of four. One team counts to 30 " + Maps.text(map, "pen_where") + ". The other runs and hides.", "…28, 29, 30!", true, -1.6, 0.0],
			[map + "_hide_2", "Seek", "Then the hunt is on: 2 minutes. Seekers wear a red ring. Crouch to sneak, and keep still.", "SHHH…", true, 1.2, 12.0],
			[map + "_hide_3", "Caught!", "A hit with the seeker's bat sends you to jail. Another hider can smash its lock 10 times to break everyone out.", "FOUND YOU!", false, -0.8, 0.0],
			["podium", "Last one hidden", "Find every hider and the seekers take the round; one left hidden and the hiders do. Teams swap each round. Best of 3.", "", false, 1.8, 8.0]]
	if mode == "splat":   # (Splat Snipers, DESIGN §13: its own frames since 15 Dec, ui/loading/<map>_splat_1-3.jpg)
		panels = [
			[map + "_splat_1", "Find a sniper", "You start with a bat. Every gun crate is purple and holds one of six paint snipers.", "MINE!", true, -1.6, 0.0],
			[map + "_splat_2", "Splat them", "Hold to scope, let go to fire. Your paint stays on whoever you hit, and they leave footprints.", "SPLAT!", true, 1.2, 12.0],
			[map + "_splat_3", "Rainbow sniper", "With 1:00 left a golden crate drops. Its rainbow paint downs in one hit.", "GOLD!", false, -0.8, 0.0],
			["podium", "Most eliminations", "The most eliminations when the 5 minutes run out wins. A tie plays on.", "", false, 1.8, 8.0]]
	if mode == "race":   # (Kill Race, plan_killrace.md: its own captions; Star Hunt's pictures till its own frames, phase 6)
		panels = [
			[map + "_race_1", "Grab a gun", "You start with a bat and a pistol. There are twice the gun crates, and any gun can be in one.", "MINE!", true, -1.6, 0.0],
			[map + "_race_2", "Take them out", "No going down: 0 health and you're out. You're back in a second and a half.", "GOT YOU!", true, 1.2, 12.0],
			[map + "_race_3", "Keep it going", "An elimination fills your gun. Every face races along the track at the top.", "NEXT!", false, -0.8, 0.0],
			["podium", "First to 20", "First to 20 eliminations wins, or the most when the 6 minutes run out. A tie plays on.", "", false, 1.8, 8.0]]
	for i in panels.size():
		if not quick:
			strip.add_child(_panel(i + 1, panels[i]))
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(gap)
	# the title, and the stars
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(row)
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 0)
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.size_flags_vertical = Control.SIZE_SHRINK_END
	row.add_child(tv)
	# the game's title (Pete, 11 Dec: FunTazeeYah, "remove imok completely"), then the mode in words, players and map
	var name_mark := Marks.title(84)
	name_mark.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	tv.add_child(name_mark)
	_gap(tv, 14)
	_label(tv, String(MODE_NAMES.get(mode, "STAR HUNT")) + " · 8 PLAYERS · " + Maps.text(map, "label"), 14, UI.GREY, UI.spaced(UI.text(500), 2))
	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", 12)
	sv.size_flags_vertical = Control.SIZE_SHRINK_END
	row.add_child(sv)
	_track = Control.new()
	_track.custom_minimum_size = Vector2(10 * 40 + 9 * 12, 64)
	_track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_track.draw.connect(_draw_track)
	sv.add_child(_track)
	_status = _label(sv, "", 12, UI.DIM, UI.spaced(UI.text(500), 1))
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	for i in 10:
		_on.append(-1.0)

## a comic panel: the frame in a white border, its number, the caption under it and a speech bubble
func _panel(n: int, p: Array) -> Control:
	var slot := Control.new()
	slot.custom_minimum_size = Vector2(340, 425)
	slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var face := Control.new()
	face.size = slot.custom_minimum_size
	face.pivot_offset = face.size * 0.5
	face.rotation_degrees = float(p[5])
	face.position.y = float(p[6])
	face.modulate.a = 0.0
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.add_child(face)
	face.set_meta("y", float(p[6]))
	_faces.append(face)
	var frame := Panel.new()
	var fs := StyleBoxFlat.new()
	fs.bg_color = Color(0.13, 0.13, 0.15)
	fs.border_color = PAPER
	fs.set_border_width_all(6)
	fs.shadow_color = Color(0, 0, 0, 0.6)
	fs.shadow_size = 1
	fs.shadow_offset = Vector2(0, 8)
	frame.add_theme_stylebox_override("panel", fs)
	frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	face.add_child(frame)
	var pic := TextureRect.new()
	var path := "res://ui/loading/%s.jpg" % p[0]
	if not ResourceLoader.exists(path) and String(p[0]).contains("_hide_"):   # (Hide & Seek: Collection's till its own are taken)
		path = "res://ui/loading/%s.jpg" % String(p[0]).replace("_hide_", "_")
	if not ResourceLoader.exists(path) and String(p[0]).contains("_splat_"):   # (Splat Snipers: the same, for a map with none of its own)
		path = "res://ui/loading/%s.jpg" % String(p[0]).replace("_splat_", "_")
	if not ResourceLoader.exists(path) and String(p[0]).contains("_race_"):   # (Kill Race: Star Hunt's till its own are taken)
		path = "res://ui/loading/%s.jpg" % String(p[0]).replace("_race_", "_")
	if ResourceLoader.exists(path):
		pic.texture = load(path)
	pic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS   # (15 Dec: shrunk to the card without shimmering
	# grain; the pictures import with mipmaps)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	pic.set_anchors_preset(Control.PRESET_FULL_RECT)
	pic.offset_left = 6
	pic.offset_top = 6
	pic.offset_right = -6
	pic.offset_bottom = -6
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	face.add_child(pic)
	# the caption, along the bottom
	var cap := PanelContainer.new()
	cap.add_theme_stylebox_override("panel", _paper(16, 10))
	cap.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	cap.grow_vertical = Control.GROW_DIRECTION_BEGIN
	cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	face.add_child(cap)
	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 3)
	cap.add_child(cv)
	_label(cv, String(p[1]).to_upper(), 30, INK, UI.tight(UI.title(), -4, -3))
	var line := _label(cv, String(p[2]), 13, Color(0.23, 0.23, 0.23), UI.text(500))
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.custom_minimum_size.x = 300
	# the number, top left
	var num := PanelContainer.new()
	num.add_theme_stylebox_override("panel", _paper(12, 2))
	num.mouse_filter = Control.MOUSE_FILTER_IGNORE
	face.add_child(num)
	_label(num, str(n), 30, INK, UI.tight(UI.title(), -4, -3))
	# the speech bubble
	if String(p[3]) != "":
		var b := PanelContainer.new()
		var bs := StyleBoxFlat.new()
		bs.bg_color = UI.GOLD if p[4] else Color(1, 1, 1)
		bs.border_color = INK
		bs.set_border_width_all(3)
		bs.set_corner_radius_all(14)
		bs.content_margin_left = 14
		bs.content_margin_right = 14
		bs.content_margin_top = 6
		bs.content_margin_bottom = 6
		bs.anti_aliasing = true
		b.add_theme_stylebox_override("panel", bs)
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.position = Vector2(64 if n != 2 else 150, 34 if n != 2 else 46)
		face.add_child(b)
		_label(b, String(p[3]), 21, INK, UI.title())
		var tail := Polygon2D.new()
		tail.color = INK
		tail.antialiased = true
		tail.polygon = PackedVector2Array([Vector2(22, 0), Vector2(40, 0), Vector2(18, 18)])
		b.add_child(tail)
		b.resized.connect(func(): tail.position = Vector2(0, b.size.y - 2))
	return slot

func _paper(mx: int, my: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = PAPER
	s.content_margin_left = mx
	s.content_margin_right = mx
	s.content_margin_top = my
	s.content_margin_bottom = my + 2
	return s

func _label(parent: Node, text: String, size: int, col: Color, font: Font) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l

func _gap(parent: Node, h: int) -> void:
	var c := Control.new()
	c.custom_minimum_size.y = h
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(c)

func _process(dt: float) -> void:
	dt = minf(dt, 0.1)   # (a long build step is one frame: the stars roll on from where they left off rather than jump)
	_t += dt
	var up := (Time.get_ticks_msec() - _up_ms) / 1000.0   # seconds on screen, by the clock
	# deal the panels by the clock, one a frame (12 Dec): all four are up early in the load, so there's time to read
	# them while it builds (dealt in _t, the last one could land only as the screen went)
	if _dealt < _faces.size() and up >= DEAL_AT + _dealt * DEAL_GAP:
		var f: Control = _faces[_dealt]
		var y: float = f.get_meta("y")
		f.position.y = y + 40.0
		f.scale = Vector2(0.92, 0.92)
		var tw := f.create_tween().set_parallel(true).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(f, "modulate:a", 1.0, 0.2)
		tw.tween_property(f, "position:y", y, 0.4)
		tw.tween_property(f, "scale", Vector2.ONE, 0.4)
		_dealt += 1
	# roll the stars up to how far along the load is, one at a time
	var want := clampi(floori(_p * 10.0 + 0.001), 0, 10)
	_roll_t -= dt
	if _shown_n < want and _roll_t <= 0.0:
		_on[_shown_n] = 0.0
		_shown_n += 1
		_roll_t = ROLL * (0.4 if quick else 1.0)
	for i in 10:
		if float(_on[i]) >= 0.0:
			_on[i] = float(_on[i]) + dt
	_track.queue_redraw()
	# loaded: wait out the minimum (or a key), then go. (12 Dec) The minimum is by the clock from when the screen went
	# up, so it runs during the load: counted in _t, which takes at most 0.1 s from each long build frame, it only began
	# once the load was over and held the screen ~7 s more after every Quit to menu and Play again.
	if _loaded and not _going and _shown_n >= 10 and (_skip or not hold or (up >= MIN_SHOW and _dealt >= _faces.size())):
		_going = true
		var tw := create_tween()
		tw.tween_property(_root, "modulate:a", 0.0, 0.25 if quick else 0.6).set_trans(Tween.TRANS_SINE)
		tw.tween_callback(queue_free)

## the star track: ten stars, empty outlines until they fill gold (a white flash and a pop as each lands)
func _draw_track() -> void:
	var sz := 40.0
	var gap := 12.0
	var font: Font = UI.spaced(UI.text(600), 2)
	for i in 10:
		var c := Vector2(i * (sz + gap) + sz * 0.5, _track.size.y - sz * 0.5)
		var t: float = _on[i]
		var k := 1.0 + 0.4 * maxf(0.0, 1.0 - t / 0.25) if t >= 0.0 else 1.0
		var pts := _crown_points(c, sz * 0.5 * k) if mode == "king" else _star_points(c, sz * 0.5 * k)
		if t >= 0.0:
			var flash := clampf(1.0 - t / 0.3, 0.0, 1.0)
			_track.draw_colored_polygon(pts, UI.GOLD.lerp(Color(1, 1, 1), flash))
			var outline := pts.duplicate()
			outline.append(pts[0])
			_track.draw_polyline(outline, Color("#fff6d8"), 2.0, true)
		else:
			_track.draw_colored_polygon(pts, Color(1, 1, 1, 0.07))
			var outline := pts.duplicate()
			outline.append(pts[0])
			_track.draw_polyline(outline, Color(1, 1, 1, 0.35), 2.0, true)
		if (i == 7 or i == 9) and mode != "hide" and mode != "splat" and mode != "race":   # (Hide & Seek, Splat Snipers: the stars just count the load)
			var word := ("MARKED" if i == 7 else "CASH IN") if mode != "king" else ("HEARTBEAT" if i == 7 else "100")
			var w := font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
			_track.draw_string(font, Vector2(c.x - w * 0.5, 10), word, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, UI.col("danger") if i == 7 else UI.GOLD)

## (King of the Hill) a crown: a band with three points, the middle one tallest
func _crown_points(c: Vector2, r: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for p in [Vector2(-0.85, 0.62), Vector2(-0.95, -0.5), Vector2(-0.45, -0.02), Vector2(0, -0.78), Vector2(0.45, -0.02), Vector2(0.95, -0.5), Vector2(0.85, 0.62)]:
		pts.append(c + p * r)
	return pts

func _star_points(c: Vector2, r: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for j in 10:
		var a := -PI * 0.5 + j * PI / 5.0
		var rr := r if j % 2 == 0 else r * 0.45
		pts.append(c + Vector2(cos(a), sin(a)) * rr)
	return pts

func _input(e: InputEvent) -> void:
	if not _loaded or _going:
		return
	if (e is InputEventKey and e.pressed and not e.echo) or (e is InputEventMouseButton and e.pressed) or (e is InputEventJoypadButton and e.pressed):
		_skip = true
		get_viewport().set_input_as_handled()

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

## how far along (0-1) and what's happening; waits a frame so it's drawn before the next step blocks.
## (9 Dec) A whole new frame first: with drawing on its own thread, the drawn signal can come from a frame already
## queued, so steps ran on back to back without the game ever starting a new frame. Windows then had no answer from
## the window for 5 s and more (Quit to menu, timed 9 Dec), and marks it "not responding" from 5 s; and this screen's
## stars and panels, moved in _process, stood still.
func step(p: float, what: String) -> void:
	times.append("%s %d ms" % [what, Time.get_ticks_msec()])
	_p = maxf(_p, p)
	_status.text = what.to_upper()
	await get_tree().process_frame
	await _drawn()

## the load is done: the stars finish rolling, and the screen stays until it's been up MIN_SHOW seconds or a key is
## pressed, then fades and goes
func finish() -> void:
	await step(1.0, "Ready")
	_loaded = true
	if hold:
		_status.text = "READY  ·  ANY KEY TO START"
		get_parent().move_child(self, -1)   # (last in the tree: it hears keys before the menu does)
