extends CanvasLayer
## The HUD, in the web game's monochrome look: black cards, thin grey edges, white Arial, colour only as a highlight
## (gold #ffc83a for Collection). Phase 2: health (and stamina, until 10 Dec) bottom left, weapon and bullets bottom right, kill feed
## under the minimap, crosshair that opens with spread, hit marker, damage numbers, red flash when you're hurt, down
## and eliminated messages. Phase 3 (DESIGN §8): leaderboard top left (all 8 by stars, then kills: Players · ★ · K ·
## D, you in blue, others red, the dead dimmed), count-up clock and goal top centre with the ★ n / 10 counter under it
## (gold border at 10), circular minimap top right, the cash-in bar (a gold screen-edge flash when someone was marked, until 10 Dec),
## the loading card and countdown, and the win screen followed by the results table.
## AAA phase 6 (30 Nov): the same layout in the menus' look (ui/ui_style.gd): dark glass cards with a faint top edge
## instead of grey outlined boxes, Barlow Condensed for the numbers (clock, health, ammo, stars, the countdown and big
## messages), Inter for words, small spaced capitals for labels, thinner bars.
## AAA phase 6 (1 Dec, Pete picked "Broadcast" with "Collectible" health and ammo from three mock-ups): slanted plates
## like a sports broadcast for the top and the left and right edges: the clock beside the star count on solid gold
## with ten pips, a banner under them when your stars change ("+1 STAR · 3 TO GO", red when you drop them; the shop
## hint at 10), one plate per player (the leader gold, you edged blue), feed chips edged gold for star news and red for
## eliminations. Health and ammo are chunky rounded pills with white outlines: your character's face and a green bar
## that drains (a pale trail shows the hit), the gun's name, a tick per bullet and the count. They slide in when the
## fight starts.

const UI := preload("res://ui/ui_style.gd")
const Portrait := preload("res://ui/portrait.gd")
const RaceTrack := preload("res://ui/race_track.gd")
const RaceCallout := preload("res://ui/race_callout.gd")
const Weapons := preload("res://weapons/weapons.gd")
const Minimap := preload("res://ui/minimap.gd")
const WeaponModel := preload("res://weapons/weapon_model.gd")
const Sfx := preload("res://audio/sfx.gd")
const Crosshair := preload("res://ui/crosshair.gd")
const ItemReveal := preload("res://crates/item_reveal.gd")
const BoostHud := preload("res://ui/boost_hud.gd")

const WHITE := Color(1, 1, 1)
const GREY := Color(0.62, 0.62, 0.62)
const RED := Color(0.91, 0.27, 0.23)
const EDGE := Color(0.42, 0.42, 0.42)
const GOLD := Color("#ffc83a")
const BLUE := UI.BLUE   # (lighter than the web's 0.18, 0.5, 0.88, which was hard to read on the dark glass)
const PLATE := Color(0.03, 0.035, 0.045, 0.82)   # the broadcast plates' dark glass
const INK := Color(0.07, 0.065, 0.06)            # text on gold
const SLANT := 0.25                               # how far the plates lean (about 14°)
const BAR_W := 194.0                              # the health bar (210 until 10 Dec: the pill is the ammo pill's size now)

const FACE_SHADER := """
shader_type canvas_item;
uniform vec4 back : source_color = vec4(0.16, 0.17, 0.21, 1.0);
uniform vec4 ring : source_color = vec4(1.0);
uniform vec4 tint : source_color = vec4(1.0);
void fragment() {
	float d = length(UV - vec2(0.5)) * 2.0;
	float aa = fwidth(d) * 1.2;
	vec4 t = texture(TEXTURE, UV);
	vec3 c = mix(back.rgb, t.rgb * tint.rgb, t.a);
	c = mix(c, ring.rgb, smoothstep(0.86 - aa, 0.86, d));
	COLOR = vec4(c, 1.0 - smoothstep(1.0 - aa, 1.0, d));
}
"""

## someone aiming at you (Pete, 3 Dec: "The yellow highlight when someone aims at you should only display at the top of
## the screen if they're in front, right, left and bottom if they are aiming at you from behind and only last as long as
## their aim is on or around/near your body"): a soft glow on the one screen edge facing them, only while their
## gun points within AIM_NEAR of your body and they can see you. Red (Pete, 10 Dec: "change the screen alert ... to red
## so that it stands out against the yellow 10 stars warning"; yellow until then): the palette's danger colour, so the
## colour-blind settings change it too
const AIM_SHADER := """
shader_type canvas_item;
uniform vec4 tint : source_color;
uniform vec4 sides = vec4(0.0);   // top, right, bottom, left
void fragment() {
	vec2 u = UV;
	float a = sides.x * smoothstep(0.16, 0.0, u.y) * smoothstep(0.0, 0.3, min(u.x, 1.0 - u.x))
		+ sides.y * smoothstep(0.88, 1.0, u.x) * smoothstep(0.0, 0.3, min(u.y, 1.0 - u.y))
		+ sides.z * smoothstep(0.84, 1.0, u.y) * smoothstep(0.0, 0.3, min(u.x, 1.0 - u.x))
		+ sides.w * smoothstep(0.12, 0.0, u.x) * smoothstep(0.0, 0.3, min(u.y, 1.0 - u.y));
	COLOR = vec4(tint.rgb, tint.a * clamp(a, 0.0, 1.0));
}
"""
const AIM_NEAR := 0.9        # m: an aim line this close to your body counts
const AIM_RANGE := 60.0
const AIM_ALPHA := 0.55
var _aim_mat: ShaderMaterial
var _aim_sides := Vector4.ZERO
var aim_seen := Vector4.ZERO   # the sides being aimed from this frame (the checks)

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
var _hp_bar: Panel
var _hp_trail: Panel       # the pale part behind the bar that catches up a moment after a hit
var _hp_back: Panel
var _hp_title: Label
var _hp_show := 1.0        # what the bar shows (it eases to the real health), and the trail
var _hp_trail_k := 1.0
var _hp_trail_wait := 0.0
var _face: Control
var _face_tint := Color(-1, -1, -1)   # (the tint last given the face's shader: set again only when it changes)
var _help_t := 0.0
var _portrait: SubViewport
var _wpn_chip: PanelContainer
var _wpn_name: Label
var _wpn_ammo: Label
var _wpn_of: Label
var _mag: Control          # a tick per bullet
var _wpn_box: Control      # the weapon corner (slots and the ammo pill): shakes when you're out of ammo (8 Dec)
var _wpn_pill: Control
var _ammo_shake_t := 0.0
var _ammo_shake_home := 0.0
var _ammo_out_seen := 0
var ammo_shakes := 0       # how many times it shook (the checks)
const AMMO_SHAKE := 0.5    # s
var _mag_full := 0
var _mag_cur := 0
var _mag_low := false
var _slot_m: PanelContainer
var _slot_g: PanelContainer
var _top: HBoxContainer    # clock plate and star plate, top centre
var _star_plate: PanelContainer
var _star_num: Label
var _star_of: Label
var _pips: Array = []
var _banner: PanelContainer
var _ban_a: Label
var _ban_b: Label
var _ban_t := 0.0
var _ban_col := Color.WHITE
var _ban_ta := ""
var _ban_tb := ""
var _last_stars := -1
var _lb_box: VBoxContainer
var _lb_rows: Array = []   # {plate, name, mk, stars, k, d}
var _state_was := ""
var _corners: Array = []   # [control, slide-in offset]
var _gadget_lbl: Label   # "Q  MINE   G  STUN   BOOST 7" (what you carry, and the boost left)
var _white: ColorRect      # a stun grenade's flash over the whole screen
var _feed: VBoxContainer
var _center: Label
var _center_sub: Label
var _swap_card: PanelContainer   # "E  Swap your MP5 (14) for the UMP (20)", under the crosshair
var _swap_text: Label
var _chute_card: PanelContainer   # under the parachute (fighter.gd chute_on): "WASD steer · C cut away"
var _chute_text: Label
var _hurt: ColorRect
var _cross: Control
var _optic: Control
var _dirc: Control               # damage direction markers (AAA phase 2)
var _dirs: Array = []            # {src, at, t, k}
var _marks: Control              # (King of the Hill) the loose crown's and the Hill's markers
var _king_was: Node = null       # (King of the Hill) who wore the crown last frame, for the banner
var _goal_lbl: Label             # under the clock: what the match is for
const DIR_T := 1.6
var _hit_t := 0.0
var _hit_head := false
var _hit_down := false
var _on_target := false    # an enemy under the crosshair, in reach (it turns red)
var _fps: Label
var _shield: Label
var _shield_bar: Control
var _lb_t := 0.0
var _clock: Label
var _cash_card: PanelContainer
var _cash_bar: ColorRect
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
var _board_card: PanelContainer   # (15 Dec) the held scoreboard (Tab / D-pad down)
var _board: VBoxContainer
var _board_head: Label
var _board_t := 0.0
var _again: Label
var _win_t := -1.0
var minimap: Control
var reveal: Control           # crates/item_reveal.gd

func _ready() -> void:
	_font = UI.text(500)
	_hurt = ColorRect.new()
	_hurt.color = Color(0.75, 0.05, 0.08, 0.0)
	_hurt.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hurt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hurt)
	# (no gold flash round the screen's edge when someone reaches 8 stars: Pete, 10 Dec, "It's annoying ... get rid of
	# it and just have the red one", the aim warning below. The marked cue's sound, the red X-ray and the map's gold
	# star still say it)
	_aim_mat = ShaderMaterial.new()
	var ash := Shader.new()
	ash.code = AIM_SHADER
	_aim_mat.shader = ash
	_aim_mat.set_shader_parameter("tint", Color(UI.col("danger"), AIM_ALPHA))
	var aim_rect := ColorRect.new()
	aim_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	aim_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	aim_rect.material = _aim_mat
	add_child(aim_rect)
	# F3: performance readout (AAA plan phase 0) under the players card
	_perf = _label(12, Color(0.85, 0.9, 0.85, 0.95))
	_pin(_perf, Control.PRESET_TOP_LEFT, 20, 300, false, false)
	_perf.visible = false
	add_child(_perf)
	# the controls line on a soft dark pill (16 Dec, review: the grey text was lost over light floors and sand), growing
	# both ways from the bottom middle
	_help = _label(11, Color(0.86, 0.86, 0.86, 0.92))
	_pin(_help, Control.PRESET_CENTER_BOTTOM, 0, -12, false, true)
	_help.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var pill := StyleBoxFlat.new()
	pill.bg_color = Color(0.03, 0.03, 0.045, 0.55)
	pill.set_corner_radius_all(11)
	pill.content_margin_left = 14
	pill.content_margin_right = 14
	pill.content_margin_top = 3
	pill.content_margin_bottom = 4
	pill.anti_aliasing = true
	_help.add_theme_stylebox_override("normal", pill)
	_fps = _label(10, Color(1, 1, 1, 0.55), "cap")   # Settings → Display → Show FPS
	_pin(_fps, Control.PRESET_TOP_RIGHT, -6, 2, true, false)
	add_child(_fps)
	add_child(_help)
	_build_veil()
	_build_shout()
	_build_phase3()
	for l in [_win_title, _win_sub]:
		_float(l)
	_build_health()
	_build_ammo()
	var boost_hud := BoostHud.new()   # the speed boost's speed lines, flash and countdown ring
	boost_hud.setup(player)
	add_child(boost_hud)
	_white = ColorRect.new()
	_white.color = Color(1, 1, 1, 0)
	_white.set_anchors_preset(Control.PRESET_FULL_RECT)
	_white.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_white)
	# kill feed, top right, under the minimap
	_feed = VBoxContainer.new()
	_pin(_feed, Control.PRESET_TOP_RIGHT, -20, 250, true, false)
	_feed.alignment = BoxContainer.ALIGNMENT_BEGIN
	_feed.add_theme_constant_override("separation", 4)
	add_child(_feed)
	_corners.append([_feed, Vector2(60, 0)])
	# crosshair and hit marker
	_cross = Control.new()
	_cross.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cross.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cross.draw.connect(_draw_cross)
	add_child(_cross)
	# the crossbow's lens and the launcher's optic, under everything else on the HUD
	_optic = Control.new()
	_optic.set_anchors_preset(Control.PRESET_FULL_RECT)
	_optic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_optic.draw.connect(_draw_optic_layer)
	add_child(_optic)
	move_child(_optic, 0)
	_dirc = Control.new()
	_dirc.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dirc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dirc.draw.connect(_draw_dirs)
	add_child(_dirc)
	_marks = Control.new()   # (King of the Hill) where the loose crown and the Hill are
	_marks.set_anchors_preset(Control.PRESET_FULL_RECT)
	_marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_marks.draw.connect(_draw_marks)
	add_child(_marks)
	move_child(_marks, 1)
	_shield = _label(11, WHITE, "cap")
	_shield.text = "SPAWN SHIELD"
	_shield.custom_minimum_size.x = 160
	_shield.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pin(_shield, Control.PRESET_CENTER, -80, 40, false, false)
	add_child(_shield)
	# (18 Dec) and under it a thin bar that runs down with it, in the bubble's colour
	_shield_bar = Control.new()
	_shield_bar.custom_minimum_size = Vector2(120, 8)
	_shield_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shield_bar.draw.connect(_draw_shield_bar)
	_pin(_shield_bar, Control.PRESET_CENTER, -60, 60, false, false)
	add_child(_shield_bar)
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
	_chute_card = _card()   # under the parachute: how to fly it
	_pin(_chute_card, Control.PRESET_CENTER, -170, 320, false, false)   # (low: clear of you, hanging under it)
	_chute_card.custom_minimum_size = Vector2(340, 0)
	_chute_text = _label(15, WHITE)
	_chute_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_chute_card.add_child(_chute_text)
	_chute_card.modulate.a = 0.0
	add_child(_chute_card)
	_build_news()
	if player:
		player.dealt_hit.connect(_on_dealt_hit)
		player.hurt.connect(_on_hurt)
	if game:
		game.feed_msg.connect(add_feed)
		game.hide_news.connect(_on_hide_news)
	reveal = ItemReveal.new()   # what came out of your crate, spinning under the crosshair
	add_child(reveal)
	reveal.setup(game, player)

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
	# players, top left: one slanted plate each, filled in by _fill_players; a header row with no plate
	_lb_box = VBoxContainer.new()
	_lb_box.add_theme_constant_override("separation", 3)
	_pin(_lb_box, Control.PRESET_TOP_LEFT, 22, 20, false, false)
	add_child(_lb_box)
	var head := _player_row()
	(head.plate.get_theme_stylebox("panel") as StyleBoxFlat).bg_color = Color(0, 0, 0, 0)
	for k in ["name", "stars", "k", "d"]:
		var hl: Label = head[k]
		hl.add_theme_font_override("font", UI.spaced(UI.text(600), 2))
		hl.add_theme_font_size_override("font_size", 9)
		hl.add_theme_color_override("font_color", Color(1, 1, 1, 0.7))
		_float(hl)
	head.name.text = "PLAYERS"
	_head_score = head.stars
	_head_k = head.k
	_head_d = head.d
	head.k.text = "K"
	head.d.text = "D"
	_corners.append([_lb_box, Vector2(-80, 0)])
	# top centre: the clock plate and the star plate side by side, the banner under them
	_top = HBoxContainer.new()
	_top.add_theme_constant_override("separation", 4)
	_pin(_top, Control.PRESET_CENTER_TOP, 0, 20, false, false)
	_top.grow_horizontal = Control.GROW_DIRECTION_BOTH
	add_child(_top)
	_corners.append([_top, Vector2(0, -90)])
	var clp := _plate(PLATE, 22, 7)
	_top.add_child(clp)
	var clv := VBoxContainer.new()
	clv.add_theme_constant_override("separation", 3)
	clp.add_child(clv)
	_clock = _label(40, WHITE, "num")
	_clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_clock.custom_minimum_size.x = 96
	clv.add_child(_clock)
	var goal := _label(9, GREY, "cap")
	goal.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	clv.add_child(goal)
	_goal_lbl = goal
	_star_plate = _plate(GOLD, 22, 7)
	_top.add_child(_star_plate)
	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", 4)
	sv.alignment = BoxContainer.ALIGNMENT_CENTER
	_star_plate.add_child(sv)
	var sr := HBoxContainer.new()
	sr.add_theme_constant_override("separation", 6)
	sr.alignment = BoxContainer.ALIGNMENT_CENTER
	sv.add_child(sr)
	_star_num = _label(40, INK, "num")
	sr.add_child(_star_num)
	_star_of = _label(22, Color(INK, 0.55), "num")
	_star_of.size_flags_vertical = Control.SIZE_SHRINK_END
	sr.add_child(_star_of)
	var pr := HBoxContainer.new()
	pr.add_theme_constant_override("separation", 3)
	pr.alignment = BoxContainer.ALIGNMENT_CENTER
	sv.add_child(pr)
	for i in 10:
		var p := ColorRect.new()
		p.custom_minimum_size = Vector2(12, 5)
		p.color = Color(INK, 0.22)
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pr.add_child(p)
		_pips.append(p)
	_banner = _plate(PLATE, 20, 6)
	var bs := _banner.get_theme_stylebox("panel") as StyleBoxFlat
	bs.border_width_left = 5
	bs.border_color = GOLD
	_pin(_banner, Control.PRESET_CENTER_TOP, 0, 104, false, false)
	_banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	add_child(_banner)
	var bh := HBoxContainer.new()
	bh.add_theme_constant_override("separation", 8)
	_banner.add_child(bh)
	_ban_a = _label(19, GOLD, "num")
	bh.add_child(_ban_a)
	_ban_b = _label(19, WHITE, "num")
	bh.add_child(_ban_b)
	for l in [_ban_a, _ban_b]:
		l.add_theme_font_override("font", UI.spaced(UI.title(), 1))
	_banner.visible = false
	# minimap, top right (the kill feed sits under it)
	minimap = Minimap.new()
	minimap.player = player
	minimap.game = game
	minimap.level = game.level if game else null
	minimap.font = UI.spaced(UI.text(600), 1)
	_pin(minimap, Control.PRESET_TOP_RIGHT, -220, 20, false, false)
	add_child(minimap)
	_corners.append([minimap, Vector2(80, 0)])
	# cash-in bar, low centre
	_cash_card = _card()
	_pin(_cash_card, Control.PRESET_CENTER_BOTTOM, -130, -130, false, true)
	_cash_card.custom_minimum_size.x = 260
	add_child(_cash_card)
	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 8)
	_cash_card.add_child(cv)
	var ct := _label(11, GOLD, "cap")
	ct.text = "CASHING IN · STAY IN THE CONE"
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
	# loading card during the countdown: the mode, then its rules big, one numbered line each (Pete, 14 Dec), under the
	# countdown's number
	_load_card = _card()
	_pin(_load_card, Control.PRESET_CENTER_TOP, -LOAD_W * 0.5, LOAD_Y, false, false)
	_load_card.custom_minimum_size.x = LOAD_W
	var ls := _load_card.get_theme_stylebox("panel") as StyleBoxFlat
	ls.bg_color.a = 0.78   # (darker than the other cards: the rules are read over a bright map)
	ls.content_margin_top = 18
	ls.content_margin_bottom = 16
	add_child(_load_card)
	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 4)
	_load_card.add_child(lv)
	_load_l0 = _label(48, GOLD, "num")
	_load_l0.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lv.add_child(_load_l0)
	_load_l1 = _label(13, GREY, "cap")
	_load_l1.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lv.add_child(_load_l1)
	var gap := Control.new()
	gap.custom_minimum_size.y = 14
	lv.add_child(gap)
	_load_rules = VBoxContainer.new()
	_load_rules.add_theme_constant_override("separation", 12)
	_load_rules.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	lv.add_child(_load_rules)
	var gap2 := Control.new()
	gap2.custom_minimum_size.y = 10
	lv.add_child(gap2)
	refresh_mode()
	_load_bots = _label(11, GREY, "cap")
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
	# (15 Dec) the held scoreboard: everyone's score, big, in the middle while Tab (D-pad down) is down
	_board_card = _card()
	var board_box := _board_card.get_theme_stylebox("panel") as StyleBoxFlat
	board_box.bg_color = Color(0.02, 0.022, 0.035, 0.9)   # (darker than the menus' cards: it sits over the match, not a blur)
	board_box.set_content_margin_all(22)
	_pin(_board_card, Control.PRESET_CENTER, -380, -270, false, false)
	_board_card.custom_minimum_size.x = 760
	_board_card.visible = false
	add_child(_board_card)
	var bv := VBoxContainer.new()
	bv.add_theme_constant_override("separation", 14)
	_board_card.add_child(bv)
	_board_head = _label(13, GOLD, "cap")
	bv.add_child(_board_head)
	_board = VBoxContainer.new()
	_board.add_theme_constant_override("separation", 3)
	bv.add_child(_board)
	if game:
		game.center_msg.connect(_on_center_msg)
		game.won.connect(_on_won)

func _on_center_msg(title: String, sub: String, secs: float) -> void:
	_msg_title = title
	_msg_sub = sub
	_msg_t = secs

func _on_won(f: Node) -> void:
	_win.visible = true
	_win_t = 0.0
	_win_title.text = "VICTORY" if f.is_player else "%s WINS" % String(f.display_name).to_upper()
	var hs_w: Node = game.get("hide_seek") if game else null
	if hs_w and hs_w.winning_team() >= 0:   # (Pete, 14 Dec: the winning team wins)
		_win_title.text = "YOUR TEAM WINS" if hs_w.won_by(player) else "THEIR TEAM WINS"
	_win_sub.text = String(game.how_won()).to_upper()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _dpad_down_held() -> bool:
	for d in Input.get_connected_joypads():
		if Input.is_joy_button_pressed(d, JOY_BUTTON_DPAD_DOWN):
			return true
	return false

## (15 Dec) hold Tab (D-pad down) for everyone's score, big, in the middle; let go and it's gone. The list top left
## stays as it is. Not in Hide & Seek, whose score is the teams' rounds, already on screen
func _board_tick(dt: float) -> void:
	var want: bool = game != null and game.hide_seek == null and game.state in ["fight", "countdown"] and InputMap.has_action("scoreboard") and Input.is_action_pressed("scoreboard")
	if want and player != null and player.dpad_zooms() and _dpad_down_held():   # (18 Dec) D-pad down zooms the scope out then
		want = false
	if want != _board_card.visible:
		_board_card.visible = want
		_board_t = 0.0
	if not want:
		return
	_board_t -= dt
	if _board_t > 0.0:
		return
	_board_t = 0.25
	var where: String = String(game.level.text("name")) if game.level and game.level.has_method("text") else ""
	_board_head.text = (String(game.mode_name()) + "   ·   " + where + "   ·   " + String(game.clock_text())).to_upper()
	for c in _board.get_children():   # (out now, not at the frame's end: the box would lay both lots out)
		_board.remove_child(c)
		c.queue_free()
	var sp: Node = game.splat   # (Sniper Splat!: the eliminations are the score, then the paint landed)
	var rc: bool = _race_mode()   # (Kill Race: the eliminations, then the streak this life)
	_board.add_child(_board_row(["", "PLAYER", "ELIM" if sp else ("PTS" if rc else ("PTS" if _king_mode() else "★")), "HITS" if sp else ("STREAK" if rc else "K"), "D"], GREY, 0, false))
	var place := 0
	for f in game.standings():
		place += 1
		var col: Color = UI.col("you") if f.is_player else WHITE
		if not f.alive:
			col = col.darkened(0.5)
		_board.add_child(_board_row([str(place), String(f.display_name), str(game.score_of(f)), str(sp.hits.get(f, 0)) if sp else (str(f.streak) if rc else str(f.kills)), str(f.deaths)], col, place, f.is_player))

## one row of the held scoreboard: place, name, score (gold), and two counts; yours on a brighter plate. place 0 is
## the headings
func _board_row(cells: Array, col: Color, place: int, mine: bool) -> PanelContainer:
	var p := PanelContainer.new()
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0, 0, 0, 0) if place == 0 else (Color(1, 1, 1, 0.14) if mine else Color(1, 1, 1, 0.045))
	s.set_corner_radius_all(3)
	s.content_margin_left = 14
	s.content_margin_right = 16
	s.content_margin_top = 2 if place == 0 else 5
	s.content_margin_bottom = 2 if place == 0 else 5
	p.add_theme_stylebox_override("panel", s)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 0)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(row)
	var widths := [44, 0, 90, 70, 70]
	for i in 5:
		var l: Label
		if place == 0:
			l = _label(11, GREY, "cap")
		elif i == 1:
			l = _label(22, col, "strong")
		else:
			l = _label(24, GREY if i == 0 else (GOLD if i == 2 else Color(1, 1, 1, 0.85)), "num")
		l.text = String(cells[i])
		if i == 1:
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			l.clip_text = true
		else:
			l.custom_minimum_size.x = widths[i]
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if i == 0 else HORIZONTAL_ALIGNMENT_RIGHT
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(l)
	return p

## fill a 4-column grid with Players · ★ · K · D for everyone, most stars first
func _fill_table(grid: GridContainer, size: int) -> void:
	for c in grid.get_children():
		c.queue_free()
	var sp: Node = game.splat   # (Splat Snipers: the eliminations are the score, then the paint landed)
	var rc: bool = _race_mode()   # (Kill Race: the eliminations, then the streak this life)
	for h in (["PLAYERS", "ELIM", "HITS", "D"] if sp else (["PLAYERS", "PTS", "STREAK", "D"] if rc else ["PLAYERS", "PTS" if _king_mode() else "★", "K", "D"])):
		var hl := _label(size - 3, GREY, "cap")
		hl.text = h
		if h != "PLAYERS":
			hl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		grid.add_child(hl)
	for f in game.standings():
		var col: Color = UI.col("you") if f.is_player else UI.col("them")
		if not f.alive:
			col = col.darkened(0.55)
		var cells := [f.display_name, str(game.score_of(f)), str(sp.hits.get(f, 0)) if sp else (str(f.streak) if rc else str(f.kills)), str(f.deaths)]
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

## a slanted broadcast plate: dark glass (or gold), leaning like a sports graphic; what's on it stays upright
func _plate(bg: Color, mx: int, my: int) -> PanelContainer:
	var p := PanelContainer.new()
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.skew = Vector2(SLANT, 0)
	s.anti_aliasing = true
	s.content_margin_left = mx
	s.content_margin_right = mx
	s.content_margin_top = my
	s.content_margin_bottom = my
	p.add_theme_stylebox_override("panel", s)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p

## a chunky rounded pill with a white outline and a hard drop shadow (health and ammo)
func _pill() -> PanelContainer:
	var p := PanelContainer.new()
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.085, 0.09, 0.115, 0.9)
	s.border_color = Color(1, 1, 1, 0.92)
	s.set_border_width_all(2)
	s.set_corner_radius_all(99)
	s.shadow_color = Color(0, 0, 0, 0.45)
	s.shadow_size = 1
	s.shadow_offset = Vector2(0, 3)
	s.anti_aliasing = true
	s.content_margin_left = 16
	s.content_margin_right = 18
	s.content_margin_top = 6
	s.content_margin_bottom = 6
	p.add_theme_stylebox_override("panel", s)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p

## a small rounded chip with a word on it (the gun's name, the weapon slots); outlined like the pills when it sits on
## the game
func _chip(size: int, outlined: bool) -> PanelContainer:
	var p := PanelContainer.new()
	var s := StyleBoxFlat.new()
	s.bg_color = Color(1, 1, 1, 0.12) if not outlined else Color(0.085, 0.09, 0.115, 0.88)
	if outlined:
		s.border_color = Color(1, 1, 1, 0.92)
		s.set_border_width_all(2)
		s.shadow_color = Color(0, 0, 0, 0.4)
		s.shadow_size = 1
		s.shadow_offset = Vector2(0, 2)
	s.set_corner_radius_all(99)
	s.anti_aliasing = true
	s.content_margin_left = 11
	s.content_margin_right = 11
	s.content_margin_top = 3
	s.content_margin_bottom = 3
	p.add_theme_stylebox_override("panel", s)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var l := _label(size, WHITE, "num")
	l.add_theme_font_override("font", UI.spaced(UI.title(), 1))
	p.add_child(l)
	return p

func _chip_on(c: PanelContainer, on: bool) -> void:
	_set_bg(c.get_theme_stylebox("panel") as StyleBoxFlat, GOLD if on else Color(0.085, 0.09, 0.115, 0.88))
	_set_col(c.get_child(0) as Label, INK if on else Color(1, 1, 1, 0.75))

## (19 Dec, the fps review) colours set only when they change. Godot lays a label out again for every colour set on
## it, the same colour or not, and every set on a style box redraws its panel: the HUD re-set about 13 a frame
## unchanged, and the player list about 60 in one frame four times a second (about 1 ms a frame in a bot match)
static func _set_col(c: Control, col: Color, what: StringName = &"font_color") -> void:
	if not c.has_theme_color_override(what) or c.get_theme_color(what) != col:
		c.add_theme_color_override(what, col)

static func _set_bg(s: StyleBoxFlat, col: Color) -> void:
	if s.bg_color != col:
		s.bg_color = col

static func _set_edge(s: StyleBoxFlat, col: Color) -> void:
	if s.border_color != col:
		s.border_color = col

static func _set_edge_w(s: StyleBoxFlat, w: int) -> void:   # all four sides
	if s.border_width_left != w or s.border_width_top != w or s.border_width_right != w or s.border_width_bottom != w:
		s.set_border_width_all(w)

static func _set_edge_left(s: StyleBoxFlat, w: int) -> void:
	if s.border_width_left != w:
		s.border_width_left = w

## health, bottom left: your face, the bar, the number. (Pete, 10 Dec: "Make health the same size bar as ammo and
## remove the random grey line under green health") the pill is the ammo pill's height (52 px, was 72) and about its
## length with a gun in hand; the grey line was the stamina bar (what a double jump spends), gone from the HUD.
func _build_health() -> void:
	var hc := _pill()
	(hc.get_theme_stylebox("panel") as StyleBoxFlat).content_margin_left = 6
	_pin(hc, Control.PRESET_BOTTOM_LEFT, 20, -22, false, true)
	add_child(hc)
	_corners.append([hc, Vector2(-120, 0)])
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	hc.add_child(row)
	_face = _make_face()
	row.add_child(_face)
	var hv := VBoxContainer.new()
	hv.add_theme_constant_override("separation", 3)
	hv.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(hv)
	_hp_title = _label(9, GREY, "cap")
	_hp_title.text = "HEALTH"
	hv.add_child(_hp_title)
	_hp_back = Panel.new()
	var bs := StyleBoxFlat.new()
	bs.bg_color = Color(1, 1, 1, 0.12)
	bs.border_color = Color(1, 1, 1, 0.5)
	bs.set_border_width_all(2)
	bs.set_corner_radius_all(11)
	bs.anti_aliasing = true
	_hp_back.add_theme_stylebox_override("panel", bs)
	_hp_back.custom_minimum_size = Vector2(BAR_W + 4.0, 20)
	_hp_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hv.add_child(_hp_back)
	_hp_trail = _bar_fill(Color(1, 1, 1, 0.55))
	_hp_back.add_child(_hp_trail)
	_hp_bar = _bar_fill(UI.col("health"))
	_hp_back.add_child(_hp_bar)
	_hp_num = _label(42, WHITE, "num")   # (the ammo count's size)
	_hp_num.custom_minimum_size.x = 58
	_hp_num.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hp_num.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_hp_num)

func _bar_fill(col: Color) -> Panel:
	var p := Panel.new()
	var s := StyleBoxFlat.new()
	s.bg_color = col
	s.set_corner_radius_all(8)
	s.anti_aliasing = true
	p.add_theme_stylebox_override("panel", s)
	p.position = Vector2(2, 2)
	p.size = Vector2(BAR_W, 16)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p

## your character's face in a round white-rimmed frame (ui/portrait.gd), or their initial if they have no model
func _make_face() -> Control:
	var tr := TextureRect.new()
	tr.custom_minimum_size = Vector2(40, 40)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = FACE_SHADER
	mat.shader = sh
	tr.material = mat
	var cid := ""
	if player and player.get("model") != null:
		cid = String(player.model.get("id"))
	if cid != "":
		_portrait = Portrait.new()
		add_child(_portrait)
		_portrait.build(cid)
	if _portrait and _portrait.ok:
		tr.texture = _portrait.get_texture()
	else:
		var img := Image.create_empty(4, 4, false, Image.FORMAT_RGBA8)
		tr.texture = ImageTexture.create_from_image(img)
		var l := _label(30, WHITE, "num")
		l.text = String(player.display_name).left(1).to_upper() if player else "?"
		l.set_anchors_preset(Control.PRESET_FULL_RECT)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		tr.add_child(l)
	return tr

## weapon, bottom right: what you carry and the slots over the pill with the gun's name, a tick per bullet and the count
func _build_ammo() -> void:
	var wv := VBoxContainer.new()
	wv.alignment = BoxContainer.ALIGNMENT_END
	wv.add_theme_constant_override("separation", 7)
	_pin(wv, Control.PRESET_BOTTOM_RIGHT, -20, -22, true, true)
	add_child(wv)
	_corners.append([wv, Vector2(120, 0)])
	_wpn_box = wv
	_gadget_lbl = _label(11, GOLD, "cap")
	_gadget_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_float(_gadget_lbl)
	wv.add_child(_gadget_lbl)
	# (Hide & Seek, Pete, 15 Dec: "Create a stun logo by the ammo info on screen to show how long left until stun refills")
	# the stun grenade's round badge, left of the weapon pill: lit with its key when you have it, dim with a gold ring
	# filling and the seconds left while it comes back (_draw_stun)
	_stun_icon = Control.new()
	_stun_icon.custom_minimum_size = Vector2(STUN_ICON, STUN_ICON)
	_stun_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_stun_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stun_icon.draw.connect(_draw_stun)
	_stun_icon.visible = false
	var slots := HBoxContainer.new()
	slots.alignment = BoxContainer.ALIGNMENT_END
	slots.add_theme_constant_override("separation", 5)
	wv.add_child(slots)
	_slot_m = _chip(12, true)
	_slot_g = _chip(12, true)
	slots.add_child(_slot_m)
	slots.add_child(_slot_g)
	var pill := _pill()
	pill.size_flags_horizontal = Control.SIZE_SHRINK_END
	var prow := HBoxContainer.new()   # the stun badge, then the pill
	prow.alignment = BoxContainer.ALIGNMENT_END
	prow.add_theme_constant_override("separation", 10)
	prow.size_flags_horizontal = Control.SIZE_SHRINK_END
	wv.add_child(prow)
	prow.add_child(_stun_icon)
	prow.add_child(pill)
	_wpn_pill = pill
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	pill.add_child(row)
	_wpn_chip = _chip(15, false)
	_wpn_name = _wpn_chip.get_child(0)
	row.add_child(_wpn_chip)
	_mag = Control.new()
	_mag.custom_minimum_size = Vector2(0, 24)
	_mag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_mag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mag.draw.connect(_draw_mag)
	row.add_child(_mag)
	var nr := HBoxContainer.new()
	nr.add_theme_constant_override("separation", 5)
	row.add_child(nr)
	_wpn_ammo = _label(42, WHITE, "num")
	_wpn_ammo.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	nr.add_child(_wpn_ammo)
	_wpn_of = _label(22, Color(1, 1, 1, 0.55), "num")
	_wpn_of.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	nr.add_child(_wpn_of)

const STUN_ICON := 64.0
var _stun_icon: Control
var _stun_ready := false   # (what _draw_stun draws, set each frame in _process)
var _stun_back := 0.0      # seconds till it's back, 0 when ready
## the stun badge: a dark round plate edged white like the pills, a round grenade on it (body, cap, lever and pin ring)
## with flash rays when it's ready and a key chip under it; while it comes back the grenade is dim, a gold ring fills
## round the edge from the top and the seconds left sit big in the middle
func _draw_stun() -> void:
	var sz := _stun_icon.size
	var c := sz * 0.5
	var r := minf(sz.x, sz.y) * 0.5 - 2.0
	_stun_icon.draw_circle(c, r, Color(0.085, 0.09, 0.115, 0.92))
	var hs: Node = game.get("hide_seek") if game else null
	var frac := 1.0 if _stun_ready else clampf(1.0 - _stun_back / float(hs.STUN_BACK if hs else 60.0), 0.0, 1.0)
	if _stun_ready:   # a gold edge, breathing
		var t := float(Time.get_ticks_msec()) / 1000.0
		_stun_icon.draw_arc(c, r, 0, TAU, 48, GOLD, 3.0, true)
		_stun_icon.draw_arc(c, r + 2.0, 0, TAU, 48, Color(GOLD, 0.25 + 0.2 * sin(t * 4.0)), 3.0, true)
	else:
		_stun_icon.draw_arc(c, r, 0, TAU, 48, Color(1, 1, 1, 0.25), 2.0, true)
		_stun_icon.draw_arc(c, r - 1.5, -PI * 0.5, -PI * 0.5 + TAU * frac, 48, GOLD, 4.0, true)
	var body := Color(1, 1, 1) if _stun_ready else Color(1, 1, 1, 0.2)
	var br := r * 0.46
	var g := c + Vector2(0, br * 0.22)
	_stun_icon.draw_rect(Rect2(g + Vector2(-br * 0.36, -br * 1.36), Vector2(br * 0.72, br * 0.5)), body)   # the cap
	_stun_icon.draw_line(g + Vector2(br * 0.36, -br * 1.25), g + Vector2(br * 0.92, -br * 0.45), body, 3.0, true)   # the lever
	_stun_icon.draw_arc(g + Vector2(-br * 0.72, -br * 1.15), br * 0.3, 0, TAU, 16, body, 2.0, true)   # the pin's ring
	_stun_icon.draw_circle(g, br, body)
	if _stun_ready:   # a lightning bolt on it: the stun
		var bolt := PackedVector2Array()
		for p in [Vector2(0.18, -0.78), Vector2(-0.42, 0.1), Vector2(-0.04, 0.1), Vector2(-0.2, 0.8), Vector2(0.44, -0.14), Vector2(0.05, -0.14)]:
			bolt.append(g + (p as Vector2) * br * 0.95)
		_stun_icon.draw_colored_polygon(bolt, INK)
		var key := _key_of("use_stun")   # the key, on a small gold chip at the bottom
		var kf: Font = UI.title()
		var kw := kf.get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		var kr := Rect2(Vector2(c.x - kw * 0.5 - 5.0, sz.y - 15.0), Vector2(kw + 10.0, 15.0))
		_stun_icon.draw_rect(kr, GOLD)
		_stun_icon.draw_string(kf, Vector2(kr.position.x + 5.0, kr.end.y - 2.5), key, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, INK)
	else:
		var n := str(ceili(_stun_back))
		var f: Font = UI.title()
		var w := f.get_string_size(n, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x
		_stun_icon.draw_string_outline(f, Vector2(c.x - w * 0.5, c.y + 9.0), n, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, 4, Color(0, 0, 0, 0.7))
		_stun_icon.draw_string(f, Vector2(c.x - w * 0.5, c.y + 9.0), n, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, WHITE)

## out of ammo (Pete, 8 Dec: "Out of ammo should shake your ammo info box to remind you you are out"): when your last
## bullet goes, and each time you pull the trigger on the empty gun, the weapon corner shakes side to side for half a
## second, and the pill flashes red
var _ammo_player_id := 0

func _ammo_shake(dt: float) -> void:
	var n: int = int(player.get("out_of_ammo_n"))
	if player.get_instance_id() != _ammo_player_id:   # a new player to follow: no shake for what came before
		_ammo_player_id = player.get_instance_id()
		_ammo_out_seen = n
	if n != _ammo_out_seen:
		_ammo_out_seen = n
		if _ammo_shake_t <= 0.0:
			_ammo_shake_home = _wpn_box.position.x
		_ammo_shake_t = AMMO_SHAKE
		ammo_shakes += 1
	if _ammo_shake_t <= 0.0:
		return
	_ammo_shake_t = maxf(0.0, _ammo_shake_t - dt)
	var p := 1.0 - _ammo_shake_t / AMMO_SHAKE   # 0 → 1
	var fade := pow(1.0 - p, 1.5)
	_wpn_box.position.x = _ammo_shake_home + 11.0 * fade * sin(p * AMMO_SHAKE * TAU * 9.0)
	_wpn_pill.self_modulate = Color(1.0, 1.0 - 0.55 * fade, 1.0 - 0.55 * fade)
	if _ammo_shake_t <= 0.0:
		_wpn_box.position.x = _ammo_shake_home
		_wpn_pill.self_modulate = Color.WHITE

## the magazine: a gold tick per bullet left, faint ones for the spent (one tick for several in a big magazine)
func _draw_mag() -> void:
	if _mag_full <= 0:
		return
	var per := maxi(1, ceili(_mag_full / 30.0))
	var n := ceili(float(_mag_full) / per)
	var on := ceili(float(_mag_cur) / per)
	var col := UI.col("danger") if _mag_low else GOLD
	for i in n:
		_mag.draw_rect(Rect2(i * 6.0, 0.0, 4.0, _mag.size.y), col if i < on else Color(1, 1, 1, 0.2))

## a player plate for the list (top left): name, MARKED, stars, kills, deaths
func _player_row(parent: Node = null) -> Dictionary:
	var p := _plate(PLATE, 13, 3)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 9)
	p.add_child(h)
	var nm := _label(13, WHITE, "strong")
	nm.custom_minimum_size.x = 104
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nm.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(nm)
	var mk := _label(8, UI.col("marked"), "cap")
	mk.text = "MARKED"
	mk.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mk.visible = false
	h.add_child(mk)
	var d := {"plate": p, "name": nm, "mk": mk}
	for k in ["stars", "k", "d"]:
		var l := _label(17 if k == "stars" else 15, GOLD if k == "stars" else Color(1, 1, 1, 0.6), "num")
		l.custom_minimum_size.x = 22 if k == "stars" else 18
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(l)
		d[k] = l
	(parent if parent else _lb_box).add_child(p)
	return d

## everyone by stars (then kills): the leader on gold, you edged blue, the marked tagged, the dead dimmed
func _fill_players() -> void:
	var hs_t: Node = game.hide_seek
	var teams_on: bool = hs_t != null and not (hs_t.teams[0] as Array).is_empty()
	if _team_box:
		_team_box.visible = teams_on
	if _head_d:   # (the teams have their own column heads)
		(_head_d.get_parent().get_parent() as Control).visible = not teams_on
	if teams_on:   # (Hide & Seek: the two teams, _fill_teams)
		for r in _lb_rows:
			(r.plate as PanelContainer).visible = false
		_fill_teams(hs_t)
		return
	var list: Array = game.standings()
	while _lb_rows.size() < list.size():
		_lb_rows.append(_player_row())
	for i in _lb_rows.size():
		var r: Dictionary = _lb_rows[i]
		var plate: PanelContainer = r.plate
		plate.visible = i < list.size()
		if not plate.visible:
			continue
		var f = list[i]
		var lead: bool = i == 0 and game.score_of(f) > 0
		var st := plate.get_theme_stylebox("panel") as StyleBoxFlat
		_set_bg(st, GOLD if lead else Color(PLATE, 0.74))
		_set_edge_left(st, 4 if f.is_player else 0)
		_set_edge(st, UI.col("you"))
		(r.name as Label).text = String(f.display_name)
		_set_col(r.name as Label, INK if lead else (UI.col("you") if f.is_player else WHITE))
		(r.stars as Label).text = str(game.score_of(f))
		_set_col(r.stars as Label, INK if lead else GOLD)
		var hs: Node = game.hide_seek   # (Hide & Seek: Found and Caught in place of K and D, seekers tagged)
		var sp: bool = _splat_mode() and game.splat != null   # (Sniper Splat!: Hits in place of K, which said the Elims again)
		var rc: bool = _race_mode() and game.race != null   # (Kill Race: the streak this life in place of K)
		(r.k as Label).text = str(hs.found.get(f, 0)) if hs else (str(game.splat.hits.get(f, 0)) if sp else (str(f.streak) if rc else str(f.kills)))
		(r.d as Label).text = str(hs.caught.get(f, 0)) if hs else str(f.deaths)
		for k in ["k", "d"]:
			_set_col(r[k] as Label, Color(INK, 0.6) if lead else Color(1, 1, 1, 0.6))
			(r[k] as Label).custom_minimum_size.x = HIDE_COL_W if hs else (SPLAT_COL_W if (sp or rc) and k == "k" else 18.0)
		var rcx: Node = game.race   # (Kill Race: MATCH PT one from the win, else BOUNTY on the crowned leader)
		(r.mk as Label).visible = hs.is_seeker(f) if hs else (f.marked or f == rcx.crowned if rcx else f.marked)
		(r.mk as Label).text = "SEEKER" if hs else ("KING" if game.king else (("MATCH PT" if f.marked else "BOUNTY") if rcx else "MARKED"))
		_set_col(r.mk as Label, Color(0.62, 0.05, 0.04) if lead else (SEEK_RED if hs else UI.col("marked")))
		plate.modulate.a = 1.0 if f.alive else 0.45

## the corners slide in from their edges when the fight starts
## (10 Dec) each slides by shifting its four offsets together, not by setting its position: a corner that changes size
## as it slides keeps its pin. Until then a kill-feed line arriving in the first second ("Kitty picked up a bat") left
## the feed's right edge that line's width past the screen's for the rest of the match, its lines cut off or out of sight.
func _slide_in() -> void:
	var i := 0
	for c in _corners:
		var ctl: Control = c[0]
		var off: Vector2 = c[1]
		var at := [Vector2.ZERO]   # how far it's shifted now
		var shift := func(k: float) -> void:
			var d: Vector2 = off * k - (at[0] as Vector2)
			at[0] = off * k
			ctl.offset_left += d.x
			ctl.offset_right += d.x
			ctl.offset_top += d.y
			ctl.offset_bottom += d.y
		shift.call(1.0)
		ctl.modulate.a = 0.0
		var tw := ctl.create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_method(shift, 1.0, 0.0, 0.5).set_delay(0.05 * i)
		tw.tween_property(ctl, "modulate:a", 1.0, 0.3).set_delay(0.05 * i)
		i += 1

## the banner under the star count, for a few seconds
func _show_banner(a: String, b: String, col: Color, secs := 2.4) -> void:
	_ban_ta = a
	_ban_tb = b
	_ban_col = col
	_ban_t = secs
	_banner.visible = true
	_banner.pivot_offset = _banner.size * 0.5
	_banner.scale = Vector2(1.3, 1.3)
	var tw := _banner.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_banner, "scale", Vector2.ONE, 0.35)

## a quick punch: up and back with a little overshoot
func _pop(c: Control) -> void:
	c.pivot_offset = c.size * 0.5
	var tw := c.create_tween()
	tw.tween_property(c, "scale", Vector2(1.14, 1.14), 0.08)
	tw.tween_property(c, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

## (Pete, 10 Dec: taking a star should feel bigger) the star plate pops further than _pop, its face flashes near white
## and a gold glow swells round it and fades, about 0.7 s in all
var star_pops := 0   # (the checks)
func _star_pop() -> void:
	star_pops += 1
	var c := _star_plate
	c.pivot_offset = c.size * 0.5
	var tw := c.create_tween()
	tw.tween_property(c, "scale", Vector2(1.3, 1.3), 0.09).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(c, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var s := c.get_theme_stylebox("panel") as StyleBoxFlat
	var glow := func(k: float) -> void:
		s.shadow_size = roundi(24.0 * k)
		s.shadow_color = Color(1.0, 0.86, 0.32, 0.8 * k)
		s.bg_color = GOLD.lerp(WHITE, 0.55 * k)
	var g := c.create_tween()
	g.tween_method(glow, 0.0, 1.0, 0.08)
	g.tween_method(glow, 1.0, 0.0, 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

## a feed line: a slanted chip, edged gold for star news and red for eliminations and lost stars (since 10 Dec only
## eliminations reach it: collection_game.gd FEED_KILLS_ONLY)
func add_feed(text: String, mine: bool) -> void:
	if _hide_mode():   # (Hide & Seek: its news pops up big in the feed's place, _on_hide_news; Pete, 15 Dec)
		return
	var low := text.to_lower()
	var edge := Color(0, 0, 0, 0)
	if "eliminated" in low or " lost " in low:
		edge = UI.col("danger")
	elif "star" in low or "cashed" in low or "shop" in low or "crown" in low or "hill" in low:
		edge = GOLD
	var c := _plate(Color(PLATE, 0.78), 14, 5)
	if edge.a > 0.0:
		var s := c.get_theme_stylebox("panel") as StyleBoxFlat
		s.border_width_right = 4
		s.border_color = edge
	c.size_flags_horizontal = Control.SIZE_SHRINK_END
	var l := _label(13, WHITE if mine else Color(1, 1, 1, 0.82), "strong" if mine else "text")
	l.text = text
	c.add_child(l)
	_feed.add_child(c)
	while _feed.get_child_count() > 6:
		_feed.get_child(0).free()
	c.modulate.a = 0.0
	var tw := c.create_tween()
	tw.tween_property(c, "modulate:a", 1.0, 0.15)
	tw.tween_interval(5.0)
	tw.tween_property(c, "modulate:a", 0.0, 0.6)
	tw.tween_callback(c.queue_free)

## (18 Dec, the review's B4) the hurt and body-hit sounds at most once every SOUND_GAP: they played once a bullet, so a
## Sting burst stacked about 12 into one smear. Hits in between are added up, and the next one that plays is as loud
## as their sum (with a little pitch wobble)
const SOUND_GAP := 90   # ms
var _sound_at := {}     # name -> when it last played, ms
var _sound_held := {}   # name -> damage of the hits since then that didn't play
var _sound_sum := {}    # name -> the damage the one playing now stands for

## true if name may play now (then _sound_sum[name] is this hit's damage and the held hits' before it)
func _sound_due(name: String, amount: int) -> bool:
	var now := Time.get_ticks_msec()
	var last: int = int(_sound_at.get(name, -100000))
	if now - last < SOUND_GAP:
		_sound_held[name] = int(_sound_held.get(name, 0)) + amount
		return false
	_sound_sum[name] = (int(_sound_held.get(name, 0)) if now - last < SOUND_GAP * 3 else 0) + amount
	_sound_held[name] = 0
	_sound_at[name] = now
	return true

## dB over a single hit of `one` damage for what the one playing now stands for (up to +4 dB)
func _sound_k(name: String, one: float) -> float:
	var s := float(_sound_sum.get(name, 0))
	return clampf(linear_to_db(maxf(s, one) / one), 0.0, 4.0)

func _on_dealt_hit(target: Node, amount: int, head: bool, finished: bool) -> void:
	_hit_t = 0.22
	_hit_head = head
	_hit_down = finished or target.downed or not target.alive
	if Settings.hit_sound:
		# (8 Dec, Pete: "subtle and a deeper sound") a body hit is a soft low thud now; the headshot keeps its ding
		if head:
			Sfx.play_ui(self, "headshot", -6.0, 1.0)
		elif _sound_due("hit_soft", amount):
			Sfx.play_ui(self, "hit_soft", -8.0 + _sound_k("hit_soft", 25.0), randf_range(0.94, 1.06))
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
	if _sound_due("hurt", amount):
		Sfx.play_ui(self, "hurt", linear_to_db(clampf(float(_sound_sum["hurt"]) / 30.0, 0.45, 1.0)) - 4.0, randf_range(0.94, 1.06))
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
## the aim warning: which edges, eased in fast and out fast so it lasts only as long as the aim does
func _tick_aim(dt: float) -> void:
	aim_seen = _aimed_from()
	var k := clampf(dt * 14.0, 0.0, 1.0)
	_aim_sides = _aim_sides.lerp(aim_seen, k)
	_aim_mat.set_shader_parameter("sides", _aim_sides)
	_aim_mat.set_shader_parameter("tint", Color(UI.col("danger"), AIM_ALPHA))   # (the colour-blind setting can change mid-match)

func _aimed_from() -> Vector4:
	var out := Vector4.ZERO
	if player == null or game == null or not player.alive or game.state != "fight":
		return out
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return out
	var body: Vector3 = player.global_position + Vector3.UP * 1.0
	var space: PhysicsDirectSpaceState3D = player.get_world_3d().direct_space_state
	for o in game.fighters:
		if o == player or not o.alive or o.downed or String(o.gun_id) == "" or String(o.slot) != "gun":
			continue
		if not o.can_hurt(player):
			continue   # (16 Dec: no warning from one whose shot can't hurt you: a non-king's in King of the Hill)
		var eye: Vector3 = o.eye_pos()
		var to: Vector3 = body - eye
		var dist := to.length()
		if dist > AIM_RANGE or dist < 0.5:
			continue
		var dir: Vector3 = o.aim_forward()
		var along := to.dot(dir)
		if along <= 0.0:
			continue
		# how far the aim line passes from your body (head to feet: the nearest point of a 1.8 m segment)
		var near := INF
		for h in [-0.9, -0.45, 0.0, 0.45, 0.75]:
			var p: Vector3 = body + Vector3.UP * h - eye
			near = minf(near, (p - dir * p.dot(dir)).length())
		if near > AIM_NEAR:
			continue
		var q := PhysicsRayQueryParameters3D.create(eye, body, 1)
		if space.intersect_ray(q):
			continue   # a wall between you
		# where they are, seen from your view: ahead (top), right, behind (bottom), left
		var rel: Vector3 = cam.global_basis.inverse() * (o.global_position - player.global_position)
		var a := atan2(rel.x, -rel.z)
		if absf(a) <= PI * 0.25:
			out.x = 1.0
		elif absf(a) >= PI * 0.75:
			out.z = 1.0
		elif a > 0.0:
			out.y = 1.0
		else:
			out.w = 1.0
	return out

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

## King of the Hill (the mode is known before the match node makes its King, so the HUD asks the mode)
func _king_mode() -> bool:
	return game != null and String(game.get("mode")) == "king"

## (Hide & Seek) the top plate: "SEEKER" on red or "HIDER" on white, the round and a pip a round; the line under
## the clock: what's happening; and the black screen while you count at the pen (plan_modes.md §2-3). Null puts the
## gold star plate back.
const SEEK_RED := Color(0.86, 0.16, 0.12)
const HIDE_COL_W := 44.0
const SPLAT_COL_W := 30.0   # (Sniper Splat!'s Hits: HITS, and counts past 99)
var _role_was := "?"
var _count_veil: ColorRect
var _veil_num: Label
var _veil_sub: Label
## (18 Dec, the review's S10) the last 10 seconds on the match's clock (or a Hide & Seek hunt's) beat once a second,
## the countdown's own marimba, quiet at first and a step higher each of the last 3. Not in overtime
var _ten_last := -1
var last_ten_beats := 0   # (the checks)
func _last_ten() -> void:
	var left: float = game.secs_left()
	var s := ceili(left)
	if left <= 0.0 or s > 10:
		_ten_last = -1
		return
	if s == _ten_last:
		return
	_ten_last = s
	last_ten_beats += 1
	Sfx.play_ui(self, "count_beat", -15.0 if s > 3 else -10.0, 1.0 if s > 3 else pow(2.0, float(4 - s) * 2.0 / 12.0))

var _count_last := -1
var counted := 0   # (the checks) seconds shown on the black screen
func _hide_plate(hs: Node) -> void:
	var st := _star_plate.get_theme_stylebox("panel") as StyleBoxFlat
	var counting: float = hs.counting(player) if hs else -1.0
	_count_veil.visible = counting >= 0.0 and game.state == "fight"
	if _count_veil.visible:
		var c := ceili(counting)
		_veil_num.text = str(c)
		if c != _count_last:
			_count_last = c
			counted += 1
			Sfx.play_ui(self, "count_beat", -14.0, 0.8)
	else:
		_count_last = -1
	if hs == null:
		if _role_was != "":
			_role_was = ""
			st.bg_color = GOLD
			_star_num.add_theme_color_override("font_color", INK)
			_star_of.add_theme_color_override("font_color", Color(INK, 0.55))
			for p in _pips:
				(p as ColorRect).visible = true
				(p as ColorRect).custom_minimum_size.x = 12.0
		return
	var seek: bool = hs.is_seeker(player)
	var role := "seeker" if seek else "hider"
	var ink: Color = WHITE if seek else INK
	if role != _role_was:
		if _role_was in ["seeker", "hider"] and game.state == "fight":
			_pop(_star_plate)
		_role_was = role
		st.bg_color = SEEK_RED if seek else WHITE
		_star_num.add_theme_color_override("font_color", ink)
		_star_of.add_theme_color_override("font_color", Color(ink, 0.6))
	_star_num.text = "SEEKER" if seek else "HIDER"
	_star_of.text = "ROUND %d · BEST OF %d" % [maxi(1, int(hs.round_i)), int(hs.ROUNDS)]
	var mine: int = maxi(0, hs.team_of(player))
	for i in _pips.size():   # (a pip a round, in the colour of the team that won it: blue yours, red theirs; Pete, 15 Dec)
		var p: ColorRect = _pips[i]
		p.visible = i < int(hs.ROUNDS)
		p.custom_minimum_size.x = 22.0 if p.visible else 12.0
		if i < (hs.results as Array).size():
			p.color = hs.TEAM_BLUE if int(hs.results[i]) == mine else hs.TEAM_RED
		else:
			p.color = Color(ink, 0.5) if i == int(hs.round_i) - 1 else Color(ink, 0.22)
	match String(hs.phase):
		"hide": _goal_lbl.text = "COUNTING" if seek else "HIDE!"
		"seek": _goal_lbl.text = "%d HIDDEN" % hs.hiders().size() + ("  ·  %d IN JAIL" % hs.jailed.size() if not hs.jailed.is_empty() else "")
		"card": _goal_lbl.text = "ROUND OVER"
		"done": _goal_lbl.text = "MATCH OVER"
		_: _goal_lbl.text = "HIDE OR SEEK"

## (Hide & Seek) the counting seeker's black screen, under the top plates, the feed and the centre messages: the count
## big in the middle (plan_modes.md §2: "a black screen, 'Counting… 30' and the count ticking")
func _build_veil() -> void:
	_count_veil = ColorRect.new()
	_count_veil.color = Color(0.02, 0.02, 0.035, 1.0)
	_count_veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	_count_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_count_veil.visible = false
	add_child(_count_veil)
	# (16 Dec: the count up top, under the top plates, whose clock already says COUNTING; the rules card under it)
	_veil_num = _label(104, WHITE, "num")
	_veil_num.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_veil_num.custom_minimum_size.x = 600
	_pin(_veil_num, Control.PRESET_CENTER_TOP, -300, 92, false, false)
	_count_veil.add_child(_veil_num)
	_veil_sub = _label(15, Color(1, 1, 1, 0.5))
	_veil_sub.text = "Eyes shut. Everyone's hiding. A hit with the bat catches."
	_veil_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_veil_sub.custom_minimum_size.x = 600
	_pin(_veil_sub, Control.PRESET_CENTER, -300, 110, false, false)
	_count_veil.add_child(_veil_sub)

## (Hide & Seek) as the hunt starts, a hider gets HERE / THEY / COME!! in huge letters over most of the screen, a word at
## a time slamming in, then gone (Pete, 14 Dec: "should appear in huge letters that take up most of the screen")
const SHOUT_T := 2.2
const SHOUT_WORDS := ["HERE", "THEY", "COME!!"]
var _shout: VBoxContainer
var _shout_words: Array = []
var _shout_t := -1.0
var _hs_phase_was := ""
var shouts := 0   # (the checks)
func _build_shout() -> void:
	_shout = VBoxContainer.new()
	_shout.set_anchors_preset(Control.PRESET_FULL_RECT)
	_shout.alignment = BoxContainer.ALIGNMENT_CENTER
	_shout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shout.visible = false
	add_child(_shout)
	for w in SHOUT_WORDS:
		var l := _label(100, WHITE, "num")
		l.text = w
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_color_override("font_outline_color", Color(0.42, 0.03, 0.03))
		l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.45))
		_shout.add_child(l)
		_shout_words.append(l)

func _tick_shout(dt: float, hs: Node) -> void:
	var ph := String(hs.phase) if hs else ""
	if ph == "seek" and _hs_phase_was == "hide" and not hs.is_seeker(player) and not hs.is_jailed(player):
		_start_shout()
	_hs_phase_was = ph
	if _shout_t < 0.0:
		return
	_shout_t += dt
	if _shout_t >= SHOUT_T or game.state != "fight":
		_shout_t = -1.0
		_shout.visible = false
		return
	for i in _shout_words.size():
		var l: Label = _shout_words[i]
		var k := clampf((_shout_t - i * 0.14) / 0.16, 0.0, 1.0)   # (each word slams in, a beat after the last)
		l.pivot_offset = l.size * 0.5
		l.scale = Vector2.ONE * lerpf(1.7, 1.0, 1.0 - pow(1.0 - k, 3.0))
		l.modulate.a = k * clampf((SHOUT_T - _shout_t) / 0.35, 0.0, 1.0)

func _start_shout() -> void:
	shouts += 1
	_shout_t = 0.0
	var h: float = get_viewport().get_visible_rect().size.y
	var big := int(h * 0.29)   # (three lines filling most of the screen's height)
	for l in _shout_words:
		(l as Label).add_theme_font_size_override("font_size", big)
		(l as Label).add_theme_constant_override("outline_size", maxi(4, int(big * 0.07)))
		(l as Label).add_theme_constant_override("shadow_offset_y", maxi(3, int(big * 0.04)))
		(l as Label).add_theme_constant_override("line_spacing", -int(big * 0.25))
		(l as Label).modulate.a = 0.0
	_shout.add_theme_constant_override("separation", -int(big * 0.3))
	_shout.visible = true

## (Hide & Seek, Pete, 15 Dec: "much bigger, clearer text that pops up on your screen when someone is spotted/found/jail
## etc (in same style as the rules on count down at start). This info should replace the kill feed for this mode") a
## stack of dark cards low in the middle, the newest at the bottom: one big line, names in their team's colour, a smaller
## line under it; each slams in, stays NEWS_T and fades. NEWS_MAX at once.
## (Pete, 15 Dec: "move the pop up notices to the right of the screen where there's space so it doesn't get in the way of
## your view too much … Things like you found jinx etc … can stay central") news about you stays low in the middle;
## the rest goes down the right, between the minimap and the weapon box, a size smaller and right-aligned.
const NEWS_T := 3.4
const NEWS_MAX := 3
var _news_box: VBoxContainer    # news about you, low in the middle
var _news_side: VBoxContainer   # everyone else's, on the right
var news_shown := 0        # (the checks)
var news_last := ""        # (the checks) the newest card's words
var news_last_side := false   # (the checks) the newest card went on the right
func _build_news() -> void:
	_news_box = VBoxContainer.new()
	_news_box.add_theme_constant_override("separation", 8)
	_news_box.alignment = BoxContainer.ALIGNMENT_END
	_news_box.custom_minimum_size.x = 1000
	_pin(_news_box, Control.PRESET_CENTER_BOTTOM, -500, -150, false, true)
	_news_box.add_to_group("hud_news")   # (the subtitles rise over it: ui/captions.gd)
	add_child(_news_box)
	_news_side = VBoxContainer.new()
	_news_side.add_theme_constant_override("separation", 8)
	_pin(_news_side, Control.PRESET_TOP_RIGHT, -24, 268, true, false)
	add_child(_news_side)

func _on_hide_news(parts: Array, sub: String) -> void:
	if game == null or game.hide_seek == null or game.state != "fight":
		return
	var hs: Node = game.hide_seek
	var mine := parts.has(player)
	var box: VBoxContainer = _news_box if mine else _news_side
	var card := _card()
	var cs := card.get_theme_stylebox("panel") as StyleBoxFlat
	cs.bg_color.a = 0.8   # (as the countdown's rules card)
	cs.content_margin_left = 26 if mine else 18
	cs.content_margin_right = 26 if mine else 18
	cs.content_margin_top = 10 if mine else 7
	cs.content_margin_bottom = 12 if mine else 9
	card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER if mine else Control.SIZE_SHRINK_END
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	card.add_child(v)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12 if mine else 9)
	row.alignment = BoxContainer.ALIGNMENT_CENTER if mine else BoxContainer.ALIGNMENT_END
	v.add_child(row)
	var words: Array[String] = []
	for p in parts:
		var l: Label
		if p is Node and is_instance_valid(p):
			l = _label(40 if mine else 28, hs.team_col(p), "num")
			l.text = "YOU" if p == player else String(p.display_name).to_upper()
		else:
			l = _label(32 if mine else 23, WHITE, "strong")
			l.text = String(p)
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.add_child(l)
		words.append(l.text)
	if sub != "":
		var s := _label(18 if mine else 15, Color(1, 1, 1, 0.72), "text")
		s.text = sub
		s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if mine else HORIZONTAL_ALIGNMENT_RIGHT
		v.add_child(s)
	box.add_child(card)
	while box.get_child_count() > NEWS_MAX:
		box.get_child(0).free()
	news_shown += 1
	news_last_side = not mine
	news_last = " ".join(words) + (" / " + sub if sub != "" else "")
	card.modulate.a = 0.0
	card.scale = Vector2(1.25, 1.25)
	_news_pivot.call_deferred(card)
	var tw := card.create_tween().set_parallel(true)
	tw.tween_property(card, "modulate:a", 1.0, 0.12)
	tw.tween_property(card, "scale", Vector2.ONE, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var out := card.create_tween()
	out.tween_interval(NEWS_T)
	out.tween_property(card, "modulate:a", 0.0, 0.45)
	out.tween_callback(card.queue_free)

## a news card grows from its middle (once it's laid out; it may be gone by then, pushed off by newer ones)
func _news_pivot(card: Variant) -> void:   # (untyped: a freed card can't be passed as a Control)
	if is_instance_valid(card):
		var c := card as Control
		c.pivot_offset = c.size * 0.5 if c.get_parent() == _news_box else Vector2(c.size.x, c.size.y * 0.5)   # (the right's from its right edge)

## (Hide & Seek, Pete, 15 Dec: "It should be more obvious who is on the red and blue team ... List the 2 teams separately
## with a gap between them"; no points, no found) the players' list as two teams: yours (blue) on top, the other (red)
## under a gap; each under its own title with whether it's seeking or hiding and the rounds it's won; names in the team's
## colour, you first and edged white, a SEEKER or IN JAIL tag, times caught
var _team_box: VBoxContainer
var _team_heads: Array = []   # per place (0 yours, 1 theirs): {name, role, wins}
var _team_rows: Array = [[], []]
func _build_teams() -> void:
	_team_box = VBoxContainer.new()
	_team_box.add_theme_constant_override("separation", 3)
	_team_box.visible = false
	_lb_box.add_child(_team_box)
	for k in 2:
		if k == 1:
			var gap := Control.new()
			gap.custom_minimum_size.y = 14
			_team_box.add_child(gap)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 8)
		_team_box.add_child(h)
		var nm := _label(15, WHITE, "num")
		nm.add_theme_font_override("font", UI.spaced(UI.title(), 2))
		nm.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_float(nm)
		h.add_child(nm)
		# (Pete, 15 Dec: "Make the hiding rounds and seeking rounds won in yellow so it matches the score colour")
		var role := _label(9, GOLD, "cap")
		role.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		role.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_float(role)
		h.add_child(role)
		var wl := _label(9, GOLD, "cap")
		wl.text = "ROUNDS WON"
		wl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_float(wl)
		h.add_child(wl)
		var w := _label(22, GOLD, "num")
		w.custom_minimum_size.x = 30
		w.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		w.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_float(w)
		h.add_child(w)
		# (Pete, 15 Dec: "Players/caught should appear below the blue/red team line … also … above red team") each
		# team's own column heads, under its title
		var cols := _player_row(_team_box)
		(cols.plate.get_theme_stylebox("panel") as StyleBoxFlat).bg_color = Color(0, 0, 0, 0)
		for c in ["name", "d"]:
			var hl: Label = cols[c]
			hl.add_theme_font_override("font", UI.spaced(UI.text(600), 2))
			hl.add_theme_font_size_override("font_size", 9)
			hl.add_theme_color_override("font_color", Color(1, 1, 1, 0.7))
			_float(hl)
		cols.name.text = "PLAYERS"
		cols.d.text = "CAUGHT"
		cols.d.custom_minimum_size.x = HIDE_COL_W
		for c in ["stars", "k"]:
			(cols[c] as Label).visible = false
		_team_heads.append({"name": nm, "role": role, "wins": w, "cols": cols.plate})

func _fill_teams(hs: Node) -> void:
	if _team_box == null:
		_build_teams()
	_team_box.visible = true
	var mine: int = hs.team_of(player)
	if mine < 0:
		mine = 0
	for k in 2:
		var t: int = mine if k == 0 else 1 - mine
		var col: Color = hs.TEAM_BLUE if k == 0 else hs.TEAM_RED
		var members: Array = (hs.teams[t] as Array).filter(func(f): return is_instance_valid(f))
		members.sort_custom(func(a, b): return a.is_player or (not b.is_player and String(a.display_name) < String(b.display_name)))
		var hd: Dictionary = _team_heads[k]
		(hd.name as Label).text = "BLUE TEAM" if k == 0 else "RED TEAM"
		_set_col(hd.name as Label, col)
		var seeking: bool = members.any(func(f): return hs.is_seeker(f))
		(hd.role as Label).text = "·  SEEKING" if seeking else "·  HIDING"
		(hd.wins as Label).text = str(hs.team_wins(t))
		var rows: Array = _team_rows[k]
		var at: int = _team_box.get_children().find(_team_heads[k].cols) + 1
		while rows.size() < members.size():
			var r := _player_row(_team_box)
			_team_box.move_child(r.plate, at + rows.size())
			for c in ["stars", "k"]:
				(r[c] as Label).visible = false
			rows.append(r)
		for i in rows.size():
			var r: Dictionary = rows[i]
			var plate: PanelContainer = r.plate
			plate.visible = i < members.size()
			if not plate.visible:
				continue
			var f: Node = members[i]
			var st := plate.get_theme_stylebox("panel") as StyleBoxFlat
			_set_bg(st, Color(PLATE, 0.74))
			_set_edge_left(st, 4 if f.is_player else 0)
			_set_edge(st, WHITE)
			(r.name as Label).text = String(f.display_name)
			_set_col(r.name as Label, col)
			var jailed: bool = hs.is_jailed(f)
			(r.mk as Label).visible = hs.is_seeker(f) or jailed
			(r.mk as Label).text = "SEEKER" if hs.is_seeker(f) else "IN JAIL"
			_set_col(r.mk as Label, SEEK_RED if hs.is_seeker(f) else Color(1, 1, 1, 0.6))
			(r.d as Label).text = str(hs.caught.get(f, 0))
			(r.d as Label).custom_minimum_size.x = HIDE_COL_W
			plate.modulate.a = 0.75 if jailed else 1.0

## Hide & Seek (asked of the mode, like King of the Hill)
func _hide_mode() -> bool:
	return game != null and String(game.get("mode")) == "hide"

## Splat Snipers (asked of the mode too)
func _splat_mode() -> bool:
	return game != null and String(game.get("mode")) == "splat"

## Kill Race (asked of the mode too)
func _race_mode() -> bool:
	return game != null and String(game.get("mode")) == "race"

## (Kill Race) the race track under the clock (ui/race_track.gd), made the first time the mode plays, and the banner
## moved down under it; the plate pops on each of your eliminations
var race_track: Control = null
var race_callout: Control = null   # ui/race_callout.gd
var _race_was := -1
func _tick_race(rc: Node) -> void:
	var show: bool = rc != null and game.state == "fight"   # (with the other corners, after the countdown's rules card)
	if show and race_track == null:
		race_track = RaceTrack.new()
		var sh := Shader.new()
		sh.code = FACE_SHADER
		race_track.setup(game, player, sh)
		_pin(race_track, Control.PRESET_CENTER_TOP, 0, 104, false, false)
		race_track.offset_left = -RaceTrack.W * 0.5
		race_track.offset_right = RaceTrack.W * 0.5
		race_track.offset_bottom = 104.0 + RaceTrack.H
		add_child(race_track)
	if race_track != null:
		if show and not race_track.visible:
			race_track.reset()
		race_track.visible = show
		if show:
			race_track.refresh()
	_banner.offset_top = 104.0 + (RaceTrack.H + 8.0 if show else 0.0)
	if rc != null and race_callout == null:   # (phase 2: your own moments slammed across the screen)
		race_callout = RaceCallout.new()
		add_child(race_callout)
		rc.shout.connect(func(f: Node, word: String, sub: String, col: Color, level: int) -> void:
			if f == player and game.state == "fight":
				race_callout.push(word, sub, col, level))
	if race_callout != null and not show:
		race_callout.clear()
	if rc == null:
		_race_was = -1
		return
	var n: int = rc.points(player)
	if _race_was >= 0 and n > _race_was and game.state == "fight" and n % 2 == 1:
		_pop(_star_plate)   # (an even count pops with its pip)
	_race_was = n

var _splat_was := -1
## (Splat Snipers) the standing banner's words, if there's one to show: the rainbow sniper in your hands, its golden
## crate out, or no sniper yet
func _splat_banner(sp: Node) -> bool:
	var gid: String = player.gun_id
	if gid == Weapons.RAINBOW:
		_ban_a.text = "RAINBOW SNIPER"
		_ban_b.text = "·  ONE HIT DOWNS"
		_ban_col = GOLD
		return true
	if sp.rainbow_pos() != Vector3.INF:
		_ban_a.text = "RAINBOW SNIPER"
		_ban_b.text = "·  A GOLDEN CRATE IS OUT · GO GET IT"
		_ban_col = GOLD
		return true
	if not Weapons.is_sniper(gid):
		_ban_a.text = "FIND A SNIPER"
		_ban_b.text = "·  IN THE PURPLE CRATES"
		_ban_col = WHITE
		return true
	return false

## the mode's own words (built with the HUD, and again when the start screen switches mode: main.gd)
var _head_score: Label
var _head_k: Label
var _head_d: Label
var _load_l0: Label
var _load_l1: Label
var _load_rules: VBoxContainer
const LOAD_W := 900.0
const LOAD_Y := 300.0
const LOAD_Y_COUNTING := 340.0
func refresh_mode() -> void:
	var hm := _hide_mode()
	var sm := _splat_mode()
	var rm := _race_mode()
	if _head_score:
		_head_score.text = "PTS" if _king_mode() or rm else ("ELIM" if sm else "★")
		_head_score.visible = not hm   # (Hide & Seek: no points, no found since 15 Dec: only times caught)
	if _head_k:
		_head_k.text = "HITS" if sm else ("STRK" if rm else "K")   # (16 Dec, Sniper Splat!: K said the eliminations twice, as the pause menu found)
		_head_k.visible = not hm
		_head_d.text = "CAUGHT" if hm else "D"
		for l in [_head_k, _head_d]:
			l.custom_minimum_size.x = HIDE_COL_W if hm else 18.0
		_head_k.custom_minimum_size.x = SPLAT_COL_W if sm or rm else _head_k.custom_minimum_size.x
	if _goal_lbl:
		_goal_lbl.text = "HIDE OR SEEK" if hm else ("HOLD THE CROWN" if _king_mode() else ("SNIPER SPLAT!" if sm else ("KILL RACE" if rm else "CASH IN 10 STARS")))
	if _load_l1:
		_load_l0.text = String(game.mode_name()).to_upper() if game else "STAR HUNT"
		_load_l1.text = "8 PLAYERS · " + (String(game.level.text("name")).to_upper() if game and game.level else "THE MANSION")
	if _load_rules:
		for c in _load_rules.get_children():
			c.queue_free()
		var rules: PackedStringArray = game.rules() if game and game.level else PackedStringArray(["Find 10 hidden stars", "Cash them in at the shop", "First to cash in wins"])
		for i in rules.size():
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 16)
			row.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var n := _label(36, GOLD, "num")
			n.text = str(i + 1)
			n.custom_minimum_size.x = 22
			n.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			n.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			row.add_child(n)
			var t := _label(30, WHITE, "strong")
			t.text = rules[i]
			t.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			row.add_child(t)
			_load_rules.add_child(row)
	_last_stars = -1   # (the plate's pips are redrawn)
	_splat_was = -1
	for pip in _pips:   # (no pips in Splat Snipers)
		(pip as ColorRect).visible = not sm
	_role_was = "?"

## (King of the Hill) a gold marker over the loose crown, and a ring marker over the Hill, each with how far; off
## screen they sit on the screen's edge pointing the way (plan_modes.md §1: "a pointer to the crown when it's loose")
func _draw_marks() -> void:
	var sp: Node = game.splat if game else null   # (Splat Snipers) the golden crate while it's out
	if sp and sp.on and game.state == "fight" and player.cam != null and player.alive and sp.rainbow_pos() != Vector3.INF:
		_mark_at(player.cam, sp.rainbow_pos() + Vector3.UP * 1.3, "rainbow", 1.0)
	var kg: Node = game.king if game else null
	if kg == null or not kg.on or game.state != "fight" or player.cam == null or not player.alive:
		return
	var cam: Camera3D = player.cam
	if kg.crown_shown():   # (14 Dec: a dropped crown gets its marker when the minimap shows it, 10 s after the drop)
		_mark_at(cam, (kg.crown_at as Vector3) + Vector3.UP * 0.9, "crown", 1.0)
	var hp: Vector3 = kg.hill_pos()
	if hp != Vector3.INF and not kg.in_hill(player):
		_mark_at(cam, hp + Vector3.UP * 1.2, "hill", 0.75 if kg.holder == player else 0.45)

func _mark_at(cam: Camera3D, at: Vector3, kind: String, alpha: float) -> void:
	var sz := _marks.size
	var margin := 46.0
	var behind := cam.is_position_behind(at)
	var p := cam.unproject_position(at)
	var on := not behind and p.x > margin and p.x < sz.x - margin and p.y > margin and p.y < sz.y - margin
	var col := Color(GOLD, alpha)
	var dist: float = player.global_position.distance_to(at)
	if not on:   # on the edge, pointing the way
		var c := sz * 0.5
		var loc: Vector3 = cam.global_basis.inverse() * (at - cam.global_position)
		var dir := Vector2(loc.x, -loc.y)   # (camera space: x right, y up; behind you it still says which side)
		dir = dir.normalized() if dir.length() > 0.01 else Vector2.DOWN
		var half := c - Vector2(margin, margin)
		var k := minf(half.x / maxf(absf(dir.x), 0.001), half.y / maxf(absf(dir.y), 0.001))
		p = c + dir * k
		var tip := p + dir * 14.0
		var side := Vector2(-dir.y, dir.x) * 9.0
		_marks.draw_colored_polygon(PackedVector2Array([tip, p + side, p - side]), col)
	if kind == "crown":   # a little crown: a band and three points
		var w := 13.0
		var pts := PackedVector2Array([p + Vector2(-w, 6), p + Vector2(-w, -6), p + Vector2(-w * 0.5, 0), p + Vector2(0, -9),
			p + Vector2(w * 0.5, 0), p + Vector2(w, -6), p + Vector2(w, 6)])
		_marks.draw_colored_polygon(pts, col)
		pts.append(pts[0])
		_marks.draw_polyline(pts, Color(0.15, 0.1, 0.0, alpha * 0.8), 1.5, true)
	elif kind == "rainbow":   # (Splat Snipers) the golden crate: a gold diamond round a rainbow of four
		var dm := PackedVector2Array([p + Vector2(0, -12), p + Vector2(12, 0), p + Vector2(0, 12), p + Vector2(-12, 0)])
		_marks.draw_colored_polygon(dm, col)
		var hues := [Color("#ff2e88"), Color("#ffd400"), Color("#62e000"), Color("#00c2ff")]
		for i in 4:
			var a := Vector2.from_angle(i * PI * 0.5 - PI * 0.5) * 6.0
			var b := Vector2.from_angle((i + 1) * PI * 0.5 - PI * 0.5) * 6.0
			_marks.draw_colored_polygon(PackedVector2Array([p, p + a, p + b]), Color(hues[i], alpha))
		dm.append(dm[0])
		_marks.draw_polyline(dm, Color(0.15, 0.1, 0.0, alpha * 0.8), 1.5, true)
	else:   # the Hill: a ring
		_marks.draw_arc(p, 10.0, 0, TAU, 28, col, 3.0, true)
	var lbl := "%d m" % roundi(dist)
	var fs := 12
	var tw := _font.get_string_size(lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	_marks.draw_string(_font, p + Vector2(-tw * 0.5, 26), lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1, alpha * 0.9))

func _process(dt: float) -> void:
	# (12 Dec) and not while the player is out of the scene: a Quit to menu once ran this a frame after the player had
	# left it, and the aim check's ray had no world to cast in (Invalid access to 'direct_space_state')
	if player == null or not player.is_inside_tree():
		return
	_board_tick(dt)
	_hurt.color.a = maxf(0.0, _hurt.color.a - dt * 1.2)
	_hit_t = maxf(0.0, _hit_t - dt)
	for d in _dirs:
		d.t = float(d.t) - dt
	_dirs = _dirs.filter(func(d): return float(d.t) > 0.0)
	if not player.alive:
		_dirs.clear()
	_dirc.queue_redraw()
	_ammo_shake(dt)
	var id: String = player.current_weapon()
	var g := Weapons.stat(id)
	# health: the bar eases down after a hit, a pale trail waits a moment and follows (and jumps up with healing)
	var want := 0.0
	var danger := false
	if player.downed:
		_hp_title.text = "DOWN"
		_set_col(_hp_title, UI.col("danger"))
		_hp_num.text = str(ceili(player.dhp))
		want = clampf(player.dhp / 30.0, 0.0, 1.0)
		danger = true
	else:
		var king: bool = player.hp_max > player.HP_MAX   # (King of the Hill: the king's double health, out of 200)
		_hp_title.text = "KING'S HEALTH" if king else "HEALTH"
		_set_col(_hp_title, Color("#ffc83a") if king else GREY)
		_hp_num.text = str(ceili(player.hp)) if player.alive else "0"
		want = clampf(player.hp / player.hp_max, 0.0, 1.0) if player.alive else 0.0
		danger = player.hp <= 30.0
	if want < _hp_show - 0.002:
		_hp_trail_wait = 0.5
	_hp_show = lerpf(_hp_show, want, 1.0 - exp(-dt * 16.0))
	_hp_trail_wait -= dt
	if _hp_trail_k < _hp_show:
		_hp_trail_k = _hp_show
	elif _hp_trail_wait <= 0.0:
		_hp_trail_k = move_toward(_hp_trail_k, _hp_show, dt * 0.9)
	_hp_bar.size.x = BAR_W * _hp_show
	_hp_bar.visible = _hp_show > 0.01
	_hp_trail.size.x = BAR_W * _hp_trail_k
	_hp_trail.visible = _hp_trail_k > 0.01
	var bar_col: Color = UI.col("danger") if danger else UI.col("health")
	# (Pete, 10 Dec) standing still heals twice as fast: the bar shimmers brighter while it does
	if player.alive and not player.downed and player.hp < player.hp_max and player.regen_still() and player._now() - player.last_hurt > player.regen_delay():
		bar_col = bar_col.lerp(WHITE, 0.25 + 0.2 * sin(Time.get_ticks_msec() * 0.012))
	_set_bg(_hp_bar.get_theme_stylebox("panel") as StyleBoxFlat, bar_col)
	_set_col(_hp_num, UI.col("danger") if danger and player.alive else WHITE)
	var tint: Color = Color(0.35, 0.35, 0.35) if not player.alive else (Color(1.0, 0.55, 0.5) if player.downed else WHITE)
	if _face.material and tint != _face_tint:   # grey when you're out, reddish when you're down
		_face_tint = tint
		(_face.material as ShaderMaterial).set_shader_parameter("tint", tint)
	# weapon
	var skin: String = player.bat_skin if id == "bat" else player.gun_skin
	var sk: String = String(WeaponModel.SKIN_NAMES.get(skin, "")) if id != "fists" else ""
	_wpn_name.text = ((sk + " ") if sk != "" else "").to_upper() + String(g.name).to_upper()
	if id == "binos":   # (Hide & Seek's binoculars in hand: a weapon of their own, Pete, 14 Dec)
		_wpn_name.text = "BINOCULARS"
	var wcol: Color = GOLD if skin == "gold" and sk != "" else WHITE   # the gold bat glows gold
	# (Hide & Seek, Pete, 11 Dec) a seeker's bat thrown: it says so, not "fists", till they pick it up again
	var hs_: Node = game.get("hide_seek") if game else null
	var thrown: bool = id == "fists" and hs_ != null and hs_.bats != null and hs_.bats.bat_of(player) != null
	if thrown:
		_wpn_name.text = "BAT THROWN · GO GET IT"
		wcol = GOLD
	_set_col(_wpn_name, wcol)
	var melee := Weapons.is_melee(id)
	var full: int = 0 if melee else Weapons.full(player.gun_id)
	var cur: int = 0 if melee else int(player.ammo)
	var low: bool = not melee and cur <= 5
	_wpn_ammo.visible = not melee
	_wpn_of.visible = not melee
	_mag.visible = not melee
	if not melee:
		_wpn_ammo.text = str(cur)
		_wpn_of.text = "/ %d" % full
		_set_col(_wpn_ammo, UI.col("danger") if low else WHITE)
	if full != _mag_full or cur != _mag_cur or low != _mag_low:
		_mag_full = full
		_mag_cur = cur
		_mag_low = low
		var per := maxi(1, ceili(full / 30.0))
		_mag.custom_minimum_size.x = maxf(0.0, ceili(float(full) / per) * 6.0 - 2.0)
		_mag.queue_redraw()
	var melee_name := "BAT" if player.has_bat else ("BAT THROWN" if thrown else "FISTS")   # (everyone carries a bat now)
	var gun_name := String(Weapons.stat(player.gun_id).name).to_upper() if player.gun_id != "" else ("BINOCULARS" if is_instance_valid(player.binos) else "—")
	(_slot_m.get_child(0) as Label).text = "1  " + melee_name
	(_slot_g.get_child(0) as Label).text = "2  " + gun_name
	_chip_on(_slot_m, player.slot == "melee")
	_chip_on(_slot_g, player.slot != "melee")
	var gl: Array[String] = []
	# right click uses the item picked up last (or the only one), so its key line says so
	var rmb := "stun" if player.has_stun and (player.last_item == "stun" or not player.has_mine) else "mine"
	if player.has_mine:   # (x2, x3 when carrying more than one: Pete, 4 Dec)
		gl.append("%s%s  MINE%s" % [_key_of("use_mine"), (" / " + _btn_of("aim")) if rmb == "mine" else "", (" ×%d" % player.mines) if player.mines > 1 else ""])
	if player.has_stun:
		gl.append("%s%s  STUN%s" % [_key_of("use_stun"), (" / " + _btn_of("aim")) if rmb == "stun" else "", (" ×%d" % player.stuns) if player.stuns > 1 else ""])
	else:   # (Hide & Seek: a hider's used stun comes back after a minute, Pete, 14 Dec: how long)
		var hs_s: Node = game.get("hide_seek") if game else null
		var back: float = hs_s.stun_wait(player) if hs_s and hs_s.on else 0.0
		if back > 0.0:
			gl.append("STUN BACK IN %d" % ceili(back))
	if is_instance_valid(player.binos):   # (Hide & Seek: everyone's binoculars, a weapon of their own: flicked to on this
		# key, looked through on aim; a seeker tags through them with fire)
		var hs_b: Node = game.get("hide_seek") if game else null
		if player.slot == "binos":
			gl.append("%s  LOOK%s     %s  %s" % [_btn_of("aim"), ("  ·  %s TAG" % _btn_of("fire")) if hs_b and hs_b.is_seeker(player) else "", _key_of("use_mine"), "BAT" if player.has_bat else "PUT AWAY"])
		else:
			gl.append("%s  BINOCULARS" % _key_of("use_mine"))
	# (the boost's time left is its ring now: ui/boost_hud.gd)
	if player.daze_t > 0.0:
		gl.append("STUNNED")
	_gadget_lbl.text = "     ".join(gl)
	# (Hide & Seek, Pete, 15 Dec: "Remove the stun/rmb etc yellow writing above ammo") the stun badge in its place, for a
	# free hider
	var hs_g: Node = game.get("hide_seek") if game else null
	var hm: bool = hs_g != null and hs_g.on
	_gadget_lbl.visible = not gl.is_empty() and not hm
	var badge: bool = hm and game.state == "fight" and not hs_g.is_seeker(player) \
		and (player.has_stun or hs_g.stun_wait(player) > 0.0)   # (in jail too since 15 Dec: it comes back there)
	_stun_icon.visible = badge
	if badge:
		_stun_ready = player.has_stun
		_stun_back = 0.0 if _stun_ready else hs_g.stun_wait(player)
		_stun_icon.queue_redraw()
	if Settings.reduce_flash:   # (Settings → Reduce flashing) a soft grey veil, at about a third, in place of the white
		_white.color = Color(0.5, 0.52, 0.56, minf(float(player.flash_a), 1.0) * 0.35)
	else:
		_white.color = Color(1, 1, 1, player.flash_a)
	# centre messages
	if not player.alive and death_card:   # the "who got you" card says it (ui/death_card.gd)
		_center.text = ""
		_center_sub.text = ""
	elif not player.alive:
		_center.text = "ELIMINATED"
		_center_sub.text = "Respawning in %.0f" % ceilf(maxf(0.0, player.respawn_t))
	elif player.downed and hs_g != null and hs_g.is_jailed(player):   # (Pete, 15 Dec: batted down in jail, 2 s)
		_center.text = "KNOCKED DOWN"
		_center_sub.text = "Back up in %.1f s" % maxf(0.0, player.GET_UP * (1.0 - player.revive))
	elif player.downed:
		_center.text = "YOU'RE DOWN"
		_center_sub.text = "Crawl to cover · back up in %.1f s" % maxf(0.0, 5.0 * (1.0 - player.revive))
	else:
		_center.text = ""
		_center_sub.text = ""
	var raw: Variant = player.swap_offer   # (untyped first: a gun lying there can be gone, freed, by the time this runs)
	var offer: Node = raw if is_instance_valid(raw) else null
	_swap_card.visible = player.alive and not player.downed and offer != null
	if _swap_card.visible:   # standing on a different gun with 10+ bullets left in yours
		var o_name: String = Weapons.stat(offer.id).name
		if bool(offer.by_choice) and (player.gun_id == "" or player.ammo <= 0):   # (a gun dropped by someone eliminated: 7 Dec)
			_swap_text.text = "%s   Pick up the %s (%d)" % [_key_of("interact"), o_name, offer.ammo]
		else:
			_swap_text.text = "%s   Swap your %s (%d) for the %s (%d)" % [_key_of("interact"),
				Weapons.stat(player.gun_id).name, player.ammo, o_name, offer.ammo]
	_shield.visible = player.alive and player.shield_t > 0.0
	_shield_bar.visible = _shield.visible
	if _shield.visible:   # (18 Dec) which cover it is, and how much of it is left
		_shield.text = "CROWN SHIELD" if player.shield_gold else ("SPAWN SHIELD" if player.shield_whole > 1.0 else "SHIELD")
		_shield_bar.queue_redraw()
	var chute_up: bool = player.alive and bool(player.get("chute_on"))
	_chute_card.modulate.a = move_toward(_chute_card.modulate.a, 1.0 if chute_up else 0.0, dt * (5.0 if chute_up else 3.0))
	_chute_card.visible = _chute_card.modulate.a > 0.0
	if chute_up:
		if not Input.get_connected_joypads().is_empty():
			_chute_text.text = "Left stick  steer   ·   B  cut away"
		else:
			var mv := "".join(["move_forward", "move_left", "move_back", "move_right"].map(func(a): return _btn_of(a)))
			_chute_text.text = "%s  steer   ·   %s  cut away" % [mv, _btn_of("crouch")]
	_perf_tick(dt)
	_help.visible = Settings.show_help
	_help_t -= dt
	if not _help.visible:
		_help_t = 0.0
	elif _help_t <= 0.0:   # (19 Dec, the fps review) the controls line is a dozen key lookups: 4 times a second, and only when shown
		_help_t = 0.25
		_help.text = help_text(not Input.get_connected_joypads().is_empty())
	_fps.visible = Settings.show_fps
	if _fps.visible:
		_fps.text = "%d FPS" % Engine.get_frames_per_second()
	_on_target = _enemy_in_sights()
	_process_phase3(dt)
	_cross.queue_redraw()
	_optic.queue_redraw()

## the controls line: the controller's buttons when one is plugged in (controller pass, AAA phase 6), else your keys as
## they're bound now
func help_text(pad: bool) -> String:
	# (16 Dec, review) Hide & Seek's own: no guns, mines or swaps there; the binoculars, the stun, a seeker's bat and
	# its throw, a hider's lying flat
	var hs: Node = game.get("hide_seek") if game else null
	if hs != null and player != null:
		var seek: bool = hs.is_seeker(player)
		if pad:
			return "Left stick move · Right stick look · A jump · " + ("B crouch · RT swing · LT throw bat" if seek else "B crouch (hold: lie flat)") \
				+ " · D-pad ← binoculars · D-pad → stun · D-pad ↑ dance · Back camera · Start pause"
		var mv0 := "".join(["move_forward", "move_left", "move_back", "move_right"].map(func(a): return _btn_of(a)))
		return "%s move · %s jump · %s · %s binoculars · %s stun · %s dance · %s camera · %s pause" % [mv0, _btn_of("jump"),
			("%s crouch · %s swing · %s throw bat" % [_btn_of("crouch"), _btn_of("fire"), _btn_of("aim")]) if seek else ("%s crouch (hold: lie flat)" % _btn_of("crouch")),
			_key_of("use_mine"), _key_of("use_stun"), _key_of("emote"), _btn_of("camera_toggle"), _btn_of("pause").replace("Escape", "Esc")]
	if pad:
		return "Left stick move · Right stick look · A jump · B crouch · RT attack · LT aim or item · RB bat / gun · X swap gun · D-pad ← mine · D-pad → stun · Back camera · Start pause"
	var mv := "".join(["move_forward", "move_left", "move_back", "move_right"].map(func(a): return _btn_of(a)))
	return ("%s move · %s jump · %s crouch · %s camera · %s attack · %s aim or item · %s bat · %s gun · %s swap gun · %s mine · %s stun · "
			+ ("F3 bot view · " if Settings.dev_tools() else "") + "%s pause") % [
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
	# the corners wait out the countdown and slide in when the fight starts
	if game.state != _state_was:
		if game.state == "fight" and _state_was == "countdown":
			_slide_in()
		_state_was = game.state
	if game.state == "countdown":
		for c in _corners:
			(c[0] as Control).modulate.a = 0.0
	_lb_t -= dt
	if _lb_t <= 0.0:
		_lb_t = 0.25
		_fill_players()
	_clock.text = game.clock_text()
	_clock.add_theme_color_override("font_color", UI.col("danger") if game.race != null and game.race.frenzy and game.state == "fight" else WHITE)   # (Kill Race: red in the frenzy)
	_last_ten()
	var kg: Node = game.king   # (King of the Hill: the plate counts the crown's points, a pip for every 10)
	var hs: Node = game.hide_seek   # (Hide & Seek: the plate says your role and the round)
	var sp: Node = game.splat   # (Splat Snipers: the plate counts your eliminations; no pips, no goal)
	var rc: Node = game.race   # (Kill Race: the plate counts your eliminations to 20, a pip for every 2)
	var n: int = game.score_of(player)
	var pipn: int = n / 10 if kg else (0 if sp else (n / 2 if rc else n))
	_tick_race(rc)
	_tick_shout(dt, hs)
	if hs:
		_hide_plate(hs)
	else:
		_hide_plate(null)
		_star_num.text = str(n) if kg or sp or rc else "★ %d" % n
		_star_of.text = "ELIMS" if sp else "/ %d" % game.score_goal()
	if sp and n != _splat_was:
		if _splat_was >= 0 and n > _splat_was and game.state == "fight":
			_pop(_star_plate)
		else:
			for pip in _pips:   # (no pips in Splat Snipers: the first frame of it)
				(pip as ColorRect).visible = false
		_splat_was = n
	if pipn != _last_stars and not hs and not sp:
		if _last_stars >= 0 and game.state == "fight":
			var dn := pipn - _last_stars
			if kg or rc:
				if dn > 0:
					_pop(_star_plate)
			elif dn > 0:
				_show_banner("+%d STAR%s" % [dn, "" if dn == 1 else "S"], ("·  %d TO GO" % (game.STARS - n)) if n < game.STARS else "·  10 OF 10", GOLD)
				_star_pop()
			else:
				_show_banner("−%d STAR%s" % [-dn, "" if dn == -1 else "S"], "·  DROPPED", UI.col("danger"))
		for i in _pips.size():   # the pips fill; a new one flashes white
			var pip: ColorRect = _pips[i]
			var pc: Color = INK if i < pipn else Color(INK, 0.22)
			if i < pipn and _last_stars >= 0 and i >= _last_stars:
				pip.color = WHITE
				pip.create_tween().tween_property(pip, "color", pc, 0.6)
			else:
				pip.color = pc
		_last_stars = pipn
	var st := _star_plate.get_theme_stylebox("panel") as StyleBoxFlat
	_set_edge(st, WHITE)   # a white edge all round at 10 (King of the Hill: while you wear the crown)
	var lead: Node = game.standings()[0] if (sp or rc) and not game.standings().is_empty() else null
	if sp or rc:   # (a white edge while you lead)
		_set_edge_w(st, 2 if lead == player and n > 0 else 0)
		_goal_lbl.text = ("KILL RACE" if rc else "SNIPER SPLAT!") if lead == null or game.score_of(lead) == 0 else ("YOU LEAD" if lead == player else "%s LEADS · %d" % [String(lead.display_name).to_upper(), game.score_of(lead)])
	else:
		_set_edge_w(st, 2 if (kg.holder == player if kg else (n >= game.STARS and not hs)) else 0)
	if kg:
		if kg.holder != _king_was:
			_king_was = kg.holder
			if kg.holder == player:
				_pop(_star_plate)
		_goal_lbl.text = "YOU'RE KING" if kg.holder == player else ("%s IS KING" % String(kg.holder.display_name).to_upper() if kg.holder else "HOLD THE CROWN")
	_marks.queue_redraw()
	# the banner: a star change for a moment, else the shop hint while you hold 10 (it doesn't say which corner:
	# Pete, 30 Nov, you find it close up)
	_ban_t -= dt
	var bcol := _ban_col
	if _ban_t > 0.0:
		_ban_a.text = _ban_ta
		_ban_b.text = _ban_tb
		_banner.modulate.a = clampf(_ban_t / 0.35, 0.0, 1.0)
		_banner.visible = true
	elif kg and game.state == "fight" and kg.on and (kg.holder == player or kg.holder == null):
		# King of the Hill: wearing it, or it's loose (plan_modes.md §1)
		if kg.holder == player:
			_ban_a.text = "YOU HAVE THE CROWN"
			_ban_b.text = "·  IN THE HILL · DOUBLE POINTS" if kg.in_hill(player) else "·  HOLD IT · THE GOLD HILL SCORES DOUBLE"
		elif not kg.loose:
			_ban_a.text = "THE CROWN"
			_ban_b.text = "·  ON ITS STAND · GRAB IT"
		elif kg.crown_shown():
			_ban_a.text = "CROWN DOWN"
			_ban_b.text = "·  ON THE MAP · GRAB IT"
		else:   # (14 Dec) dropped: it's somewhere else, and not on the minimap yet
			_ban_a.text = "THE CROWN MOVED"
			_ban_b.text = "·  FIND IT · ON THE MAP IN %d" % int(ceilf(kg.hide_left()))
		_banner.modulate.a = 1.0
		_banner.visible = true
		bcol = GOLD
	elif hs and game.state == "fight" and hs.phase == "hide" and not hs.is_seeker(player):
		# Hide & Seek: a big HIDE while the seeker counts (plan_modes.md §2)
		_ban_a.text = "HIDE"
		_ban_b.text = "·  %s  ·  THE SEEKERS ARE COUNTING" % hs.clock_text()   # (a team of them since 14 Dec)
		_banner.modulate.a = 1.0
		_banner.visible = true
		bcol = WHITE
	elif hs and game.state == "fight" and hs.phase == "seek" and (hs.is_jailed(player) or hs.at_lock(player)):
		# (Pete, 14 Dec) in jail, waiting on a hider to smash the lock; or at its door, smashing it
		var dents := "%d / %d" % [int(hs.jail.hits), int(hs.JAIL_HITS)]
		if hs.is_jailed(player):
			# (Pete, 15 Dec: a bat in jail, for your team-mates and the bars, which call your team)
			_ban_a.text = "IN JAIL"
			_ban_b.text = ("·  LOCK %s" % dents) if int(hs.jail.hits) > 0 else "·  %s  BAT YOUR TEAM  ·  BANG THE BARS TO CALL FOR HELP" % _btn_of("fire")
			bcol = SEEK_RED
		else:
			_ban_a.text = "SMASH THE LOCK"
			_ban_b.text = "·  %s  ·  %s  ·  FREES %d" % [_btn_of("fire"), dents, hs.jailed.size()]
			bcol = GOLD
		_banner.modulate.a = 1.0
		_banner.visible = true
	elif sp and game.state == "fight" and sp.on and player.alive and _splat_banner(sp):
		# Splat Snipers: find a sniper while you've none; the golden crate while it's out; the rainbow sniper in hand
		_banner.modulate.a = 1.0
		_banner.visible = true
		bcol = _ban_col
	elif n >= game.STARS and game.state == "fight" and not kg and not hs and not sp and not rc:
		_ban_a.text = "10 STARS"
		_ban_b.text = "·  " + (String(game.level.text("shop_hint")) if game.level else "Find the open shop (a lawn corner or the roof) and cash in").to_upper()
		_banner.modulate.a = 1.0
		_banner.visible = true
		bcol = GOLD
	else:
		_banner.visible = false
	_set_col(_ban_a, bcol)
	_set_edge(_banner.get_theme_stylebox("panel") as StyleBoxFlat, bcol)
	_banner.pivot_offset = _banner.size * 0.5
	var cp: float = game.cash_progress(player)
	_cash_card.visible = cp > 0.0 and game.state == "fight"
	_cash_bar.size.x = 230.0 * cp
	_tick_aim(dt)
	# (Pete, 16 Dec: "The rules at the begining of hide and seek can stay on screen during your countdown to play") and on
	# Hide & Seek's black counting screen, a little lower: the round's own message goes between it and the count
	var count_rules: bool = _count_veil != null and _count_veil.visible
	_load_card.visible = game.state == "countdown" or count_rules
	_load_card.position.y = LOAD_Y_COUNTING if count_rules else LOAD_Y
	_veil_sub.visible = not count_rules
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
	if _shout and _shout.visible:   # (HERE THEY COME!! fills the screen: nothing else in the middle)
		_center.text = ""
		_center_sub.text = ""
	if _win_t >= 0.0:
		_win_t += dt
		_center.text = ""
		_center_sub.text = ""
		_top.visible = false   # the win title takes the top of the screen
		_banner.visible = false
		if _win_t > 2.5 and not _results_card.visible and show_results:
			_results_card.visible = true
			_fill_table(_results, 16)

## the protection bubble's time left: a thin rounded bar under its words, the bubble's own colour on a dark track
func _draw_shield_bar() -> void:
	if player == null or player.shield_t <= 0.0:
		return
	var w := _shield_bar.size.x
	var k := clampf(player.shield_t / maxf(0.05, player.shield_whole), 0.0, 1.0)
	var col: Color = Color(1.0, 0.78, 0.25) if player.shield_gold else Color(0.36, 0.86, 1.0)
	var track := StyleBoxFlat.new()
	track.bg_color = Color(0.02, 0.03, 0.05, 0.55)
	track.set_corner_radius_all(3)
	track.anti_aliasing = true
	_shield_bar.draw_style_box(track, Rect2(0, 1, w, 6))
	if k > 0.02:
		var fill := StyleBoxFlat.new()
		fill.bg_color = col
		fill.set_corner_radius_all(2)
		fill.anti_aliasing = true
		var fw := maxf(4.0, (w - 2.0) * k)
		_shield_bar.draw_style_box(fill, Rect2((w - fw) * 0.5, 2, fw, 4))   # (it closes in on the middle)

## the crosshair (ui/crosshair.gd, set up in Settings → Crosshair & hits): its arms open with the gun's current spread;
## a dot with the bat; hidden when aiming down iron sights in first person; red over an enemy in reach; the hit marker
func _draw_cross() -> void:
	if player == null or not player.alive or (game and game.state in ["won", "countdown"]) or (_count_veil and _count_veil.visible):
		return   # (and not over Hide & Seek's black counting screen, nor over the countdown's rules)
	if player.binos_k() > 0.3:
		return   # (nor through the binoculars)
	var c := _cross.size * 0.5
	var id: String = player.current_weapon()
	var melee: bool = Weapons.is_melee(id) or player.downed
	var aimed_fp: bool = player.first_person() and player.ads_k > 0.8
	var sight := String(Weapons.ads(id).sight)
	var spread_px := tan(deg_to_rad(player.current_spread())) / tan(deg_to_rad(player.cam.fov * 0.5)) * _cross.size.y * 0.5
	if melee or not aimed_fp:
		Crosshair.draw(_cross, c, Settings, spread_px if not melee and Settings.xh_dynamic else 0.0, melee, _on_target and Settings.xh_red)
	elif player.scoped():
		pass   # (the lens is drawn under the HUD: _draw_optic_layer)
	elif sight == "ring":
		_draw_pellet_ring(c, maxf(spread_px, 6.0))
	elif sight == "dot":
		_red_dot(c, 3.0)
	elif sight == "optic":
		var rk := clampf((player.ads_k - 0.8) / 0.2, 0.0, 1.0)
		if String(Weapons.ads(id).get("reticle", "dot")) == "ring":
			_draw_reflex_ring(c, rk)
		else:
			_draw_reflex_dot(c, rk)
	if _hit_t > 0.0 and Settings.hit_marker:
		Crosshair.draw_hit(_cross, c, Settings, _hit_t / 0.22, _hit_head, _hit_down)

## ---- the sights once aimed in first person (Pete, 2 Dec: a better ADS, different for SMGs, the shotgun and the
## crossbow / launcher; weapons.gd ADS)
const RED_DOT := Color(1.0, 0.165, 0.165)   # 1v1's reticle red (#ff2a2a)
const LENS_DARK := Color(0.043, 0.047, 0.063)

func _draw_optic_layer() -> void:
	if player != null and player.alive and not (game and game.state == "won") and player.binos_k() > 0.0:
		_draw_binos(_optic.size * 0.5, player.binos_k())
		return
	if player == null or not player.alive or (game and game.state == "won") or not player.scoped():
		return
	var sight := String(Weapons.ads(player.current_weapon()).sight)
	_draw_optic(_optic.size * 0.5, sight, clampf((player.ads_k - 0.9) / 0.1, 0.0, 1.0))

## the SMGs' and pistols': a small glowing red dot on the iron sights (1v1's red-dot reticle)
func _red_dot(c: Vector2, r: float, cv: Control = null) -> void:
	var to := cv if cv else _cross
	to.draw_circle(c, r + 2.6, Color(RED_DOT, 0.12))
	to.draw_circle(c, r + 1.2, Color(RED_DOT, 0.3))
	to.draw_circle(c, r + 0.6, Color(0.04, 0.07, 0.13, 0.55))
	to.draw_circle(c, r, RED_DOT)

## the SMGs' mini reflex sight (weapons/optic.gd): its red dot on the aim, in the window of the sight on the gun
## (k fades it in as the gun comes up)
func _draw_reflex_dot(c: Vector2, k: float) -> void:
	if k <= 0.0:
		return
	var s := _cross.size.y / 1080.0 * 1.5
	_cross.draw_circle(c, 5.0 * s, Color(RED_DOT, 0.14 * k))
	_cross.draw_circle(c, 3.4 * s, Color(RED_DOT, 0.35 * k))
	_cross.draw_circle(c, 2.4 * s, Color(RED_DOT, k))

## the crossbow's (Pete, 9 Dec: "a circle instead of a dot"): a thin red ring on the aim in the same reflex sight, the
## bolt landing in its middle, with the dot's soft glow round it
func _draw_reflex_ring(c: Vector2, k: float) -> void:
	if k <= 0.0:
		return
	var s := _cross.size.y / 1080.0 * 1.5
	_cross.draw_arc(c, 6.0 * s, 0.0, TAU, 48, Color(RED_DOT, 0.16 * k), 4.2 * s, true)
	_cross.draw_arc(c, 6.0 * s, 0.0, TAU, 48, Color(RED_DOT, k), 1.5 * s, true)

## the shotgun's: one thin ring the size of its pellet spread (it tightens as you aim and settle) and the dot, so you
## see where the 9 pellets will land
func _draw_pellet_ring(c: Vector2, r: float) -> void:
	_cross.draw_arc(c, r, 0.0, TAU, 72, Color(0.04, 0.07, 0.13, 0.45), 3.4, true)
	_cross.draw_arc(c, r, 0.0, TAU, 72, Color(1, 1, 1, 0.9), 1.6, true)
	_red_dot(c, 2.2)

## the launcher's optic: the screen goes dark outside a round lens that closes in as it comes up (k 0..1). Kept plain
## (Pete, 6 Dec: "clean ads"): the dot and one chevron under it for the rocket's drop, turning red with a ring when
## someone's under it (the crossbow had a lens like it with four fine hairs till 9 Dec, now the SMGs' reflex sight)
func _draw_optic(c: Vector2, kind: String, k: float) -> void:
	var sz := _optic.size
	var scope := kind == "scope"
	var r := minf(sz.x, sz.y) * (0.34 if scope else 0.38) * lerpf(1.35, 1.0, k * k * (3.0 - 2.0 * k))
	var w := sz.length() * 1.2
	var u := minf(sz.x, sz.y) / 1080.0
	_optic.draw_arc(c, r + w * 0.5, 0.0, TAU, 128, Color(LENS_DARK, k), w)   # outside the lens
	if scope:   # the HDR's (1v1's sniper scope): fine dark hairs right across the lens, a white rim glowing in, the red dot
		var hair := Color(LENS_DARK, 0.85 * k)
		_optic.draw_line(c - Vector2(r, 0), c + Vector2(r, 0), hair, 1.5 * u, true)
		_optic.draw_line(c - Vector2(0, r), c + Vector2(0, r), hair, 1.5 * u, true)
		_optic.draw_arc(c, r - 6.0 * u, 0.0, TAU, 128, Color(1, 1, 1, 0.14 * k), 12.0 * u, true)
		_optic.draw_arc(c, r, 0.0, TAU, 128, Color(1, 1, 1, k), 3.0 * u, true)
		# (Pete, 11 Dec: "Add tiny red circle to the sniper scope") a thin red ring round the dot, softly glowing
		_optic.draw_arc(c, 9.0 * u, 0.0, TAU, 48, Color(RED_DOT, 0.18 * k), 4.5 * u, true)
		_optic.draw_arc(c, 9.0 * u, 0.0, TAU, 48, Color(RED_DOT, k), 1.6 * u, true)
		_red_dot(c, 1.8 * u, _optic)
		# its zoom (Pete, 12 Dec: 2x to 6x on the wheel), small and white low in the lens
		var zt := "%dx" % player.scope_x
		var fs := roundi(30.0 * u)
		var tw := _font.get_string_size(zt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var zp := c + Vector2(-tw * 0.5, r * 0.82)
		_optic.draw_string(_font, zp + Vector2(0, 2.0 * u), zt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0, 0, 0, 0.5 * k))
		_optic.draw_string(_font, zp, zt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1, 0.9 * k))
		return
	_optic.draw_arc(c, r - 5.0 * u, 0.0, TAU, 128, Color(0, 0, 0, 0.3 * k), 10.0 * u, true)   # the lens edge shading in
	_optic.draw_arc(c, r, 0.0, TAU, 128, Color(0.16, 0.17, 0.2, k), 3.0 * u, true)   # and its rim
	var on := _on_target
	var ink2 := Color(RED_DOT, k) if on else Color(0.03, 0.035, 0.045, 0.9 * k)
	var chev := PackedVector2Array([c + Vector2(-0.06, 0.1) * r, c + Vector2(0, 0.06) * r, c + Vector2(0.06, 0.1) * r])
	_optic.draw_polyline(chev, ink2, 2.4 * u, true)
	_red_dot(c, 2.6 * u, _optic)
	if on:   # someone under it: a thin red ring round the dot, breathing
		var pr := (26.0 + 2.5 * sin(Time.get_ticks_msec() * 0.0126)) * u
		_optic.draw_arc(c, pr, 0.0, TAU, 64, Color(RED_DOT, 0.9 * k), 2.4 * u, true)

## Hide & Seek's binoculars (game/modes/binoculars.gd; Pete, 12 Dec): the view through two round lenses side by side,
## dark outside them, closing in as they come up (k 0..1), their zoom low in the middle
func _draw_binos(c: Vector2, k: float) -> void:
	var sz := _optic.size
	var ke := k * k * (3.0 - 2.0 * k)
	var u := minf(sz.x, sz.y) / 1080.0
	var r := minf(sz.x, sz.y) * 0.36 * lerpf(1.6, 1.0, ke)
	var dx := r * 0.72                        # each lens's centre this far from the middle
	var cl := c - Vector2(dx, 0)
	var cr := c + Vector2(dx, 0)
	var dark := Color(LENS_DARK, ke)
	# outside both lenses: dark, a strip at a time (the union of two circles is no single polygon to fill)
	var step := maxf(1.0, roundf(2.0 * u))
	var y := 0.0
	while y < sz.y:
		var my := y + step * 0.5 - c.y
		if absf(my) >= r:
			_optic.draw_rect(Rect2(0, y, sz.x, step), dark)
		else:
			var hw := sqrt(r * r - my * my)
			var a := cl.x - hw
			var b := cr.x + hw
			_optic.draw_rect(Rect2(0, y, maxf(0.0, a), step), dark)
			_optic.draw_rect(Rect2(b, y, maxf(0.0, sz.x - b), step), dark)
		y += step
	# the rims round the outsides only (where the lenses meet there's no edge), shading in, smoothing the strips' steps
	var t := acos(clampf(dx / r, -1.0, 1.0))
	for i in 2:
		var cc := cl if i == 0 else cr
		var a0 := t if i == 0 else -(PI - t)
		var a1 := TAU - t if i == 0 else PI - t
		_optic.draw_arc(cc, r - 10.0 * u, a0, a1, 96, Color(0, 0, 0, 0.28 * ke), 20.0 * u, true)
		_optic.draw_arc(cc, r + 2.0 * u, a0, a1, 96, dark, 6.0 * u, true)
		_optic.draw_arc(cc, r - 1.0 * u, a0, a1, 96, Color(0.2, 0.21, 0.24, ke), 2.5 * u, true)
	# a faint blue sheen on the glass
	_optic.draw_circle(c + Vector2(-dx * 0.4, -r * 0.45), r * 0.18, Color(0.6, 0.8, 1.0, 0.035 * ke))
	if player.binos and player.binos.up():
		var zt := "%dx" % int(player.binos.zoom)
		var fs := roundi(30.0 * u)
		var tw := _font.get_string_size(zt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var zp := c + Vector2(-tw * 0.5, r * 0.82)
		_optic.draw_string(_font, zp + Vector2(0, 2.0 * u), zt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0, 0, 0, 0.5 * ke))
		_optic.draw_string(_font, zp, zt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1, 0.9 * ke))
		# a seeker in the hunt: how to tag who they see (Pete, 13 Dec)
		var hs_t: Node = game.get("hide_seek") if game else null
		if hs_t and hs_t.on and hs_t.phase == "seek" and hs_t.is_seeker(player):
			var tt := "%s  TAG" % _btn_of("fire")
			var fs2 := roundi(22.0 * u)
			var tw2 := _font.get_string_size(tt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs2).x
			var tp := c + Vector2(-tw2 * 0.5, r * 0.82 + 30.0 * u)   # (under the zoom, on the dark where the lenses meet)
			_optic.draw_string(_font, tp + Vector2(0, 2.0 * u), tt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs2, Color(0, 0, 0, 0.5 * ke))
			_optic.draw_string(_font, tp, tt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs2, Color(1, 0.55, 0.5, 0.9 * ke))

## an enemy right under the crosshair and in reach: guns 150 m, the bat (or fists) its reach
func _enemy_in_sights() -> bool:
	# (18 Dec, found playing: a map switch's reload_current_scene took the player out of the tree a frame before the
	# HUD, whose next look down the crosshair had no world to ask: a script error, and a debugger break in the editor)
	if player == null or not player.is_inside_tree() or not player.alive or player.downed or game == null or player.cam == null:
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
	if not (o in game.fighters) or not player.can_hurt(o):   # (16 Dec: by the mode's rules, not just anyone alive)
		return false
	if Weapons.is_melee(id):
		var d: Vector3 = (o as Node3D).global_position - player.global_position
		return Vector2(d.x, d.z).length() <= reach
	return true
