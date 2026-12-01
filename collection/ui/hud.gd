extends CanvasLayer
## The HUD, in the web game's monochrome look: black cards, thin grey edges, white Arial, colour only as a highlight
## (gold #ffc83a for Collection). Phase 2: health and stamina bottom left, weapon and bullets bottom right, kill feed
## under the minimap, crosshair that opens with spread, hit marker, damage numbers, red flash when you're hurt, down
## and eliminated messages. Phase 3 (DESIGN §8): leaderboard top left (all 8 by stars, then kills: Players · ★ · K ·
## D, you in blue, others red, the dead dimmed), count-up clock and goal top centre with the ★ n / 10 counter under it
## (gold border at 10), circular minimap top right, the cash-in bar, a gold screen-edge flash when someone is marked,
## the loading card and countdown, and the win screen followed by the results table.
## AAA phase 6 (30 Nov): the same layout in the menus' look (ui/ui_style.gd): dark glass cards with a faint top edge
## instead of grey outlined boxes, Barlow Condensed for the numbers (clock, health, ammo, stars, the countdown and big
## messages), Inter for words, small spaced capitals for labels, thinner bars.

const UI := preload("res://ui/ui_style.gd")
const Weapons := preload("res://weapons/weapons.gd")
const Minimap := preload("res://ui/minimap.gd")
const WeaponModel := preload("res://weapons/weapon_model.gd")
const Sfx := preload("res://audio/sfx.gd")
const Crosshair := preload("res://ui/crosshair.gd")

const WHITE := Color(1, 1, 1)
const GREY := Color(0.62, 0.62, 0.62)
const RED := Color(0.91, 0.27, 0.23)
const EDGE := Color(0.42, 0.42, 0.42)
const GOLD := Color("#ffc83a")
const BLUE := UI.BLUE   # (lighter than the web's 0.18, 0.5, 0.88, which was hard to read on the dark glass)

const EDGE_SHADER := """
shader_type canvas_item;
uniform vec4 tint : source_color;
uniform float amount = 0.0;
void fragment() {
	float d = length((UV - vec2(0.5)) * vec2(1.6, 1.25));
	COLOR = vec4(tint.rgb, tint.a * amount * smoothstep(0.45, 0.95, d));
}
"""

var player: Node = null
var game: Node = null

var _font: Font
var _help: Label
var _perf: Label
var _pf_frames := 0
var _pf_time := 0.0
var _pf_worst := 0.0
var _pf_text := ""
var _hp_num: Label
var _hp_bar: ColorRect
var _hp_back: ColorRect
var _st_bar: ColorRect
var _hp_title: Label
var _wpn_name: Label
var _wpn_ammo: Label
var _wpn_slots: Label
var _gadget_lbl: Label   # "Q  MINE   G  STUN   BOOST 7" (what you carry, and the boost left)
var _white: ColorRect      # a stun grenade's flash over the whole screen
var _feed: VBoxContainer
var _center: Label
var _center_sub: Label
var _swap_card: PanelContainer   # "E  Swap your MP5 (14) for the UMP (20)", under the crosshair
var _swap_text: Label
var _hurt: ColorRect
var _cross: Control
var _dirc: Control               # damage direction markers (AAA phase 2)
var _dirs: Array = []            # {src, at, t, k}
const DIR_T := 1.6
var _hit_t := 0.0
var _hit_head := false
var _hit_down := false
var _on_target := false    # an enemy under the crosshair, in reach (it turns red)
var _fps: Label
var _shield: Label
var _lb: GridContainer
var _lb_t := 0.0
var _clock: Label
var _score_card: PanelContainer
var _star_card: PanelContainer
var _star_lbl: Label
var _shop_hint: Label
var _cash_card: PanelContainer
var _cash_bar: ColorRect
var _edge_mat: ShaderMaterial
var _edge_t := 0.0
var _msg_t := 0.0
var _msg_title := ""
var _msg_sub := ""
var _load_card: PanelContainer
var _load_bots: Label
var _win: Control
var _win_title: Label
var _win_sub: Label
var _results: GridContainer
var death_card: Node = null   # ui/death_card.gd, when main.gd has made one: it takes over "Eliminated / Respawning"
var show_results := true   # the old results card after a win; off when main.gd cuts to the win podium (ui/win_screen.gd)
var _results_card: PanelContainer
var _again: Label
var _win_t := -1.0
var minimap: Control

func _ready() -> void:
	_font = UI.text(500)
	_hurt = ColorRect.new()
	_hurt.color = Color(0.75, 0.05, 0.08, 0.0)
	_hurt.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hurt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hurt)
	_edge_mat = ShaderMaterial.new()
	var esh := Shader.new()
	esh.code = EDGE_SHADER
	_edge_mat.shader = esh
	_edge_mat.set_shader_parameter("tint", GOLD)
	var edge := ColorRect.new()
	edge.set_anchors_preset(Control.PRESET_FULL_RECT)
	edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	edge.material = _edge_mat
	add_child(edge)
	# F3: performance readout (AAA plan phase 0) under the players card
	_perf = _label(12, Color(0.85, 0.9, 0.85, 0.95))
	_pin(_perf, Control.PRESET_TOP_LEFT, 20, 236, false, false)
	_perf.visible = false
	add_child(_perf)
	_help = _label(11, Color(0.6, 0.6, 0.6, 0.8))
	_pin(_help, Control.PRESET_CENTER_BOTTOM, -400, -16, false, true)
	_help.custom_minimum_size.x = 800
	_help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_fps = _label(10, Color(1, 1, 1, 0.55), "cap")   # Settings → Display → Show FPS
	_pin(_fps, Control.PRESET_TOP_RIGHT, -6, 2, true, false)
	add_child(_fps)
	add_child(_help)
	_build_phase3()
	for l in [_shop_hint, _win_title, _win_sub]:
		_float(l)
	# health card, bottom left
	var hc := _card()
	_pin(hc, Control.PRESET_BOTTOM_LEFT, 20, -20, false, true)
	add_child(hc)
	var hv := VBoxContainer.new()
	hv.add_theme_constant_override("separation", 6)
	hc.add_child(hv)
	var row := HBoxContainer.new()
	hv.add_child(row)
	_hp_title = _label(11, GREY, "cap")
	_hp_title.text = "HEALTH"
	_hp_title.custom_minimum_size.x = 84
	_hp_title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_hp_title)
	_hp_num = _label(38, WHITE, "num")
	row.add_child(_hp_num)
	_hp_back = ColorRect.new()
	_hp_back.color = Color(1, 1, 1, 0.14)
	_hp_back.custom_minimum_size = Vector2(230, 4)
	hv.add_child(_hp_back)
	_hp_bar = ColorRect.new()
	_hp_bar.color = WHITE
	_hp_bar.size = Vector2(230, 4)
	_hp_back.add_child(_hp_bar)
	var sb := ColorRect.new()
	sb.color = Color(1, 1, 1, 0.08)
	sb.custom_minimum_size = Vector2(230, 2)
	hv.add_child(sb)
	_st_bar = ColorRect.new()
	_st_bar.color = Color(1, 1, 1, 0.5)
	_st_bar.size = Vector2(230, 2)
	sb.add_child(_st_bar)
	# weapon card, bottom right
	var wc := _card()
	_pin(wc, Control.PRESET_BOTTOM_RIGHT, -20, -20, true, true)
	add_child(wc)
	var wv := VBoxContainer.new()
	wv.alignment = BoxContainer.ALIGNMENT_END
	wc.add_child(wv)
	_wpn_name = _label(13, WHITE, "cap")
	_wpn_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	wv.add_child(_wpn_name)
	_wpn_ammo = _label(44, WHITE, "num")
	_wpn_ammo.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	wv.add_child(_wpn_ammo)
	_wpn_slots = _label(10, GREY, "cap")
	_wpn_slots.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	wv.add_child(_wpn_slots)
	_gadget_lbl = _label(11, GOLD, "cap")
	_gadget_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	wv.add_child(_gadget_lbl)
	_white = ColorRect.new()
	_white.color = Color(1, 1, 1, 0)
	_white.set_anchors_preset(Control.PRESET_FULL_RECT)
	_white.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_white)
	# kill feed, top right
	_feed = VBoxContainer.new()
	_pin(_feed, Control.PRESET_TOP_RIGHT, -20, 250, true, false)
	_feed.alignment = BoxContainer.ALIGNMENT_BEGIN
	add_child(_feed)
	# crosshair and hit marker
	_cross = Control.new()
	_cross.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cross.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cross.draw.connect(_draw_cross)
	add_child(_cross)
	_dirc = Control.new()
	_dirc.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dirc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dirc.draw.connect(_draw_dirs)
	add_child(_dirc)
	_shield = _label(11, WHITE, "cap")
	_shield.text = "SPAWN SHIELD"
	_shield.custom_minimum_size.x = 160
	_shield.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pin(_shield, Control.PRESET_CENTER, -80, 40, false, false)
	add_child(_shield)
	# centre message: down / eliminated, the countdown, the game's messages
	_center = _label(72, WHITE, "num")
	_pin(_center, Control.PRESET_CENTER_TOP, -400, 214, false, false)   # under the star counter and the shop hint
	_center.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_center.custom_minimum_size = Vector2(800, 0)
	add_child(_center)
	_center_sub = _label(16, Color(1, 1, 1, 0.75))
	_pin(_center_sub, Control.PRESET_CENTER_TOP, -400, 284, false, false)
	_center_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_center_sub.custom_minimum_size = Vector2(800, 0)
	add_child(_center_sub)
	for l in [_shield, _center, _center_sub]:
		_float(l)
	_swap_card = _card()
	_swap_card.custom_minimum_size = Vector2(460, 0)
	_pin(_swap_card, Control.PRESET_CENTER, -230, 70, false, false)
	_swap_text = _label(15, WHITE)
	_swap_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_swap_card.add_child(_swap_text)
	_swap_card.visible = false
	add_child(_swap_card)
	if player:
		player.dealt_hit.connect(_on_dealt_hit)
		player.hurt.connect(_on_hurt)
	if game:
		game.feed_msg.connect(add_feed)

## anchor a control to a corner/edge, `ox, oy` px in from it; grow_*_begin makes it expand towards the screen
## fps, average and worst frame time over the last second, and what the renderer drew (F3)
func _perf_tick(dt: float) -> void:
	var on: bool = game != null and game.debug
	_perf.visible = on
	_pf_frames += 1
	_pf_time += dt
	_pf_worst = maxf(_pf_worst, dt)
	if _pf_time >= 1.0:
		_pf_text = "%d fps · %.1f ms avg · %.1f ms worst\n%d draw calls · %.0fk triangles · %d objects\nVRAM %.0f MB" % [
			_pf_frames, 1000.0 * _pf_time / _pf_frames, 1000.0 * _pf_worst,
			Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
			Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000.0,
			Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME),
			Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0]
		_pf_frames = 0
		_pf_time = 0.0
		_pf_worst = 0.0
	if on:
		_perf.text = _pf_text

func _pin(c: Control, preset: int, ox: float, oy: float, grow_h_begin: bool, grow_v_begin: bool) -> void:
	c.set_anchors_preset(preset)
	c.offset_left = ox
	c.offset_right = ox
	c.offset_top = oy
	c.offset_bottom = oy
	c.grow_horizontal = Control.GROW_DIRECTION_BEGIN if grow_h_begin else Control.GROW_DIRECTION_END
	c.grow_vertical = Control.GROW_DIRECTION_BEGIN if grow_v_begin else Control.GROW_DIRECTION_END

## leaderboard, scoreboard and star counter, minimap, cash-in bar, loading card, win screen
func _build_phase3() -> void:
	# leaderboard, top left
	var lc := _card()
	_pin(lc, Control.PRESET_TOP_LEFT, 20, 20, false, false)
	add_child(lc)
	_lb = GridContainer.new()
	_lb.columns = 4
	_lb.add_theme_constant_override("h_separation", 16)
	_lb.add_theme_constant_override("v_separation", 3)
	lc.add_child(_lb)
	# scoreboard: clock and goal, top centre; the star counter under it
	var sc := _card()
	_score_card = sc
	_pin(sc, Control.PRESET_CENTER_TOP, -85, 20, false, false)
	sc.custom_minimum_size.x = 170
	add_child(sc)
	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", 2)
	sc.add_child(sv)
	_clock = _label(36, WHITE, "num")
	_clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sv.add_child(_clock)
	var goal := _label(10, GREY, "cap")
	goal.text = "CASH IN 10 STARS"
	goal.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sv.add_child(goal)
	_star_card = _card()
	_pin(_star_card, Control.PRESET_CENTER_TOP, -65, 106, false, false)
	_star_card.custom_minimum_size.x = 130
	add_child(_star_card)
	_star_lbl = _label(30, WHITE, "num")
	_star_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_star_card.add_child(_star_lbl)
	_shop_hint = _label(14, GOLD, "strong")
	_shop_hint.text = "Cash in at the shop outside"
	_pin(_shop_hint, Control.PRESET_CENTER_TOP, -250, 170, false, false)
	_shop_hint.custom_minimum_size.x = 500
	_shop_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_shop_hint)
	# minimap, top right (the kill feed sits under it)
	minimap = Minimap.new()
	minimap.player = player
	minimap.game = game
	minimap.level = game.level if game else null
	minimap.font = UI.spaced(UI.text(600), 1)
	_pin(minimap, Control.PRESET_TOP_RIGHT, -220, 20, false, false)
	add_child(minimap)
	# cash-in bar, low centre
	_cash_card = _card()
	_pin(_cash_card, Control.PRESET_CENTER_BOTTOM, -130, -130, false, true)
	_cash_card.custom_minimum_size.x = 260
	add_child(_cash_card)
	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 8)
	_cash_card.add_child(cv)
	var ct := _label(11, GOLD, "cap")
	ct.text = "CASHING IN · STAND STILL"
	ct.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cv.add_child(ct)
	var cb := ColorRect.new()
	cb.color = Color(1, 1, 1, 0.14)
	cb.custom_minimum_size = Vector2(230, 4)
	cv.add_child(cb)
	_cash_bar = ColorRect.new()
	_cash_bar.color = GOLD
	_cash_bar.size = Vector2(0, 4)
	cb.add_child(_cash_bar)
	# loading card during the countdown
	_load_card = _card()
	_pin(_load_card, Control.PRESET_CENTER, -330, -150, false, false)
	_load_card.custom_minimum_size.x = 660
	add_child(_load_card)
	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 6)
	_load_card.add_child(lv)
	var l1 := _label(11, GOLD, "cap")
	l1.text = "COLLECTION · 8 PLAYERS · " + (String(game.level.text("name")).to_upper() if game and game.level else "THE MANSION")
	l1.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lv.add_child(l1)
	var l2 := _label(15, Color(1, 1, 1, 0.8))
	l2.text = "Start with a bat · find 10 hidden stars · cash them in at the open shop outside · first to cash in wins"
	l2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lv.add_child(l2)
	_load_bots = _label(10, GREY, "cap")
	_load_bots.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lv.add_child(_load_bots)
	# win screen and results
	_win = Control.new()
	_win.set_anchors_preset(Control.PRESET_FULL_RECT)
	_win.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_win.visible = false
	add_child(_win)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.45)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_win.add_child(dim)
	_win_title = _label(110, WHITE, "num")
	_pin(_win_title, Control.PRESET_CENTER_TOP, -600, 110, false, false)
	_win_title.custom_minimum_size.x = 1200
	_win_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_win.add_child(_win_title)
	_win_sub = _label(14, GOLD, "cap")
	_pin(_win_sub, Control.PRESET_CENTER_TOP, -400, 230, false, false)
	_win_sub.custom_minimum_size.x = 800
	_win_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_win.add_child(_win_sub)
	_results_card = _card()
	_pin(_results_card, Control.PRESET_CENTER, -200, -110, false, false)
	_results_card.custom_minimum_size.x = 400
	_results_card.visible = false
	_win.add_child(_results_card)
	var rv := VBoxContainer.new()
	_results_card.add_child(rv)
	var rt := _label(11, GREY, "cap")
	rt.text = "RESULTS"
	rv.add_child(rt)
	_results = GridContainer.new()
	_results.columns = 4
	_results.add_theme_constant_override("h_separation", 24)
	rv.add_child(_results)
	_again = _label(14, GREY)
	_again.text = "Enter: play again · Esc: menu"
	_again.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rv.add_child(_again)
	if game:
		game.center_msg.connect(_on_center_msg)
		game.leader_marked.connect(func(_f): _edge_t = 1.4)
		game.won.connect(_on_won)

func _on_center_msg(title: String, sub: String, secs: float) -> void:
	_msg_title = title
	_msg_sub = sub
	_msg_t = secs

func _on_won(f: Node) -> void:
	_win.visible = true
	_win_t = 0.0
	_win_title.text = "VICTORY" if f.is_player else "%s WINS" % String(f.display_name).to_upper()
	_win_sub.text = "CASHED IN %d STARS" % game.STARS
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

## fill a 4-column grid with Players · ★ · K · D for everyone, most stars first
func _fill_table(grid: GridContainer, size: int) -> void:
	for c in grid.get_children():
		c.queue_free()
	for h in ["PLAYERS", "★", "K", "D"]:
		var hl := _label(size - 3, GREY, "cap")
		hl.text = h
		if h != "PLAYERS":
			hl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		grid.add_child(hl)
	for f in game.standings():
		var col: Color = UI.col("you") if f.is_player else UI.col("them")
		if not f.alive:
			col = col.darkened(0.55)
		var cells := [f.display_name, str(f.stars), str(f.kills), str(f.deaths)]
		for i in 4:
			var l := _label(size, col if i == 0 else (GOLD if i == 1 and f.marked else (WHITE if f.alive else GREY)), "strong" if i == 0 else "text")
			l.text = cells[i]
			if i > 0:
				l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			grid.add_child(l)

## a label: kind "text" (Inter), "strong" (Inter semibold), "cap" (small spaced capitals) or "num" (Barlow Condensed,
## for numbers and big words)
func _label(size: int, col: Color, kind := "text") -> Label:
	var l := Label.new()
	var f: Font = _font
	match kind:
		"strong": f = UI.text(600)
		"cap": f = UI.spaced(UI.text(600), 2)
		"num": f = UI.tight(UI.title(), -roundi(size * 0.12), -roundi(size * 0.1))
	l.add_theme_font_override("font", f)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

## text straight over the game (no card under it): a soft dark shadow so it reads against a bright sky
func _float(l: Label) -> void:
	var big := l.get_theme_font_size("font_size") >= 40
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.5 if big else 0.4))
	l.add_theme_constant_override("shadow_offset_x", 0)
	l.add_theme_constant_override("shadow_offset_y", 2 if big else 1)
	l.add_theme_constant_override("shadow_outline_size", 6 if big else 2)

## a dark glass card (the menus' panels): no outline, a faint line along the top
func _card() -> PanelContainer:
	var p := PanelContainer.new()
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.015, 0.015, 0.02, 0.62)
	s.border_color = Color(1, 1, 1, 0.09)
	s.border_width_top = 1
	s.set_corner_radius_all(3)
	s.anti_aliasing = true
	s.content_margin_left = 16
	s.content_margin_right = 16
	s.content_margin_top = 11
	s.content_margin_bottom = 11
	p.add_theme_stylebox_override("panel", s)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p

func add_feed(text: String, mine: bool) -> void:
	var c := _card()
	var l := _label(13, WHITE if mine else Color(1, 1, 1, 0.78), "strong" if mine else "text")
	l.text = text
	c.add_child(l)
	_feed.add_child(c)
	while _feed.get_child_count() > 6:
		_feed.get_child(0).free()
	var tw := c.create_tween()
	tw.tween_interval(5.0)
	tw.tween_property(c, "modulate:a", 0.0, 0.6)
	tw.tween_callback(c.queue_free)

func _on_dealt_hit(target: Node, amount: int, head: bool, finished: bool) -> void:
	_hit_t = 0.22
	_hit_head = head
	_hit_down = finished or target.downed or not target.alive
	if Settings.hit_sound:
		Sfx.play_ui(self, "headshot" if head else "hit", -6.0, 1.0 if head else 1.05)
	if not Settings.dmg_numbers:
		return
	# a floating damage number over them
	var n := Label3D.new()
	n.text = str(amount)
	n.font = UI.title()
	n.font_size = 52
	n.outline_size = 8
	n.modulate = UI.col("head") if head else WHITE
	n.outline_modulate = Color(0, 0, 0, 0.85)
	n.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	n.no_depth_test = true
	n.fixed_size = true
	n.pixel_size = 0.0007
	var top: float = 1.0 if target.downed else 2.5
	game.add_child(n)
	n.global_position = target.global_position + Vector3(randf_range(-0.3, 0.3), top, randf_range(-0.3, 0.3))
	var tw := n.create_tween()
	tw.set_parallel(true)
	tw.tween_property(n, "global_position:y", n.global_position.y + 0.8, 0.7)
	tw.tween_property(n, "modulate:a", 0.0, 0.7).set_delay(0.25)
	tw.chain().tween_callback(n.queue_free)

func _on_hurt(amount: int, src: Node, _head: bool) -> void:
	_hurt.color.a = clampf(0.1 + amount / 120.0, 0.12, 0.35)
	Sfx.play_ui(self, "hurt", linear_to_db(clampf(amount / 30.0, 0.45, 1.0)) - 4.0)
	# which way it came from (AAA phase 2): one marker per attacker, refreshed by each hit
	if src is Node3D and src != player and is_instance_valid(src):
		var found := false
		for d in _dirs:
			if d.src == src:
				d.t = DIR_T
				d.at = (src as Node3D).global_position
				d.k = maxf(float(d.k), clampf(amount / 34.0, 0.45, 1.0))
				found = true
		if not found:
			_dirs.append({"src": src, "at": (src as Node3D).global_position, "t": DIR_T, "k": clampf(amount / 34.0, 0.45, 1.0)})

## damage direction (AAA phase 2): a short arc round the crosshair towards whoever hit you, following them as you
## turn, fading over DIR_T seconds
func _draw_dirs() -> void:
	if player == null or player.cam == null or not player.alive:
		return
	var c := _dirc.size * 0.5
	var r := minf(_dirc.size.y * 0.16, 150.0)
	var col := UI.col("danger")
	var cam: Camera3D = player.cam
	for d in _dirs:
		if is_instance_valid(d.src) and (d.src as Node3D).is_inside_tree():
			d.at = (d.src as Node3D).global_position
		var loc: Vector3 = cam.global_basis.inverse() * ((d.at as Vector3) - cam.global_position)
		var a := atan2(loc.x, -loc.z)   # 0 ahead, + to the right
		var k := clampf(float(d.t) / DIR_T, 0.0, 1.0)
		var w := 0.32 + 0.12 * float(d.k)
		var cc := Color(col.r, col.g, col.b, 0.85 * minf(1.0, k * 2.5) * float(d.k))
		_dirc.draw_arc(c, r, a - w - PI * 0.5, a + w - PI * 0.5, 24, cc, 5.0 + 3.0 * float(d.k), true)
		# a small point at the arc's middle, so it reads as an arrow
		var tip := c + Vector2(sin(a), -cos(a)) * (r + 12.0)
		var side := Vector2(cos(a), sin(a)) * 7.0
		var base := c + Vector2(sin(a), -cos(a)) * (r + 3.0)
		_dirc.draw_colored_polygon(PackedVector2Array([tip, base + side, base - side]), cc)

func _process(dt: float) -> void:
	if player == null:
		return
	_hurt.color.a = maxf(0.0, _hurt.color.a - dt * 1.2)
	_hit_t = maxf(0.0, _hit_t - dt)
	for d in _dirs:
		d.t = float(d.t) - dt
	_dirs = _dirs.filter(func(d): return float(d.t) > 0.0)
	if not player.alive:
		_dirs.clear()
	_dirc.queue_redraw()
	var id: String = player.current_weapon()
	var g := Weapons.stat(id)
	# health
	if player.downed:
		_hp_title.text = "DOWN"
		_hp_title.add_theme_color_override("font_color", UI.col("danger"))
		_hp_num.text = str(ceili(player.dhp))
		_hp_bar.color = UI.col("danger")
		_hp_bar.size.x = 230.0 * clampf(player.dhp / 30.0, 0.0, 1.0)
	else:
		_hp_title.text = "HEALTH"
		_hp_title.add_theme_color_override("font_color", GREY)
		_hp_num.text = str(ceili(player.hp)) if player.alive else "0"
		_hp_bar.color = WHITE if player.hp > 30.0 else UI.col("danger")
		_hp_bar.size.x = 230.0 * clampf(player.hp / 100.0, 0.0, 1.0) if player.alive else 0.0
	_st_bar.size.x = 230.0 * clampf(player.stamina / 100.0, 0.0, 1.0)
	# weapon
	var skin: String = player.bat_skin if id == "bat" else player.gun_skin
	var sk: String = String(WeaponModel.SKIN_NAMES.get(skin, "")) if id != "fists" else ""
	_wpn_name.text = ((sk + " ") if sk != "" else "").to_upper() + String(g.name).to_upper()
	_wpn_name.add_theme_color_override("font_color", GOLD if skin == "gold" and sk != "" else WHITE)   # the gold bat glows gold
	if Weapons.is_melee(id):
		_wpn_ammo.text = "—"
	else:
		_wpn_ammo.text = "%d / %d" % [player.ammo, Weapons.full(player.gun_id)]
	_wpn_ammo.add_theme_color_override("font_color", UI.col("danger") if not Weapons.is_melee(id) and player.ammo <= 5 else WHITE)
	var melee_name := "BAT" if player.has_bat else "FISTS"   # (everyone carries a bat now)
	var gun_name := String(Weapons.stat(player.gun_id).name).to_upper() if player.gun_id != "" else "—"
	_wpn_slots.text = "1  %s     2  %s" % [melee_name, gun_name]
	var gl: Array[String] = []
	# right click uses the item picked up last (or the only one), so its key line says so
	var rmb := "stun" if player.has_stun and (player.last_item == "stun" or not player.has_mine) else "mine"
	if player.has_mine:
		gl.append("%s%s  MINE" % [_key_of("use_mine"), (" / " + _btn_of("aim")) if rmb == "mine" else ""])
	if player.has_stun:
		gl.append("%s%s  STUN" % [_key_of("use_stun"), (" / " + _btn_of("aim")) if rmb == "stun" else ""])
	if player.boost_t > 0.0:
		gl.append("BOOST %d" % ceili(player.boost_t))
	if player.daze_t > 0.0:
		gl.append("STUNNED")
	_gadget_lbl.text = "     ".join(gl)
	_gadget_lbl.visible = not gl.is_empty()
	_white.color.a = player.flash_a
	# centre messages
	if not player.alive and death_card:   # the "who got you" card says it (ui/death_card.gd)
		_center.text = ""
		_center_sub.text = ""
	elif not player.alive:
		_center.text = "ELIMINATED"
		_center_sub.text = "Respawning in %.0f" % ceilf(maxf(0.0, player.respawn_t))
	elif player.downed:
		_center.text = "YOU'RE DOWN"
		_center_sub.text = "Crawl to cover · back up in %.1f s" % maxf(0.0, 5.0 * (1.0 - player.revive))
	else:
		_center.text = ""
		_center_sub.text = ""
	var offer: Node = player.swap_offer
	_swap_card.visible = player.alive and not player.downed and offer != null and is_instance_valid(offer)
	if _swap_card.visible:   # standing on a different gun with 10+ bullets left in yours
		_swap_text.text = "%s   Swap your %s (%d) for the %s (%d)" % [_key_of("interact"),
			Weapons.stat(player.gun_id).name, player.ammo, Weapons.stat(offer.id).name, offer.ammo]
	_shield.visible = player.alive and player.shield_t > 0.0
	_perf_tick(dt)
	_help.visible = Settings.show_help
	_help.text = help_text(not Input.get_connected_joypads().is_empty())
	_fps.visible = Settings.show_fps
	_fps.text = "%d FPS" % Engine.get_frames_per_second()
	_on_target = _enemy_in_sights()
	_process_phase3(dt)
	_cross.queue_redraw()

## the controls line: the controller's buttons when one is plugged in (controller pass, AAA phase 6), else your keys as
## they're bound now
func help_text(pad: bool) -> String:
	if pad:
		return "Left stick move · Right stick look · A jump · B crouch · RT attack · LT aim or item · RB bat / gun · X swap gun · D-pad ← mine · D-pad → stun · Back camera · Start pause"
	var mv := "".join(["move_forward", "move_left", "move_back", "move_right"].map(func(a): return _btn_of(a)))
	return "%s move · %s jump · %s crouch · %s camera · %s attack · %s aim or item · %s bat · %s gun · %s swap gun · %s mine · %s stun · F3 bot view · %s pause" % [
		mv, _btn_of("jump"), _btn_of("crouch"), _btn_of("camera_toggle"), _btn_of("fire"), _btn_of("aim"), _btn_of("weapon_melee"),
		_btn_of("weapon_gun"), _key_of("interact"), _key_of("use_mine"), _key_of("use_stun"), _btn_of("pause").replace("Escape", "Esc")]

## the first key (or mouse button) bound to an action, as text
## the first key or mouse button for an action, short: "RMB", "Q"
func _btn_of(action: String) -> String:
	for ev in InputMap.action_get_events(action):
		if ev is InputEventMouseButton:
			match (ev as InputEventMouseButton).button_index:
				MOUSE_BUTTON_LEFT: return "LMB"
				MOUSE_BUTTON_RIGHT: return "RMB"
				MOUSE_BUTTON_MIDDLE: return "MMB"
				_: return "Mouse %d" % (ev as InputEventMouseButton).button_index
		if ev is InputEventKey:
			var k: InputEventKey = ev
			return OS.get_keycode_string(k.physical_keycode if k.physical_keycode != 0 else k.keycode)
	return "Aim"

func _key_of(action: String) -> String:
	for ev in InputMap.action_get_events(action):
		if ev is InputEventKey:
			var k: InputEventKey = ev
			return OS.get_keycode_string(k.physical_keycode if k.physical_keycode != 0 else k.keycode)
	return "Interact"

func _process_phase3(dt: float) -> void:
	if game == null:
		return
	_lb_t -= dt
	if _lb_t <= 0.0:
		_lb_t = 0.25
		_fill_table(_lb, 13)
	var secs := int(game.clock)
	_clock.text = "%d:%02d" % [secs / 60, secs % 60]
	var n: int = player.stars
	_star_lbl.text = "★ %d / %d" % [n, game.STARS]
	_star_lbl.add_theme_color_override("font_color", GOLD if n > 0 else WHITE)
	var st := _star_card.get_theme_stylebox("panel") as StyleBoxFlat
	st.border_color = GOLD if n >= game.STARS else Color(1, 1, 1, 0.09)   # a gold edge all round at 10
	st.set_border_width_all(2 if n >= game.STARS else 0)
	if n < game.STARS:
		st.border_width_top = 1
	_shop_hint.visible = n >= game.STARS and game.state == "fight"
	if _shop_hint.visible:   # it doesn't say which corner (Pete, 30 Nov: you find it close up)
		_shop_hint.text = game.level.text("shop_hint") if game and game.level else "Find the open shop on a lawn corner and cash in"
	var cp: float = game.cash_progress(player)
	_cash_card.visible = cp > 0.0 and game.state == "fight"
	_cash_bar.size.x = 230.0 * cp
	_edge_t = maxf(0.0, _edge_t - dt)
	_edge_mat.set_shader_parameter("amount", clampf(_edge_t / 1.4, 0.0, 1.0) * 0.9)
	_load_card.visible = game.state == "countdown"
	_load_bots.text = "Bots: %s" % String(Settings.bots).capitalize()
	_msg_t -= dt
	# centre message: down / eliminated win over timed messages; the countdown shows its number
	if player.alive and not player.downed and game.state != "won":
		if game.state == "countdown":
			_center.text = str(ceili(game.countdown))
			_center_sub.text = ""
		elif _msg_t > 0.0:
			_center.text = _msg_title
			_center_sub.text = _msg_sub
	if _win_t >= 0.0:
		_win_t += dt
		_center.text = ""
		_center_sub.text = ""
		_score_card.visible = false   # the win title takes the top of the screen
		_star_card.visible = false
		_shop_hint.visible = false
		if _win_t > 2.5 and not _results_card.visible and show_results:
			_results_card.visible = true
			_fill_table(_results, 16)

## the crosshair (ui/crosshair.gd, set up in Settings → Crosshair & hits): its arms open with the gun's current spread;
## a dot with the bat; hidden when aiming down iron sights in first person; red over an enemy in reach; the hit marker
func _draw_cross() -> void:
	if player == null or not player.alive or (game and game.state == "won"):
		return
	var c := _cross.size * 0.5
	var id: String = player.current_weapon()
	var melee: bool = Weapons.is_melee(id) or player.downed
	var aimed_fp: bool = player.first_person() and player.ads_k > 0.8
	if melee or not aimed_fp:
		var spread_px := 0.0
		if not melee and Settings.xh_dynamic:
			var fov: float = player.cam.fov
			spread_px = tan(deg_to_rad(player.current_spread())) / tan(deg_to_rad(fov * 0.5)) * _cross.size.y * 0.5
		Crosshair.draw(_cross, c, Settings, spread_px, melee, _on_target and Settings.xh_red)
	if _hit_t > 0.0 and Settings.hit_marker:
		Crosshair.draw_hit(_cross, c, Settings, _hit_t / 0.22, _hit_head, _hit_down)

## an enemy right under the crosshair and in reach: guns 150 m, the bat (or fists) its reach
func _enemy_in_sights() -> bool:
	if player == null or not player.alive or player.downed or game == null or player.cam == null:
		return false
	var cam: Camera3D = player.cam
	var id: String = player.current_weapon()
	var reach: float = float(Weapons.stat(id).get("reach", 3.0)) if Weapons.is_melee(id) else 150.0
	var from := cam.global_position
	var dir := -cam.global_basis.z
	var to := from + dir * (reach + from.distance_to(player.eye_pos()) + 0.5)
	var q := PhysicsRayQueryParameters3D.create(from, to, player.SHOT_MASK, [player.get_rid()])
	var hit: Dictionary = player.get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return false
	var o: Object = hit.collider
	if not (o in game.fighters) or o == player or not o.alive:
		return false
	if Weapons.is_melee(id):
		var d: Vector3 = (o as Node3D).global_position - player.global_position
		return Vector2(d.x, d.z).length() <= reach
	return true
