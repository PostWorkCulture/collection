extends Control
## Circular minimap (DESIGN §8), top right: a floor plan of the floor you're on, drawn from the Mansion layout and
## turned so you always face up; 60 m across (90 on the Valley and the Cove: maps.gd "minimap_m"). Marked players (8+ stars) show as a gold 5-point star with a dark
## outline, pinned to the rim when they're out of range. A floor label under it: GROUND / 1ST FLOOR / ROOF.

const MinimapPlan := preload("res://ui/minimap_plan.gd")
const Ziplines := preload("res://ziplines/ziplines.gd")

const SPAN := 60.0           # metres across the circle
const PX_PER_M := 4          # floor plan resolution
const GOLD := Color("#ffc83a")
const SEEK_RED := Color(0.86, 0.16, 0.12)   # (Hide & Seek) seekers
const HIDE_SEE := 15.0                       # how near a seeker shows on a hider's minimap

const SHADER := """
shader_type canvas_item;
uniform sampler2D map : filter_linear;
uniform sampler2D blocks : filter_linear;   // (a map with its own builder) its pieces, ui/minimap_plan.gd blocks()
uniform bool use_blocks = false;
uniform vec2 me;
uniform vec2 right_v;
uniform vec2 fwd_v;
uniform float span;
uniform vec2 origin;
uniform vec2 size_m;
void fragment() {
	vec2 p = UV - vec2(0.5);
	float r = length(p);
	if (r > 0.5) { discard; }
	vec2 w = me + (p.x * right_v - p.y * fwd_v) * span;
	vec2 uv = (w - origin) / size_m;
	vec3 c = vec3(0.0);
	if (uv.x >= 0.0 && uv.x <= 1.0 && uv.y >= 0.0 && uv.y <= 1.0) {
		vec4 m = texture(map, uv);
		c = mix(c, m.rgb, m.a);
		if (use_blocks) {   // where they cover over half, read smooth between the metres, its edge a pixel soft
			float b = texture(blocks, uv).r;
			float e = max(fwidth(b) * 0.75, 0.002);
			c = mix(c, vec3(0.8), smoothstep(0.5 - e, 0.5 + e, b));
		}
	}
	COLOR = vec4(c, 0.66 * smoothstep(0.5, 0.485, r) + 0.0);
}
"""

var player: Node = null
var game: Node = null
var level: Node = null
var font: Font

var _maps: Array[ImageTexture] = []   # ground, first floor, roof
var _blocks: ImageTexture = null       # (a map with its own builder) its pieces' outline
var _rect: ColorRect
var _mat: ShaderMaterial
var _label: Label
var span := SPAN
var _ways: Array = []    # [where, "zip" / "up" / "lift", top]: the zips' grab spots and the lifts (Pete, 18 Dec, the review's M7)
var _marks: Array = []   # [where, "lighthouse" / "mill" / "fort"]: the map's landmarks (its site's minimap_marks())
var _x0 := -60.0
var _z0 := -45.0
var _w := 120.0
var _d := 90.0

func _ready() -> void:
	custom_minimum_size = Vector2(200, 200)
	size = Vector2(200, 200)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bd: Dictionary = level.layout.get("bounds", {})
	_x0 = float(bd.get("x0", -60))
	_z0 = float(bd.get("z0", -45))
	_w = float(bd.get("x1", 60)) - _x0
	_d = float(bd.get("z1", 45)) - _z0
	if level.get("site"):   # (a map with its own builder: the Valley) one picture for every height: water and the pieces
		# (drawn once for the map, about 0.15 s, and kept on it: the HUD is made anew for every match)
		if not level.has_meta("minimap"):
			level.set_meta("minimap", [ImageTexture.create_from_image(level.site.minimap_image(PX_PER_M)),
					ImageTexture.create_from_image(MinimapPlan.blocks(_x0, _z0, int(_w), int(_d), level.site.minimap_blocks()))])
		var kept: Array = level.get_meta("minimap")
		var t: ImageTexture = kept[0]
		_maps = [t, t, t]
		_blocks = kept[1]
	else:
		if not level.has_meta("minimap"):   # (kept the same way)
			level.set_meta("minimap", [_plan(0.0, 0.8, 2.2, true), _plan(5.5, 6.6, 7.8, false), _plan(10.9, 11.6, 12.8, false)])
		_maps.assign(level.get_meta("minimap"))
	_mat = ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = SHADER
	_mat.shader = sh
	var mm: String = level.text("minimap_m") if level.has_method("text") else ""
	span = float(mm) if mm != "" else SPAN
	_mat.set_shader_parameter("span", span)
	_ways = _gather_ways()
	if level.get("site") and level.site.has_method("minimap_marks"):
		_marks = level.site.minimap_marks()
	_mat.set_shader_parameter("origin", Vector2(_x0, _z0))
	_mat.set_shader_parameter("size_m", Vector2(_w, _d))
	if _blocks:
		_mat.set_shader_parameter("blocks", _blocks)
		_mat.set_shader_parameter("use_blocks", true)
	_rect = ColorRect.new()
	_rect.material = _mat
	_rect.size = size
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.show_behind_parent = true
	add_child(_rect)
	_label = Label.new()
	_label.add_theme_font_override("font", font)
	_label.add_theme_font_size_override("font_size", 11)
	_label.add_theme_color_override("font_color", Color(0.9, 0.9, 0.9))
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# on a small dark badge, centred under the map (16 Dec, review: the bare grey word was lost over bright floors)
	var badge := StyleBoxFlat.new()
	badge.bg_color = Color(0.03, 0.03, 0.045, 0.6)
	badge.set_corner_radius_all(8)
	badge.content_margin_left = 9
	badge.content_margin_right = 9
	badge.content_margin_top = 1
	badge.content_margin_bottom = 2
	badge.anti_aliasing = true
	_label.add_theme_stylebox_override("normal", badge)
	_label.position = Vector2(0, 204)
	add_child(_label)
	if game and game.has_signal("noise"):
		game.noise.connect(_on_noise)

## (Pete, 18 Dec, the review's P4) Star Hunt: a short red dot where someone fires within 40 m of you (as far as the shot's
## noise carries for the bots), so you can find a fight or keep out of one; before, nothing showed until someone had 8
const SHOT_NEAR := 40.0
const SHOT_SHOW := 1.2
const SHOT_RED := Color(0.93, 0.2, 0.16)
var _shots := {}      # who fired -> [where, seconds left]
var shot_dots := 0    # (the checks)
var lead_shown := 0   # (the checks) the last minute's leader flashes seen

func _on_noise(pos: Vector3, radius: float, src: Node) -> void:
	if radius < 40.0 or player == null or src == player or game == null or String(game.get("mode")) != "collection":
		return   # (a shot is the 40 m noise; steps and swings are quieter)
	if pos.distance_to(player.global_position) > SHOT_NEAR:
		return
	shot_dots += 1
	_shots[src] = [pos, SHOT_SHOW]

## (Pete, 18 Dec, the review's M7: "the minimap shows ... no ways up or landmarks") where the zips are grabbed and where the
## lifts are, as small icons, on the floor you're on (the Mansion) or anywhere (a map with one picture for every height)
func _gather_ways() -> Array:
	var out: Array = []
	if level.get("house") and not (level.house as Dictionary).is_empty():   # the grand hall's two lines up through the skylights
		for L in Ziplines.LINES:
			out.append([L.pad, "zip", 0.0])
	for z in level.roof_zips:
		out.append([Ziplines.roof_pad(z), "up", 0.0])
	for cz in level.cross_zips:
		out.append([cz.pad, "zip", 0.0])
	for l in level.lifts:
		var b: AABB = l.box
		out.append([Vector3(b.get_center().x, b.position.y, b.get_center().z), "lift", b.end.y])
	return out

func _way_shown(w: Array, fl: int) -> bool:
	if level.get("site"):
		return true
	var y: float = (w[0] as Vector3).y
	if String(w[1]) == "lift":
		return fl >= floor_index(y + 0.3) and fl <= floor_index(float(w[2]) - 0.3)
	return floor_index(y + 0.3) == fl

func _way_icon(at: Vector2, kind: String) -> void:
	var ink := Color(1, 1, 1, 0.92)
	draw_circle(at, 5.5, Color(0.05, 0.06, 0.08, 0.82))
	draw_arc(at, 5.5, 0, TAU, 16, Color(1, 1, 1, 0.55), 1.0, true)
	match kind:
		"zip":   # a cable across with the handle hanging off it
			draw_line(at + Vector2(-3.6, -1.8), at + Vector2(3.6, 1.2), ink, 1.3, true)
			draw_line(at + Vector2(0.2, -0.2), at + Vector2(0.2, 2.6), ink, 1.1, true)
			draw_line(at + Vector2(-1.3, 2.6), at + Vector2(1.7, 2.6), ink, 1.3, true)
		"up":    # a vertical zip: an arrow up
			draw_colored_polygon(PackedVector2Array([at + Vector2(0, -3.8), at + Vector2(3.0, -0.6), at + Vector2(-3.0, -0.6)]), ink)
			draw_line(at + Vector2(0, -0.8), at + Vector2(0, 3.6), ink, 1.5, true)
		_:       # a lift: up and down
			draw_colored_polygon(PackedVector2Array([at + Vector2(0, -4.0), at + Vector2(2.7, -1.0), at + Vector2(-2.7, -1.0)]), ink)
			draw_colored_polygon(PackedVector2Array([at + Vector2(0, 4.0), at + Vector2(2.7, 1.0), at + Vector2(-2.7, 1.0)]), ink)

const MARK_INK := Color(1.0, 0.95, 0.82)
func _mark_icon(at: Vector2, kind: String, a: float) -> void:
	var ink := Color(MARK_INK, a)
	var dark := Color(0.12, 0.09, 0.05, a)
	draw_circle(at, 8.5, Color(0.05, 0.06, 0.08, 0.8 * a))
	draw_arc(at, 8.5, 0, TAU, 24, Color(MARK_INK, 0.8 * a), 1.3, true)
	match kind:
		"lighthouse":   # a tapering tower with its lamp lit
			draw_colored_polygon(PackedVector2Array([at + Vector2(-2.6, 5.2), at + Vector2(2.6, 5.2), at + Vector2(1.5, -2.6), at + Vector2(-1.5, -2.6)]), ink)
			draw_line(at + Vector2(-2.1, 1.6), at + Vector2(2.1, 1.6), dark, 1.2, true)
			draw_circle(at + Vector2(0, -4.4), 1.7, Color(GOLD, a))
			draw_line(at + Vector2(2.2, -4.8), at + Vector2(5.4, -6.0), Color(GOLD, 0.8 * a), 1.0, true)
			draw_line(at + Vector2(-2.2, -4.8), at + Vector2(-5.4, -6.0), Color(GOLD, 0.8 * a), 1.0, true)
		"mill":         # the water wheel: a rim and its spokes
			draw_arc(at, 4.8, 0, TAU, 20, ink, 1.6, true)
			for i in 4:
				var d := Vector2.from_angle(i * PI / 4.0) * 4.8
				draw_line(at - d, at + d, ink, 1.1, true)
			draw_circle(at, 1.3, ink)
		_:              # the Fort: a keep with battlements
			draw_colored_polygon(PackedVector2Array([at + Vector2(-5.2, 5.0), at + Vector2(5.2, 5.0), at + Vector2(5.2, -2.0),
					at + Vector2(3.6, -2.0), at + Vector2(3.6, -4.6), at + Vector2(1.6, -4.6), at + Vector2(1.6, -2.0),
					at + Vector2(-1.6, -2.0), at + Vector2(-1.6, -4.6), at + Vector2(-3.6, -4.6), at + Vector2(-3.6, -2.0),
					at + Vector2(-5.2, -2.0)]), ink)
			draw_rect(Rect2(at + Vector2(-1.2, 1.4), Vector2(2.4, 3.6)), dark)

## one floor as a picture: the floor slabs (tops between floor_lo and band_lo) in dark grey, then anything standing
## in the band band_lo..band_hi (walls, furniture) in light grey, glass a little darker
func _plan(floor_lo: float, band_lo: float, band_hi: float, ground: bool) -> ImageTexture:
	var img := Image.create(int(_w) * PX_PER_M, int(_d) * PX_PER_M, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var h: Dictionary = level.house
	if ground and not h.is_empty():
		_box(img, -float(h.x), -float(h.z), float(h.x), float(h.z), Color(0.24, 0.24, 0.24, 1))
	for b in level.layout.boxes:
		var a: Array = b.b
		var top := float(a[4])
		if not ground and top >= floor_lo and top <= band_lo and float(a[4]) - float(a[1]) < 1.0:
			_box(img, a[0], a[2], a[3], a[5], Color(0.24, 0.24, 0.24, 1))
	for b in level.layout.boxes:
		var a: Array = b.b
		if float(a[1]) < band_hi and float(a[4]) > band_lo:
			var glass: bool = int(b.g) == 1 or b.p == "glass"
			_box(img, a[0], a[2], a[3], a[5], Color(0.5, 0.55, 0.6, 1) if glass else Color(0.8, 0.8, 0.8, 1))
	var rc: Variant = level.get("roof_cover")   # (the roof's shed, tanks and units: mansion_roof.gd, 18 Dec)
	if rc is Dictionary:
		for fp in (rc as Dictionary).get("footprints", []):
			var fr: Rect2 = fp[0]
			if 11.35 < band_hi and 11.35 + float(fp[1]) > band_lo:
				_box(img, fr.position.x, fr.position.y, fr.end.x, fr.end.y, Color(0.8, 0.8, 0.8, 1))
	return ImageTexture.create_from_image(img)

## a box's footprint on the plan, its edges smoothed (15 Dec, ui/minimap_plan.gd; they snapped to a quarter metre)
func _box(img: Image, x0: float, z0: float, x1: float, z1: float, c: Color) -> void:
	MinimapPlan.rect(img, PX_PER_M, x0 - _x0, z0 - _z0, x1 - _x0, z1 - _z0, c)

func floor_index(y: float) -> int:
	return 0 if y < 4.5 else (1 if y < 10.0 else 2)

## (Pete, 10 Dec: "Once you get 10 stars, once every 10 seconds the shop that you need to go to should appear on your
## mini map") with 10 stars the open shop pings on the minimap as soon as you have them and every 10 s after, for 2.5 s:
## a gold S in a dot with a ring spreading out from it, pinned to the rim when it's out of range. Only yours on screen; the bots
## hear the same ping (bot_brain.gd _look_at_shops, Pete 11 Dec), and close up the shop's own pad and sign glow as before.
const SHOP_EVERY := 10.0
const SHOP_SHOW := 2.5
var _shop_t := -1.0          # seconds since you got your 10th star (-1: you haven't got them)
var _lead_cycle := -1
var shop_pings := 0          # (the checks)

func shop_ping() -> float:   # 0..1, how much of the ping shows now
	if _shop_t < 0.0:
		return 0.0
	var ph := fmod(_shop_t, SHOP_EVERY)
	if ph >= SHOP_SHOW:
		return 0.0
	return minf(1.0, minf(ph / 0.25, (SHOP_SHOW - ph) / 0.5))

func _process(dt: float) -> void:
	if player == null:
		return
	var want: bool = game != null and not game.get("king") and game.state == "fight" and player.alive and int(player.stars) >= int(game.STARS)
	if not want:
		_shop_t = -1.0
	else:
		if _shop_t < 0.0 or fmod(_shop_t + dt, SHOP_EVERY) < fmod(_shop_t, SHOP_EVERY):
			shop_pings += 1
		_shop_t = maxf(_shop_t, 0.0) + dt
	for s in _shots.keys():
		_shots[s][1] = float(_shots[s][1]) - dt
		if float(_shots[s][1]) <= 0.0:
			_shots.erase(s)
	var lc: int = game.lead_cycle() if game and game.has_method("lead_cycle") else -1
	if lc != _lead_cycle:
		_lead_cycle = lc
		if lc >= 0 and not (game.leaders() as Array).filter(func(o: Node) -> bool: return o != player).is_empty():
			lead_shown += 1
	var p: Vector3 = player.global_position
	var fl := floor_index(p.y)
	_mat.set_shader_parameter("map", _maps[fl])
	_mat.set_shader_parameter("me", Vector2(p.x, p.z))
	var r: Vector3 = player.right()
	var f: Vector3 = player.forward()
	_mat.set_shader_parameter("right_v", Vector2(r.x, r.z))
	_mat.set_shader_parameter("fwd_v", Vector2(f.x, f.z))
	var word: String = String(level.text("label")) if level.get("site") else ["GROUND", "1ST FLOOR", "ROOF"][fl]
	if _label.text != word:
		_label.text = word
		_label.reset_size()
		_label.position = Vector2(100.0 - _label.size.x * 0.5, 204)
	queue_redraw()

func _draw() -> void:
	if player == null:
		return
	var c := size * 0.5
	var rad := size.x * 0.5
	draw_arc(c, rad - 0.5, 0, TAU, 64, Color(0.42, 0.42, 0.42), 1.0, true)
	var k := size.x / span
	var me: Vector3 = player.global_position
	var r: Vector3 = player.right()
	var f: Vector3 = player.forward()
	# (Pete, 18 Dec, the review's M7) the ways up and across, and the landmarks (pinned to the rim when far, a compass)
	var fl := floor_index(me.y)
	for w in _ways:
		if not _way_shown(w, fl):
			continue
		var wd: Vector3 = (w[0] as Vector3) - me
		var ws := Vector2(wd.x * r.x + wd.z * r.z, -(wd.x * f.x + wd.z * f.z)) * k
		if ws.length() < rad - 7.0:
			_way_icon(c + ws, String(w[1]))
	for mk in _marks:
		var md: Vector3 = (mk[0] as Vector3) - me
		var ms := Vector2(md.x * r.x + md.z * r.z, -(md.x * f.x + md.z * f.z)) * k
		var mfar := ms.length() > rad - 10.0
		if mfar:
			ms = ms.normalized() * (rad - 10.0)
		_mark_icon(c + ms, String(mk[1]), 0.7 if mfar else 1.0)
	for src in _shots:   # (Star Hunt) where someone fired, a moment
		var e: Array = _shots[src]
		var ds: Vector3 = (e[0] as Vector3) - me
		var ss := Vector2(ds.x * r.x + ds.z * r.z, -(ds.x * f.x + ds.z * f.z)) * k
		if ss.length() > rad - 6.0:
			ss = ss.normalized() * (rad - 6.0)
		var fa := minf(1.0, float(e[1]) / 0.4)
		draw_circle(c + ss, 3.6, Color(SHOT_RED, 0.95 * fa))
		draw_arc(c + ss, 3.6, 0, TAU, 12, Color(0.18, 0.02, 0.0, 0.8 * fa), 1.2, true)
	# (Star Hunt's last minute, Pete 18 Dec) the leader flashes every 10 s: a gold dot with a crown, a ring spreading from it
	var lp: float = game.lead_phase() if game and game.has_method("lead_phase") else -1.0
	if lp >= 0.0 and lp < float(game.LEAD_SHOW):
		var la := minf(1.0, minf(lp / 0.25, (float(game.LEAD_SHOW) - lp) / 0.5))
		for o in game.leaders():
			if o == player:
				continue
			var dl: Vector3 = o.global_position - me
			var sl := Vector2(dl.x * r.x + dl.z * r.z, -(dl.x * f.x + dl.z * f.z)) * k
			if sl.length() > rad - 9.0:
				sl = sl.normalized() * (rad - 9.0)
			var grow := fmod(lp, 0.6) / 0.6
			draw_arc(c + sl, 7.0 + grow * 15.0, 0, TAU, 32, Color(1, 1, 1, (1.0 - grow) * 0.85 * la), 2.0, true)
			draw_circle(c + sl, 7.5, Color(GOLD, la))
			draw_arc(c + sl, 7.5, 0, TAU, 20, Color(1, 1, 1, la), 1.5, true)
			var cr := c + sl   # a little crown on it
			var crown := PackedVector2Array([cr + Vector2(-4.5, 3.0), cr + Vector2(-4.5, -2.5), cr + Vector2(-2.2, 0.0), cr + Vector2(0, -3.5),
					cr + Vector2(2.2, 0.0), cr + Vector2(4.5, -2.5), cr + Vector2(4.5, 3.0)])
			draw_colored_polygon(crown, Color(0.15, 0.1, 0.0, la))
	var rc: Node = game.get("race") if game else null
	if game and rc == null:
		for o in game.fighters:
			if o == player or not o.alive or not o.marked:
				continue
			var d: Vector3 = o.global_position - me
			var s := Vector2(d.x * r.x + d.z * r.z, -(d.x * f.x + d.z * f.z)) * k
			if s.length() > rad - 9.0:
				s = s.normalized() * (rad - 9.0)
			_star(c + s, 8.0)
	# (Hide & Seek, plan_modes.md §2) seekers as red dots: a hider sees those within 15 m, a seeker sees the others always
	var hs: Node = game.get("hide_seek") if game else null
	if hs and hs.on:
		var me_seek: bool = hs.is_seeker(player)
		for o in hs.seekers:
			if o == player or not is_instance_valid(o):
				continue
			var d: Vector3 = o.global_position - me
			if not me_seek and Vector2(d.x, d.z).length() > HIDE_SEE:
				continue
			var s := Vector2(d.x * r.x + d.z * r.z, -(d.x * f.x + d.z * f.z)) * k
			if s.length() > rad - 9.0:
				s = s.normalized() * (rad - 9.0)
			draw_circle(c + s, 5.0, SEEK_RED)
			draw_arc(c + s, 5.0, 0, TAU, 16, Color(0.2, 0.02, 0.0), 1.5, true)
		# (Pete, 14 Dec) the jail, while anyone's in it: a little barred gold cage, pinned to the rim when far
		if not (hs.jailed as Array).is_empty() and hs.jail:
			var dj: Vector3 = hs.jail.global_position - me
			var sj := Vector2(dj.x * r.x + dj.z * r.z, -(dj.x * f.x + dj.z * f.z)) * k
			if sj.length() > rad - 9.0:
				sj = sj.normalized() * (rad - 9.0)
			var p := c + sj
			var pulse := 0.75 + 0.25 * sin(float(Time.get_ticks_msec()) * 0.008)
			if hs.calling() and not hs.is_seeker(player):   # (Pete, 15 Dec) someone's banging on its bars: it rings out to their team
				var gr := fmod(float(Time.get_ticks_msec()) / 1000.0, 0.7) / 0.7
				draw_arc(p, 9.0 + gr * 16.0, 0, TAU, 32, Color(GOLD, (1.0 - gr) * 0.9), 2.2, true)
			draw_circle(p, 8.0, Color(0.08, 0.06, 0.04, 0.85))
			draw_arc(p, 8.0, 0, TAU, 24, Color(GOLD, pulse), 1.6, true)
			for bx in [-3.0, 0.0, 3.0]:
				draw_line(p + Vector2(bx, -4.5), p + Vector2(bx, 4.5), GOLD, 1.4, true)
		# (Pete, 15 Dec: "When there's 20 seconds left of the round anyone left hiding flashes up on the minimap") to
		# everyone: each free hider as a dot in their team's colour (blue yours, red theirs), blinking, a white ring spreading
		# from it, pinned to the rim when far
		if hs.revealing():
			var tt := float(Time.get_ticks_msec()) / 1000.0
			for o in hs.hiders():
				if o == player or not is_instance_valid(o):
					continue
				var dh: Vector3 = o.global_position - me
				var sh := Vector2(dh.x * r.x + dh.z * r.z, -(dh.x * f.x + dh.z * f.z)) * k
				if sh.length() > rad - 9.0:
					sh = sh.normalized() * (rad - 9.0)
				var blink := 0.55 + 0.45 * sin(tt * 12.0)
				var grow := fmod(tt, 0.6) / 0.6
				var col: Color = hs.team_col(o)
				draw_arc(c + sh, 5.5 + grow * 13.0, 0, TAU, 28, Color(1, 1, 1, (1.0 - grow) * 0.8), 2.0, true)
				draw_circle(c + sh, 6.0, Color(col, blink))
				draw_arc(c + sh, 6.0, 0, TAU, 18, Color(1, 1, 1, blink), 1.5, true)
		# (Pete, 13 Dec) a seeker's binocular tag: where the hider was seen, for 2 s, to every seeker: a white-edged red dot
		# with a ring spreading out from it twice a second, fading at the end, pinned to the rim when far
		if me_seek:
			for t in hs.tags:
				var dt: Vector3 = (t.at as Vector3) - me
				var st := Vector2(dt.x * r.x + dt.z * r.z, -(dt.x * f.x + dt.z * f.z)) * k
				if st.length() > rad - 9.0:
					st = st.normalized() * (rad - 9.0)
				var left := float(t.t)
				var a := minf(1.0, left / 0.4)
				var grow := fmod(hs.TAG_SHOW - left, 0.5) / 0.5
				draw_arc(c + st, 6.0 + grow * 14.0, 0, TAU, 32, Color(SEEK_RED, (1.0 - grow) * 0.9 * a), 2.0, true)
				draw_circle(c + st, 6.0, Color(SEEK_RED, a))
				draw_arc(c + st, 6.0, 0, TAU, 20, Color(1, 1, 1, 0.9 * a), 1.5, true)
	# (King of the Hill) the Hill as a gold ring to scale and the loose crown as a gold dot, pinned to the rim when far
	var kg: Node = game.get("king") if game else null
	if kg and kg.on:
		var hp: Vector3 = kg.hill_pos()
		if hp != Vector3.INF:
			var dh := hp - me
			var sh := Vector2(dh.x * r.x + dh.z * r.z, -(dh.x * f.x + dh.z * f.z)) * k
			if sh.length() > rad - 9.0:
				sh = sh.normalized() * (rad - 9.0)
				draw_arc(c + sh, 5.0, 0, TAU, 16, GOLD, 2.0, true)
			else:
				draw_arc(c + sh, kg.HILL_R * k, 0, TAU, 32, GOLD, 2.0, true)
		if kg.crown_shown():   # (14 Dec) a dropped crown only 10 s after the drop: it flashes as it comes on
			var dc: Vector3 = (kg.crown_at as Vector3) - me
			var sc := Vector2(dc.x * r.x + dc.z * r.z, -(dc.x * f.x + dc.z * f.z)) * k
			if sc.length() > rad - 9.0:
				sc = sc.normalized() * (rad - 9.0)
			var age: float = kg.shown_for()
			if age < float(kg.FLASH):   # gold rings spreading from it, and the dot blinking white
				var grow := fmod(age, 0.5) / 0.5
				var fade := minf(1.0, (float(kg.FLASH) - age) / 0.4)
				draw_arc(c + sc, 5.5 + grow * 16.0, 0, TAU, 32, Color(GOLD, (1.0 - grow) * 0.9 * fade), 2.5, true)
				draw_circle(c + sc, 7.5, Color(1, 1, 1, (0.5 + 0.5 * sin(age * 18.0)) * 0.8 * fade))
			draw_circle(c + sc, 5.5, GOLD)
			draw_arc(c + sc, 5.5, 0, TAU, 16, Color(0.15, 0.1, 0.0), 1.5, true)
	# (Kill Race, plan_killrace.md §2 B and E) everyone ON FIRE as a flickering orange dot with a flame's point; whoever
	# is at match point as a red dot with a white ring spreading from it; pinned to the rim when far
	if rc and rc.on:
		var tf := float(Time.get_ticks_msec()) / 1000.0
		for o in game.fighters:
			if o == player or not o.alive or not (o.race_fire or o.marked):
				continue
			var d: Vector3 = o.global_position - me
			var s := Vector2(d.x * r.x + d.z * r.z, -(d.x * f.x + d.z * f.z)) * k
			if s.length() > rad - 9.0:
				s = s.normalized() * (rad - 9.0)
			var p := c + s
			if o.marked:
				var grow := fmod(tf, 0.6) / 0.6
				draw_arc(p, 6.0 + grow * 14.0, 0, TAU, 28, Color(1, 1, 1, (1.0 - grow) * 0.85), 2.0, true)
				draw_circle(p, 6.5, SEEK_RED)
				draw_arc(p, 6.5, 0, TAU, 18, Color.WHITE, 1.5, true)
			else:
				var fk := 0.8 + 0.2 * sin(tf * 23.0 + float(o.get_instance_id() % 7))
				var flame := PackedVector2Array([p + Vector2(-5.0, 2.5), p + Vector2(0, -8.5 * fk), p + Vector2(5.0, 2.5), p + Vector2(0, 6.0)])
				draw_colored_polygon(flame, Color(1.0, 0.48, 0.1))
				draw_circle(p + Vector2(0, 1.5), 2.6, Color(1.0, 0.9, 0.5))
	# (Splat Snipers) the rainbow sniper's golden crate: a gold diamond, pinned to the rim when far (DESIGN §13)
	var spl: Node = game.get("splat") if game else null
	if spl and spl.on and spl.rainbow_pos() != Vector3.INF:
		var dr: Vector3 = spl.rainbow_pos() - me
		var sr := Vector2(dr.x * r.x + dr.z * r.z, -(dr.x * f.x + dr.z * f.z)) * k
		if sr.length() > rad - 9.0:
			sr = sr.normalized() * (rad - 9.0)
		var dm := PackedVector2Array([c + sr + Vector2(0, -7), c + sr + Vector2(7, 0), c + sr + Vector2(0, 7), c + sr + Vector2(-7, 0)])
		draw_colored_polygon(dm, GOLD)
		dm.append(dm[0])
		draw_polyline(dm, Color(0.15, 0.1, 0.0), 1.5, true)
	# (no shop marker most of the time: which shop is open only shows close up, at the shop itself; Pete, 30 Nov; but
	# with 10 stars it pings every 10 s, Pete, 10 Dec)
	var ping := shop_ping()
	if ping > 0.0 and level and game.shop_i < level.shop_spots.size():
		var dp: Vector3 = (level.shop_spots[game.shop_i].pos as Vector3) - me
		var sp := Vector2(dp.x * r.x + dp.z * r.z, -(dp.x * f.x + dp.z * f.z)) * k
		if sp.length() > rad - 9.0:
			sp = sp.normalized() * (rad - 9.0)
		var ph := fmod(_shop_t, SHOP_EVERY)
		var grow := fmod(ph, 1.0)   # a ring spreading out once a second
		draw_arc(c + sp, 6.0 + grow * 16.0, 0, TAU, 32, Color(GOLD, (1.0 - grow) * 0.9 * ping), 2.0, true)
		draw_circle(c + sp, 6.5, Color(GOLD, ping))
		draw_arc(c + sp, 6.5, 0, TAU, 20, Color(0.15, 0.1, 0.0, ping), 1.5, true)
		if font:   # the gold S the minimap had for the shop before 30 Nov
			draw_string(font, c + sp + Vector2(-3.5, 4.0), "S", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.15, 0.1, 0.0, ping))
	# you: a white arrow pointing the way you face
	var tri := PackedVector2Array([c + Vector2(0, -8), c + Vector2(6, 6), c + Vector2(0, 3), c + Vector2(-6, 6)])
	draw_colored_polygon(tri, Color(1, 1, 1))
	draw_polyline(tri + PackedVector2Array([tri[0]]), Color(0, 0, 0, 0.7), 1.0, true)

func _star(at: Vector2, r: float) -> void:
	var pts := PackedVector2Array()
	for i in 10:
		var rr := r if i % 2 == 0 else r * 0.45
		var a := -PI * 0.5 + i * PI / 5.0
		pts.append(at + Vector2(cos(a), sin(a)) * rr)
	draw_colored_polygon(pts, GOLD)
	pts.append(pts[0])
	draw_polyline(pts, Color(0.15, 0.1, 0.0), 1.5, true)
